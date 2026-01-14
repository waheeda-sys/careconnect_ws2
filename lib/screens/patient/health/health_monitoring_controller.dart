import 'dart:async';
import 'package:careconnect/screens/patient/health/heart_rate_detector.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../data/services/health_monitoring_service.dart';
import '../../../data/services/camera_heart_rate_service.dart';
import 'package:firebase_auth/firebase_auth.dart';


class HealthMonitoringController {

   final String userRole;
  final String? targetPatientId;
  
  // Add Firebase Auth
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // Add patient info for nurse/family view
  Map<String, dynamic>? patientInfo;
  List<Map<String, dynamic>> assignedPatients = []; // For nurses
  List<Map<String, dynamic>> familyPatients = []; // For family members

  HealthMonitoringController({
    this.userRole = 'patient',
    this.targetPatientId, String? patientId,
  }) {
    _cameraHeartRateService.heartRateDetector = HeartRateDetector();
  }
  // Controllers
  final sysController = TextEditingController();
  final diaController = TextEditingController();
  final heartController = TextEditingController();
  final tempController = TextEditingController();

  // Data
  Map<String, dynamic>? todayReading;
  Map<String, String>? healthAnalysis;
  
  // Statistics
  String selectedPeriod = 'Weekly';
  Map<String, dynamic> statistics = {};
  
  // Camera Heart Rate
  final CameraHeartRateService _cameraHeartRateService = CameraHeartRateService();
  
  // Services
  final HealthMonitoringService _healthService = HealthMonitoringService();
  final HealthAnalysisService _analysisService = HealthAnalysisService();
  
  // Snackbar state
  String? snackbarMessage;
  Color? snackbarColor;

  // Getters for camera state
  bool get isMeasuringHeartRate => _cameraHeartRateService.isMeasuringHeartRate;
  int get heartRate => _cameraHeartRateService.heartRate;
  double get signalQuality => _cameraHeartRateService.signalQuality;

  

  Future<void> initializeCamera() async {
    await _cameraHeartRateService.initializeCamera();
  }

// Add these properties to HealthMonitoringController class
List<Map<String, dynamic>> recentMeasurements = [];

  get _controller => null;
  
  bool? get mounted => null;
  
