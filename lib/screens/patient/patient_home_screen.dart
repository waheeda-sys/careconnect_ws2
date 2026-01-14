import 'package:careconnect/screens/patient/profile/patient_profile_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'package:careconnect/screens/patient/health/health_monitoring.dart';

//ai
import 'package:careconnect/screens/ai/ai_chat_screen.dart';
import 'package:lucide_icons/lucide_icons.dart';

// Import tab screens
import 'package:careconnect/screens/patient/dashboard/patient_dashboard_tab.dart';
import 'package:careconnect/screens/patient/task/patient_tasks_tab.dart';

// Import widgets
import '../../core/widgets/floating_sos_button.dart';
import '../../data/services/notification_service.dart';

class PatientHomeScreen extends StatefulWidget {
  const PatientHomeScreen({super.key});

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen> with WidgetsBindingObserver{
  int _currentIndex = 0;
  // Tab screens (4 tabs now)
  late final List<Widget> _screens;
  bool _hasScheduledNotifications = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); // Untuk detect app resume
    _screens = [
      PatientDashboard(onTabChange: _onTabTapped),// Index 1 - Home
      const HealthMonitoringPage(), // Index 2 - Health
      const PatientTasksTab(),        // Index 3 - Tasks
      const PatientProfileScreen(),  // Index 4 - Profile
    ];
    // Schedule notification sebaik app start
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeAndScheduleNotifications();
    });
  }

  Future<void> _initializeAndScheduleNotifications() async {
    if (_hasScheduledNotifications) {
      print('⏭️ Notifications already scheduled, skipping...');
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      print('❌ No user logged in');
      return;
    }

    print('🔔 Initializing notifications for patient: ${user.uid}');

    NotificationService().initialize().then((_) {
      print('✅ Notification service initialized');

      NotificationService().initialize(requestBatteryOpt: true);
      // Schedule di background — tak block UI
      NotificationService().scheduleMedicationNotifications(user.uid).then((_) {
        _hasScheduledNotifications = true;
        print('✅ Patient notifications scheduled successfully');
      }).catchError((e) {
        print('❌ Failed to schedule: $e');
      });
    }).catchError((e) {
      print('❌ Failed to initialize notification service: $e');
    });
  }


  // Detect bila app balik dari background (resume)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed) {
      print('📱 App resumed, rescheduling notifications...');
      _hasScheduledNotifications = false; // Reset flag
      _initializeAndScheduleNotifications();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onTabTapped(int index) {
    setState(() {
      _currentIndex = index;
    });

    // Haptic feedback for better UX
    HapticFeedback.lightImpact();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Stack(
        children: [
          // Main content (tabs)
          IndexedStack(
            index: _currentIndex,
            children: _screens,
          ),

          // AI Chat Button - Bottom Right Corner (above bottom nav)
          Positioned(
            right: 16,
            bottom: 20, // 60px (bottom nav height) + 16px spacing
            child: FloatingActionButton(
              heroTag: 'ai_chat_fab',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AIChatScreen(),
                  ),
                );
              },
              backgroundColor: const Color(0xFF1f3a93),
              foregroundColor: Colors.white,
              elevation: 6,
              tooltip: 'Chat with AI Assistant',
              child: const Icon(
                LucideIcons.bot,
                size: 28,
              ),
            ),
          ),
        ],
      ),

      // SOS Button - kekal guna floatingActionButton supaya notch automatic & positioning sempurna
      floatingActionButton: SizedBox(
        width: 70,
        height: 70,
        child: FloatingSosButton(
          onPressed: _handleSosPressed,
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,

      // Bottom Navigation Bar dengan notch
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: BottomAppBar(
          shape: const CircularNotchedRectangle(),
          notchMargin: 10,
          color: Colors.white,
          elevation: 8,
          clipBehavior: Clip.antiAlias,
          child: Container(
            height: 60,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(icon: Iconsax.home_1, activeIcon: Iconsax.home_15, label: 'Home', index: 0),
                _buildNavItem(icon: Iconsax.heart, activeIcon: Iconsax.heart5, label: 'Health', index: 1),
                const SizedBox(width: 70), // Spacer untuk SOS notch
                _buildNavItem(icon: Iconsax.task_square, activeIcon: Iconsax.task_square5, label: 'Tasks', index: 2),
                _buildNavItem(icon: Iconsax.profile_circle, activeIcon: Iconsax.profile_circle5, label: 'Profile', index: 3),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required int index,
  }) {
    final isSelected = _currentIndex == index;

    return Expanded(
      child: InkWell(
        onTap: () => _onTabTapped(index),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isSelected ? activeIcon : icon,
                size: isSelected ? 26 : 24,
                color: isSelected ? AppColors.primary : Colors.grey[400],
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: isSelected ? 11 : 10,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: isSelected ? AppColors.primary : Colors.grey[400],
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleSosPressed() {
    // Haptic feedback for emergency button
    HapticFeedback.heavyImpact();

    // Show confirmation dialog
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Iconsax.danger, color: Colors.red, size: 28),
            SizedBox(width: 12),
            Text('Emergency Alert'),
          ],
        ),
        content: const Text(
          'Are you in an emergency? This will alert your family members and assigned nurse immediately.',
          style: TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _triggerEmergencyAlert();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: const Text(
              'Send Alert',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _triggerEmergencyAlert() {
    // TODO: Implement emergency alert logic
    // - Send notification to family members
    // - Send notification to assigned nurse
    // - Log emergency event
    // - Share location if permission granted

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Iconsax.tick_circle, color: Colors.white),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Emergency alert sent to your care team!',
                style: TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
      ),
    );
  }
}