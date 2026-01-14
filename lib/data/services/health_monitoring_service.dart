import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';

class HealthDataResult {
  final bool success;
  final Map<String, dynamic>? data;
  final String? error;

  HealthDataResult({
    required this.success,
    this.data,
    this.error,
  });
}

class HealthMonitoringService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<HealthDataResult> saveHealthData({
    required String sys,
    required String dia,
    required String heart,
    required String temp,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        return HealthDataResult(
          success: false,
          error: 'User not logged in',
        );
      }

      DateTime now = DateTime.now();
      String date = DateFormat('yyyy-MM-dd').format(now);
      String time = DateFormat('HH:mm:ss').format(now);
      String formattedDateTime = DateFormat('yyyy-MM-dd hh:mm a').format(now);

      Map<String, dynamic> healthData = {
        'userId': user.uid,  // Link to user
        'userName': user.displayName ?? 'Patient',
        'Date': date,
        'Time': time,
        'HeartRate': int.tryParse(heart) ?? 0,
        'BloodPressure': '$sys/$dia',
        'Temperature': double.tryParse(temp) ?? 0.0,
        'CreatedAt': FieldValue.serverTimestamp(),
      };

      await _firestore.collection('healthMonitor').add(healthData);

      Map<String, dynamic> uiData = {
        "sys": sys,
        "dia": dia,
        "heart": heart,
        "temp": temp,
        "date": formattedDateTime,
        "userId": user.uid,
      };

      return HealthDataResult(
        success: true,
        data: uiData,
      );
    } catch (e) {
      print('Error saving to Firebase: $e');
      return HealthDataResult(
        success: false,
        error: e.toString(),
      );
    }
  }

  // Add this method to HealthMonitoringService class
