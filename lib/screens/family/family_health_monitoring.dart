import 'dart:math' show min;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:careconnect/screens/patient/health/health_monitoring_controller.dart';
import 'package:careconnect/data/services/health_monitoring_service.dart';
import 'package:careconnect/screens/patient/health/all_measurement_page.dart';

class FamilyHealthMonitoringPage extends StatefulWidget {
  final String? patientId;
  final String? patientName;
  final String? relationship;
  final Map<String, dynamic>? initialPatientData;

  const FamilyHealthMonitoringPage({
    super.key,
    this.patientId,
    this.patientName,
    this.relationship,
    this.initialPatientData,
  });

  @override
  State<FamilyHealthMonitoringPage> createState() => _FamilyHealthMonitoringPageState();
}

class _FamilyHealthMonitoringPageState extends State<FamilyHealthMonitoringPage> {
  late HealthMonitoringController? _controller;
  int _selectedPeriod = 0; // 0: Week, 1: Month
  String _selectedMetric = 'Blood Pressure';
  
  // Chart data state
  List<FlSpot> _chartSpots = [];
  List<String> _chartLabels = [];
  double _chartAverage = 0;
  double _chartMin = 0;
  double _chartMax = 0;
  String _chartTrend = 'stable';
  bool _isLoadingChart = false;
  
  // Patient list state
  List<Map<String, dynamic>> _linkedPatients = [];
  bool _isLoadingPatients = false;
  
  // Firebase instances
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // Service instance
  final HealthMonitoringService _healthService = HealthMonitoringService();

  @override
  void initState() {
    super.initState();
    
    // Only initialize controller if patient is selected
    if (widget.patientId != null && widget.patientName != null) {
      _controller = HealthMonitoringController(
        userRole: 'family',
        targetPatientId: widget.patientId!,
      );
      _loadInitialData();
    } else {
      _controller = null;
      // Load linked patients
      _loadLinkedPatients();
    }
  }

  Future<void> _loadLinkedPatients() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      if (mounted) {
        setState(() => _isLoadingPatients = true);
      }
      
      print('Loading patients for family member: ${user.uid}');
      
      // Query familyMembers collection where familyId matches current user
      QuerySnapshot familyMemberSnapshot = await _firestore
          .collection('familyMembers')
          .where('familyId', isEqualTo: user.uid)
          .get();

      print('Found ${familyMemberSnapshot.docs.length} family member documents');

      List<Map<String, dynamic>> patients = [];
      
      for (var doc in familyMemberSnapshot.docs) {
        final memberData = doc.data() as Map<String, dynamic>;
        final linkedPatients = (memberData['linkedPatients'] as List<dynamic>?) ?? [];
        
        print('Family member: ${memberData['fullName']} has ${linkedPatients.length} linked patients');
        
        for (var patientId in linkedPatients) {
          final patientIdStr = patientId.toString();
          print('Fetching patient data for ID: $patientIdStr');
          
          // Get patient details from users collection
          DocumentSnapshot patientSnapshot = await _firestore
              .collection('users')
              .doc(patientIdStr)
              .get();
          
          if (patientSnapshot.exists) {
            final patientData = patientSnapshot.data() as Map<String, dynamic>;
            print('Found patient: ${patientData['fullName']}');
            
            // Get today's health reading for this patient
            final todaysReading = await _getTodaysReading(patientIdStr);
            
            // Get relationship from member data if available
            String relationship = 'Family Member';
            if (memberData.containsKey('relationshipType')) {
              relationship = memberData['relationshipType'] as String;
            } else if (memberData.containsKey('fullName')) {
              relationship = 'Linked to ${memberData['fullName']}';
            }
            
            patients.add({
              'id': patientIdStr,
              'name': patientData['fullName'] ?? 'Unknown Patient',
              'email': patientData['email'] ?? '',
              'relationship': relationship,
              'age': _calculateAge(patientData['dateOfBirth']),
              'todaysReading': todaysReading,
              'memberData': memberData,
            });
          } else {
            print('Patient document not found for ID: $patientIdStr');
          }
        }
      }

