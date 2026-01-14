import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'package:intl/intl.dart';
import 'package:careconnect/data/models/task_model.dart';

//medication
import 'package:careconnect/data/services/medication_service.dart';

class PatientTasksTab extends StatefulWidget {
  const PatientTasksTab({super.key});

  @override
  State<PatientTasksTab> createState() => _PatientTasksTabState();
}

class _PatientTasksTabState extends State<PatientTasksTab> {
  int _selectedCategory = 0; // 0: All, 1: Health, 2: Medication, 3: Wellness
  final List<TaskItem> _tasks = [];
  final List<TaskItem> _medicationTasks = [];
  DateTime _selectedDate = DateTime.now();

  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
  GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    _loadTasks();
    _loadMedication();
  }

  void _loadTasks() {
    _tasks.addAll([
      // Morning Tasks
      TaskItem(
        id: '1',
        title: 'Measure Blood Pressure',
        subtitle: 'Morning reading',
        category: TaskCategory.health,
        time: const TimeOfDay(hour: 8, minute: 30),
        isCompleted: true,
        icon: LucideIcons.activity,
        color: Colors.red,
      ),
      TaskItem(
        id: '2',
        title: 'Log Blood Sugar',
        subtitle: 'Before breakfast',
        category: TaskCategory.health,
        time: const TimeOfDay(hour: 9, minute: 0),
        isCompleted: false,
        icon: LucideIcons.droplet,
        color: Colors.blue,
      ),

      // Afternoon Tasks
      TaskItem(
        id: '3',
        title: 'Drink Water',
        subtitle: '6 glasses today',
        category: TaskCategory.wellness,
        time: const TimeOfDay(hour: 14, minute: 0),
        isCompleted: false,
        icon: LucideIcons.droplets,
        color: Colors.cyan,
      ),
      TaskItem(
        id: '4',
        title: 'Light Exercise',
        subtitle: '15-minute walk',
        category: TaskCategory.wellness,
        time: const TimeOfDay(hour: 15, minute: 0),
        isCompleted: false,
        icon: LucideIcons.footprints,
        color: Colors.green,
      ),

      // Evening Tasks
      TaskItem(
        id: '5',
        title: 'Measure Blood Pressure',
        subtitle: 'Evening reading',
        category: TaskCategory.health,
        time: const TimeOfDay(hour: 21, minute: 0),
        isCompleted: false,
        icon: LucideIcons.activity,
        color: Colors.red,
      ),
    ]);
  }

  //medication
  Future<void> _loadMedication() async {
    final currentUserId = FirebaseAuth.instance.currentUser!.uid;
    print('Current Patient UID: $currentUserId');

    try {
      final meds = await MedicationService().fetchMedications(currentUserId);
      print('Fetched ${meds.length} medications');

      final selectedDateOnly = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
      final dateKey = DateFormat('yyyy-MM-dd').format(_selectedDate);

      setState(() {
        _medicationTasks.clear();

        for (var med in meds) {
          print('Processing Med: ${med.name}, times: ${med.times}');
          final startDay = DateTime(med.startDate.year, med.startDate.month, med.startDate.day);
          final endDay = DateTime(med.endDate.year, med.endDate.month, med.endDate.day);

          if (selectedDateOnly.isBefore(startDay) || selectedDateOnly.isAfter(endDay)) {
            print('Medication ${med.name} is not active on selected date');
            continue;
          }

          for (var timeStr in med.times) {
            try {
              // Clean the time string
              final cleanedTimeStr = timeStr.trim();

              // 2. Gunakan format yang tepat: "h:mm a" untuk "8:00 AM"
              // 'h' untuk 12-hour, 'mm' untuk minutes, 'a' untuk AM/PM
              final DateFormat formatter = DateFormat("h:mm a");
              final DateTime parsedTime = formatter.parse(cleanedTimeStr);

              // Try multiple time formats
              TimeOfDay time = TimeOfDay(hour: parsedTime.hour, minute: parsedTime.minute);

              // Safe completion status check
              final bool isTaken = () {
                final dayStatus = med.completionStatus[dateKey];
                if (dayStatus is Map<String, dynamic>) {
                  final map = dayStatus as Map<String, dynamic>;
                  final timeStatus = map[cleanedTimeStr];
                  return timeStatus is bool && timeStatus == true;
                }
                if (dayStatus is bool) {
                  return dayStatus;
                }
                return false;
              }();

              // 3. Tambah ke list
              _medicationTasks.add(TaskItem(
                id: '${med.id}_$cleanedTimeStr',
                title: med.name,
                subtitle: med.dosage,
                category: TaskCategory.medication,
                time: time,
                isCompleted: isTaken,
                medicationId: med.id,
                medicationTime: cleanedTimeStr,
                icon: LucideIcons.pill,
                color: Colors.orange,
              ));

              print('Successfully added task for ${med.name} at ${time.format(context)}');
            } catch (e) {
              print('Error processing medication time "$timeStr" for "${med.name}": $e');
            }
          }
        }

        print('Total medication tasks loaded: ${_medicationTasks.length}');
      });
    } catch (e) {
      print('Error fetching medications: $e');
      // Show error to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading medications: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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
      await _loadMedication();
    }
  }

  String _getDateDisplay() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);

    if (selected == today) return 'Today';
    if (selected == today.add(const Duration(days: 1))) return 'Tomorrow';
    if (selected == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('MMM d, yyyy').format(_selectedDate);
  }

  List<TaskItem> get _allTasks => [..._tasks, ..._medicationTasks];

  List<TaskItem> get _filteredTasks {
    if (_selectedCategory == 0) return _allTasks;
    if (_selectedCategory == 2) return _medicationTasks;
    return _tasks.where((task) => task.category.index == _selectedCategory - 1).toList();
  }

  int get _completedTasksCount => _allTasks.where((task) => task.isCompleted).length;
  double get _completionPercentage => _allTasks.isEmpty ? 0 : (_completedTasksCount / _allTasks.length);

  List<TaskItem> get _morningTasks => _allTasks.where((t) => t.time.hour < 12).toList();
  List<TaskItem> get _afternoonTasks => _allTasks.where((t) => t.time.hour >= 12 && t.time.hour < 18).toList();
  List<TaskItem> get _eveningTasks => _allTasks.where((t) => t.time.hour >= 18).toList();

  @override
  Widget build(BuildContext context) {
    final isToday = DateTime.now().day == _selectedDate.day &&
        DateTime.now().month == _selectedDate.month &&
        DateTime.now().year == _selectedDate.year;
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadMedication, // load medication dari Firestore
          color: AppColors.primary,
          backgroundColor: Colors.white,
          child: CustomScrollView(
            slivers: [
              // Header with Stats
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.primary,
                        AppColors.primary.withValues(alpha: 0.8),
                      ],
                    ),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Routine Tasks',
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              DateFormat('EEEE, MMMM d').format(DateTime.now()),
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withValues(alpha: 0.9),
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Progress Card
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Today\'s Progress',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '$_completedTasksCount of ${_allTasks.length} tasks completed',
                                            style: TextStyle(
                                              color: Colors.white.withValues(alpha: 0.9),
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          '${(_completionPercentage * 100).toInt()}%',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                      value: _completionPercentage,
                                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                                      minHeight: 8,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Category Filter
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildCategoryChip('All', 0, LucideIcons.layoutGrid),
                              const SizedBox(width: 8),
                              _buildCategoryChip('Health', 1, LucideIcons.heartPulse),
                              const SizedBox(width: 8),
                              _buildCategoryChip('Medication', 2, LucideIcons.pill),
                              const SizedBox(width: 8),
                              _buildCategoryChip('Wellness', 3, LucideIcons.sparkles),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Tasks List
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ✅ Date filter muncul atas medication list
                      if (_selectedCategory == 2) ...[
                        _buildDateFilter(),
                        const SizedBox(height: 24),
                      ],

                      if (_selectedCategory == 0) ...[
                        // Show by time of day
                        if (_morningTasks.isNotEmpty) ...[
                          _buildTimeSection('Morning', _morningTasks, LucideIcons.sunrise),
                          const SizedBox(height: 24),
                        ],
                        if (_afternoonTasks.isNotEmpty) ...[
                          _buildTimeSection('Afternoon', _afternoonTasks, LucideIcons.sun),
                          const SizedBox(height: 24),
                        ],
                        if (_eveningTasks.isNotEmpty) ...[
                          _buildTimeSection('Evening', _eveningTasks, LucideIcons.moon),
                          const SizedBox(height: 24),
                        ],
                      ] else ...[
                        // Show filtered tasks
                        _buildTasksList(_filteredTasks),
                      ],
                      const SizedBox(height: 100), // Bottom padding
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      )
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
                    color: const Color(0xFF3B82F6).withOpacity(0.3),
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
                      color: Colors.white.withOpacity(0.2),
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
                          'Viewing Tasks',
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
        if (!isToday) ...[
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () {
              setState(() {
                _selectedDate = DateTime.now();
              });
              _loadMedication();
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

  Widget _buildCategoryChip(String label, int index, IconData icon) {
    final isSelected = _selectedCategory == index;
    return InkWell(
      onTap: () => setState(() => _selectedCategory = index),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.white.withValues(alpha:0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.transparent : Colors.white.withValues(alpha:0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? AppColors.primary : Colors.white,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isSelected ? AppColors.primary : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeSection(String title, List<TaskItem> tasks, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: Colors.grey[700]),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey[900],
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${tasks.where((t) => t.isCompleted).length}/${tasks.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildTasksList(tasks),
      ],
    );
  }

  Widget _buildTasksList(List<TaskItem> tasks) {
    if (tasks.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Column(
          children: [
            Icon(LucideIcons.checkCircle2, size: 48, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'No tasks for today',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: tasks.map((task) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _buildTaskCard(task),
      )).toList(),
    );
  }

  Widget _buildTaskCard(TaskItem task) {
    return InkWell(
      onTap: () => _toggleTaskCompletion(task),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: task.isCompleted ? task.color.withValues(alpha:0.3) : Colors.grey[200]!,
            width: task.isCompleted ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withValues(alpha:0.08),
              blurRadius: 20,
              spreadRadius: 0,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Checkbox
            GestureDetector(
              onTap: () => _toggleTaskCompletion(task),
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: task.isCompleted ? task.color : Colors.transparent,
                  border: Border.all(
                    color: task.isCompleted ? task.color : Colors.grey[400]!,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: task.isCompleted
                    ? const Icon(LucideIcons.check, size: 16, color: Colors.white)
                    : null,
              ),
            ),
            const SizedBox(width: 16),

            // Icon
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: task.color.withValues(alpha:0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(task.icon, color: task.color, size: 20),
            ),
            const SizedBox(width: 16),

            // Task Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: task.isCompleted ? Colors.grey[600] : Colors.grey[900],
                      decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    task.subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(LucideIcons.clock, size: 12, color: Colors.grey[500]),
                      const SizedBox(width: 4),
                      Text(
                        task.time.format(context),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[500],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: task.color.withValues(alpha:0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          task.category.label,
                          style: TextStyle(
                            fontSize: 11,
                            color: task.color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleTaskCompletion(TaskItem task) async {
    final messenger = ScaffoldMessenger.of(context);
    // Clear any existing snackbars immediately
    messenger.clearSnackBars();

    // Store original state for rollback
    final originalState = task.isCompleted;

    setState(() {
      task.isCompleted = !task.isCompleted;
    });

    // If it's a medication task, update Firestore
    if (task.medicationId != null && task.medicationTime != null) {
      try {
        await MedicationService().markAsTaken(
          task.medicationId!,
          task.medicationTime!,
          task.isCompleted,
        );
      } catch (e) {
        // Rollback on error
        if (mounted) {
          setState(() {
            task.isCompleted = originalState;
          });

          messenger.showSnackBar(
            SnackBar(
              content: Text('Failed to update: $e'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        }
        return; // Exit early on error
      }
    }

    // Show success message with undo
    if (mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            task.isCompleted ? 'Task completed! 🎉' : 'Task marked as incomplete',
            style: const TextStyle(fontSize: 14),
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: task.isCompleted ? AppColors.success : Colors.grey[700],
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _showAddTaskDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Add New Task',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),

              _buildTaskTypeOption(
                'Health Monitoring',
                'Measure vitals, log symptoms',
                LucideIcons.heartPulse,
                Colors.red[400]!,
              ),
              _buildTaskTypeOption(
                'Medication',
                'Take prescribed medicine',
                LucideIcons.pill,
                Colors.orange[400]!,
              ),
              _buildTaskTypeOption(
                'Wellness Activity',
                'Exercise, hydration, rest',
                LucideIcons.sparkles,
                Colors.green[400]!,
              ),
              _buildTaskTypeOption(
                'Custom Task',
                'Create your own task',
                LucideIcons.edit,
                AppColors.primary,
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTaskTypeOption(
      String title,
      String subtitle,
      IconData icon,
      Color color,
      ) {
    return InkWell(
      onTap: () {
        Navigator.pop(context);
        // TODO: Navigate to add task screen
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Adding $title task...'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha:0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            Icon(LucideIcons.chevronRight, color: Colors.grey[400], size: 20),
          ],
        ),
      ),
    );
  }
}