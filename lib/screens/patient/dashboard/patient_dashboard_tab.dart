import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:careconnect/providers/auth_provider.dart' as auth;
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// Import link widgets
import 'package:careconnect/core/widgets/link_code_card.dart';
import 'package:careconnect/core/widgets/link_requests_card.dart';

class PatientDashboard extends StatelessWidget {
  final Function(int)? onTabChange; // Callback to change tabs

  const PatientDashboard({super.key, this.onTabChange});

  @override
  Widget build(BuildContext context) {
    print('🔵 Building PatientDashboard...');

    try {
      final authProvider = Provider.of<auth.AuthProvider>(context, listen: false);
      final user = authProvider.currentUser;
      final firebaseUser = FirebaseAuth.instance.currentUser;
      final now = DateTime.now();
      final greeting = _getGreeting();

      print('🔵 User: ${user?.name}, Firebase User: ${firebaseUser?.uid}');

      return Scaffold(
        backgroundColor: Colors.grey[50],
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Welcome Header with Date
                _buildWelcomeHeader(greeting, user?.name ?? 'Guest', now),
                const SizedBox(height: 24),

                // === Link Code Card ===
                if (firebaseUser != null) ...[
                  LinkCodeCard(seniorId: firebaseUser.uid),
                  const SizedBox(height: 16),
                ],

                // === Link Requests Card ===
                if (firebaseUser != null) ...[
                  LinkRequestsCard(seniorId: firebaseUser.uid),
                  const SizedBox(height: 24),
                ],

                // === Connected Care Team ===
                if (firebaseUser != null) ...[
                  _buildSectionHeader('My Care Team', ''),
                  const SizedBox(height: 16),
                  _buildCareTeam(firebaseUser.uid),
                  const SizedBox(height: 24),
                ],

                // Today's Medications
                _buildSectionHeader(
                  'Today\'s Medications',
                  'View All',
                  onTap: () => _navigateToTab(context, 2), // Tasks tab (index 2)
                ),
                const SizedBox(height: 16),
                if (firebaseUser != null)
                  _buildMedicationsFromFirebase(firebaseUser.uid)
                else
                  _buildEmptyState('Please log in to view medications'),
                const SizedBox(height: 24),

                // Recent Health Monitoring
                _buildSectionHeader(
                  'Recent Health Records',
                  'View All',
                  onTap: () => _navigateToTab(context, 1), // Health tab (index 1)
                ),
                const SizedBox(height: 16),
                if (firebaseUser != null)
                  _buildHealthMonitoringFromFirebase(firebaseUser.uid)
                else
                  _buildEmptyState('Please log in to view health records'),
                const SizedBox(height: 24),

                // Recent Activity
                _buildSectionHeader('Recent Activity', ''),
                const SizedBox(height: 16),
                _buildRecentActivity(),

                const SizedBox(height: 100),
              ],
            ),
          ),
        ),
      );
    } catch (e, stackTrace) {
      print('❌❌❌ FATAL ERROR in PatientDashboard: $e');
      print('Stack trace: $stackTrace');

      return Scaffold(
        backgroundColor: Colors.grey[50],
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(LucideIcons.alertCircle, size: 64, color: Colors.red[400]),
                  const SizedBox(height: 16),
                  const Text(
                    'Something went wrong',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Error: $e',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
  }

  void _navigateToTab(BuildContext context, int tabIndex) {
    if (onTabChange != null) {
      onTabChange!(tabIndex);
    }
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  Widget _buildWelcomeHeader(String greeting, String name, DateTime date) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$greeting,',
          style: TextStyle(
            fontSize: 18,
            color: Colors.grey[600],
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          name,
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: Colors.grey[900],
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(LucideIcons.calendar, size: 16, color: Colors.grey[600]),
            const SizedBox(width: 6),
            Text(
              DateFormat('EEEE, MMMM d, yyyy').format(date),
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, String action, {VoidCallback? onTap}) {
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
            onPressed: onTap,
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

  Widget _buildMedicationsFromFirebase(String userId) {
    print('🔵 Loading medications for user: $userId');

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('medicine')
          .where('patientId', isEqualTo: userId)
          .snapshots(),
      builder: (context, snapshot) {
        print('🔵 Medications snapshot state: ${snapshot.connectionState}');

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingCard();
        }

        if (snapshot.hasError) {
          print('❌ Medication Error: ${snapshot.error}');
          return _buildErrorCard('Unable to load medications');
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          print('⚠️ No medications found');
          return _buildEmptyState('No medications scheduled');
        }

        print('✅ Found ${snapshot.data!.docs.length} medications');

        try {
          final docs = snapshot.data!.docs.take(3).toList();

          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: docs.asMap().entries.map((entry) {
                final index = entry.key;
                final doc = entry.value;
                final data = doc.data() as Map<String, dynamic>;
                final isLast = index == docs.length - 1;

                return Column(
                  children: [
                    _buildMedicationItem(data),
                    if (!isLast) Divider(height: 1, color: Colors.grey[200]),
                  ],
                );
              }).toList(),
            ),
          );
        } catch (e) {
          print('❌ Error building medication list: $e');
          return _buildErrorCard('Error displaying medications');
        }
      },
    );
  }

  Widget _buildMedicationItem(Map<String, dynamic> data) {
    final name = data['name']?.toString() ?? 'Medicine';
    final dosage = data['dosage']?.toString() ?? '';
    final frequency = data['frequency']?.toString() ?? '';

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              LucideIcons.pill,
              size: 20,
              color: AppColors.primary,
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
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (dosage.isNotEmpty || frequency.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      [dosage, frequency].where((s) => s.isNotEmpty).join(' • '),
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () {},
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Take Now', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildHealthMonitoringFromFirebase(String userId) {
    print('🔵 Loading health records for user: $userId');

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('healthMonitor')
          .where('userId', isEqualTo: userId)
          .snapshots(),
      builder: (context, snapshot) {
        print('🔵 Health records snapshot state: ${snapshot.connectionState}');

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingCard();
        }

        if (snapshot.hasError) {
          print('❌ Health Monitor Error: ${snapshot.error}');
          return _buildErrorCard('Unable to load health records');
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          print('⚠️ No health records found');
          return _buildEmptyState('No health records yet');
        }

        print('✅ Found ${snapshot.data!.docs.length} health records');

        try {
          final docs = snapshot.data!.docs.take(3).toList();

          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: docs.asMap().entries.map((entry) {
                final index = entry.key;
                final doc = entry.value;
                final data = doc.data() as Map<String, dynamic>;
                final isLast = index == docs.length - 1;

                return Column(
                  children: [
                    _buildHealthRecordItem(data),
                    if (!isLast) Divider(height: 24, color: Colors.grey[200]),
                  ],
                );
              }).toList(),
            ),
          );
        } catch (e) {
          print('❌ Error building health records list: $e');
          return _buildErrorCard('Error displaying health records');
        }
      },
    );
  }

  Widget _buildHealthRecordItem(Map<String, dynamic> data) {
    final bp = data['BloodPressure']?.toString() ?? 'N/A';
    final hr = data['HeartRate']?.toString() ?? 'N/A';
    final temp = data['Temperature']?.toString() ?? 'N/A';

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue[50],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(LucideIcons.activity, color: Colors.blue[400], size: 24),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Health Check',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'BP: $bp • HR: $hr bpm • Temp: $temp°C',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[700],
                ),
              ),
            ],
          ),
        ),

      ],
    );
  }

  Widget _buildLoadingCard() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: const Center(
        child: CircularProgressIndicator(),
      ),
    );
  }

  Widget _buildErrorCard(String message) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.red[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red[200]!),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.alertCircle, color: Colors.red[400]),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: Colors.red[700], fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Center(
        child: Column(
          children: [
            Icon(LucideIcons.inbox, size: 48, color: Colors.grey[300]),
            const SizedBox(height: 12),
            Text(
              message,
              style: TextStyle(color: Colors.grey[500], fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentActivity() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildActivityItem(
            'Medication taken',
            'Aspirin 100mg',
            '2 hours ago',
            LucideIcons.check,
            AppColors.success,
          ),
          Divider(height: 24, color: Colors.grey[200]),
          _buildActivityItem(
            'Health check',
            'BP: 120/80 mmHg',
            '5 hours ago',
            LucideIcons.activity,
            Colors.blue[400]!,
          ),
        ],
      ),
    );
  }

  Widget _buildActivityItem(
      String title,
      String subtitle,
      String time,
      IconData icon,
      Color color,
      ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 13, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
        Text(
          time,
          style: TextStyle(fontSize: 12, color: Colors.grey[500]),
        ),
      ],
    );
  }

  // === BUILD CARE TEAM ===
  Widget _buildCareTeam(String userId) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('patients')
          .doc(userId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingCard();
        }

        if (snapshot.hasError) {
          print('❌ Care team error: ${snapshot.error}');
          return _buildErrorCard('Unable to load care team');
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          return _buildEmptyState('No data available');
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;
        final familyMembers = data['familyMembers'] as List<dynamic>? ?? [];
        final assignedNurses = data['assignedNurses'] as List<dynamic>? ?? [];

        if (familyMembers.isEmpty && assignedNurses.isEmpty) {
          return _buildEmptyCareTeam();
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[200]!),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              // Family Members
              if (familyMembers.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(LucideIcons.users, size: 20, color: Colors.purple[400]),
                      const SizedBox(width: 8),
                      Text(
                        'Family Members (${familyMembers.length})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                ...familyMembers.map((familyId) =>
                    _buildCareTeamMember(familyId.toString(), 'familyMembers')
                ),
                if (assignedNurses.isNotEmpty)
                  Divider(height: 1, color: Colors.grey[200]),
              ],

              // Assigned Nurses
              if (assignedNurses.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(LucideIcons.stethoscope, size: 20, color: Colors.blue[400]),
                      const SizedBox(width: 8),
                      Text(
                        'Assigned Nurses (${assignedNurses.length})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                ...assignedNurses.map((nurseId) =>
                    _buildCareTeamMember(nurseId.toString(), 'nurses')
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildCareTeamMember(String userId, String collection) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection(collection)
          .doc(userId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox.shrink();
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;
        final name = data['fullName']?.toString() ?? 'Unknown';
        final email = data['email']?.toString() ?? '';
        final phone = data['phoneNumber']?.toString() ?? '';
        final isNurse = collection == 'nurses';

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Colors.grey[100]!, width: 1),
            ),
          ),
          child: Row(
            children: [
              // Avatar
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isNurse
                      ? Colors.blue[100]
                      : Colors.purple[100],
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Center(
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: isNurse
                          ? Colors.blue[700]
                          : Colors.purple[700],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (email.isNotEmpty)
                      Text(
                        email,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (phone.isNotEmpty)
                      Text(
                        phone,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                  ],
                ),
              ),
              // Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isNurse
                      ? Colors.blue[50]
                      : Colors.purple[50],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isNurse ? 'Nurse' : 'Family',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isNurse
                        ? Colors.blue[700]
                        : Colors.purple[700],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyCareTeam() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Center(
        child: Column(
          children: [
            Icon(LucideIcons.userPlus, size: 48, color: Colors.grey[300]),
            const SizedBox(height: 12),
            Text(
              'No care team members yet',
              style: TextStyle(
                color: Colors.grey[500],
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Share your link code to connect with family and nurses',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}