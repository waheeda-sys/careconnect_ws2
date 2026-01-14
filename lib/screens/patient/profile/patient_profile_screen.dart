import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';
import 'package:careconnect/providers/profile_provider.dart';
import 'package:careconnect/providers/auth_provider.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'package:careconnect/screens/patient/profile/edit_patient_profile_screen.dart';

class PatientProfileScreen extends StatefulWidget {
  const PatientProfileScreen({super.key});

  @override
  State<PatientProfileScreen> createState() => _PatientProfileScreenState();
}

class _PatientProfileScreenState extends State<PatientProfileScreen> {
  int _linkedFamilyCount = 0;

  @override
  void initState() {
    super.initState();
    // Use addPostFrameCallback to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadProfile();
    });
  }

  Future<void> _loadProfile() async {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    await profileProvider.loadProfile('patient');

    // Load linked family count
    final count = await profileProvider.getLinkedFamilyMembersCount();
    setState(() {
      _linkedFamilyCount = count;
    });
  }

  Future<void> _handleRefresh() async {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    await profileProvider.refreshProfile('patient');
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = Provider.of<ProfileProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EditPatientProfileScreen(),
                ),
              );

              if (result == true) {
                _handleRefresh();
              }
            },
            icon: const Icon(LucideIcons.edit),
          ),
        ],
      ),
      body: profileProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : profileProvider.errorMessage != null
          ? _buildErrorState(profileProvider.errorMessage!)
          : profileProvider.profileData == null
          ? const Center(child: Text('No profile data found'))
          : RefreshIndicator(
        onRefresh: _handleRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            children: [
              _buildProfileHeader(profileProvider.profileData!),
              const SizedBox(height: 24),
              _buildPersonalInfo(profileProvider.profileData!),
              const SizedBox(height: 16),
              _buildAddressInfo(profileProvider.profileData!),
              const SizedBox(height: 16),
              _buildHealthInfo(profileProvider.profileData!),
              const SizedBox(height: 16),
              _buildAccountInfo(profileProvider.profileData!),
              const SizedBox(height: 24),
              _buildLogoutButton(authProvider),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(String error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(LucideIcons.alertCircle, size: 64, color: Colors.red),
          const SizedBox(height: 16),
          Text(
            'Error loading profile',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _handleRefresh,
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(Map<String, dynamic> data) {
    final name = data['fullName'] ?? data['name'] ?? 'User';
    final email = data['email'] ?? '';

    // Get initials (first letter of first and last name)
    String getInitials(String name) {
      final parts = name.trim().split(' ');
      if (parts.length >= 2) {
        return '${parts[0][0]}${parts[parts.length - 1][0]}'.toUpperCase();
      }
      return name.isNotEmpty ? name[0].toUpperCase() : 'U';
    }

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
          // Beautiful Profile Avatar with Gradient
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white,
                  Colors.grey[100]!,
                ],
              ),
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
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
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
          // Role Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.user, size: 16, color: Colors.white),
                SizedBox(width: 6),
                Text(
                  'Patient',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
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
        _buildInfoRow('Phone', data['phoneNumber'] ?? 'Not set', LucideIcons.phone),
        _buildDivider(),
        _buildInfoRow('NRIC / MyKad', data['nric'] ?? 'Not set', LucideIcons.creditCard),
        _buildDivider(),
        _buildDivider(),
        _buildInfoRow('Gender', _capitalize(data['gender'] ?? 'Not set'), LucideIcons.users),
        _buildDivider(),
        _buildInfoRow('Race', _capitalize(data['race'] ?? 'Not set'), LucideIcons.globe),
        _buildDivider(),
        _buildInfoRow('Religion', _capitalize(data['religion'] ?? 'Not set'), LucideIcons.heart),
      ],
    );
  }

  Widget _buildAddressInfo(Map<String, dynamic> data) {
    final address = data['address'] ?? 'Not set';
    final city = data['city'] ?? '';
    final state = data['state'] ?? '';
    final postcode = data['postcode'] ?? '';

    final fullAddress = '$address${city.isNotEmpty ? '\n$city' : ''}${state.isNotEmpty ? ', $state' : ''}${postcode.isNotEmpty ? ' $postcode' : ''}';

    return _buildInfoCard(
      title: 'Address Information',
      icon: LucideIcons.mapPin,
      children: [
        _buildInfoRow('Street Address', data['address'] ?? 'Not set', LucideIcons.home),
        _buildDivider(),
        _buildInfoRow('City', data['city'] ?? 'Not set', LucideIcons.building),
        _buildDivider(),
        _buildInfoRow('State', data['state'] ?? 'Not set', LucideIcons.map),
        _buildDivider(),
        _buildInfoRow('Postcode', data['postcode'] ?? 'Not set', LucideIcons.mailbox),
      ],
    );
  }

  Widget _buildHealthInfo(Map<String, dynamic> data) {
    final height = data['height']?.toString() ?? '';
    final weight = data['weight']?.toString() ?? '';
    final location = data['location'] ?? 'Not set';

    return _buildInfoCard(
      title: 'Health Information',
      icon: LucideIcons.heart,
      children: [
        _buildInfoRow(
          'Height',
          height.isNotEmpty ? '$height cm' : 'Not set',
          LucideIcons.ruler,
        ),
        _buildDivider(),
        _buildInfoRow(
          'Weight',
          weight.isNotEmpty ? '$weight kg' : 'Not set',
          LucideIcons.scale,
        ),
        _buildDivider(),
        _buildInfoRow('Current Location', location, LucideIcons.navigation),
      ],
    );
  }

  Widget _buildAccountInfo(Map<String, dynamic> data) {

    final createdAt = data['createdAt'];

    String joinedDate = 'Unknown';
    if (createdAt != null) {
      try {
        final timestamp = createdAt is DateTime
            ? createdAt
            : (createdAt as dynamic).toDate();
        joinedDate = DateFormat('MMM dd, yyyy').format(timestamp);
      } catch (e) {
        joinedDate = 'Unknown';
      }
    }

    return _buildInfoCard(
      title: 'Account Information',
      icon: LucideIcons.info,
      children: [
        _buildInfoRow('Member Since', joinedDate, LucideIcons.calendar),
      ],
    );
  }

  Widget _buildInfoCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 20, color: AppColors.primary),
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
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
                    fontSize: 13,
                    color: Colors.grey[600],
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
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
    return Divider(height: 1, color: Colors.grey[200], indent: 52);
  }

  Widget _buildLogoutButton(AuthProvider authProvider) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () async {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Logout'),
              content: const Text('Are you sure you want to logout?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  child: const Text('Logout'),
                ),
              ],
            ),
          );

          if (confirmed == true) {
            await authProvider.logout();
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/login');
            }
          }
        },
        icon: const Icon(LucideIcons.logOut),
        label: const Text('Logout'),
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

  String _capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}