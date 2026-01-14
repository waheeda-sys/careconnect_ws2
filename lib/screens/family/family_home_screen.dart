import 'package:careconnect/screens/family/family_health_monitoring.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'package:careconnect/screens/family/profile/family_profile_screen.dart';
import 'package:careconnect/screens/family/link_patient_screen.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

//medication
import 'package:careconnect/screens/family/activity/activity_medication_section.dart';
import 'package:careconnect/screens/family/activity/activity_card.dart';
import 'package:careconnect/data/services/medication_service.dart';

//notification
import 'package:careconnect/data/services/notification_service.dart';
import 'package:provider/provider.dart';

//ai
import 'package:careconnect/screens/ai/ai_chat_screen.dart';

import '../../data/models/medication_model.dart';
import '../../providers/auth_provider.dart';

class FamilyHomeScreen extends StatefulWidget {
  const FamilyHomeScreen({super.key});

  @override
  State<FamilyHomeScreen> createState() => _FamilyHomeScreenState();
}

class _FamilyHomeScreenState extends State<FamilyHomeScreen> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  List<String>? _patientIds;
  bool _isLoading = true;
  bool _hasScheduledNotifications = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadPatientIds();
      _initializeAndScheduleFamilyNotifications();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      print('📱 Family app resumed, rescheduling notifications...');
      _hasScheduledNotifications = false;
      _initializeAndScheduleFamilyNotifications();
    }
  }

  Future<void> _initializeAndScheduleFamilyNotifications() async {
    if (_hasScheduledNotifications) {
      print('⏭️ Family notifications already scheduled, skipping...');
      return;
    }

    if (_patientIds == null || _patientIds!.isEmpty) {
      print('⚠️ No linked patients yet, skipping family notification scheduling');
      return;
    }

    print('🔔 Initializing family notifications for patients: $_patientIds');

    try {
      await NotificationService().initialize(requestBatteryOpt: true);
      print('✅ Notification service initialized for family');

      await NotificationService().scheduleNotificationsForMonitoredPatients(_patientIds!);
      setState(() {
        _hasScheduledNotifications = true;
      });
      print('✅ Family notifications scheduled successfully');
    } catch (e) {
      print('❌ Failed to schedule family notifications: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadPatientIds() async {
    try {
      print('Family: Loading LINKED patients...');
      final authProvider = context.read<AuthProvider>();
      final familyId = authProvider.firebaseUser?.uid;
      if (familyId == null) {
        print('❌ No familyId found');
        setState(() {
          _patientIds = [];
          _isLoading = false;
        });
        return;
      }
      final ids = await MedicationService().getLinkedPatientIds(familyId);
      print('=== DEBUG ===');
      print('Family ID: $familyId');
      print('Linked patient IDs: $ids');
      print('Count: ${ids.length}');
      setState(() {
        _patientIds = ids;
        _isLoading = false;
      });
      _hasScheduledNotifications = false;
      _initializeAndScheduleFamilyNotifications();
    } catch (e) {
      print('Error loading patient IDs: $e');
      setState(() {
        _patientIds = [];
        _isLoading = false;
      });
      await NotificationService().cancelAllNotifications();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            const _OverviewTab(),
            const FamilyHealthMonitoringPage(),
            _ActivityTab(patientIds: _patientIds ?? []),
            const FamilyProfileScreen(),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),

      // Floating AI Chat Button
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // Open AI Chat Screen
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
          LucideIcons.bot, // AI robot icon - perfect for AI assistant
          size: 28,
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey[200]!)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(LucideIcons.home, 'Overview', 0),
              _buildNavItem(LucideIcons.activity, 'Health', 1),
              _buildNavItem(LucideIcons.clipboard, 'Activity', 2),
              _buildNavItem(LucideIcons.user, 'Profile', 3),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index) {
    final isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedIndex = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: isSelected ? AppColors.primary : Colors.grey[600],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? AppColors.primary : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Overview Tab - WITH REAL FIREBASE DATA & NRIC AGE
class _OverviewTab extends StatelessWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('Please log in'));
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(user),
                const SizedBox(height: 24),
                _buildLinkPatientButton(context),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
        _buildLinkedPatientsList(user.uid),
        const SliverToBoxAdapter(
          child: SizedBox(height: 100),
        ),
      ],
    );
  }

  Widget _buildHeader(User user) {
    final hour = DateTime.now().hour;
    String greeting = 'Good Morning';
    if (hour >= 12 && hour < 17) greeting = 'Good Afternoon';
    if (hour >= 17) greeting = 'Good Evening';

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('familyMembers')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        final name = snapshot.hasData && snapshot.data!.exists
            ? (snapshot.data!.data() as Map<String, dynamic>)['fullName']?.toString() ?? 'Family Member'
            : 'Family Member';

        return Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    greeting,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey[200]!),
                  ),
                  child: Icon(
                    LucideIcons.bell,
                    size: 20,
                    color: Colors.grey[700],
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEF4444),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildLinkPatientButton(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const LinkPatientScreen()),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(20),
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
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                LucideIcons.link,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Link to Patient',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Enter 6-digit code to connect',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              color: Colors.white,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkedPatientsList(String familyId) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('familyMembers')
          .doc(familyId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError || !snapshot.hasData || !snapshot.data!.exists) {
          return SliverToBoxAdapter(
            child: _buildEmptyState(),
          );
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;
        final linkedPatients = data['linkedPatients'] as List<dynamic>? ?? [];

        if (linkedPatients.isEmpty) {
          return SliverToBoxAdapter(
            child: _buildEmptyState(),
          );
        }

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
                  (context, index) {
                final patientId = linkedPatients[index].toString();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _buildPatientCard(patientId),
                );
              },
              childCount: linkedPatients.length,
            ),
          ),
        );
      },
    );
  }

  Widget _buildPatientCard(String patientId) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox.shrink();
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;
        final name = data['fullName']?.toString() ?? 'Unknown Patient';
        final email = data['email']?.toString() ?? '';
        final nric = data['nric']?.toString();

        // Calculate age from NRIC first, then fallback to dateOfBirth
        String age = '';
        if (nric != null && nric.isNotEmpty) {
          age = _calculateAgeFromNRIC(nric);
        }
        if (age.isEmpty && data['dateOfBirth'] != null) {
          age = _calculateAge(data['dateOfBirth']);
        }

        return Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF667eea),
                Color(0xFF764ba2),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF667eea).withOpacity(0.3),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              // Patient Info Header
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : '?',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            age.isNotEmpty
                                ? '$age years old'
                                : (email.isNotEmpty ? email : 'Age unknown'),
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.white70,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Latest Health Stats
              _buildLatestHealthStats(patientId),

              // Medications Status
              Padding(
                padding: const EdgeInsets.all(16),
                child: _buildMedicationsStatus(patientId),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLatestHealthStats(String patientId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('healthMonitor')
          .where('userId', isEqualTo: patientId)
          .snapshots(),
      builder: (context, snapshot) {
        String bp = '--/--';
        String hr = '--';
        String temp = '--';

        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          final docs = snapshot.data!.docs;
          docs.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aDate = aData['CreatedAt'] as Timestamp?;
            final bDate = bData['CreatedAt'] as Timestamp?;
            if (aDate == null || bDate == null) return 0;
            return bDate.compareTo(aDate);
          });

          final latestData = docs.first.data() as Map<String, dynamic>;
          bp = latestData['BloodPressure']?.toString() ?? '--/--';
          hr = latestData['HeartRate']?.toString() ?? '--';
          temp = latestData['Temperature']?.toString() ?? '--';
        }

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem(bp, 'Blood Pressure', LucideIcons.activity),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildStatItem(hr, 'Heart Rate', LucideIcons.heart),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildStatItem('$temp°C', 'Temperature', LucideIcons.thermometer),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatItem(String value, String label, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 20),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.white70,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildMedicationsStatus(String patientId) {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('medicine')
          .where('patientId', isEqualTo: patientId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(LucideIcons.pill, color: Colors.white70, size: 18),
                SizedBox(width: 8),
                Text(
                  'No medications scheduled',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          );
        }

        final meds = snapshot.data!.docs;
        int totalMeds = meds.length;
        int takenToday = 0;

        for (var doc in meds) {
          final data = doc.data() as Map<String, dynamic>;
          final completionStatus = data['completionStatus'] as Map<String, dynamic>? ?? {};
          final times = data['times'] as List<dynamic>? ?? [];

          for (var time in times) {
            final statusKey = '$today ${time.toString()}';
            if (completionStatus[statusKey] == true) {
              takenToday++;
              break;
            }
          }
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.pill, color: Colors.white, size: 20),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Medications Today',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$takenToday of $totalMeds taken',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: takenToday == totalMeds
                      ? Colors.green.withOpacity(0.3)
                      : Colors.orange.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  takenToday == totalMeds ? 'Complete' : 'Pending',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Column(
          children: [
            Icon(LucideIcons.users, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'No Linked Patients',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Use the "Link to Patient" button above\nto connect with your family members',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Calculate age from NRIC
  String _calculateAgeFromNRIC(String nric) {
    if (nric.length < 6) return '';

    try {
      final cleanNric = nric.replaceAll('-', '');

      final yearStr = cleanNric.substring(0, 2);
      final monthStr = cleanNric.substring(2, 4);
      final dayStr = cleanNric.substring(4, 6);

      int year = int.parse(yearStr);
      year = year < 30 ? 2000 + year : 1900 + year;

      final month = int.parse(monthStr);
      final day = int.parse(dayStr);

      if (month < 1 || month > 12 || day < 1 || day > 31) {
        return '';
      }

      final birthDate = DateTime(year, month, day);
      final now = DateTime.now();

      int age = now.year - birthDate.year;
      if (now.month < birthDate.month ||
          (now.month == birthDate.month && now.day < birthDate.day)) {
        age--;
      }

      return age.toString();
    } catch (e) {
      print('Error calculating age from NRIC: $e');
      return '';
    }
  }

  String _calculateAge(dynamic dob) {
    if (dob == null) return '';
    try {
      DateTime birthDate;
      if (dob is Timestamp) {
        birthDate = dob.toDate();
      } else if (dob is String) {
        birthDate = DateTime.parse(dob);
      } else {
        return '';
      }
      final now = DateTime.now();
      int age = now.year - birthDate.year;
      if (now.month < birthDate.month ||
          (now.month == birthDate.month && now.day < birthDate.day)) {
        age--;
      }
      return age.toString();
    } catch (e) {
      return '';
    }
  }
}

// Activity Tab - WITH MEDICATION FILTERING
class _ActivityTab extends StatefulWidget {
  final List<String> patientIds;

  const _ActivityTab({required this.patientIds});

  @override
  State<_ActivityTab> createState() => _ActivityTabState();
}

class _ActivityTabState extends State<_ActivityTab> {
  String _selectedFilter = 'All';

  final List<String> _filters = ['All', 'Vitals', 'Medications', 'Activities', 'Meals'];

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Activity Log',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 16),
                _buildActivityFilter(),
                const SizedBox(height: 20),

                if (_selectedFilter == 'Medications')
                  ActivityMedicationSection(patientIds: widget.patientIds)
                else if (_selectedFilter == 'All')
                  _ActivityMedicationSectionSimple(patientIds: widget.patientIds),

                if (_selectedFilter == 'All' || _selectedFilter == 'Medications')
                  const SizedBox(height: 20),
              ],
            ),
          ),
        ),

        if (_selectedFilter != 'Medications')
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (_selectedFilter == 'All' || _selectedFilter == 'Vitals')
                  _buildActivityItem(
                    'Vitals Check',
                    'Blood pressure recorded: 120/80 mmHg',
                    '9:15 AM',
                    LucideIcons.activity,
                    const Color(0xFFEF4444),
                  ),

                if (_selectedFilter == 'All' || _selectedFilter == 'Activities')
                  _buildActivityItem(
                    'Morning Walk',
                    'Walked 2,500 steps in 30 minutes',
                    '7:30 AM',
                    LucideIcons.footprints,
                    const Color(0xFF10B981),
                  ),

                if (_selectedFilter == 'All' || _selectedFilter == 'Meals')
                  _buildActivityItem(
                    'Meal Logged',
                    'Breakfast: Oatmeal with berries',
                    '7:00 AM',
                    LucideIcons.utensils,
                    const Color(0xFFF59E0B),
                  ),

                const SizedBox(height: 20),
              ]),
            ),
          ),
      ],
    );
  }

  Widget _buildActivityFilter() {
    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        itemBuilder: (context, index) {
          final filter = _filters[index];
          final isSelected = _selectedFilter == filter;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedFilter = filter;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? AppColors.primary : Colors.grey[300]!,
                  ),
                ),
                child: Text(
                  filter,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : Colors.grey[700],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildActivityItem(String title, String description, String time, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Text(
            time,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }
}

// Simple medication section for "All" tab
class _ActivityMedicationSectionSimple extends StatelessWidget {
  final List<String> patientIds;

  const _ActivityMedicationSectionSimple({required this.patientIds});

  @override
  Widget build(BuildContext context) {
    if (patientIds.isEmpty) {
      return const SizedBox();
    }

    return FutureBuilder<List<Medication>>(
      future: MedicationService().getMedicationsForPatients(patientIds),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox();
        }

        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const SizedBox();
        }

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final todayMeds = snapshot.data!.where((med) {
          final endDate = DateTime(med.endDate.year, med.endDate.month, med.endDate.day);
          return !today.isAfter(endDate);
        }).toList();

        if (todayMeds.isEmpty) {
          return const SizedBox();
        }

        final previewMeds = todayMeds.take(3).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Today\'s Medications',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                if (todayMeds.length > 3)
                  Text(
                    '+${todayMeds.length - 3} more',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[600],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ...previewMeds.map((med) {
              final anyTaken = med.completionStatus.values.any((taken) => taken) ?? false;
              final allTaken = med.completionStatus.values.every((taken) => taken) ?? false;

              final status = allTaken ? 'Completed' : anyTaken ? 'In Progress' : 'Scheduled';
              final statusColor = allTaken
                  ? const Color(0xFF10B981)
                  : anyTaken
                  ? const Color(0xFFF59E0B)
                  : Colors.grey[600]!;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: allTaken
                            ? const Color(0xFF10B981).withOpacity(0.1)
                            : const Color(0xFF3B82F6).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        allTaken ? LucideIcons.checkCircle2 : LucideIcons.pill,
                        size: 24,
                        color: allTaken ? const Color(0xFF10B981) : const Color(0xFF3B82F6),
                      ),
                    ),
                    const SizedBox(width: 12),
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
                            '${med.dosage} • ${med.times.join(", ")}',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[600],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: allTaken
                            ? const Color(0xFF10B981).withOpacity(0.1)
                            : anyTaken
                            ? const Color(0xFFF59E0B).withOpacity(0.1)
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
              );
            }),
          ],
        );
      },
    );
  }
}