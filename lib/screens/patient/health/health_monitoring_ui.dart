import 'package:careconnect/core/constants/app_colors.dart';
import 'package:careconnect/screens/patient/health/health_monitoring_controller.dart';
import 'package:flutter/material.dart';

class HealthMonitoringUI {
  final HealthMonitoringController controller;

  HealthMonitoringUI({required this.controller});

  Widget buildStatisticsPanel({
    required String selectedPeriod,
    required Map<String, dynamic> statistics,
    required ValueChanged<String> onPeriodChanged,
  }) {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Health Statistics",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: DropdownButton<String>(
                    value: selectedPeriod,
                    underline: const SizedBox(),
                    items: ['Weekly', 'Monthly'].map((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(value, style: const TextStyle(fontSize: 14)),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      if (newValue != null) onPeriodChanged(newValue);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Statistics Grid
            Row(
              children: [
                // Blood Pressure Stats
                Expanded(child: _buildStatItem(
                  "Avg BP",
                  "${statistics['avgSys']?.toString() ?? '0'}/${statistics['avgDia']?.toString() ?? '0'}",
                  "mmHg",
                )),
                // Heart Rate Stats
                Expanded(child: _buildStatItem(
                  "Avg Heart Rate",
                  statistics['avgHeartRate']?.toString() ?? '0',
                  "BPM",
                )),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                // Temperature Stats
                Expanded(child: _buildStatItem(
                  "Avg Temp",
                  statistics['avgTemp']?.toString() ?? '0',
                  "°C",
                )),
                // Readings Count
                Expanded(child: _buildStatItem(
                  "Readings",
                  statistics['readingsCount']?.toString() ?? '0',
                  selectedPeriod == 'Weekly' ? 'this week' : 'this month',
                )),
              ],
            ),
            const SizedBox(height: 12),
            
            // Trend
            if (statistics['trend'] != null)
              Row(
                children: [
                  const Text("Overall Trend: ", 
                      style: TextStyle(fontSize: 12, color: Colors.grey)),
                  _buildTrendWidget(statistics['trend']),
                ],
              ),
          ],
        ),
      ),
    );
  }

 Widget buildHeartRateInput({
  required TextEditingController controller,
  required bool isMeasuring,
  required int heartRate,
  required double signalQuality,
  required VoidCallback onCameraPressed,
  required BuildContext context,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // Label
      Text(
        'Heart Rate',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Colors.grey[700],
        ),
      ),
      const SizedBox(height: 8),
      
      // Input field with camera button
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              enabled: !isMeasuring, // Disable during measurement
              decoration: InputDecoration(
                hintText: isMeasuring ? 'Measuring...' : '70',
                filled: true,
                fillColor: isMeasuring ? Colors.grey[100] : Colors.grey[50],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[200]!),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[200]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.primary),
                ),
                disabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                contentPadding: const EdgeInsets.all(16),
                suffixText: 'BPM',
                suffixStyle: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          
          // Camera button
          Container(
            width: 55,
            height: 55,
            decoration: BoxDecoration(
              gradient: isMeasuring 
                ? LinearGradient(
                    colors: [Colors.red[400]!, Colors.red[600]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : LinearGradient(
                    colors: [Colors.green[400]!, Colors.green[600]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: (isMeasuring ? Colors.red : Colors.green).withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: isMeasuring ? null : onCameraPressed,
                borderRadius: BorderRadius.circular(12),
                child: Icon(
                  isMeasuring ? Icons.favorite : Icons.camera_alt,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
        ],
      ),
      
      // Measurement feedback UI
      if (isMeasuring) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.red[50]!,
                Colors.pink[50]!,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.red.withOpacity(0.2)),
            boxShadow: [
              BoxShadow(
                color: Colors.red.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              // Header with animated heart
              Row(
                children: [
                  _buildAnimatedHeart(),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Measuring Heart Rate',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Colors.red,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Keep your finger still',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              
              // Signal quality bar
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Signal Quality',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                      Text(
                        '${(signalQuality * 100).round()}%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: signalQuality > 0.6 
                            ? Colors.green 
                            : signalQuality > 0.3 
                              ? Colors.orange 
                              : Colors.red,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: signalQuality,
                      minHeight: 8,
                      backgroundColor: Colors.grey[200],
                      valueColor: AlwaysStoppedAnimation<Color>(
                        signalQuality > 0.6 
                          ? Colors.green 
                          : signalQuality > 0.3 
                            ? Colors.orange 
                            : Colors.red,
                      ),
                    ),
                  ),
                ],
              ),
              
              // Heart rate display
              if (heartRate > 0) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.favorite, color: Colors.red[400], size: 24),
                      const SizedBox(width: 12),
                      Text(
                        '$heartRate',
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color: Colors.red,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'BPM',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              
              // Instructions
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue[100]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: Colors.blue[700]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        signalQuality < 0.3
                          ? 'Cover camera with your fingertip'
                          : signalQuality < 0.6
                            ? 'Keep finger steady...'
                            : 'Good signal! Reading...',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.blue[700],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

Widget _buildAnimatedHeart() {
  return TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.8, end: 1.2),
    duration: const Duration(milliseconds: 600),
    curve: Curves.easeInOut,
    builder: (context, scale, child) {
      return Transform.scale(
        scale: scale,
        child: Icon(
          Icons.favorite,
          color: Colors.red[400],
          size: 28,
        ),
      );
    },
    onEnd: () {
      // This will automatically repeat
    },
  );
}

  Widget buildInputField(String label, String hint, TextEditingController controller) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Colors.grey[700],
        ),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: Colors.grey[50],
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey[200]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey[200]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary),
          ),
          contentPadding: const EdgeInsets.all(16),
        ),
      ),
    ],
  );
}
  Widget buildResultBox(String title, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.grey.shade200,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(value),
        ],
      ),
    );
  }

