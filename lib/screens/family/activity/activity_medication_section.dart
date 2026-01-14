// activity/activity_medication_section.dart
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:careconnect/data/models/medication_model.dart';
import 'package:careconnect/data/services/medication_service.dart';
import 'package:intl/intl.dart';

class ActivityMedicationSection extends StatefulWidget {
  final List<String> patientIds;
  const ActivityMedicationSection({
    super.key,
    required this.patientIds,
  });

  @override
  State<ActivityMedicationSection> createState() => _ActivityMedicationSectionState();
}

class _ActivityMedicationSectionState extends State<ActivityMedicationSection> {
  late Future<List<Medication>> _medications;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadMedications();
  }

  @override
  void didUpdateWidget(ActivityMedicationSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.patientIds != widget.patientIds) {
      _loadMedications();
    }
  }

  void _loadMedications() {
    _medications = MedicationService().getMedicationsForPatients(widget.patientIds);
  }

  void _showMedicationDetails(BuildContext context, Medication med, String patientName) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _MedicationDetailSheet(
        medication: med,
        patientName: patientName,
        selectedDate: _selectedDate,
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF3B82F6),
              onPrimary: Colors.white,
              onSurface: Color(0xFF0F172A),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  bool _isMedicationActiveOnDate(Medication med) {
    // Check if medication is active on selected date
    final selectedDateOnly = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final startDateOnly = DateTime(med.startDate.year, med.startDate.month, med.startDate.day);
    final endDateOnly = DateTime(med.endDate.year, med.endDate.month, med.endDate.day);

    return selectedDateOnly.isAtSameMomentAs(startDateOnly) || (selectedDateOnly.isAfter(startDateOnly) && !selectedDateOnly.isAfter(endDateOnly));
  }

  String _getDateDisplay() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);

    if (selected == today) {
      return 'Today';
    } else if (selected == today.add(const Duration(days: 1))) {
      return 'Tomorrow';
    } else if (selected == today.subtract(const Duration(days: 1))) {
      return 'Yesterday';
    } else {
      return DateFormat('MMM d, yyyy').format(_selectedDate);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.patientIds.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Column(
          children: [
            Icon(LucideIcons.pill, size: 48, color: Colors.grey[400]),
            const SizedBox(height: 12),
            Text(
              'No linked patients',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Link a patient to view their medications',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Date Filter
        _buildDateFilter(),
        const SizedBox(height: 16),

        // Medications List
        FutureBuilder<List<Medication>>(
          future: _medications,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              );
            }

            if (snapshot.hasError) {
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red[200]!),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.alertCircle, color: Colors.red[700]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Error loading medications: ${snapshot.error}',
                        style: TextStyle(color: Colors.red[700]),
                      ),
                    ),
                  ],
                ),
              );
            }

            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Column(
                  children: [
                    Icon(LucideIcons.pill, size: 48, color: Colors.grey[400]),
                    const SizedBox(height: 12),
                    Text(
                      'No medications found',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Medications will appear here once added',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              );
            }

            // Filter medications active on selected date
            final activeMeds = snapshot.data!.where(_isMedicationActiveOnDate).toList();

            if (activeMeds.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Column(
                  children: [
                    Icon(LucideIcons.calendar, size: 48, color: Colors.grey[400]),
                    const SizedBox(height: 12),
                    Text(
                      'No medications for ${_getDateDisplay()}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Try selecting a different date',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              );
            }

            // Group medications by patient
            final medicationsByPatient = <String, List<Medication>>{};
            for (var med in activeMeds) {
              medicationsByPatient.putIfAbsent(med.patientId, () => []).add(med);
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: widget.patientIds.expand((patientId) {
                final meds = medicationsByPatient[patientId] ?? [];
                if (meds.isEmpty) return <Widget>[];

                return [
                  // Patient name header
                  FutureBuilder<Map<String, dynamic>>(
                    future: MedicationService().getPatientData(patientId),
                    builder: (context, patientSnapshot) {
                      if (!patientSnapshot.hasData) {
                        return const SizedBox();
                      }

                      final patientName = patientSnapshot.data!['name'] ?? 'Unknown Patient';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12, top: 8),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                LucideIcons.user,
                                size: 16,
                                color: Color(0xFF3B82F6),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              patientName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.grey[100],
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${meds.length} med${meds.length > 1 ? 's' : ''}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  // Medications for this patient
                  ...meds.map((med) => FutureBuilder<Map<String, dynamic>>(
                    future: MedicationService().getPatientData(patientId),
                    builder: (context, patientSnapshot) {
                      final patientName = patientSnapshot.data?['name'] ?? 'Unknown';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildMedicationCard(context, med, patientName),
                      );
                    },
                  )),
                ];
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildDateFilter() {
    final isToday = DateTime.now().day == _selectedDate.day &&
        DateTime.now().month == _selectedDate.month &&
        DateTime.now().year == _selectedDate.year;

    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: _pickDate,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF3B82F6).withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      LucideIcons.calendar,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Viewing Medications',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white70,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _getDateDisplay(),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    LucideIcons.chevronDown,
                    size: 20,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        ),

        // Quick "Today" button
        if (!isToday) ...[
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () {
              setState(() {
                _selectedDate = DateTime.now();
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF3B82F6)),
              ),
              child: const Text(
                'Today',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF3B82F6),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMedicationCard(BuildContext context, Medication med, String patientName) {
    final anyTaken = med.completionStatus.values.any((taken) => taken) ?? false;
    final allTaken = med.completionStatus.values.every((taken) => taken) ?? false;

    final status = allTaken ? 'Completed' : anyTaken ? 'In Progress' : 'Scheduled';
    final statusColor = allTaken
        ? const Color(0xFF10B981)
        : anyTaken
        ? const Color(0xFFF59E0B)
        : Colors.grey[600]!;

    return GestureDetector(
      onTap: () => _showMedicationDetails(context, med, patientName),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Icon
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: allTaken
                        ? const Color(0xFF10B981).withValues(alpha: 0.1)
                        : const Color(0xFF3B82F6).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    allTaken ? LucideIcons.checkCircle2 : LucideIcons.pill,
                    size: 24,
                    color: allTaken ? const Color(0xFF10B981) : const Color(0xFF3B82F6),
                  ),
                ),
                const SizedBox(width: 12),

                // Medication name & dosage
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        med.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F172A),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        med.dosage,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),

                // Status badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: allTaken
                        ? const Color(0xFF10B981).withValues(alpha: 0.1)
                        : anyTaken
                        ? const Color(0xFFF59E0B).withValues(alpha: 0.1)
                        : Colors.grey[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),

            // Times preview
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.clock, size: 14, color: Colors.grey[600]),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      med.times.length > 2
                          ? '${med.times.take(2).join(", ")} +${med.times.length - 2} more'
                          : med.times.join(', '),
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[700],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: Colors.grey[400],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Medication Detail Bottom Sheet
class _MedicationDetailSheet extends StatelessWidget {
  final Medication medication;
  final String patientName;
  final DateTime selectedDate;

  const _MedicationDetailSheet({
    required this.medication,
    required this.patientName,
    required this.selectedDate,
  });

  @override
  Widget build(BuildContext context) {
    final endDateStr = DateFormat('MMM d, yyyy').format(medication.endDate);
    final selectedDateStr = DateFormat('MMM d, yyyy').format(selectedDate);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      LucideIcons.pill,
                      size: 24,
                      color: Color(0xFF3B82F6),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          medication.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'For $patientName • $selectedDateStr',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            // Details
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Dosage
                    _buildDetailRow(
                      'Dosage',
                      medication.dosage,
                      LucideIcons.droplet,
                      const Color(0xFF3B82F6),
                    ),
                    const SizedBox(height: 16),

                    // Times
                    _buildDetailSection(
                      'Daily Schedule',
                      medication.times,
                      LucideIcons.clock,
                      const Color(0xFF8B5CF6),
                    ),
                    const SizedBox(height: 16),

                    // Duration
                    _buildDetailRow(
                      'Treatment Until',
                      endDateStr,
                      LucideIcons.calendar,
                      const Color(0xFF10B981),
                    ),
                    const SizedBox(height: 16),

                    // Instructions (if any)
                    if (medication.instructions.isNotEmpty) ...[
                      _buildInstructionsSection(medication.instructions),
                      const SizedBox(height: 16),
                    ],

                    // Completion Status
                    _buildCompletionStatus(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailSection(String label, List<String> items, IconData icon, Color color) {
    final dateKey = DateFormat('yyyy-MM-dd').format(selectedDate);
    final dailyStatus =
        (medication.completionStatus[dateKey] as Map<String, dynamic>?) ?? {};
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: items.map((time) {
              final isTaken = dailyStatus[time] == true;

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isTaken ? const Color(0xFF10B981) : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isTaken ? const Color(0xFF10B981) : Colors.grey[200]!,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isTaken)
                      const Icon(
                        LucideIcons.check,
                        size: 16,
                        color: Colors.white,
                      ),
                    if (isTaken) const SizedBox(width: 6),
                    Text(
                      time,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: isTaken ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildInstructionsSection(String instructions) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  LucideIcons.info,
                  size: 20,
                  color: Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Instructions',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            instructions,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[700],
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletionStatus() {
    if (medication.completionStatus.isEmpty) {
      return const SizedBox();
    }

    final taken = medication.completionStatus.values.where((v) => v).length;
    final total = medication.completionStatus.length;
    final progress = taken / total;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Today\'s Progress',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
              Text(
                '$taken / $total doses',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(
                progress == 1.0
                    ? const Color(0xFF10B981)
                    : progress > 0
                    ? const Color(0xFF3B82F6)
                    : Colors.grey[400]!,
              ),
            ),
          ),
        ],
      ),
    );
  }
}