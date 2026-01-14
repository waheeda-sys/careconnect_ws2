import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';
import 'package:careconnect/providers/profile_provider.dart';
import 'package:careconnect/providers/auth_provider.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'package:careconnect/screens/nurse/profile/edit_nurse_profile_screen.dart';

class NurseProfileScreen extends StatefulWidget {
  const NurseProfileScreen({super.key});

  @override
  State<NurseProfileScreen> createState() => _NurseProfileScreenState();
}

class _NurseProfileScreenState extends State<NurseProfileScreen> {
  int _assignedPatientsCount = 0;

  @override
  void initState() {
    super.initState();
    // ✅ FIX: Schedule after build completes to prevent setState during build error
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadProfile();
    });
  }

  Future<void> _loadProfile() async {
    print('🔵 Nurse Profile: Loading profile...');
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    await profileProvider.loadProfile('nurse');
    print('✅ Nurse Profile: Profile loaded');

    // Load assigned patients count
    print('🔵 Nurse Profile: Getting assigned patients count...');
    final count = await profileProvider.getAssignedPatientsCount();
    print('📊 Nurse Profile: Assigned patients count = $count');

    if (mounted) {
      setState(() {
        _assignedPatientsCount = count;
      });
      print('✅ Nurse Profile: State updated with count = $_assignedPatientsCount');
    }
  }

  Future<void> _refreshProfile() async {
    print('🔵 Nurse Profile: Refreshing profile...');
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    await profileProvider.refreshProfile('nurse');
    print('✅ Nurse Profile: Profile refreshed');

    // Refresh assigned patients count
    print('🔵 Nurse Profile: Refreshing assigned patients count...');
    final count = await profileProvider.getAssignedPatientsCount();
    print('📊 Nurse Profile: Refreshed assigned patients count = $count');

    if (mounted) {
      setState(() {
        _assignedPatientsCount = count;
      });
      print('✅ Nurse Profile: State updated with refreshed count = $_assignedPatientsCount');
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = Provider.of<ProfileProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (profileProvider.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (profileProvider.errorMessage != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.alertCircle, size: 64, color: Colors.red[300]),
              const SizedBox(height: 16),
              Text(
                'Error loading profile',
                style: TextStyle(fontSize: 18, color: Colors.grey[600]),
              ),
              const SizedBox(height: 8),
              Text(
                profileProvider.errorMessage!,
                style: TextStyle(fontSize: 14, color: Colors.grey[500]),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loadProfile,
                icon: const Icon(LucideIcons.refreshCw),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final data = profileProvider.profileData;
    if (data == null) {
      return const Scaffold(
        body: Center(child: Text('No profile data available')),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.edit),
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EditNurseProfileScreen(),
                ),
              );
              if (result == true) {
                _refreshProfile();
              }
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshProfile,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            children: [
              _buildProfileHeader(data),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    _buildPersonalInfo(data),
                    const SizedBox(height: 16),
                    _buildProfessionalInfo(data),
                    const SizedBox(height: 16),
                    _buildAddressInfo(data),
                    const SizedBox(height: 16),
                    _buildAccountInfo(data),
                    const SizedBox(height: 24),
                    _buildLogoutButton(context, authProvider),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader(Map<String, dynamic> data) {
    final name = data['fullName'] ?? data['name'] ?? 'Nurse';
    final email = data['email'] ?? '';

    // Get initials (first letter of first and last name)
    String getInitials(String name) {
      final parts = name.trim().split(' ');
      if (parts.length >= 2) {
        return '${parts[0][0]}${parts[parts.length - 1][0]}'.toUpperCase();
      }
      return name.isNotEmpty ? name[0].toUpperCase() : 'N';
    }

    // Generate color from name
    Color getAvatarColor(String name) {
      final colors = [
        Colors.blue,
        Colors.green,
        Colors.purple,
        Colors.orange,
        Colors.pink,
        Colors.teal,
        Colors.indigo,
        Colors.red,
      ];

      final hash = name.hashCode;
      return colors[hash.abs() % colors.length];
    }

    final avatarColor = getAvatarColor(name);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.primary, AppColors.primary.withOpacity(0.8)],
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 24),
          // Colorful Profile Avatar
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: avatarColor.withOpacity(0.2),
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 20,
                  spreadRadius: 2,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Center(
              child: Text(
                getInitials(name),
                style: TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: avatarColor,
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Name
          Text(
            name,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          // Email
          Text(
            email,
            style: const TextStyle(
              fontSize: 16,
              color: Colors.white70,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 8),
          // Role Badge with Verification
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(LucideIcons.stethoscope, size: 16, color: Colors.white),
                const SizedBox(width: 6),
                const Text(
                  'Nurse',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (data['isVerified'] == true) ...[
                  const SizedBox(width: 6),
                  const Icon(LucideIcons.badgeCheck, size: 16, color: Colors.white),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildPersonalInfo(Map<String, dynamic> data) {
    return _buildInfoCard(
      title: 'Personal Information',
      icon: LucideIcons.user,
      children: [
        _buildInfoRow(
          LucideIcons.phone,
          'Phone Number',
          data['phoneNumber'] ?? data['phone'] ?? 'Not set',
        ),
        _buildDivider(),
        _buildInfoRow(
          Iconsax.card,
          'NRIC / MyKad',
          data['nric'] ?? 'Not set',
        ),
        _buildDivider(),
        _buildInfoRow(
          LucideIcons.users,
          'Gender',
          _capitalize(data['gender'] ?? 'Not set'),
        ),
        _buildDivider(),
        _buildInfoRow(
          LucideIcons.globe,
          'Race',
          _capitalize(data['race'] ?? 'Not set'),
        ),
        _buildDivider(),
        _buildInfoRow(
          LucideIcons.heart,
          'Religion',
          _capitalize(data['religion'] ?? 'Not set'),
        ),
      ],
    );
  }

  Widget _buildProfessionalInfo(Map<String, dynamic> data) {
    final isVerified = data['isVerified'] ?? false;

    return _buildInfoCard(
      title: 'Professional Information',
      icon: LucideIcons.briefcase,
      children: [
        _buildInfoRow(
          LucideIcons.fileText,
          'Certificate Number',
          data['certificateNumber'] ?? 'Not set',
        ),
        _buildDivider(),
        _buildInfoRowWithBadge(
          LucideIcons.badgeCheck,
          'Verification Status',
          isVerified ? 'Verified' : 'Pending',
          isVerified ? AppColors.success : Colors.orange,
        ),
      ],
    );
  }

  Widget _buildAddressInfo(Map<String, dynamic> data) {
    return _buildInfoCard(
      title: 'Address Information',
      icon: LucideIcons.mapPin,
      children: [
        _buildInfoRow(
          LucideIcons.home,
          'Street Address',
          data['address'] ?? 'Not set',
        ),
        _buildDivider(),
        _buildInfoRow(
          LucideIcons.building,
          'City',
          data['city'] ?? 'Not set',
        ),
        _buildDivider(),
        _buildInfoRow(
          LucideIcons.map,
          'State',
          data['state'] ?? 'Not set',
        ),
        _buildDivider(),
        _buildInfoRow(
          LucideIcons.mailbox,
          'Postcode',
          data['postcode'] ?? 'Not set',
        ),
      ],
    );
  }

  Widget _buildAccountInfo(Map<String, dynamic> data) {
    final createdAt = data['createdAt'];
    String joinedDate = 'Unknown';

    if (createdAt != null) {
      try {
        final date = createdAt.toDate();
        joinedDate = DateFormat('MMM dd, yyyy').format(date);
      } catch (e) {
        joinedDate = 'Unknown';
      }
    }

    return _buildInfoCard(
      title: 'Account Information',
      icon: LucideIcons.info,
      children: [
        _buildInfoRow(
          LucideIcons.calendar,
          'Member Since',
          joinedDate,
        ),
      ],
    );
  }

  Widget _buildInfoCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey[200]!),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRowWithBadge(
      IconData icon,
      String label,
      String value,
      Color badgeColor,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: badgeColor.withOpacity(0.3)),
                  ),
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 13,
                      color: badgeColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(color: Colors.grey[200], height: 1);
  }

  Widget _buildLogoutButton(BuildContext context, AuthProvider authProvider) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => _showLogoutDialog(context, authProvider),
        icon: const Icon(LucideIcons.logOut, size: 20),
        label: const Text(
          'Logout',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.red,
          side: const BorderSide(color: Colors.red),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context, AuthProvider authProvider) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: Container(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red[100],
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  LucideIcons.logOut,
                  color: Colors.red[700],
                  size: 32,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Logout?',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Are you sure you want to logout from your account?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey[600],
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        side: BorderSide(color: Colors.grey[300]!),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await authProvider.logout();
                        if (context.mounted) {
                          Navigator.pushReplacementNamed(context, '/login');
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red[600],
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Logout',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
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

  String _capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}