List<Widget> buildAnalysisCards(Map<String, String> analysis, Map<String, dynamic>? todayReading, BuildContext context) {
  if (todayReading == null) {
    return []; // Return empty if no reading
  }
  
  return [
    _buildAnalysisCard(
      title: "Blood Pressure",
      actualValue: "${todayReading["sys"]} / ${todayReading["dia"]} mmHg",
      value: analysis['bloodPressure']!,
      status: analysis['bpStatus']!,
      description: analysis['bpDescription']!,
      context: context,  // Add context here
    ),
    const SizedBox(height: 16),
    _buildAnalysisCard(
      title: "Heart Rate",
      actualValue: "${todayReading["heart"]} BPM",
      value: analysis['heartRate']!,
      status: analysis['hrStatus']!,
      description: analysis['hrDescription']!,
      context: context,  // Add context here
    ),
    const SizedBox(height: 16),
    _buildAnalysisCard(
      title: "Body Temperature",
      actualValue: "${todayReading["temp"]} °C",
      value: analysis['temperature']!,
      status: analysis['tempStatus']!,
      description: analysis['tempDescription']!,
      context: context,  // Add context here
    ),
  ];
}

  Widget _buildStatItem(String title, String value, String unit) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              unit,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ],
    );
  }

Widget _buildAnalysisCard({
  required String title,
  required String value,
  required String status,
  required String description,
  required String actualValue,
  required BuildContext context,  // Add context parameter
}) {
  final Color statusColor = _getStatusColor(status);
  final IconData statusIcon = _getStatusIcon(status);

  return InkWell(
    onTap: () {
      _showAnalysisDetailsDialog(
        context: context,
        title: title,
        actualValue: actualValue,
        status: status,
        value: value,
        description: description,
        statusColor: statusColor,
      );
    },
    child: Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(statusIcon, color: statusColor, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      // SHOW ACTUAL MEASUREMENT VALUE
                      Text(
                        actualValue,  // This shows "120/80 mmHg" or "72 BPM"
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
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
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

void _showAnalysisDetailsDialog({
  required BuildContext context,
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
            Icon(_getStatusIcon(status), color: statusColor),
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

  Widget _buildTrendWidget(String trend) {
    switch (trend.toLowerCase()) {
      case 'improving':
        return const Row(
          children: [
            Icon(Icons.arrow_upward, color: Colors.green, size: 16),
            SizedBox(width: 4),
            Text('Improving', style: TextStyle(color: Colors.green, fontSize: 12)),
          ],
        );
      case 'worsening':
        return const Row(
          children: [
            Icon(Icons.arrow_downward, color: Colors.red, size: 16),
            SizedBox(width: 4),
            Text('Worsening', style: TextStyle(color: Colors.red, fontSize: 12)),
          ],
        );
      default:
        return const Row(
          children: [
            Icon(Icons.remove, color: Colors.orange, size: 16),
            SizedBox(width: 4),
            Text('Stable', style: TextStyle(color: Colors.orange, fontSize: 12)),
          ],
        );
    }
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

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'low': return Icons.arrow_downward;
      case 'normal': return Icons.check_circle;
      case 'elevated': return Icons.warning;
      case 'high': return Icons.error;
      default: return Icons.help;
    }
  }
}