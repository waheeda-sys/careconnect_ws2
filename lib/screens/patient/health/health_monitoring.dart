import 'dart:math';
import 'package:careconnect/screens/patient/health/all_measurement_page.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'health_monitoring_controller.dart';
import 'health_monitoring_ui.dart';

class HealthMonitoringPage extends StatefulWidget {
  final String? patientId; // For nurse/family viewing specific patient
  final String? patientName; // For display
  final String userRole; // 'patient', 'nurse', or 'family'
  final bool isReadOnly; // For family/nurse view
  final bool canAddVitals; // Only patients can add
  final bool showActions; // Show add/edit buttons
  
  const HealthMonitoringPage({
    super.key,
    this.patientId,
    this.patientName,
    this.userRole = 'patient',
    this.isReadOnly = false,
    this.canAddVitals = true,
    this.showActions = true,
  });
  @override
  _HealthMonitoringPageState createState() => _HealthMonitoringPageState();
}


class _HealthMonitoringPageState extends State<HealthMonitoringPage> 
    with WidgetsBindingObserver {
 late HealthMonitoringController _controller;
  late HealthMonitoringUI _uiBuilder;
  int _selectedPeriod = 0; // 0: Week, 1: Month
  String _selectedMetric = 'Blood Pressure'; // 'Blood Pressure', 'Heart Rate', 'Temperature'
   // Chart data state
  List<FlSpot> _chartSpots = [];
  List<String> _chartLabels = [];
  double _chartAverage = 0;
  double _chartMin = 0;
  double _chartMax = 0;
  String _chartTrend = 'stable';
  bool _isLoadingChart = false;
 
   @override
  void initState() {
    super.initState();
    _controller = HealthMonitoringController(
      userRole: widget.userRole,
      patientId: widget.patientId,
    );
    _uiBuilder = HealthMonitoringUI(controller: _controller);
    
    // Load data based on role
    _loadInitialData();
  }

   Future<void> _loadInitialData() async {
    await _controller.loadTodaysReading();
     await _controller.loadRecentMeasurements(limit: 3); // ← ADD THIS LINE
    await _loadChartData();
    
    if (widget.userRole != 'patient') {
      await _controller.loadPatientInfo();
    }
    
    if (mounted) setState(() {});
  }
  
  // Add this method
  Future<void> _loadChartData() async {
    if (!mounted) return;
    
    setState(() {
      _isLoadingChart = true;
    });
    
    try {
      final result = await _controller.fetchChartData(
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
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _controller.stopHeartRateMeasurement();
    }
  }

  @override
  @override
Widget build(BuildContext context) {
  return Scaffold(
    backgroundColor: Colors.grey[50],
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _handleRefresh,
        color: AppColors.primary,
        backgroundColor: Colors.white,
        displacement: 40,
        edgeOffset: 0,
        child: CustomScrollView(
          slivers: [
            // Modified App Bar based on role
            SliverAppBar(
              expandedHeight: widget.patientName != null ? 140 : 120,
              floating: false,
              pinned: true,
              backgroundColor: AppColors.primary,
              flexibleSpace: FlexibleSpaceBar(
                title: Text(
                  widget.patientName != null 
                    ? '${widget.patientName}\'s Health' 
                    : 'Health Monitoring',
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
              actions: widget.canAddVitals && widget.showActions
                ? [
                    IconButton(
                      icon: const Icon(LucideIcons.plus, color: Colors.white),
                      onPressed: widget.isReadOnly 
                        ? null 
                        : () => _showAddVitalDialog(),
                    ),
                  ]
                : null,
            ),

            // Content
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Role-based banner
                    if (widget.isReadOnly)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue[100]!),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.eye, color: Colors.blue[600], size: 16),
                            const SizedBox(width: 8),
                            Text(
                              'View-only mode',
                              style: TextStyle(
                                color: Colors.blue[700],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    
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
  widget.isReadOnly ? '' : 'View All',
  onViewAll: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AllMeasurementsPage(
          controller: _controller,
          patientName: widget.patientName,
          isReadOnly: widget.isReadOnly, userRole: widget.userRole,
        ),
      ),
    );
  },
),
                    _buildRecentMeasurements(),
                    const SizedBox(height: 24),

                    
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ));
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

  // ============ PATIENTHEALTHTAB UI COMPONENTS ============
  
 Widget _buildTodaySummary() {
  // Get the overall status based on health analysis
  String overallStatus = '--';
  Color statusColor = Colors.white;
  
  if (_controller.healthAnalysis != null) {
    final analysis = _controller.healthAnalysis!;
    
    // Check what overall status is available
    if (analysis.containsKey('overall') && analysis['overall'] != null) {
      overallStatus = analysis['overall'] ?? '--';
    } else {
      // Calculate overall status based on individual vitals
      int normalCount = 0;
      if (analysis['bpStatus']?.toLowerCase() == 'normal') normalCount++;
      if (analysis['hrStatus']?.toLowerCase() == 'normal') normalCount++;
      if (analysis['tempStatus']?.toLowerCase() == 'normal') normalCount++;
      
      if (normalCount == 3) {
        overallStatus = 'Excellent';
      } else if (normalCount >= 2) {
        overallStatus = 'Good';
      } else if (normalCount >= 1) {
        overallStatus = 'Fair';
      } else {
        overallStatus = 'Needs Attention';
      }
    }
    
    // Set color based on status
    if (overallStatus.toLowerCase().contains('excellent') || 
        overallStatus.toLowerCase().contains('good')) {
      statusColor = Colors.white;
    } else if (overallStatus.toLowerCase().contains('fair') ||
               overallStatus.toLowerCase().contains('monitor')) {
      statusColor = Colors.yellow[100] ?? Colors.yellow;
    } else {
      statusColor = Colors.red[100] ?? Colors.red;
    }
  }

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
                _getStatusIcon(overallStatus),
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
                    'Today\'s Health Summary',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('MMMM dd, yyyy').format(DateTime.now()),
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        
        // Single status item instead of two
        Center(
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: statusColor,
                    width: 2,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _getStatusIcon(overallStatus),
                      color: Colors.white,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      overallStatus,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your current health status',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 14,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

IconData _getStatusIcon(String status) {
  final lowerStatus = status.toLowerCase();
  
  if (lowerStatus.contains('excellent') || 
      lowerStatus.contains('good') || 
      lowerStatus.contains('normal')) {
    return LucideIcons.checkCircle2;
  } else if (lowerStatus.contains('fair') || 
             lowerStatus.contains('monitor') ||
             lowerStatus.contains('elevated')) {
    return LucideIcons.alertTriangle;
  } else if (lowerStatus.contains('attention') || 
             lowerStatus.contains('high') ||
             lowerStatus.contains('needs')) {
    return LucideIcons.alertCircle;
  } else if (lowerStatus.contains('low')) {
    return LucideIcons.arrowDownCircle;
  } else if (lowerStatus.contains('processing') ||
             lowerStatus.contains('loading')) {
    return LucideIcons.refreshCw;
  } else {
    return LucideIcons.helpCircle;
  }
}


 Widget _buildQuickVitalsWithRealData() {
  // Check if we have today's reading
  final todayReading = _controller.todayReading;
  final hasTodaysData = _hasTodaysReading(todayReading);
  
  // Get today's date for comparison
  DateFormat('yyyy-MM-dd').format(DateTime.now());
  
  return Column(
    children: [
      // First row: Blood Pressure and Heart Rate
      Row(
        children: [
          // Blood Pressure Card
          Expanded(
            child: _buildVitalCardWithAnalysis(
              icon: LucideIcons.activity,
              label: 'Blood Pressure',
              value: hasTodaysData 
                  ? '${todayReading!["sys"]}/${todayReading["dia"]}'
                  : '--/--',
              unit: 'mmHg',
              status: hasTodaysData 
                  ? (_controller.healthAnalysis?['bpStatus'] ?? '--')
                  : 'No data',
              statusColor: hasTodaysData 
                  ? _getStatusColor(_controller.healthAnalysis?['bpStatus'] ?? '')
                  : Colors.grey,
              color: Colors.red[400]!,
              time: hasTodaysData ? 'Today' : 'No data today',
              analysisTitle: 'Blood Pressure',
              analysisValue: hasTodaysData 
                  ? (_controller.healthAnalysis?['bloodPressure'] ?? '')
                  : 'No blood pressure reading today',
              analysisStatus: hasTodaysData 
                  ? (_controller.healthAnalysis?['bpStatus'] ?? '--')
                  : 'No data',
              analysisDescription: hasTodaysData 
                  ? (_controller.healthAnalysis?['bpDescription'] ?? '')
                  : 'You haven\'t entered any blood pressure reading for today. Please record your blood pressure to get an analysis.',
              actualReading: hasTodaysData
                  ? '${todayReading?["sys"]}/${todayReading?["dia"]} mmHg'
                  : 'No reading today',
            ),
          ),
          const SizedBox(width: 12),
          
          // Heart Rate Card
          Expanded(
            child: _buildVitalCardWithAnalysis(
              icon: LucideIcons.heart,
              label: 'Heart Rate',
              value: hasTodaysData 
                  ? todayReading!["heart"].toString()
                  : '--',
              unit: 'bpm',
              status: hasTodaysData 
                  ? (_controller.healthAnalysis?['hrStatus'] ?? '--')
                  : 'No data',
              statusColor: hasTodaysData 
                  ? _getStatusColor(_controller.healthAnalysis?['hrStatus'] ?? '')
                  : Colors.grey,
              color: Colors.pink[400]!,
              time: hasTodaysData ? 'Today' : 'No data today',
              analysisTitle: 'Heart Rate',
              analysisValue: hasTodaysData 
                  ? (_controller.healthAnalysis?['heartRate'] ?? '')
                  : 'No heart rate reading today',
              analysisStatus: hasTodaysData 
                  ? (_controller.healthAnalysis?['hrStatus'] ?? '--')
                  : 'No data',
              analysisDescription: hasTodaysData 
                  ? (_controller.healthAnalysis?['hrDescription'] ?? '')
                  : 'You haven\'t entered any heart rate reading for today. Please record your heart rate to get an analysis.',
              actualReading: hasTodaysData
                  ? '${todayReading?["heart"]} BPM'
                  : 'No reading today',
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      
      // Second row: Only Temperature card (span full width or center it)
      _buildVitalCardWithAnalysis(
        icon: LucideIcons.thermometer,
        label: 'Temperature',
        value: hasTodaysData
            ? todayReading!["temp"].toString()
            : '--',
        unit: '°C',
        status: hasTodaysData 
            ? (_controller.healthAnalysis?['tempStatus'] ?? '--')
            : 'No data',
        statusColor: hasTodaysData 
            ? _getStatusColor(_controller.healthAnalysis?['tempStatus'] ?? '')
            : Colors.grey,
        color: Colors.orange[400]!,
        time: hasTodaysData ? 'Today' : 'No data today',
        analysisTitle: 'Body Temperature',
        analysisValue: hasTodaysData 
            ? (_controller.healthAnalysis?['temperature'] ?? '')
            : 'No temperature reading today',
        analysisStatus: hasTodaysData 
            ? (_controller.healthAnalysis?['tempStatus'] ?? '--')
            : 'No data',
        analysisDescription: hasTodaysData 
            ? (_controller.healthAnalysis?['tempDescription'] ?? '')
            : 'You haven\'t entered any temperature reading for today. Please record your temperature to get an analysis.',
        actualReading: hasTodaysData
            ? '${todayReading?["temp"]} °C'
            : 'No reading today',
      ),
    ],
  );
}

// Helper method to check if reading is from today
bool _hasTodaysReading(Map<String, dynamic>? reading) {
  if (reading == null) return false;
  
  // Extract date from reading (assuming format from Firebase)
  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
  
  // Check if reading contains a date field
  if (reading.containsKey("date")) {
    final readingDateStr = reading["date"].toString();
    // Extract just the date part (before space if format is "yyyy-MM-dd hh:mm a")
    final readingDate = readingDateStr.split(' ')[0];
    return readingDate == today;
  }
  
  // If no date field, check other possible date formats
  return false; // Default to false if we can't determine
}

Widget _buildVitalCardWithAnalysis({
  required IconData icon,
  required String label,
  required String value,
  required String unit,
  required String status,
  required Color statusColor,
  required Color color,
  required String time,
  required String analysisTitle,
  required String analysisValue,
  required String analysisStatus,
  required String analysisDescription,
  required String actualReading,
}) {
  return InkWell(
    onTap: () {
      if (analysisValue.isNotEmpty && analysisValue != '') {
        _showVitalAnalysisDialog(
          title: analysisTitle,
          actualValue: actualReading,
          status: analysisStatus,
          value: analysisValue,
          description: analysisDescription,
          statusColor: statusColor,
        );
      }
    },
    borderRadius: BorderRadius.circular(16),
    child: Container(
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
            mainAxisAlignment: MainAxisAlignment.center, // Added this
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
            textAlign: TextAlign.center, // Added this
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[700],
              fontWeight: FontWeight.w500,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center, // Added this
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
    ),
  );
}

void _showVitalAnalysisDialog({
  required String title,
  required String actualValue,
  required String status,
  required String value,
  required String description,
  required Color statusColor,
}) {
  showDialog(
    context: context,
    builder: (BuildContext context) {
      return AlertDialog(
        title: Row(
          children: [
            Icon(_getStatusIconForDialog(status), color: statusColor),
            const SizedBox(width: 12),
            Text(title),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Actual Measurement
            Text(
              'Measurement: $actualValue',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
            const SizedBox(height: 12),
            
            // Status with color
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            
            // Analysis Label
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 12),
            
            // Detailed Description
            Text(
              description,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      );
    },
  );
}

IconData _getStatusIconForDialog(String status) {
  switch (status.toLowerCase()) {
    case 'low': return Icons.arrow_downward;
    case 'normal': return Icons.check_circle;
    case 'elevated': return Icons.warning;
    case 'high': return Icons.error;
    default: return Icons.help;
  }
}
  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'low':
        return Colors.blue;
      case 'normal':
        return AppColors.success;
      case 'elevated':
        return Colors.orange;
      case 'high':
        return Colors.red;
      default:
        return Colors.grey;
    }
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
        if (_chartSpots.isEmpty || (_chartSpots.length == 1 && _chartSpots[0].y == 0))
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
            _chartLabels.isNotEmpty && _chartLabels[0] == 'Recent' 
                ? 'Only one reading available'
                : 'No data available for selected period',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          if (_chartLabels.isNotEmpty && _chartLabels[0] == 'Recent')
            Text(
              'Add more health readings to see trends',
              style: TextStyle(
                color: Colors.grey[500],
                fontSize: 12,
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
                    'No data available for selected period',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Add more health readings to see trends',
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
String _getMetricAbbreviation(String metric) {
  switch (metric) {
    case 'Blood Pressure':
      return 'BP';
    case 'Heart Rate':
      return 'HR';
    case 'Temperature':
      return 'Temp';
    default:
      return metric;
  }
}

 
// Replace _buildChart() and _getLeftTitles() methods in HealthMonitoringPage

Widget _buildChart() {
  if (_chartSpots.isEmpty) {
    return _buildEmptyChartState();
  }
  
  // Get Y-axis range based on metric - START FROM 0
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

// NEW: Get interval based on metric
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

 


String _getMetricUnit(String metric) {
  switch (metric) {
    case 'Blood Pressure':
      return '';
    case 'Heart Rate':
      return '';
    case 'Temperature':
      return '°';
    default:
      return '';
  }
}

// Helper method for Y-axis configuration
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
          _getTrendIcon(_chartTrend),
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


IconData _getTrendIcon(String trend) {
  switch (trend.toLowerCase()) {
    case 'increasing':
      return LucideIcons.trendingUp;
    case 'decreasing':
      return LucideIcons.trendingDown;
    default:
      return LucideIcons.minus;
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



  // ============ YOUR FUNCTIONALITY SECTIONS ============




  // Replace the _buildRecentMeasurements() method in HealthMonitoringPage:
Widget _buildRecentMeasurements() {

   print('Recent measurements count: ${_controller.recentMeasurements.length}'); 
  if (_controller.recentMeasurements.isEmpty) {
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
        for (int i = 0; i < min(3, _controller.recentMeasurements.length); i++)
          Column(
            children: [
              _buildMeasurementItemFromData(_controller.recentMeasurements[i]),
              if (i < min(3, _controller.recentMeasurements.length) - 1)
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
          'Add your first health reading to see history here',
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
  // Analyze each vital for status
  final sys = int.tryParse(data['sys'] ?? '0') ?? 0;
  final dia = int.tryParse(data['dia'] ?? '0') ?? 0;
  final heart = int.tryParse(data['heart'] ?? '0') ?? 0;
  final temp = double.tryParse(data['temp']?.toString() ?? '0.0') ?? 0.0;
  
  final bpAnalysis = _analyzeBloodPressure(sys, dia);
  final hrAnalysis = _analyzeHeartRate(heart);
  final tempAnalysis = _analyzeTemperature(temp);
  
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
                'Full Reading',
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
        Icon(LucideIcons.chevronRight, color: Colors.grey[400], size: 20),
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

// Helper analysis methods
Map<String, dynamic> _analyzeBloodPressure(int sys, int dia) {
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

Map<String, dynamic> _analyzeHeartRate(int heart) {
  if (heart < 60) {
    return {'status': 'Low', 'color': Colors.blue};
  } else if (heart <= 100) {
    return {'status': 'Normal', 'color': Colors.green};
  } else {
    return {'status': 'High', 'color': Colors.red};
  }
}

Map<String, dynamic> _analyzeTemperature(double temp) {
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


 

  void _showAddVitalDialog() {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          
          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Record New Vital',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _controller.clearControllers();
                  },
                  icon: const Icon(LucideIcons.x, size: 20),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          
          // Input form
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  // Blood Pressure
                  Row(
                    children: [
                      Expanded(
                        child: _uiBuilder.buildInputField(
                          "SYS",
                          "120",
                          _controller.sysController,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _uiBuilder.buildInputField(
                          "DIA",
                          "80",
                          _controller.diaController,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Heart Rate with Camera
                  _uiBuilder.buildHeartRateInput(
                    controller: _controller.heartController,
                    isMeasuring: _controller.isMeasuringHeartRate,
                    heartRate: _controller.heartRate,
                    signalQuality: _controller.signalQuality,
                    onCameraPressed: _controller.startHeartRateMeasurement,
                    context: context,
                  ),
                  const SizedBox(height: 16),

                  // Temperature
                  _uiBuilder.buildInputField(
                    "Temperature (°C)",
                    "36.6",
                    _controller.tempController,
                  ),
const SizedBox(height: 32),

// Save Button
SizedBox(
  width: double.infinity,
  child: ElevatedButton.icon(
    onPressed: () async {
      // Validate inputs
      if (_controller.sysController.text.isEmpty || 
          _controller.diaController.text.isEmpty ||
          (_controller.heartController.text.isEmpty && _controller.heartRate == 0) ||
          _controller.tempController.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please fill in all fields'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      try {
        // Save data
        await _controller.saveToFirebase();
        
        // Clear the loading dialog
        Navigator.pop(context);
        
        // Clear the add vital dialog
        Navigator.pop(context);
        
        // Clear controllers
        _controller.clearControllers();
        
        // Refresh ALL data
        await _refreshAllData();
        
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Health data saved successfully!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
        
      } catch (e) {
        // Clear the loading dialog
        Navigator.pop(context);
        
        // Show error message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    },
    style: ElevatedButton.styleFrom(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      elevation: 0,
      shadowColor: Colors.transparent,
    ),
    icon: const Icon(LucideIcons.save),
    label: const Text(
      'Save Health Data',
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    ),
  ),
),

// Cancel button
TextButton(
  onPressed: () {
    Navigator.pop(context);
    _controller.clearControllers();
  },
  child: const Text(
    'Cancel',
    style: TextStyle(
      fontSize: 14,
      color: Colors.grey,
    ),
  ),
),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _refreshAllData() async {
  if (!mounted) return;
  
  try {
    // Reload everything in sequence
    await _controller.loadTodaysReading();
    await _controller.loadRecentMeasurements(limit: 3);
    await _loadChartData();
    
    if (widget.userRole != 'patient') {
      await _controller.loadPatientInfo();
    }
    
  } catch (e) {
    print('Error refreshing data: $e');
    // Don't show error here - handle in _handleRefresh
    rethrow;
  }
  
  // Final rebuild
  if (mounted) {
    setState(() {});
  }
}

Future<void> _handleRefresh() async {
  try {
    await _refreshAllData();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Data refreshed successfully'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 1),
      ),
    );
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Refresh failed: $e'),
        backgroundColor: Colors.red,
      ),
    );
  }
}



    }