      // Remove duplicates in case same patient is linked to multiple family members
      final uniquePatients = <String, Map<String, dynamic>>{};
      for (var patient in patients) {
        uniquePatients[patient['id']] = patient;
      }

      if (mounted) {
        setState(() {
          _linkedPatients = uniquePatients.values.toList();
          _isLoadingPatients = false;
        });
      }
      
      print('Total unique patients loaded: ${_linkedPatients.length}');
    } catch (e) {
      print('Error loading linked patients: $e');
      if (mounted) {
        setState(() {
          _isLoadingPatients = false;
          _linkedPatients = [];
        });
      }
    }
  }

  Future<Map<String, dynamic>?> _getTodaysReading(String patientId) async {
    try {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      
      print('Fetching today\'s reading for patient: $patientId');
      
      QuerySnapshot querySnapshot = await _firestore
          .collection('healthMonitor')
          .where('userId', isEqualTo: patientId)
          .where('Date', isEqualTo: today)
          .orderBy('CreatedAt', descending: true)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final doc = querySnapshot.docs.first;
        final data = doc.data() as Map<String, dynamic>;
        
        final bp = data['BloodPressure']?.toString() ?? '';
        final List<String> bpParts = bp.split('/');
        final sys = bpParts.isNotEmpty ? bpParts[0] : '0';
        final dia = bpParts.length > 1 ? bpParts[1] : '0';

        print('Found today\'s reading: ${data['BloodPressure']}');
        
        return {
          "sys": sys,
          "dia": dia,
          "heart": data['HeartRate']?.toString() ?? '0',
          "temp": data['Temperature']?.toString() ?? '0.0',
        };
      }
      
      print('No reading found for today');
      return null;
    } catch (e) {
      print('Error getting today\'s reading: $e');
      return null;
    }
  }

  String? _calculateAge(String? dateOfBirth) {
    if (dateOfBirth == null) return null;
    try {
      final dob = DateTime.parse(dateOfBirth);
      final now = DateTime.now();
      final age = now.year - dob.year;
      return age.toString();
    } catch (e) {
      return null;
    }
  }

  Future<void> _loadInitialData() async {
    if (_controller == null) return;
    
    await _controller!.loadTodaysReading();
    await _controller!.loadRecentMeasurements(limit: 3);
    await _loadChartData();
    
    if (mounted) setState(() {});
  }
  
  Future<void> _loadChartData() async {
    if (!mounted || _controller == null) return;
    
    setState(() {
      _isLoadingChart = true;
    });
    
    try {
      final result = await _controller!.fetchChartData(
        metric: _selectedMetric.toLowerCase(),
        period: _selectedPeriod == 0 ? 'week' : 'month',
      );
      
      if (mounted) {
        setState(() {
          _chartSpots = result['spots'] ?? [];
          _chartLabels = result['labels']?.cast<String>() ?? [];
          _chartAverage = result['average'] ?? 0;
          _chartMin = result['min'] ?? 0;
          _chartMax = result['max'] ?? 0;
          _chartTrend = result['trend'] ?? 'stable';
          _isLoadingChart = false;
        });
      }
    } catch (e) {
      print('Error loading chart data: $e');
      if (mounted) {
        setState(() {
          _isLoadingChart = false;
          _chartSpots = [];
          _chartLabels = [];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // If no patient is selected, show patient list
    if (widget.patientId == null || widget.patientName == null) {
      return _buildPatientList();
    }
    
    // If patient is selected, show their monitoring data
    return _buildHealthMonitoring();
  }

  Widget _buildPatientList() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Family Members'),
        backgroundColor: const Color(0xFF1f3a93),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.refreshCw),
            onPressed: _loadLinkedPatients,
          ),
        ],
      ),
      body: _isLoadingPatients
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _linkedPatients.isEmpty
              ? _buildEmptyPatientsState()
              : RefreshIndicator(
                  onRefresh: _loadLinkedPatients,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _linkedPatients.length,
                    itemBuilder: (context, index) {
                      final patient = _linkedPatients[index];
                      return _buildPatientCard(patient);
                    },
                  ),
                ),
    );
  }

  Widget _buildEmptyPatientsState() {
    final user = _auth.currentUser;
    
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.users,
            size: 64,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          const Text(
            'No Family Members Linked',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'You haven\'t been linked to any family members yet.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey[600],
              ),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadLinkedPatients,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: const Text('Refresh'),
          ),
          
          // Debug information (optional)
          if (user != null) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[200] ?? Colors.grey),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Debug Information:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Your User ID: ${user.uid}'),
                  const SizedBox(height: 4),
                  Text('Your Email: ${user.email ?? "No email"}'),
                  const SizedBox(height: 8),
                  const Text(
                    'The system is looking for approved links in the familyMembers collection where familyId matches your User ID.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

 Widget _buildPatientCard(Map<String, dynamic> patient) {
  final todaysReading = patient['todaysReading'];
  
  return Card(
    margin: const EdgeInsets.only(bottom: 12),
    elevation: 2,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.all(12),
      leading: CircleAvatar(
        radius: 30,
        backgroundColor: const Color(0xFF1f3a93).withOpacity(0.1),
        child: Text(
          patient['name'][0].toUpperCase(),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1f3a93),
          ),
        ),
      ),
      title: Text(
        patient['name'],
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
      trailing: const Icon(LucideIcons.chevronRight),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => FamilyHealthMonitoringPage(
              patientId: patient['id'],
              patientName: patient['name'],
              relationship: patient['relationship'] ?? 'Family Member',
              initialPatientData: todaysReading,
            ),
          ),
        );
      },
    ),
  );
}

  Widget _buildHealthMonitoring() {
  return Scaffold(
    backgroundColor: Colors.grey[50],
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _refreshData,
        child: CustomScrollView(
          slivers: [
            // App Bar with back button
            SliverAppBar(
              expandedHeight: 120,
              floating: false,
              pinned: true,
              backgroundColor: AppColors.primary,
              flexibleSpace: FlexibleSpaceBar(
                title: Text(
                  '${widget.patientName}\'s Health',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                background: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.primary,
                        AppColors.primary.withOpacity(0.8),
                      ],
                    ),
                  ),
                ),
              ),
              leading: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () {
                  Navigator.pop(context);
                },
              ),
            ),

            // Content
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Today's Summary Card
                    _buildTodaySummary(),
                    const SizedBox(height: 24),

                    // Quick Vitals Grid
                    _buildQuickVitalsWithRealData(),
                    const SizedBox(height: 24),

                    // Chart Section
                    _buildChartSection(),
                    const SizedBox(height: 24),

                    // Recent Measurements
                    _buildSectionHeader('Recent Measurements', 
                      'View All',
                      onViewAll: () {
                        if (_controller != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => AllMeasurementsPage(
                                controller: _controller!,
                                patientName: widget.patientName,
                                isReadOnly: true, // Family is read-only
                                userRole: 'family',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                    _buildRecentMeasurements(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildTodaySummary() {
  final hasData = _controller?.todayReading != null;
  
  return Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.primary,
          AppColors.primary.withOpacity(0.8),
        ],
      ),
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withOpacity(0.3),
          blurRadius: 20,
          spreadRadius: 2,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                hasData ? LucideIcons.heart : LucideIcons.heartPulse,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Health Summary', 
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        LucideIcons.calendar,
                        size: 12,
                        color: Colors.white.withOpacity(0.8),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        DateFormat('MMM dd, yyyy').format(DateTime.now()),
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: _buildSummaryItem(
                icon: LucideIcons.activity,
                label: 'Vitals Status',
                value: hasData ? 'Recorded' : 'No Data',
              ),
            ),
            Container(
              width: 1,
              height: 40,
              color: Colors.white.withOpacity(0.3),
            ),
            Expanded(
              child: _buildSummaryItem(
                icon: LucideIcons.checkCircle2,
                label: 'Overall',
                value: _getOverallStatus(),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

Future<void> _refreshData() async {
  if (_controller == null) return;
  
  // Show a loading state
  if (mounted) {
    setState(() {
      _isLoadingChart = true;
    });
  }
  
  try {
    // Reload all data
    await _loadInitialData();
    
    // Also reload chart data specifically
    await _loadChartData();
    
    // Optional: Show a success message
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Health data refreshed'),
        duration: Duration(seconds: 1),
      ),
    );
  } catch (e) {
    // Show error message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error refreshing: $e'),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
  String _getOverallStatus() {
  if (_controller?.healthAnalysis == null) return 'No Data';
  
  int normalCount = 0;
  if (_controller!.healthAnalysis?['bpStatus']?.toLowerCase() == 'normal') normalCount++;
  if (_controller!.healthAnalysis?['hrStatus']?.toLowerCase() == 'normal') normalCount++;
  if (_controller!.healthAnalysis?['tempStatus']?.toLowerCase() == 'normal') normalCount++;
  
  // MATCH PATIENT PAGE LOGIC
  if (normalCount == 3) return 'Excellent'; 
  if (normalCount >= 2) return 'Good';      
  if (normalCount >= 1) return 'Fair';       
  return 'Needs Attention';                
}
  Widget _buildSummaryItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.9),
            fontSize: 12,
            letterSpacing: 0.2,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildQuickVitalsWithRealData() {
  final todayReading = _controller?.todayReading;
  final hasTodaysData = _hasTodaysReading(todayReading);
  
  return Column(
    children: [
      // First row: Blood Pressure and Heart Rate
      Row(
        children: [
          // Blood Pressure Card
          Expanded(
            child: _buildVitalCard(
              icon: LucideIcons.activity,
              label: 'Blood Pressure',
              value: hasTodaysData 
                  ? '${todayReading!["sys"]}/${todayReading["dia"]}'
                  : '--/--',
              unit: 'mmHg',
              status: hasTodaysData 
                  ? (_controller!.healthAnalysis?['bpStatus'] ?? '--')
                  : 'No data',
              statusColor: hasTodaysData 
                  ? _getStatusColor(_controller!.healthAnalysis?['bpStatus'] ?? '')
                  : Colors.grey,
              color: Colors.red[400]!,
              time: hasTodaysData ? 'Today' : 'No data',
            ),
          ),
          const SizedBox(width: 12),
          
          // Heart Rate Card
          Expanded(
            child: _buildVitalCard(
              icon: LucideIcons.heart,
              label: 'Heart Rate',
              value: hasTodaysData 
                  ? todayReading!["heart"].toString()
                  : '--',
              unit: 'bpm',
              status: hasTodaysData 
                  ? (_controller!.healthAnalysis?['hrStatus'] ?? '--')
                  : 'No data',
              statusColor: hasTodaysData 
                  ? _getStatusColor(_controller!.healthAnalysis?['hrStatus'] ?? '')
                  : Colors.grey,
              color: Colors.pink[400]!,
              time: hasTodaysData ? 'Today' : 'No data',
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      
      // Second row: Only Temperature card (full width)
      _buildVitalCard(
        icon: LucideIcons.thermometer,
        label: 'Temperature',
        value: hasTodaysData
            ? todayReading!["temp"].toString()
            : '--',
        unit: '°C',
        status: hasTodaysData 
            ? (_controller!.healthAnalysis?['tempStatus'] ?? '--')
            : 'No data',
        statusColor: hasTodaysData 
            ? _getStatusColor(_controller!.healthAnalysis?['tempStatus'] ?? '')
            : Colors.grey,
        color: Colors.orange[400]!,
        time: hasTodaysData ? 'Today' : 'No data',
      ),
    ],
  );
}

// Simple vital card - no tap functionality, just display
Widget _buildVitalCard({
  required IconData icon,
  required String label,
  required String value,
  required String unit,
  required String status,
  required Color statusColor,
  required Color color,
  required String time,
}) {
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.grey[200]!),
      boxShadow: [
        BoxShadow(
          color: Colors.grey.withOpacity(0.1),
          blurRadius: 20,
          spreadRadius: 0,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                status,
                style: TextStyle(
                  fontSize: 10,
                  color: statusColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(width: 4),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                unit,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey[700],
            fontWeight: FontWeight.w500,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.clock, size: 10, color: Colors.grey[500]),
            const SizedBox(width: 4),
            Text(
              time,
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
  




  Widget _buildChartSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 20,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Health Trends',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.2,
                ),
              ),
              if (_isLoadingChart)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                )
              else
                const Icon(LucideIcons.trendingUp, size: 20, color: AppColors.primary),
            ],
          ),
          const SizedBox(height: 16),
          
          // Metric Selector
          Row(
            children: [
              _buildMetricChip('Blood Pressure', LucideIcons.activity),
              const SizedBox(width: 8),
              _buildMetricChip('Heart Rate', LucideIcons.heart),
              const SizedBox(width: 8),
              _buildMetricChip('Temperature', LucideIcons.thermometer),
            ],
          ),
          const SizedBox(height: 16),
          
          // Period Selector
          Row(
            children: [
              _buildPeriodChip('Week', 0),
              const SizedBox(width: 8),
              _buildPeriodChip('Month', 1),
            ],
          ),
          const SizedBox(height: 24),
          
          // Chart or Empty State
          if (_isLoadingChart)
            SizedBox(
              height: 200,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(color: AppColors.primary),
                    const SizedBox(height: 16),
                    Text(
                      'Loading chart data...',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (_chartSpots.isEmpty)
            SizedBox(
              height: 200,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      LucideIcons.lineChart,
                      size: 48,
                      color: Colors.grey[300],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No trend data available',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your ${widget.relationship ?? "family member"} needs more health readings',
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            SizedBox(
              height: 200,
              child: _buildChart(),
            ),
          
          // Chart Statistics
          if (!_isLoadingChart && _chartSpots.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildChartStatistics(),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricChip(String label, IconData icon) {
    final isSelected = _selectedMetric == label;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() => _selectedMetric = label);
          _loadChartData();
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.grey[100],
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? AppColors.primary : Colors.grey[300]!,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? Colors.white : Colors.grey[600],
              ),
              const SizedBox(height: 4),
              Text(
                _getMetricAbbreviation(label),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? Colors.white : Colors.grey[700],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPeriodChip(String label, int index) {
    final isSelected = _selectedPeriod == index;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() => _selectedPeriod = index);
          _loadChartData();
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.grey[100],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? Colors.white : Colors.grey[700],
              letterSpacing: 0.2,
            ),
          ),
        ),
      ),
    );
  }

 Widget _buildChart() {
  if (_chartSpots.isEmpty) {
    return _buildEmptyChartState();
  }
  
  // Get Y-axis range based on metric - START FROM 0 (SAME AS PATIENT VIEW)
  final Map<String, List<double>> metricRanges = {
    'Blood Pressure': [0.0, 250.0],  // 0 to 250
    'Heart Rate': [0.0, 150.0],      // 0 to 150
    'Temperature': [0.0, 40.0],       // 0 to 40
  };
  
  final range = metricRanges[_selectedMetric] ?? [0.0, 100.0];
  final double minY = range[0]; // Always 0
  final double maxY = range[1];
  
  return LineChart(
    LineChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: _getHorizontalInterval(_selectedMetric),
        getDrawingHorizontalLine: (value) {
          return FlLine(
            color: Colors.grey[200]!,
            strokeWidth: 1,
            dashArray: [5, 5],
          );
        },
      ),
      titlesData: FlTitlesData(
        show: true,
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 30,
            interval: 1,
            getTitlesWidget: (double value, TitleMeta meta) {
              final index = value.toInt();
              if (index >= 0 && index < _chartLabels.length) {
                return Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    _chartLabels[index],
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              }
              return const Text('');
            },
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: _getLeftTitles(minY, maxY, _selectedMetric),
        ),
      ),
      borderData: FlBorderData(show: false),
      minX: 0,
      maxX: (_chartSpots.length - 1).toDouble(),
      minY: minY,  // Always starts from 0
      maxY: maxY,
      lineBarsData: [
        LineChartBarData(
          spots: _chartSpots,
          isCurved: true,
          color: AppColors.primary,
          barWidth: 3,
          isStrokeCapRound: true,
          preventCurveOverShooting: true,
          dotData: FlDotData(
            show: true,
            checkToShowDot: (spot, barData) {
              // Only show dot if value > 0
              return spot.y > 0;
            },
            getDotPainter: (spot, percent, barData, index) {
              return FlDotCirclePainter(
                radius: 4,
                color: Colors.white,
                strokeWidth: 2,
                strokeColor: AppColors.primary,
              );
            },
          ),
          belowBarData: BarAreaData(
            show: true,
            color: AppColors.primary.withOpacity(0.1),
          ),
        ),
      ],
      clipData: const FlClipData.all(),
    ),
  );
}

// Add this new method for empty chart state
Widget _buildEmptyChartState() {
  return SizedBox(
    height: 200,
    child: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.lineChart,
            size: 48,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          Text(
            'No data available',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add health readings to see trends',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 12,
            ),
          ),
        ],
      ),
    ),
  );
}

