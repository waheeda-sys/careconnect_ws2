import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:careconnect/data/models/medication_model.dart';
import 'package:careconnect/data/services/medication_service.dart';
import 'package:permission_handler/permission_handler.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isInitialized = false;

  Future<void> initialize({bool requestBatteryOpt = true}) async {
    if (_isInitialized) return;

    try {
      print('🔔 Initializing notification service...');
      await _requestPermissions();

      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');

      const settings = InitializationSettings(android: androidSettings);

      await _notifications.initialize(
        settings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      // Create high importance channel for Android
      const androidChannel = AndroidNotificationChannel(
        'medication_reminder',
        'Medication Reminder',
        description: 'Notifications for medication reminders',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );

      await _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(androidChannel);

      await _setupFCM();
      _isInitialized = true;
      print('✅ Notification service initialized');
      // Request ignore battery optimization (PALING PENTING!)
      if (requestBatteryOpt) {
        await _requestIgnoreBatteryOptimization();
      }
    } catch (e) {
      print('❌ Error initializing notification service: $e');
    }
  }

  Future<void> _requestPermissions() async {
    try {
      await _fcm.requestPermission(alert: true, badge: true, sound: true);

      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

      if (androidPlugin != null) {
        final notifPermission = await androidPlugin.requestNotificationsPermission();
        print('📱 Notification permission: ${notifPermission ?? "granted"}');

        // Try to request exact alarm permission (Android 12+)
        try {
          await androidPlugin.requestExactAlarmsPermission();
          print('⏰ Exact alarm permission requested (user will see system dialog)');
        } catch (e) {
          print('⚠️ Could not request exact alarm permission: $e');
          print('   User may need to enable manually in Settings');
        }
      }

      print('✅ Permissions setup completed');
    } catch (e) {
      print('❌ Error requesting permissions: $e');
    }
  }

  // BARU: Request ignore battery optimization
  Future<void> _requestIgnoreBatteryOptimization() async {
    try {
      final status = await Permission.ignoreBatteryOptimizations.status;
      if (status.isDenied) {
        final newStatus = await Permission.ignoreBatteryOptimizations.request();
        if (newStatus.isPermanentlyDenied || newStatus.isDenied) {
          print('⚠️ User denied ignore battery optimization – notifications may not work when app closed');
          // Optional: Show dialog explain & openAppSettings()
          // await openAppSettings();
        } else {
          print('✅ Ignore battery optimization granted');
        }
      } else if (status.isGranted) {
        print('✅ Battery optimization already ignored');
      }
    } catch (e) {
      print('❌ Error requesting ignore battery optimization: $e');
    }
  }

  Future<void> _setupFCM() async {
    String? token = await _fcm.getToken();
    if (token != null) await _saveFCMToken(token);
    _fcm.onTokenRefresh.listen(_saveFCMToken);
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
  }

  Future<void> _saveFCMToken(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await _firestore.collection('users').doc(user.uid).update({
      'fcmToken': token,
      'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
    });
  }

  void _handleForegroundMessage(RemoteMessage message) {
    if (message.notification != null) {
      _showNotification(
        title: message.notification!.title ?? 'CareConnect',
        body: message.notification!.body ?? '',
      );
    }
  }

  void _onNotificationTapped(NotificationResponse response) {
    print('🔔 Notification tapped: ${response.payload}');
  }

  Future<void> scheduleMedicationNotifications(String patientId) async {
    try {
      print('📅 Scheduling for patient: $patientId');
      await cancelAllNotifications();

      final medications = await MedicationService().fetchMedications(patientId);
      int scheduledCount = 0;

      for (var med in medications) {
        final count = await _scheduleMedicationReminders(med);
        scheduledCount += count;
      }
      print('✅ Successfully scheduled $scheduledCount notification(s)');

      // ✅ VERIFY SCHEDULED NOTIFICATIONS
      await _listPendingNotifications();
    } catch (e) {
      print('❌ Error scheduling notifications: $e');
    }
  }

  /// Schedule notifications for multiple patients (used by family members)
  Future<void> scheduleNotificationsForMonitoredPatients(List<String> patientIds) async {
    if (patientIds.isEmpty) {
      await cancelAllNotifications();
      return;
    }

    await cancelAllNotifications();

    try {
      print('Scheduling notifications for monitored patients: $patientIds');
      int totalScheduled = 0;

      for (final patientId in patientIds) {
        print('   Processing patient: $patientId');

        // Ambil nama patient
        final patientData = await MedicationService().getPatientData(patientId);
        final patientName = patientData['name'] ?? 'Patient';

        final medications = await MedicationService().fetchMedications(patientId);

        for (final med in medications) {
          // Pass patientName ke reminder
          final count = await _scheduleMedicationReminders(
            med,
            patientName: patientName, // ← Hanya di family side
          );
          totalScheduled += count;
        }
      }

      print('Successfully scheduled $totalScheduled notifications for family');
      await _listPendingNotifications();
    } catch (e) {
      print('Error scheduling family notifications: $e');
    }
  }

  // ✅ NEW: List all pending notifications (for debugging)
  Future<void> _listPendingNotifications() async {
    try {
      final pending = await _notifications.pendingNotificationRequests();
      print('📋 === PENDING NOTIFICATIONS (${pending.length}) ===');

      if (pending.isEmpty) {
        print('   ⚠️ NO PENDING NOTIFICATIONS! This is the problem.');
      } else {
        for (var notif in pending) {
          print('   ID: ${notif.id}');
          print('   Title: ${notif.title}');
          print('   Body: ${notif.body}');
          print('   ---');
        }
      }
    } catch (e) {
      print('❌ Error listing pending notifications: $e');
    }
  }

  Future<int> _scheduleMedicationReminders(Medication medication, {String? patientName,}) async {
    final now = tz.TZDateTime.now(tz.local);

    // Convert startDate and endDate to tz.TZDateTime
    final startDay = tz.TZDateTime(
        tz.local,
        medication.startDate.year,
        medication.startDate.month,
        medication.startDate.day
    );

    final endDay = tz.TZDateTime(
        tz.local,
        medication.endDate.year,
        medication.endDate.month,
        medication.endDate.day,
        23, 59, 59 // ✅ Set to end of day
    );

    print('   📅 Now: $now');
    print('   📅 Start: $startDay');
    print('   📅 End: $endDay');

    if (now.isAfter(endDay)) {
      print('   ⏭️ Medication period has ended. Skipping.');
      return 0;
    }

    int scheduledCount = 0;

    for (int i = 0; i < medication.times.length; i++) {
      final timeStr = medication.times[i].trim();
      final notificationId = _generateNotificationId(medication.id ?? 'med', i);

      print('   ⏰ Processing time slot: $timeStr (ID: $notificationId)');

      var scheduledDate = _getNextScheduledDate(timeStr, now, startDay);
      print('      First scheduled date: $scheduledDate');

      // ✅ PENTING: Check if within valid period
      if (scheduledDate.isAfter(endDay)) {
        print('      ⏭️ Scheduled date after end date. Skipping.');
        continue;
      }

        try {
          final String title = patientName != null
              ? '💊 $patientName'
              : '💊 Medication Reminder';

          final String body = 'Time to take ${medication.dosage} of ${medication.name}'
              '${medication.instructions.isNotEmpty == true ? " - ${medication.instructions}" : ""}';

          await _notifications.zonedSchedule(
            notificationId, // ✅ Unique ID per day
            title,
            body,
            scheduledDate,
            const NotificationDetails(
              android: AndroidNotificationDetails(
                'medication_reminder',
                'Medication Reminder',
                channelDescription: 'Notifications for medication reminders',
                importance: Importance.max,
                priority: Priority.high,
                icon: '@mipmap/ic_launcher',
                playSound: true,
                enableVibration: true,
              ),
            ),
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            matchDateTimeComponents: DateTimeComponents.time,
          );

          print('         ✓ Scheduled for: $scheduledDate');
        } catch (e) {
          print('         ❌ Failed to schedule: $e');
          break;
        }
      }
    return scheduledCount;
  }

  // ✅ IMPROVED: Better time parsing with validation
  tz.TZDateTime _getNextScheduledDate(String timeStr, tz.TZDateTime now, tz.TZDateTime startDay) {
    try {
      // Parse format like "08:00 AM" or "2:30 PM"
      final parts = timeStr.trim().split(RegExp(r'[:\s]+'));

      if (parts.length < 3) {
        print('      ⚠️ Invalid time format: $timeStr');
        return now.add(const Duration(hours: 1)); // Fallback
      }

      int hour = int.parse(parts[0]);
      final int minute = int.parse(parts[1]);
      final String period = parts[2].toUpperCase();

      // Convert to 24-hour format
      if (period == 'PM' && hour != 12) hour += 12;
      if (period == 'AM' && hour == 12) hour = 0;

      print('      Parsed time: $hour:${minute.toString().padLeft(2, '0')} ($period)');

      // Create scheduled time for today
      tz.TZDateTime scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );

      // If before start date, schedule from start date
      if (scheduled.isBefore(startDay)) {
        scheduled = tz.TZDateTime(
          tz.local,
          startDay.year,
          startDay.month,
          startDay.day,
          hour,
          minute,
        );
      }

      // If time has passed today, schedule for tomorrow
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
        print('      Time passed today, moved to: $scheduled');
      }

      return scheduled;
    } catch (e) {
      print('      ❌ Error parsing time "$timeStr": $e');
      return now.add(const Duration(hours: 1)); // Fallback
    }
  }

  int _generateNotificationId(String medicationId, int timeIndex) {
    return (medicationId + timeIndex.toString()).hashCode.abs() % 2147483647;
  }

  Future<void> _showNotification({required String title, required String body}) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'medication_reminder',
        'Medication Reminder',
        channelDescription: 'Notifications for medication reminders',
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    );
    await _notifications.show(DateTime.now().millisecond, title, body, details);
  }

  // ✅ TEST: Send immediate test notification
  Future<void> sendTestNotification() async {
    await _showNotification(
      title: '🧪 Test Notification',
      body: 'If you see this, notifications are working!',
    );
    print('🧪 Test notification sent');
  }

  Future<void> cancelAllNotifications() async {
    await _notifications.cancelAll();
    print('🗑️ All notifications cancelled');
  }
}