  get period => null;

// Add this method to HealthMonitoringController class
Future<void> loadRecentMeasurements({int limit = 10}) async { // Increased limit to 10
  try {
    String? patientId;
    
    if (userRole == 'patient') {
      final user = _auth.currentUser;
      patientId = user?.uid;
    } else {
      patientId = targetPatientId;
    }

    if (patientId == null) {
      recentMeasurements = [];
      return;
    }

    // Get ALL recent measurements, not just today's
    recentMeasurements = await _healthService.getRecentMeasurements(
      patientId: patientId,
      limit: limit,
    );
    
    print('Loaded ${recentMeasurements.length} recent measurements');
  } catch (e) {
    print('Error loading recent measurements: $e');
    recentMeasurements = [];
  }
}

// Update the loadInitialData method in HealthMonitoringController
Future<void> loadInitialData(dynamic widget) async {
  await loadTodaysReading();
  await loadRecentMeasurements(limit: 3); // Load 3 recent measurements
  await _loadChartData();
  
  if (widget.userRole != 'patient') {
    await _controller.loadPatientInfo();
  }
  
  if (mounted ?? false) setState(() {});
}
// In HealthMonitoringController class
Future<Map<String, dynamic>> fetchChartData({
  required String metric,
  required String period,
}) async {
  try {
    final firestore = FirebaseFirestore.instance;
    
    String? targetUserId;
    if (userRole == 'patient') {
      final user = _auth.currentUser;
      targetUserId = user?.uid;
    } else {
      targetUserId = targetPatientId;
    }
    
    if (targetUserId == null) {
      return _getEmptyChartData(period == 'month');
    }
    
    // Get all user data
    QuerySnapshot allDataSnapshot = await firestore
        .collection('healthMonitor')
        .where('userId', isEqualTo: targetUserId)
        .get();
    
    if (allDataSnapshot.docs.isEmpty) {
      return _getEmptyChartData(period == 'month');
    }
    
    // Sort by date
    final sortedDocs = allDataSnapshot.docs.toList()
      ..sort((a, b) {
        final aData = a.data() as Map<String, dynamic>;
        final bData = b.data() as Map<String, dynamic>;
        final aTime = (aData['CreatedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final bTime = (bData['CreatedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return aTime.compareTo(bTime);
      });
    
    if (period == 'week') {
      return _processCurrentWeekData(sortedDocs, metric);
    } else {
      return _processMonthlyData(sortedDocs, metric);
    }
    
  } catch (e) {
    print('Error fetching chart data: $e');
    return _getEmptyChartData(period == 'month');
  }
}


// Process data for weekly view
Map<String, dynamic> _processCurrentWeekData(
  List<QueryDocumentSnapshot> docs, 
  String metric
) {
  final now = DateTime.now();
  
  // Find Monday of current week
  final monday = now.subtract(Duration(days: now.weekday - 1));
  final mondayDate = DateTime(monday.year, monday.month, monday.day);
  
  // Find Sunday of current week
  final sunday = mondayDate.add(const Duration(days: 6));
  final sundayDate = DateTime(sunday.year, sunday.month, sunday.day, 23, 59, 59);
  
  print('Current week: ${DateFormat('yyyy-MM-dd').format(mondayDate)} to ${DateFormat('yyyy-MM-dd').format(sundayDate)}');
  
  // Initialize all 7 days with 0
  final Map<String, List<double>> dailyData = {};
  final dateFormat = DateFormat('yyyy-MM-dd');
  
  for (int i = 0; i < 7; i++) {
    final date = mondayDate.add(Duration(days: i));
    final dateKey = dateFormat.format(date);
    dailyData[dateKey] = []; // Empty = will show 0
  }
  
  // Fill with actual data from current week only
  for (var doc in docs) {
    final data = doc.data() as Map<String, dynamic>;
    final timestamp = data['CreatedAt'] as Timestamp?;
    if (timestamp == null) continue;
    
    final docDate = timestamp.toDate();
    
    // Only include data from current week
    if (docDate.isAfter(mondayDate.subtract(const Duration(seconds: 1))) && 
        docDate.isBefore(sundayDate.add(const Duration(seconds: 1)))) {
      
      final dateKey = dateFormat.format(docDate);
      double value = _extractValueFromData(data, metric);
      
      if (value > 0 && dailyData.containsKey(dateKey)) {
        dailyData[dateKey]!.add(value);
      }
    }
  }

  final List<FlSpot> spots = [];
  final List<String> labels = [];
  final List<double> values = [];
  
  final dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  
  for (int i = 0; i < 7; i++) {
    final date = mondayDate.add(Duration(days: i));
    final dateKey = dateFormat.format(date);
    
    // Calculate average or use 0
    double avgValue = 0;
    if (dailyData[dateKey]!.isNotEmpty) {
      avgValue = dailyData[dateKey]!.reduce((a, b) => a + b) / dailyData[dateKey]!.length;
    }
    
    labels.add(dayNames[i]);
    values.add(avgValue);
    spots.add(FlSpot(i.toDouble(), avgValue));
  }
  
  return _calculateChartStats(spots, labels, values);
}
// Process data for monthly view
Map<String, dynamic> _processMonthlyData(List<QueryDocumentSnapshot> docs, String metric) {
  // Group data by month
  final Map<String, List<double>> monthlyData = {};
  final Map<String, String> monthToDisplay = {};
  
  for (var doc in docs) {
    final data = doc.data() as Map<String, dynamic>;
    final timestamp = data['CreatedAt'] as Timestamp?;
    if (timestamp == null) continue;
    
    final date = timestamp.toDate();
    final monthKey = DateFormat('yyyy-MM').format(date); // e.g., "2024-01"
    
    double value = _extractValueFromData(data, metric);
    
    if (value > 0) {
      if (!monthlyData.containsKey(monthKey)) {
        monthlyData[monthKey] = [];
        // Format as "Jan 2024", "Feb 2024", etc.
        monthToDisplay[monthKey] = DateFormat('MMM yyyy').format(date);
      }
      monthlyData[monthKey]!.add(value);
    }
  }
  
  // Sort months
  final sortedMonths = monthlyData.keys.toList()
    ..sort((a, b) => a.compareTo(b));
  
  // Keep only last 6 months
  final recentMonths = sortedMonths.length > 6 
      ? sortedMonths.sublist(sortedMonths.length - 6)
      : sortedMonths;
  
  final List<FlSpot> spots = [];
  final List<String> labels = [];
  final List<double> values = [];
  
  for (int i = 0; i < recentMonths.length; i++) {
    final monthKey = recentMonths[i];
    final monthlyValues = monthlyData[monthKey]!;
    final avgValue = monthlyValues.reduce((a, b) => a + b) / monthlyValues.length;
    
    // Use short month name (e.g., "Jan", "Feb")
    final date = DateFormat('yyyy-MM').parse(monthKey);
    final displayLabel = DateFormat('MMM').format(date); // "Jan", "Feb", etc.
    
    labels.add(displayLabel);
    values.add(avgValue);
    spots.add(FlSpot(i.toDouble(), avgValue));
  }
  
  return _calculateChartStats(spots, labels, values);
}

// Extract value based on metric
double _extractValueFromData(Map<String, dynamic> data, String metric) {
  switch (metric.toLowerCase()) {
    case 'blood pressure':
      final bp = data['BloodPressure']?.toString() ?? '0/0';
      final parts = bp.split('/');
      if (parts.isNotEmpty) {
        return double.tryParse(parts[0]) ?? 0; // Use systolic value
      }
      break;
    case 'heart rate':
      final hr = data['HeartRate'];
      if (hr != null) {
        if (hr is int) return hr.toDouble();
        if (hr is double) return hr;
        if (hr is String) return double.tryParse(hr) ?? 0;
      }
      break;
    case 'temperature':
      final temp = data['Temperature'];
      if (temp != null) {
        if (temp is int) return temp.toDouble();
        if (temp is double) return temp;
        if (temp is String) return double.tryParse(temp) ?? 0;
      }
      break;
  }
  return 0;
}

// Calculate chart statistics
Map<String, dynamic> _calculateChartStats(
  List<FlSpot> spots, 
  List<String> labels, 
  List<double> values
) {
  final nonZeroValues = values.where((v) => v > 0).toList();
  
  final double average = nonZeroValues.isNotEmpty 
      ? nonZeroValues.reduce((a, b) => a + b) / nonZeroValues.length 
      : 0;
  final double min = nonZeroValues.isNotEmpty 
      ? nonZeroValues.reduce((a, b) => a < b ? a : b) 
      : 0;
  final double max = nonZeroValues.isNotEmpty 
      ? nonZeroValues.reduce((a, b) => a > b ? a : b) 
      : 0;
  
  String trend = 'stable';
  if (nonZeroValues.length >= 2) {
    final firstValue = nonZeroValues.first;
    final lastValue = nonZeroValues.last;
    if (firstValue > 0) {
      final change = ((lastValue - firstValue) / firstValue * 100);
      
      if (change > 5) {
        trend = 'increasing';
      } else if (change < -5) {
        trend = 'decreasing';
      }
    }
  }
  
  return {
    'spots': spots,
    'labels': labels,
    'average': average,
    'min': min,
    'max': max,
    'trend': trend,
  };
}

Map<String, dynamic> _getEmptyChartData(bool isMonthView) {
  if (!isMonthView) {
    // Weekly: Current week Monday-Sunday with all 0s
    final List<FlSpot> spots = [];
    final List<String> labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    
    for (int i = 0; i < 7; i++) {
      spots.add(FlSpot(i.toDouble(), 0));
    }
    
    return {
      'spots': spots,
      'labels': labels,
      'average': 0,
      'min': 0,
      'max': 0,
      'trend': 'stable',
    };
  } else {
    // Monthly: unchanged
    final List<FlSpot> spots = [];
    final List<String> labels = [];
    
    final now = DateTime.now();
    for (int i = 5; i >= 0; i--) {
      final date = DateTime(now.year, now.month - i, 1);
      labels.add(DateFormat('MMM').format(date));
      spots.add(FlSpot((5 - i).toDouble(), 0));
    }
    
    return {
      'spots': spots,
      'labels': labels,
      'average': 0,
      'min': 0,
      'max': 0,
      'trend': 'stable',
    };
  }
}


 Future<void> loadTodaysReading() async {
  try {
    String? patientId = targetPatientId;
    
    // If nurse/family viewing specific patient, use that ID
    // Otherwise, use current user ID for patients
    if (userRole == 'patient') {
      final user = _auth.currentUser;
      patientId = user?.uid;
    }

    if (patientId == null) {
      todayReading = null;
      healthAnalysis = null;
      return;
    }

    final reading = await _healthService.getTodaysReading(
      patientId: patientId,
    );

    if (reading != null) {
      todayReading = reading;
      
      // Analyze the data
      healthAnalysis = _analysisService.analyzeHealthData(
        sys: int.tryParse(reading["sys"] ?? "0") ?? 0,
        dia: int.tryParse(reading["dia"] ?? "0") ?? 0,
        heart: int.tryParse(reading["heart"] ?? "0") ?? 0,
        temp: double.tryParse(reading["temp"] ?? "0.0") ?? 0.0,
      );
    } else {
      todayReading = null;
      healthAnalysis = null;
    }
  } catch (e) {
    print('Error loading today\'s reading: $e');
    todayReading = null;
    healthAnalysis = null;
  }
}

// Load patient info for nurse/family view
Future<void> loadPatientInfo() async {
  try {
    if (userRole == 'nurse') {
      assignedPatients = await _healthService.getAssignedPatients();
    } else if (userRole == 'family') {
      familyPatients = await _healthService.getFamilyPatients();
    }

    // If viewing specific patient, load their info
    if (targetPatientId != null) {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(targetPatientId!)
          .get();
      
      if (userDoc.exists) {
        patientInfo = userDoc.data() as Map<String, dynamic>;
      }
    }
  } catch (e) {
    print('Error loading patient info: $e');
  }
}

  Future<void> startHeartRateMeasurement() async {
    await _cameraHeartRateService.startHeartRateMeasurement(
      onHeartRateUpdate: (hr) {
        if (hr > 0) {
          heartController.text = hr.toString();
        }
      },
      onMeasurementComplete: (hr, success) {
        if (success && hr > 0) {
          showSnackbar('Heart rate measurement completed: $hr BPM', Colors.green);
        } else {
          showSnackbar('Could not detect heart rate. Please try again.', Colors.orange);
        }
      },
    );
  }

  Future<void> stopHeartRateMeasurement() async {
    await _cameraHeartRateService.stopHeartRateMeasurement();
  }

  Future<void> loadStatistics({required String metric, required String period}) async {
    // Replace with actual Firebase data
    statistics = {
      'avgSys': 125,
      'avgDia': 82,
      'avgHeartRate': 78,
      'avgTemp': 36.8,
      'readingsCount': 7,
      'trend': 'stable',
    };
  }

  Future<void> saveToFirebase() async {
  // Check permissions
   final user = _auth.currentUser;
  if (user == null) {
    showSnackbar('You must be logged in', Colors.red);
    return;
  }
  
  if (userRole != 'patient') {
    showSnackbar('Only patients can add health readings', Colors.orange);
    return;
  }

  if (sysController.text.isEmpty || diaController.text.isEmpty || 
      (heartController.text.isEmpty && _cameraHeartRateService.heartRate == 0) || 
      tempController.text.isEmpty) {
    showSnackbar('Please fill in all fields', Colors.red);
    return;
  }
  
  final result = await _healthService.saveHealthData(
    sys: sysController.text,
    dia: diaController.text,
    heart: heartController.text.isEmpty 
        ? _cameraHeartRateService.heartRate.toString() 
        : heartController.text,
    temp: tempController.text,
  );

  if (result.success) {
    todayReading = result.data;
    
    healthAnalysis = _analysisService.analyzeHealthData(
      sys: int.tryParse(sysController.text) ?? 0,
      dia: int.tryParse(diaController.text) ?? 0,
      heart: int.tryParse(
        heartController.text.isEmpty 
            ? _cameraHeartRateService.heartRate.toString() 
            : heartController.text
      ) ?? 0,
      temp: double.tryParse(tempController.text) ?? 0.0,
    );
    
    clearControllers();
    showSnackbar('Health data saved successfully!', Colors.green);
  } else {
    showSnackbar('Error saving data: ${result.error}', Colors.red);
  }
}

void showSnackbar(String message, Color color) {
  snackbarMessage = message;
  snackbarColor = color;
}

void clearSnackbar() {
  snackbarMessage = null;
  snackbarColor = null;
}

void clearControllers() {
  sysController.clear();
  diaController.clear();
  heartController.clear();
  tempController.clear();
_cameraHeartRateService.heartRateDetector = HeartRateDetector();}

  Future<void> _loadChartData() async {}
  
  void setState(Null Function() param0) {}

}

class HealthAnalysisService {
  Map<String, String> analyzeHealthData({
    required int sys,
    required int dia,
    required int heart,
    required double temp,
  }) {
    Map<String, String> analysis = {};

    // Blood Pressure Analysis
    if (sys < 90 || dia < 60) {
      analysis['bloodPressure'] = 'Low Blood Pressure';
      analysis['bpStatus'] = 'Low';
      analysis['bpDescription'] = 'Your blood pressure is lower than normal. Consider consulting a doctor.';
    } else if (sys <= 120 && dia <= 80) {
      analysis['bloodPressure'] = 'Normal Blood Pressure';
      analysis['bpStatus'] = 'Normal';
      analysis['bpDescription'] = 'Your blood pressure is within the normal range. Great job!';
    } else if (sys <= 129 && dia <= 80) {
      analysis['bloodPressure'] = 'Elevated Blood Pressure';
      analysis['bpStatus'] = 'Elevated';
      analysis['bpDescription'] = 'Your blood pressure is elevated. Consider lifestyle changes.';
    } else if (sys <= 139 || dia <= 89) {
      analysis['bloodPressure'] = 'High Blood Pressure (Stage 1)';
      analysis['bpStatus'] = 'High';
      analysis['bpDescription'] = 'You have stage 1 hypertension. Consult a doctor.';
    } else {
      analysis['bloodPressure'] = 'High Blood Pressure (Stage 2)';
      analysis['bpStatus'] = 'High';
      analysis['bpDescription'] = 'You have stage 2 hypertension. Seek medical attention.';
    }

    // Heart Rate Analysis
    if (heart < 60) {
      analysis['heartRate'] = 'Low Heart Rate (Bradycardia)';
      analysis['hrStatus'] = 'Low';
      analysis['hrDescription'] = 'Your heart rate is lower than normal for adults.';
    } else if (heart <= 100) {
      analysis['heartRate'] = 'Normal Heart Rate';
      analysis['hrStatus'] = 'Normal';
      analysis['hrDescription'] = 'Your heart rate is within the normal range.';
    } else {
      analysis['heartRate'] = 'High Heart Rate (Tachycardia)';
      analysis['hrStatus'] = 'High';
      analysis['hrDescription'] = 'Your heart rate is higher than normal.';
    }

    // Temperature Analysis
    if (temp < 36.0) {
      analysis['temperature'] = 'Low Body Temperature (Hypothermia)';
      analysis['tempStatus'] = 'Low';
      analysis['tempDescription'] = 'Your body temperature is below normal. Seek medical attention if symptomatic.';
    } else if (temp <= 37.5) {
      analysis['temperature'] = 'Normal Body Temperature';
      analysis['tempStatus'] = 'Normal';
      analysis['tempDescription'] = 'Your body temperature is within the normal range.';
    } else if (temp <= 38.5) {
      analysis['temperature'] = 'Mild Fever';
      analysis['tempStatus'] = 'Elevated';
      analysis['tempDescription'] = 'You have a mild fever. Rest and stay hydrated.';
    } else {
      analysis['temperature'] = 'High Fever';
      analysis['tempStatus'] = 'High';
      analysis['tempDescription'] = 'You have a high fever. Consider consulting a doctor.';
    }

    return analysis;
  }
}