Future<List<Map<String, dynamic>>> getRecentMeasurements({
  String? patientId,
  int limit = 10,
}) async {
  try {
    final currentUser = _auth.currentUser;
    final targetUserId = patientId ?? currentUser?.uid;
    
    if (targetUserId == null) {
      return [];
    }

    print('Fetching recent measurements for user: $targetUserId');
    
    // REMOVE the Date filter to get ALL data
    QuerySnapshot querySnapshot = await _firestore
        .collection('healthMonitor')
        .where('userId', isEqualTo: targetUserId)
        .orderBy('CreatedAt', descending: true) // Newest first
        .limit(limit)
        .get();

    print('Found ${querySnapshot.docs.length} measurements');
    
    List<Map<String, dynamic>> measurements = [];
    
    for (var doc in querySnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      
      // Parse blood pressure
      final bp = data['BloodPressure']?.toString() ?? '';
      final List<String> bpParts = bp.split('/');
      final sys = bpParts.isNotEmpty ? bpParts[0] : '0';
      final dia = bpParts.length > 1 ? bpParts[1] : '0';
      
      // Format date - now handles ALL dates, not just today/yesterday
      String formattedDate = '';
      if (data['CreatedAt'] != null) {
        final timestamp = data['CreatedAt'] as Timestamp;
        final dateTime = timestamp.toDate();
        
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final readingDay = DateTime(dateTime.year, dateTime.month, dateTime.day);
        
        if (readingDay.isAtSameMomentAs(today)) {
          formattedDate = 'Today, ${DateFormat('h:mm a').format(dateTime)}';
        } else if (readingDay.isAtSameMomentAs(today.subtract(const Duration(days: 1)))) {
          formattedDate = 'Yesterday, ${DateFormat('h:mm a').format(dateTime)}';
        } else {
          formattedDate = DateFormat('MMM dd, h:mm a').format(dateTime);
        }
      } else {
        // Fallback to Date and Time fields
        final date = data['Date']?.toString() ?? '';
        final time = data['Time']?.toString() ?? '';
        formattedDate = '$date $time';
      }

      measurements.add({
        'id': doc.id,
        'sys': sys,
        'dia': dia,
        'heart': data['HeartRate']?.toString() ?? '0',
        'temp': data['Temperature']?.toString() ?? '0.0',
        'formattedDate': formattedDate,
        'dateTime': data['CreatedAt'],
        'rawData': data,
      });
    }

    return measurements;
  } catch (e) {
    print('Error getting recent measurements: $e');
    return [];
  }
}

  // Get health data for specific user
  Future<List<Map<String, dynamic>>> getHealthDataForUser({
    String? userId,
    String? patientId, // For nurse/family viewing specific patient
    int limit = 10,
  }) async {
    try {
      final currentUser = _auth.currentUser;
      final targetUserId = patientId ?? userId ?? currentUser?.uid;
      
      if (targetUserId == null) {
        return [];
      }

      QuerySnapshot querySnapshot = await _firestore
          .collection('healthMonitor')
          .where('userId', isEqualTo: targetUserId)
          .orderBy('CreatedAt', descending: true)
          .limit(limit)
          .get();

      return querySnapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    } catch (e) {
      print('Error getting health data: $e');
      return [];
    }
  }

  // Get today's reading for specific user
 Future<Map<String, dynamic>?> getTodaysReading({
  String? patientId,
}) async {
  try {
    final currentUser = _auth.currentUser;
    final targetUserId = patientId ?? currentUser?.uid;
    
    if (targetUserId == null) return null;

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    
    QuerySnapshot querySnapshot = await _firestore
        .collection('healthMonitor')
        .where('userId', isEqualTo: targetUserId)
        .where('Date', isEqualTo: today)
        .orderBy('Time', descending: true) // Get latest of today
        .limit(1)
        .get();

    if (querySnapshot.docs.isNotEmpty) {
      final doc = querySnapshot.docs.first;
      final data = doc.data() as Map<String, dynamic>;
      
      final bp = data['BloodPressure']?.toString() ?? '';
      final List<String> bpParts = bp.split('/');
      final sys = bpParts.isNotEmpty ? bpParts[0] : '0';
      final dia = bpParts.length > 1 ? bpParts[1] : '0';

      return {
        "id": doc.id,
        "sys": sys,
        "dia": dia,
        "heart": data['HeartRate']?.toString() ?? '0',
        "temp": data['Temperature']?.toString() ?? '0.0',
        "date": '$today ${data['Time']}',
        "timestamp": data['CreatedAt'],
        "userId": data['userId'],
      };
    }
    
    return null;
  } catch (e) {
    print('Error getting today\'s reading: $e');
    return null;
  }
}
Future<List<Map<String, dynamic>>> getPatientHistoricalData({
  required String patientId,
  int limit = 30, // Last 30 readings
}) async {
  try {
    print('Fetching historical data for patient: $patientId');
    
    QuerySnapshot querySnapshot = await _firestore
        .collection('healthMonitor')
        .where('userId', isEqualTo: patientId)
        .orderBy('CreatedAt', descending: true) // Get newest first
        .limit(limit)
        .get();

    List<Map<String, dynamic>> historicalData = [];
    
    for (var doc in querySnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      
      // Parse blood pressure
      final bp = data['BloodPressure']?.toString() ?? '';
      final List<String> bpParts = bp.split('/');
      final sys = bpParts.isNotEmpty ? bpParts[0] : '0';
      final dia = bpParts.length > 1 ? bpParts[1] : '0';
      
      // Format date and time nicely
      String formattedDateTime = '';
      if (data['CreatedAt'] != null) {
        final timestamp = data['CreatedAt'] as Timestamp;
        final dateTime = timestamp.toDate();
        
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final readingDay = DateTime(dateTime.year, dateTime.month, dateTime.day);
        
        if (readingDay.isAtSameMomentAs(today)) {
          formattedDateTime = 'Today, ${DateFormat('h:mm a').format(dateTime)}';
        } else if (readingDay.isAtSameMomentAs(today.subtract(const Duration(days: 1)))) {
          formattedDateTime = 'Yesterday, ${DateFormat('h:mm a').format(dateTime)}';
        } else {
          formattedDateTime = DateFormat('MMM dd, yyyy h:mm a').format(dateTime);
        }
      } else {
        // Fallback to Date and Time fields
        final date = data['Date']?.toString() ?? '';
        final time = data['Time']?.toString() ?? '';
        formattedDateTime = '$date $time';
      }

      historicalData.add({
        'id': doc.id,
        'sys': sys,
        'dia': dia,
        'heart': data['HeartRate']?.toString() ?? '0',
        'temp': data['Temperature']?.toString() ?? '0.0',
        'formattedDateTime': formattedDateTime,
        'date': data['Date'],
        'time': data['Time'],
        'createdAt': data['CreatedAt'],
        'rawData': data,
      });
    }

    print('Found ${historicalData.length} historical readings');
    return historicalData;
  } catch (e) {
    print('Error getting historical data: $e');
    return [];
  }
}
// Get assigned patients for nurse
Future<List<Map<String, dynamic>>> getAssignedPatients() async {
  try {
    final user = _auth.currentUser;
    if (user == null) return [];

    print('Fetching assigned patients for nurse: ${user.uid}');

    // Option 1: Check in patients collection where assignedNurse field contains nurse ID
    QuerySnapshot querySnapshot = await _firestore
        .collection('patients')
        .where('assignedNurses', arrayContains: user.uid)
        .get();

    // If no results from patients collection, try users collection as fallback
    if (querySnapshot.docs.isEmpty) {
      print('No patients found in patients collection, trying users collection...');
      querySnapshot = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'patient')
          .where('assignedNurses', arrayContains: user.uid)
          .get();
    }

    print('Found ${querySnapshot.docs.length} assigned patients');

    List<Map<String, dynamic>> patients = [];
    
    for (var doc in querySnapshot.docs) {
      final patientData = doc.data() as Map<String, dynamic>;
      final patientId = doc.id;
      
      // Get patient details
      String patientName = 'Unknown Patient';
      
      // Try different field names for name
      if (patientData['fullName'] != null) {
        patientName = patientData['fullName'];
      } else if (patientData['name'] != null) {
        patientName = patientData['name'];
      } else if (patientData['firstName'] != null && patientData['lastName'] != null) {
        patientName = '${patientData['firstName']} ${patientData['lastName']}';
      }
      
      // Get age if available
      int age = 0;
      if (patientData['age'] != null) {
        age = patientData['age'];
      } else if (patientData['dateOfBirth'] != null) {
        // Calculate age from date of birth
        try {
          final dob = (patientData['dateOfBirth'] as Timestamp).toDate();
          final now = DateTime.now();
          age = now.year - dob.year;
          if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
            age--;
          }
        } catch (e) {
          print('Error calculating age: $e');
        }
      }
      
      // Get today's health reading for this patient
      final todaysReading = await getTodaysReading(patientId: patientId);
      
      patients.add({
        'id': patientId,
        'name': patientName,
        'age': age,
        'userId': patientId,
        'todaysReading': todaysReading,
        'patientData': patientData, // Include all patient data for reference
      });
    }

    return patients;
  } catch (e) {
    print('Error getting assigned patients: $e');
    return [];
  }
}

  // Get family members patients
Future<List<Map<String, dynamic>>> getFamilyPatients() async {
  try {
    final user = _auth.currentUser;
    if (user == null) return [];

    // Find patients who have this family member in their familyMembers array
    QuerySnapshot querySnapshot = await _firestore
        .collection('users')
        .where('role', isEqualTo: 'patient')
        .where('familyMembers', arrayContains: user.uid)
        .get();

    List<Map<String, dynamic>> patients = [];
    
    for (var doc in querySnapshot.docs) {
      final patientData = doc.data() as Map<String, dynamic>;
      final patientId = doc.id;
      
      final todaysReading = await getTodaysReading(patientId: patientId);
      
      patients.add({
        'id': patientId,
        'name': patientData['fullName'] ?? patientData['name'] ?? 'Unknown',
        'userId': patientId,
        'todaysReading': todaysReading,
      });
    }

    return patients;
  } catch (e) {
    print('Error getting family patients: $e');
    return [];
  }
}
}