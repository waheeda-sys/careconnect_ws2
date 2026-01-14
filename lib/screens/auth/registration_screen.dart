import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:careconnect/providers/auth_provider.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'package:careconnect/core/constants/app_routes.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _nricController = TextEditingController(); // NEW: NRIC Controller

  String _selectedUserType = 'patient';
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  // PATIENT-SPECIFIC FIELDS (Based on ERD)
  final _patientFullNameController = TextEditingController();
  final _patientAddressController = TextEditingController();
  final _patientStateController = TextEditingController();
  final _patientCityController = TextEditingController();
  final _patientPostcodeController = TextEditingController();
  final _patientHeightController = TextEditingController();
  final _patientWeightController = TextEditingController();
  final _patientLocationController = TextEditingController();
  String _patientGender = 'male';
  String _patientRace = 'asian';
  String _patientReligion = 'islam';

  // FAMILY MEMBER-SPECIFIC FIELDS (Based on ERD)
  final _familyFullNameController = TextEditingController();
  final _familyAddressController = TextEditingController();
  final _familyStateController = TextEditingController();
  final _familyCityController = TextEditingController();
  final _familyPostcodeController = TextEditingController();
  final _familyLocationController = TextEditingController();
  String _familyGender = 'male';
  String _familyRace = 'asian';
  String _familyReligion = 'islam';
  final _familyRelationshipController = TextEditingController();
  final _familyPatientCodeController = TextEditingController();

  // NURSE-SPECIFIC FIELDS (Based on ERD)
  final _nurseFullNameController = TextEditingController();
  final _nurseAddressController = TextEditingController();
  final _nurseStateController = TextEditingController();
  final _nurseCityController = TextEditingController();
  final _nursePostcodeController = TextEditingController();
  final _nurseCertificateController = TextEditingController();
  String _nurseGender = 'male';
  String _nurseRace = 'asian';
  String _nurseReligion = 'islam';

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _phoneController.dispose();
    _nricController.dispose(); // NEW: Dispose NRIC controller

    // Patient fields
    _patientFullNameController.dispose();
    _patientAddressController.dispose();
    _patientStateController.dispose();
    _patientCityController.dispose();
    _patientPostcodeController.dispose();
    _patientHeightController.dispose();
    _patientWeightController.dispose();
    _patientLocationController.dispose();

    // Family fields
    _familyFullNameController.dispose();
    _familyAddressController.dispose();
    _familyStateController.dispose();
    _familyCityController.dispose();
    _familyPostcodeController.dispose();
    _familyLocationController.dispose();
    _familyRelationshipController.dispose();
    _familyPatientCodeController.dispose();

    // Nurse fields
    _nurseFullNameController.dispose();
    _nurseAddressController.dispose();
    _nurseStateController.dispose();
    _nurseCityController.dispose();
    _nursePostcodeController.dispose();
    _nurseCertificateController.dispose();

    _animationController.dispose();
    super.dispose();
  }

  Future<void> _handleRegistration() async {
    if (_formKey.currentState!.validate()) {
      if (_passwordController.text != _confirmPasswordController.text) {
        _showErrorSnackBar('Passwords do not match');
        return;
      }

      final authProvider = Provider.of<AuthProvider>(context, listen: false);

      Map<String, dynamic> userData = {
        'email': _emailController.text.trim(),
        'password': _passwordController.text,
        'phoneNumber': _phoneController.text.trim(),
        'nric': _nricController.text.trim().replaceAll('-', ''), // NEW: Add NRIC
        'role': _selectedUserType,
        'createdAt': DateTime.now().toIso8601String(),
        'isActive': true,
      };

      // Add role-specific data
      if (_selectedUserType == 'patient') {
        userData.addAll(_getPatientData());
      } else if (_selectedUserType == 'family') {
        userData.addAll(_getFamilyData());
      } else if (_selectedUserType == 'nurse') {
        userData.addAll(_getNurseData());
      }

      bool success = await authProvider.register(userData);

      if (success && mounted) {
        // Navigate based on role
        String route = _selectedUserType == 'patient'
            ? AppRoutes.patientHome
            : _selectedUserType == 'family'
            ? AppRoutes.familyHome
            : AppRoutes.nurseHome;
        Navigator.pushReplacementNamed(context, route);
      } else if (mounted) {
        _showErrorSnackBar(authProvider.errorMessage ?? 'Registration failed');
      }
    }
  }

  Map<String, dynamic> _getPatientData() {
    return {
      'fullName': _patientFullNameController.text.trim(),
      'gender': _patientGender,
      'race': _patientRace,
      'religion': _patientReligion,
      'address': _patientAddressController.text.trim(),
      'state': _patientStateController.text.trim(),
      'city': _patientCityController.text.trim(),
      'postcode': _patientPostcodeController.text.trim(),
      'height': double.tryParse(_patientHeightController.text.trim()) ?? 0.0,
      'weight': double.tryParse(_patientWeightController.text.trim()) ?? 0.0,
      'location': _patientLocationController.text.trim(),
      'userProfilePic': null,
      'familyPicture': null,
      'linkCode': null,
      'assignedNurses': [],
      'familyMembers': [],
    };
  }

  Map<String, dynamic> _getFamilyData() {
    return {
      'fullName': _familyFullNameController.text.trim(),
      'gender': _familyGender,
      'race': _familyRace,
      'religion': _familyReligion,
      'address': _familyAddressController.text.trim(),
      'state': _familyStateController.text.trim(),
      'city': _familyCityController.text.trim(),
      'postcode': _familyPostcodeController.text.trim(),
      'location': _familyLocationController.text.trim(),
      'userProfilePic': null,
      'patientLinkCode': _familyPatientCodeController.text.trim(),
      'relationshipType': _familyRelationshipController.text.trim(),
      'linkedPatients': [],
      'notificationPreferences': {
        'emergencyAlerts': true,
        'dailyUpdates': true,
        'medicationReminders': true,
        'appointmentReminders': true,
      },
    };
  }

  Map<String, dynamic> _getNurseData() {
    return {
      'fullName': _nurseFullNameController.text.trim(),
      'gender': _nurseGender,
      'race': _nurseRace,
      'religion': _nurseReligion,
      'address': _nurseAddressController.text.trim(),
      'state': _nurseStateController.text.trim(),
      'city': _nurseCityController.text.trim(),
      'postcode': _nursePostcodeController.text.trim(),
      'certificate': _nurseCertificateController.text.trim(),
      'userProfilePic': null,
      'assignedPatients': [],
      'currentCaseload': 0,
      'maxCaseload': 10,
      'rating': 0.0,
      'totalReviews': 0,
      'isVerified': false,
    };
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(LucideIcons.alertCircle, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: const TextStyle(fontSize: 15)),
            ),
          ],
        ),
        backgroundColor: AppColors.emergency,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(LucideIcons.arrowLeft, color: Colors.grey[800]),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Create Account',
          style: TextStyle(
            color: Colors.grey[900],
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 32),
                    _buildUserTypeSelector(),
                    const SizedBox(height: 24),
                    _buildRegistrationCard(),
                    const SizedBox(height: 24),
                    _buildTerms(),
                    const SizedBox(height: 16),
                    _buildLoginLink(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Text(
          'Join Care Connect',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Colors.grey[900],
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _getUserTypeDescription(),
          style: TextStyle(
            fontSize: 15,
            color: Colors.grey[600],
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  String _getUserTypeDescription() {
    switch (_selectedUserType) {
      case 'patient':
        return 'Register to receive personalized care';
      case 'family':
        return 'Connect with your loved ones';
      case 'nurse':
        return 'Join our care team';
      default:
        return 'Create your account to get started';
    }
  }

  Widget _buildUserTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'I am a:',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _buildUserTypeCard(
              type: 'patient',
              label: 'Patient',
              icon: LucideIcons.user,
              gradient: const LinearGradient(
                colors: [Color(0xFF667eea), Color(0xFF764ba2)],
              ),
            ),
            const SizedBox(width: 12),
            _buildUserTypeCard(
              type: 'family',
              label: 'Family',
              icon: LucideIcons.users,
              gradient: const LinearGradient(
                colors: [Color(0xFF4facfe), Color(0xFF00f2fe)],
              ),
            ),
            const SizedBox(width: 12),
            _buildUserTypeCard(
              type: 'nurse',
              label: 'Nurse',
              icon: LucideIcons.stethoscope,
              gradient: const LinearGradient(
                colors: [Color(0xFF43e97b), Color(0xFF38f9d7)],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildUserTypeCard({
    required String type,
    required String label,
    required IconData icon,
    required Gradient gradient,
  }) {
    final isSelected = _selectedUserType == type;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedUserType = type;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: BoxDecoration(
            gradient: isSelected ? gradient : null,
            color: isSelected ? null : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? Colors.transparent : Colors.grey[300]!,
              width: 1.5,
            ),
            boxShadow: isSelected
                ? [
              BoxShadow(
                color: gradient.colors.first.withOpacity(0.3),
                blurRadius: 12,
                spreadRadius: 1,
                offset: const Offset(0, 4),
              ),
            ]
                : [],
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 28,
                color: isSelected ? Colors.white : Colors.grey[600],
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : Colors.grey[700],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRegistrationCard() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 30,
            spreadRadius: 0,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSectionHeader('Account Security', LucideIcons.shield),
          const SizedBox(height: 20),
          _buildCommonFields(),

          const SizedBox(height: 24),
          Divider(color: Colors.grey[200], thickness: 1),
          const SizedBox(height: 24),

          // Role-specific fields
          if (_selectedUserType == 'patient') _buildPatientFields(),
          if (_selectedUserType == 'family') _buildFamilyFields(),
          if (_selectedUserType == 'nurse') _buildNurseFields(),

          const SizedBox(height: 32),

          Consumer<AuthProvider>(
            builder: (context, authProvider, child) {
              return _buildRegisterButton(authProvider);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCommonFields() {
    return Column(
      children: [
        _buildTextField(
          controller: _emailController,
          label: 'Email Address',
          hint: 'your.email@example.com',
          icon: LucideIcons.mail,
          keyboardType: TextInputType.emailAddress,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your email';
            }
            if (!value.contains('@')) {
              return 'Please enter a valid email';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _phoneController,
          label: 'Phone Number',
          hint: '+60 12-345 6789',
          icon: LucideIcons.phone,
          keyboardType: TextInputType.phone,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your phone number';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        // NEW: NRIC Field
        _buildTextField(
          controller: _nricController,
          label: 'NRIC / MyKad Number (Optional)',
          hint: 'XXXXXX-XX-XXXX',
          icon: Iconsax.card,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9-]')),
            LengthLimitingTextInputFormatter(14),
          ],
          validator: (value) {
            if (value == null || value.isEmpty) {
              return null; // Optional field
            }

            final cleanValue = value.replaceAll('-', '');

            if (cleanValue.length != 12) {
              return 'NRIC must be 12 digits';
            }

            try {
              final month = int.parse(cleanValue.substring(2, 4));
              final day = int.parse(cleanValue.substring(4, 6));

              if (month < 1 || month > 12) {
                return 'Invalid month in NRIC';
              }

              if (day < 1 || day > 31) {
                return 'Invalid day in NRIC';
              }
            } catch (e) {
              return 'Invalid NRIC format';
            }

            return null;
          },
          onChanged: (value) {
            // Auto-format: YYMMDD-XX-XXXX
            final cleanValue = value.replaceAll('-', '');
            if (cleanValue.length >= 6 && !value.contains('-')) {
              String formatted = cleanValue.substring(0, 6);
              if (cleanValue.length > 6) {
                formatted += '-${cleanValue.substring(6, cleanValue.length > 8 ? 8 : cleanValue.length)}';
              }
              if (cleanValue.length > 8) {
                formatted += '-${cleanValue.substring(8)}';
              }
              _nricController.value = TextEditingValue(
                text: formatted,
                selection: TextSelection.collapsed(offset: formatted.length),
              );
            }
          },
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _passwordController,
          label: 'Password',
          hint: '••••••••',
          icon: LucideIcons.lock,
          obscureText: _obscurePassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword ? LucideIcons.eyeOff : LucideIcons.eye,
              size: 20,
              color: Colors.grey[600],
            ),
            onPressed: () {
              setState(() {
                _obscurePassword = !_obscurePassword;
              });
            },
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your password';
            }
            if (value.length < 6) {
              return 'Password must be at least 6 characters';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _confirmPasswordController,
          label: 'Confirm Password',
          hint: '••••••••',
          icon: LucideIcons.lock,
          obscureText: _obscureConfirmPassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscureConfirmPassword ? LucideIcons.eyeOff : LucideIcons.eye,
              size: 20,
              color: Colors.grey[600],
            ),
            onPressed: () {
              setState(() {
                _obscureConfirmPassword = !_obscureConfirmPassword;
              });
            },
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please confirm your password';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildPatientFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader('Personal Information', LucideIcons.user),
        const SizedBox(height: 20),

        _buildTextField(
          controller: _patientFullNameController,
          label: 'Full Name',
          hint: 'John Doe',
          icon: LucideIcons.user,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your name';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: _buildDropdownField(
                label: 'Gender',
                value: _patientGender,
                icon: LucideIcons.users,
                items: const ['male', 'female'],
                onChanged: (value) {
                  setState(() {
                    _patientGender = value!;
                  });
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildDropdownField(
                label: 'Race',
                value: _patientRace,
                icon: LucideIcons.globe,
                items: const ['malay', 'chinese', 'indian', 'asian', 'other'],
                onChanged: (value) {
                  setState(() {
                    _patientRace = value!;
                  });
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _buildDropdownField(
          label: 'Religion',
          value: _patientReligion,
          icon: LucideIcons.home,
          items: const ['islam', 'christianity', 'buddhism', 'hinduism', 'other'],
          onChanged: (value) {
            setState(() {
              _patientReligion = value!;
            });
          },
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _patientAddressController,
          label: 'Address',
          hint: 'Street address',
          icon: LucideIcons.mapPin,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your address';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: _buildTextField(
                controller: _patientCityController,
                label: 'City',
                hint: 'Kuala Lumpur',
                icon: LucideIcons.building,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'City is required';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTextField(
                controller: _patientStateController,
                label: 'State',
                hint: 'Selangor',
                icon: LucideIcons.map,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'State is required';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _patientPostcodeController,
          label: 'Postcode',
          hint: '50000',
          icon: LucideIcons.mailbox,
          keyboardType: TextInputType.number,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Postcode is required';
            }
            if (value.length < 5) {
              return 'Invalid postcode';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: _buildTextField(
                controller: _patientHeightController,
                label: 'Height (cm)',
                hint: '170',
                icon: LucideIcons.ruler,
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTextField(
                controller: _patientWeightController,
                label: 'Weight (kg)',
                hint: '70',
                icon: Iconsax.weight1,
                keyboardType: TextInputType.number,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _patientLocationController,
          label: 'Current Location',
          hint: 'e.g., Hospital Ward, Home',
          icon: LucideIcons.navigation,
        ),
      ],
    );
  }

  Widget _buildFamilyFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader('Family Member Information', LucideIcons.users),
        const SizedBox(height: 20),

        _buildTextField(
          controller: _familyFullNameController,
          label: 'Full Name',
          hint: 'Your full name',
          icon: LucideIcons.user,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your name';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: _buildDropdownField(
                label: 'Gender',
                value: _familyGender,
                icon: LucideIcons.users,
                items: const ['male', 'female'],
                onChanged: (value) {
                  setState(() {
                    _familyGender = value!;
                  });
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildDropdownField(
                label: 'Race',
                value: _familyRace,
                icon: LucideIcons.globe,
                items: const ['malay', 'chinese', 'indian', 'asian', 'other'],
                onChanged: (value) {
                  setState(() {
                    _familyRace = value!;
                  });
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _buildDropdownField(
          label: 'Religion',
          value: _familyReligion,
          icon: LucideIcons.home,
          items: const ['islam', 'christianity', 'buddhism', 'hinduism', 'other'],
          onChanged: (value) {
            setState(() {
              _familyReligion = value!;
            });
          },
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _familyAddressController,
          label: 'Address',
          hint: 'Street address',
          icon: LucideIcons.mapPin,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your address';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              flex: 2,
              child: _buildTextField(
                controller: _familyCityController,
                label: 'City',
                hint: 'City',
                icon: LucideIcons.building,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Required';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _buildTextField(
                controller: _familyStateController,
                label: 'State',
                hint: 'State',
                icon: LucideIcons.map,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Required';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTextField(
                controller: _familyPostcodeController,
                label: 'Postcode',
                hint: '12345',
                icon: LucideIcons.mailbox,
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Required';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _familyLocationController,
          label: 'Your Location',
          hint: 'Your current location',
          icon: LucideIcons.navigation,
        ),

        const SizedBox(height: 24),
        Divider(color: Colors.grey[200], thickness: 1),
        const SizedBox(height: 24),

        _buildSectionHeader('Link to Patient', LucideIcons.link),
        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.blue[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.blue[200]!),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.info, size: 20, color: Colors.blue[700]),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Enter the 6-digit code provided by your patient to link accounts',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.blue[900],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _familyPatientCodeController,
          label: 'Patient Link Code',
          hint: 'Enter 6-digit code',
          icon: LucideIcons.key,
          keyboardType: TextInputType.number,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter the link code';
            }
            if (value.length != 6) {
              return 'Code must be 6 digits';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _familyRelationshipController,
          label: 'Relationship to Patient',
          hint: 'e.g., Son, Daughter, Spouse',
          icon: LucideIcons.heart,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please specify your relationship';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildNurseFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader('Professional Information', LucideIcons.briefcase),
        const SizedBox(height: 20),

        _buildTextField(
          controller: _nurseFullNameController,
          label: 'Full Name',
          hint: 'Your full name',
          icon: LucideIcons.user,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your name';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: _buildDropdownField(
                label: 'Gender',
                value: _nurseGender,
                icon: LucideIcons.users,
                items: const ['male', 'female'],
                onChanged: (value) {
                  setState(() {
                    _nurseGender = value!;
                  });
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildDropdownField(
                label: 'Race',
                value: _nurseRace,
                icon: LucideIcons.globe,
                items: const ['malay', 'chinese', 'indian', 'asian', 'other'],
                onChanged: (value) {
                  setState(() {
                    _nurseRace = value!;
                  });
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _buildDropdownField(
          label: 'Religion',
          value: _nurseReligion,
          icon: LucideIcons.home,
          items: const ['islam', 'christianity', 'buddhism', 'hinduism', 'other'],
          onChanged: (value) {
            setState(() {
              _nurseReligion = value!;
            });
          },
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _nurseAddressController,
          label: 'Address',
          hint: 'Street address',
          icon: LucideIcons.mapPin,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your address';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              flex: 2,
              child: _buildTextField(
                controller: _nurseCityController,
                label: 'City',
                hint: 'City',
                icon: LucideIcons.building,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Required';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _buildTextField(
                controller: _nurseStateController,
                label: 'State',
                hint: 'State',
                icon: LucideIcons.map,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Required';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTextField(
                controller: _nursePostcodeController,
                label: 'Postcode',
                hint: '12345',
                icon: LucideIcons.mailbox,
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Required';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _buildTextField(
          controller: _nurseCertificateController,
          label: 'Nursing Certificate Number',
          hint: 'Your certificate number',
          icon: LucideIcons.award,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your certificate number';
            }
            return null;
          },
        ),

        const SizedBox(height: 20),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.orange[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.orange[200]!),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.shieldCheck, size: 20, color: Colors.orange[700]),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Your certificate will be verified by our admin team before activation',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.orange[900],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.grey[800],
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscureText = false,
    bool readOnly = false,
    Widget? suffixIcon,
    int maxLines = 1,
    VoidCallback? onTap,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          readOnly: readOnly,
          maxLines: maxLines,
          validator: validator,
          onTap: onTap,
          onChanged: onChanged,
          inputFormatters: inputFormatters,
          style: const TextStyle(fontSize: 15),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey[400]),
            prefixIcon: Icon(icon, size: 20, color: Colors.grey[600]),
            suffixIcon: suffixIcon,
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
              borderSide: const BorderSide(color: AppColors.primary, width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.emergency),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.emergency, width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String value,
    required IconData icon,
    required List<String> items,
    required void Function(String?) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: DropdownButtonFormField<String>(
            initialValue: value,
            isExpanded: true,
            isDense: true,
            items: items.map((item) {
              return DropdownMenuItem(
                value: item,
                child: Text(
                  item[0].toUpperCase() + item.substring(1),
                  style: const TextStyle(fontSize: 14),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              );
            }).toList(),
            onChanged: onChanged,
            icon: Icon(LucideIcons.chevronDown, size: 18, color: Colors.grey[600]),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, size: 18, color: Colors.grey[600]),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRegisterButton(AuthProvider authProvider) {
    return SizedBox(
      height: 56,
      child: ElevatedButton(
        onPressed: authProvider.isLoading ? null : _handleRegistration,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.grey[300],
          elevation: 0,
          shadowColor: AppColors.primary.withOpacity(0.3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: authProvider.isLoading
            ? const SizedBox(
          height: 24,
          width: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        )
            : Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Create Account',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(width: 8),
            Icon(_getUserTypeIcon(), size: 20),
          ],
        ),
      ),
    );
  }

  IconData _getUserTypeIcon() {
    switch (_selectedUserType) {
      case 'patient':
        return LucideIcons.user;
      case 'family':
        return LucideIcons.users;
      case 'nurse':
        return LucideIcons.stethoscope;
      default:
        return LucideIcons.userPlus;
    }
  }

  Widget _buildTerms() {
    return Text(
      'By creating an account, you agree to our Terms of Service and Privacy Policy',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 12,
        color: Colors.grey[600],
        height: 1.4,
      ),
    );
  }

  Widget _buildLoginLink() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Already have an account? ',
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 15,
          ),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          ),
          child: const Text(
            'Sign In',
            style: TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }
}