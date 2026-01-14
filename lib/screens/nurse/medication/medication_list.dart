import 'package:flutter/material.dart';
import 'package:careconnect/data/models/medication_model.dart';
import 'package:careconnect/data/services/medication_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:careconnect/core/constants/app_routes.dart';
import 'package:careconnect/screens/nurse/medication/edit_medication.dart';

class PatientMedicationListPage extends StatefulWidget {
  const PatientMedicationListPage({super.key});

  @override
  State<PatientMedicationListPage> createState() =>
      _PatientMedicationListPageState();
}

class _PatientMedicationListPageState
    extends State<PatientMedicationListPage> {
  final MedicationService _service = MedicationService();
  final DateFormat _dateFmt = DateFormat('MMM dd, yyyy');

  //Date filter state
  DateTime _selectedDate = DateTime.now();
  bool _isDateFilterApplied = false;

  // ==============================
  // GET patientId FROM ROUTE
  // ==============================
  String? _routePatientId() {
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args == null) return null;
    if (args is Map<String, dynamic>) {
      return args['patientId'] as String?;
    }
    if (args is String) return args;
    return null;
  }

  // ==============================
  // SHOW DATE PICKER
  // ==============================
  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: const Color(0xFF1f3a93), // Warna primary app kamu
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        _isDateFilterApplied = true;
      });
    }
  }

  // Reset filter
  void _clearDateFilter() {
    setState(() {
      _selectedDate = DateTime.now();
      _isDateFilterApplied = false;
    });
  }

  // ==============================
  // NAVIGATE TO ADD MEDICATION
  // ==============================
  void _navigateToAdd(String patientId) {
    Navigator.pushNamed(
      context,
      AppRoutes.addMedication,
      arguments: {'patientId': patientId},
    );
  }

  // ==============================
  // DELETE MEDICATION
  // ==============================
  Future<void> _confirmDelete(BuildContext context, Medication m) async {
    if (m.id == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Medication'),
        content: Text('Are you sure you want to delete "${m.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      // Cancel notification
      await FlutterLocalNotificationsPlugin().cancelAll();

      // Delete dari Firestore
      await _service.deleteMedication(m.id!);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Medication deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Delete failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ==============================
  // CALCULATE COMPLETION STATS
  // ==============================
  Map<String, dynamic> _getCompletionStats(Medication m) {
    final total = m.times.length;
    final completed = m.times.where((time) => m.isTimeCompleted(time)).length;
    final percentage = total > 0 ? (completed / total * 100).round() : 0;

    return {
      'completed': completed,
      'total': total,
      'percentage': percentage,
      'isFullyCompleted': completed == total && total > 0,
      'isPartiallyCompleted': completed > 0 && completed < total,
    };
  }

  // ==============================
  // BUILD TIME CHIPS WITH STATUS
  // ==============================
  Widget _buildTimeChips(Medication m) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: m.times.map((time) {
        final isCompleted = m.isTimeCompleted(time);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isCompleted ? Colors.green[100] : Colors.grey[200],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isCompleted ? Colors.green : Colors.grey[400]!,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isCompleted ? Icons.check_circle : Icons.schedule,
                size: 14,
                color: isCompleted ? Colors.green[700] : Colors.grey[600],
              ),
              const SizedBox(width: 4),
              Text(
                time,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isCompleted ? Colors.green[700] : Colors.grey[700],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ==============================
  // BUILD COMPLETION BADGE
  // ==============================
  Widget _buildCompletionBadge(Map<String, dynamic> stats) {
    final completed = stats['completed'] as int;
    final total = stats['total'] as int;
    final percentage = stats['percentage'] as int;
    final isFullyCompleted = stats['isFullyCompleted'] as bool;
    final isPartiallyCompleted = stats['isPartiallyCompleted'] as bool;

    Color badgeColor;
    Color textColor;
    String text;

    if (isFullyCompleted) {
      badgeColor = Colors.green[100]!;
      textColor = Colors.green[700]!;
      text = 'All Done';
    } else if (isPartiallyCompleted) {
      badgeColor = Colors.orange[100]!;
      textColor = Colors.orange[700]!;
      text = '$completed/$total';
    } else {
      badgeColor = Colors.grey[200]!;
      textColor = Colors.grey[600]!;
      text = '0/$total';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: badgeColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          if (!isFullyCompleted && total > 0) ...[
            const SizedBox(height: 2),
            Text(
              '$percentage%',
              style: TextStyle(
                color: textColor,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==============================
  // UI
  // ==============================
  @override
  Widget build(BuildContext context) {
    final String? pagePatientId = _routePatientId();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F3A93),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Medication History'),
            if (_isDateFilterApplied)
              Text(
                'Filtered: ${_dateFmt.format(_selectedDate)}',
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
          ],
        ),
        actions: [
          // Calendar Filter Button
          IconButton(
            icon: Stack(
              children: [
                const Icon(Icons.calendar_today),
                if (_isDateFilterApplied)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: Colors.orange,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            tooltip: 'Filter by date',
            onPressed: () => _selectDate(context),
          ),
          // Clear filter (only if applied)
          if (_isDateFilterApplied)
            IconButton(
              icon: const Icon(Icons.clear),
              tooltip: 'Clear date filter',
              onPressed: _clearDateFilter,
            ),
          // Add button
          if (pagePatientId != null)
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'Add Medication',
              onPressed: () => _navigateToAdd(pagePatientId),
            ),
        ],
      ),
      body: StreamBuilder<List<Medication>>(
        stream: _service.streamAllMedications(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          List<Medication> meds = snapshot.data!;

          // Filter berdasarkan patientId (jika ada)
          if (pagePatientId != null) {
            meds = meds.where((m) => m.patientId == pagePatientId).toList();
          }

          // NEW: Filter berdasarkan tarikh jika aktif
          if (_isDateFilterApplied) {
            final selectedDay = DateTime(
                _selectedDate.year, _selectedDate.month, _selectedDate.day);

            meds = meds.where((m) {
              final start = DateTime(m.startDate.year, m.startDate.month, m.startDate.day);
              final end = DateTime(m.endDate.year, m.endDate.month, m.endDate.day);
              return !selectedDay.isBefore(start) && !selectedDay.isAfter(end);
            }).toList();
          }

          if (meds.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.medication_outlined,
                      size: 64,
                      color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    _isDateFilterApplied
                        ? 'No medications on ${_dateFmt.format(_selectedDate)}'
                        : 'No medications found',
                    style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                  ),
                  if (pagePatientId != null && !_isDateFilterApplied) ...[
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => _navigateToAdd(pagePatientId),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Medication'),
                    ),
                  ],
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: meds.length,
            itemBuilder: (context, i) {
              final m = meds[i];
              final stats = _getCompletionStats(m);

              return Card(
                key: ValueKey(m.id),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                margin: const EdgeInsets.symmetric(vertical: 8),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              m.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                          ),
                          _buildCompletionBadge(stats),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Dosage & Frequency
                      Text(
                        '${m.dosage} · ${m.frequency}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Time Chips
                      _buildTimeChips(m),
                      const SizedBox(height: 12),

                      // Date Range
                      Row(
                        children: [
                          Icon(Icons.calendar_today,
                              size: 14,
                              color: Colors.grey[600]),
                          const SizedBox(width: 6),
                          Text(
                            '${_dateFmt.format(m.startDate)} - ${_dateFmt.format(m.endDate)}',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),

                      // Instructions
                      if (m.instructions.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue[200]!),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.info_outline,
                                  size: 16,
                                  color: Colors.blue[700]),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  m.instructions,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.blue[900],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Action Buttons
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => EditMedicationPage(
                                    medication: m,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.edit, size: 18),
                            label: const Text('Edit'),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.blue,
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: () => _confirmDelete(context, m),
                            icon: const Icon(Icons.delete, size: 18),
                            label: const Text('Delete'),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}