SideTitles _getLeftTitles(double minY, double maxY, String metric) {
  List<double> showTitles = [];
  
  switch (metric) {
    case 'Blood Pressure':
      // 0, 50, 100, 150, 200, 250
      showTitles = [0, 50, 100, 150, 200, 250];
      break;
      
    case 'Heart Rate':
      // 0, 25, 50, 75, 100, 125, 150
      showTitles = [0, 25, 50, 75, 100, 125, 150];
      break;
      
    case 'Temperature':
      // 0, 10, 20, 30, 40
      showTitles = [0, 10, 20, 30, 40];
      break;
      
    default:
      showTitles = [0, 20, 40, 60, 80, 100];
  }
  
  return SideTitles(
    showTitles: true,
    reservedSize: 40,
    getTitlesWidget: (double value, TitleMeta meta) {
      if (showTitles.contains(value)) {
        return Padding(
          padding: const EdgeInsets.only(right: 8.0),
          child: Text(
            value.toStringAsFixed(0),
            style: const TextStyle(
              fontSize: 10,
              color: Colors.grey,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.right,
          ),
        );
      }
      return const Text('');
    },
  );
}


  Widget _buildChartStatistics() {
    final unit = _getMetricUnit(_selectedMetric);
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            'Average',
            '${_chartAverage.toStringAsFixed(_selectedMetric == 'Temperature' ? 1 : 0)}$unit',
            LucideIcons.trendingUp,
            Colors.blue,
          ),
          _buildStatItem(
            'Min',
            '${_chartMin.toStringAsFixed(_selectedMetric == 'Temperature' ? 1 : 0)}$unit',
            LucideIcons.arrowDown,
            Colors.green,
          ),
          _buildStatItem(
            'Max',
            '${_chartMax.toStringAsFixed(_selectedMetric == 'Temperature' ? 1 : 0)}$unit',
            LucideIcons.arrowUp,
            Colors.orange,
          ),
          _buildStatItem(
            'Trend',
            _chartTrend,
            getTrendIcon(_chartTrend),
            _getTrendColor(_chartTrend),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.grey[800],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Colors.grey[500],
          ),
        ),
      ],
    );
  }

  Widget _buildRecentMeasurements() {
    if (_controller?.recentMeasurements.isEmpty ?? true) {
      return _buildEmptyMeasurements();
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 20,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          for (int i = 0; i < min(3, _controller!.recentMeasurements.length); i++)
            Column(
              children: [
                _buildMeasurementItemFromData(_controller!.recentMeasurements[i]),
                if (i < min(3, _controller!.recentMeasurements.length) - 1)
                  Divider(height: 1, color: Colors.grey[200]),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyMeasurements() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 20,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            LucideIcons.history,
            size: 48,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          Text(
            'No recent measurements',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your ${widget.relationship ?? "family member"} hasn\'t recorded any health readings yet',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildMeasurementItemFromData(Map<String, dynamic> data) {
    final sys = int.tryParse(data['sys'] ?? '0') ?? 0;
    final dia = int.tryParse(data['dia'] ?? '0') ?? 0;
    final heart = int.tryParse(data['heart'] ?? '0') ?? 0;
    final temp = double.tryParse(data['temp']?.toString() ?? '0.0') ?? 0.0;
    
    final bpAnalysis = analyzeBloodPressure(sys, dia);
    final hrAnalysis = analyzeHeartRate(heart);
    final tempAnalysis = analyzeTemperature(temp);
    
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(LucideIcons.activity, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Health Reading',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 8),
                
                // Vital values in a row
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _buildMiniVitalItem('BP', '${data['sys']}/${data['dia']}', bpAnalysis['status'], bpAnalysis['color']),
                    _buildMiniVitalItem('HR', '${data['heart']}', hrAnalysis['status'], hrAnalysis['color']),
                    _buildMiniVitalItem('Temp', '${data['temp']}°C', tempAnalysis['status'], tempAnalysis['color']),
                  ],
                ),
                
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(LucideIcons.clock, size: 12, color: Colors.grey[500]),
                    const SizedBox(width: 4),
                    Text(
                      data['formattedDate'] ?? 'Unknown date',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniVitalItem(String label, String value, String status, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[800],
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, String action, {VoidCallback? onViewAll}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        title,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Colors.grey[900],
          letterSpacing: -0.3,
        ),
      ),
      if (action.isNotEmpty)
        TextButton(
          onPressed: onViewAll,
          child: Text(
            action,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
    ],
  );
}

IconData getTrendIcon(String trend) {
    switch (trend.toLowerCase()) {
      case 'increasing': return LucideIcons.trendingUp;
      case 'decreasing': return LucideIcons.trendingDown;
      default: return LucideIcons.minus;
    }
  }

  Color _getTrendColor(String trend) {
  switch (trend.toLowerCase()) {
    case 'increasing':
      return Colors.red;
    case 'decreasing':
      return Colors.green;
    default:
      return Colors.grey;
  }
}
  
  Map<String, dynamic> analyzeBloodPressure(int sys, int dia) {
    if (sys < 90 || dia < 60) {
      return {'status': 'Low', 'color': Colors.blue};
    } else if (sys <= 120 && dia <= 80) {
      return {'status': 'Normal', 'color': Colors.green};
    } else if (sys <= 129 && dia <= 80) {
      return {'status': 'Elevated', 'color': Colors.orange};
    } else {
      return {'status': 'High', 'color': Colors.red};
    }
  }

  Map<String, dynamic> analyzeHeartRate(int heart) {
    if (heart < 60) {
      return {'status': 'Low', 'color': Colors.blue};
    } else if (heart <= 100) {
      return {'status': 'Normal', 'color': Colors.green};
    } else {
      return {'status': 'High', 'color': Colors.red};
    }
  }

  Map<String, dynamic> analyzeTemperature(double temp) {
    if (temp < 36.0) {
      return {'status': 'Low', 'color': Colors.blue};
    } else if (temp <= 37.5) {
      return {'status': 'Normal', 'color': Colors.green};
    } else if (temp <= 38.5) {
      return {'status': 'Fever', 'color': Colors.orange};
    } else {
      return {'status': 'High', 'color': Colors.red};
    }
  }
}

  // Helper methods
  bool _hasTodaysReading(Map<String, dynamic>? reading) {
    if (reading == null) return false;
    
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    
    if (reading.containsKey("date")) {
      final readingDateStr = reading["date"].toString();
      final readingDate = readingDateStr.split(' ')[0];
      return readingDate == today;
    }
    
    return false;
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'low': return Colors.blue;
      case 'normal': return Colors.green;
      case 'elevated': return Colors.orange;
      case 'high': return Colors.red;
      default: return Colors.grey;
    }
  }

  String _getMetricAbbreviation(String metric) {
    switch (metric) {
      case 'Blood Pressure': return 'BP';
      case 'Heart Rate': return 'HR';
      case 'Temperature': return 'Temp';
      default: return metric;
    }
  }

  String _getMetricUnit(String metric) {
    switch (metric) {
      case 'Blood Pressure': return '';
      case 'Heart Rate': return '';
      case 'Temperature': return '°';
      default: return '';
    }
  }

  double _getHorizontalInterval(String metric) {
  switch (metric) {
    case 'Blood Pressure':
      return 50;  // 0, 50, 100, 150, 200, 250
    case 'Heart Rate':
      return 25;  // 0, 25, 50, 75, 100, 125, 150
    case 'Temperature':
      return 10;  // 0, 10, 20, 30, 40
    default:
      return 20;
  }

  
}