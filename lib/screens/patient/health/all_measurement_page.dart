import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'health_monitoring_controller.dart';

class AllMeasurementsPage extends StatefulWidget {
  final HealthMonitoringController controller;
  final String? patientName;
  final bool isReadOnly;

  const AllMeasurementsPage({
    super.key,
    required this.controller,
    this.patientName,
    this.isReadOnly = false,
    required String userRole,
  });

  @override
  _AllMeasurementsPageState createState() => _AllMeasurementsPageState();
}

class _AllMeasurementsPageState extends State<AllMeasurementsPage> {
  List<Map<String, dynamic>> _allMeasurements = [];
  List<Map<String, dynamic>> _filteredMeasurements = [];
  bool _isLoading = true;
  String _selectedFilter = 'all'; // 'all', 'week', 'month', 'custom'
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _loadAllMeasurements();
  }

  Future<void> _loadAllMeasurements() async {
    setState(() => _isLoading = true);
    
    await widget.controller.loadRecentMeasurements(limit: 100);
    _allMeasurements = widget.controller.recentMeasurements;
    _applyFilter(_selectedFilter);
    
    setState(() => _isLoading = false);
  }

  void _applyFilter(String filter) {
    setState(() {
      _selectedFilter = filter;
      final now = DateTime.now();
      
      if (filter == 'week') {
        // Get start of current week (Monday)
        final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        final startOfWeekMidnight = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
        
        _filteredMeasurements = _allMeasurements.where((measurement) {
          final date = measurement['dateTime'] as Timestamp?;
          return date != null && date.toDate().isAfter(startOfWeekMidnight);
        }).toList();
      } else if (filter == 'month') {
        // Get start of current month
        final startOfMonth = DateTime(now.year, now.month, 1);
        
        _filteredMeasurements = _allMeasurements.where((measurement) {
          final date = measurement['dateTime'] as Timestamp?;
          return date != null && date.toDate().isAfter(startOfMonth);
        }).toList();
      } else if (filter == 'custom') {
        _applyCustomFilter();
      } else {
        _filteredMeasurements = _allMeasurements;
      }
    });
  }

  void _applyCustomFilter() {
    if (_selectedDate == null) {
      _filteredMeasurements = _allMeasurements;
      return;
    }

    _filteredMeasurements = _allMeasurements.where((measurement) {
      final date = measurement['dateTime'] as Timestamp?;
      if (date == null) return false;
      
      final measurementDate = date.toDate();
      
      // Check if the date matches
      return measurementDate.year == _selectedDate!.year &&
             measurementDate.month == _selectedDate!.month &&
             measurementDate.day == _selectedDate!.day;
    }).toList();
  }

  Future<void> _showDatePicker() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _selectedFilter = 'custom';
        _applyCustomFilter();
      });
    }
  }

  void _clearCustomFilters() {
    setState(() {
      _selectedDate = null;
      _selectedFilter = 'all';
      _applyFilter('all');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.patientName != null
              ? '${widget.patientName}\'s Measurements'
              : 'My Measurements',
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.refreshCw),
            onPressed: _loadAllMeasurements,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              children: [
                Row(
                  children: [
                    _buildFilterChip('All', 'all'),
                    const SizedBox(width: 8),
                    _buildFilterChip('This Week', 'week'),
                    const SizedBox(width: 8),
                    _buildFilterChip('This Month', 'month'),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _showDatePicker,
                  icon: const Icon(LucideIcons.calendarDays, size: 16),
                  label: Text(
                    _selectedDate != null
                        ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                        : 'Select Date',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _selectedDate != null
                        ? AppColors.primary
                        : Colors.grey[700],
                    side: BorderSide(
                      color: _selectedDate != null
                          ? AppColors.primary
                          : Colors.grey[300]!,
                    ),
                  ),
                ),
                if (_selectedDate != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: TextButton.icon(
                      onPressed: _clearCustomFilters,
                      icon: const Icon(LucideIcons.x, size: 16),
                      label: const Text('Clear Filters'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          
          // Measurement count
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Text(
                  '${_filteredMeasurements.length} measurement${_filteredMeasurements.length == 1 ? '' : 's'}',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          
          // Measurements list
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredMeasurements.isEmpty
                    ? _buildEmptyState()
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _filteredMeasurements.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final measurement = _filteredMeasurements[index];
                          return _buildMeasurementCard(measurement, index);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _selectedFilter == value;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) => _applyFilter(value),
      backgroundColor: Colors.grey[100],
      selectedColor: AppColors.primary,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.grey[700],
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected ? AppColors.primary : Colors.grey[300]!,
        ),
      ),
    );
  }

  Widget _buildMeasurementCard(Map<String, dynamic> data, int index) {
    final sys = int.tryParse(data['sys'] ?? '0') ?? 0;
    final dia = int.tryParse(data['dia'] ?? '0') ?? 0;
    final heart = int.tryParse(data['heart'] ?? '0') ?? 0;
    final temp = double.tryParse(data['temp']?.toString() ?? '0.0') ?? 0.0;
    
    final bpAnalysis = _analyzeBloodPressure(sys, dia);
    final hrAnalysis = _analyzeHeartRate(heart);
    final tempAnalysis = _analyzeTemperature(temp);
    
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Reading #${_allMeasurements.length - _allMeasurements.indexOf(data)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getOverallColor([bpAnalysis, hrAnalysis, tempAnalysis]),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _getOverallStatus([bpAnalysis, hrAnalysis, tempAnalysis]),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            
            // Date and time
            Row(
              children: [
                Icon(LucideIcons.calendar, size: 14, color: Colors.grey[500]),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    data['formattedDate'] ?? 'Unknown date',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Vital signs grid
            SizedBox(
              height: 100,
              child: GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                childAspectRatio: 1.2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  _buildVitalGridItem('BP', '${data['sys']}/${data['dia']}', bpAnalysis),
                  _buildVitalGridItem('HR', '${data['heart']}', hrAnalysis),
                  _buildVitalGridItem('Temp', '${data['temp']}°C', tempAnalysis),
                ],
              ),
            ),
            
            // Delete button (only if not read-only)
            if (!widget.isReadOnly)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: const Icon(LucideIcons.trash2, size: 18),
                    onPressed: () {
                      _deleteMeasurement(data['id']);
                    },
                    color: Colors.red[400],
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVitalGridItem(String title, String value, Map<String, dynamic> analysis) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: analysis['color'].withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: analysis['color'].withOpacity(0.3)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: analysis['color'],
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            analysis['status'],
            style: TextStyle(
              fontSize: 10,
              color: analysis['color'],
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Color _getOverallColor(List<Map<String, dynamic>> analyses) {
    if (analyses.any((a) => a['color'] == Colors.red)) {
      return Colors.red;
    }
    if (analyses.any((a) => a['color'] == Colors.orange)) {
      return Colors.orange;
    }
    if (analyses.every((a) => a['color'] == Colors.green)) {
      return Colors.green;
    }
    return Colors.blue;
  }

  String _getOverallStatus(List<Map<String, dynamic>> analyses) {
    final redCount = analyses.where((a) => a['color'] == Colors.red).length;
    final orangeCount = analyses.where((a) => a['color'] == Colors.orange).length;
    final greenCount = analyses.where((a) => a['color'] == Colors.green).length;
    
    // All green = Normal
    if (greenCount == analyses.length) {
      return 'Normal';
    }
    
    // All red = Needs Attention
    if (redCount == analyses.length) {
      return 'Needs Attention';
    }
    
    // All orange = Needs Attention
    if (orangeCount == analyses.length) {
      return 'Needs Attention';
    }
    
    // One red + one orange (with or without green) = Needs Attention
    if (redCount >= 1 && orangeCount >= 1) {
      return 'Needs Attention';
    }
    
    // 2 or more red = Needs Attention
    if (redCount >= 2) {
      return 'Needs Attention';
    }
    
    // More than one orange + green = Monitor
    if (orangeCount > 1 && greenCount >= 1) {
      return 'Monitor';
    }
    
    // 1 red + rest green = Monitor
    if (redCount == 1 && orangeCount == 0) {
      return 'Monitor';
    }
    
    // Any other combination with orange = Monitor
    if (orangeCount > 0) {
      return 'Monitor';
    }
    
    return 'Low';
  }

  Future<void> _deleteMeasurement(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Measurement'),
        content: const Text('Are you sure you want to delete this measurement?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await FirebaseFirestore.instance
            .collection('healthMonitor')
            .doc(id)
            .delete();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Measurement deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );

        await _loadAllMeasurements();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting measurement: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.history,
            size: 64,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          Text(
            'No measurements found',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _selectedFilter != 'all' || _selectedDate != null
                ? 'No measurements in the selected period'
                : 'Start by adding your first health reading',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          if (_selectedFilter != 'all' || _selectedDate != null)
            ElevatedButton(
              onPressed: _clearCustomFilters,
              child: const Text('Show All Measurements'),
            ),
        ],
      ),
    );
  }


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
}