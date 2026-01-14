import 'package:flutter/foundation.dart';
import 'package:careconnect/data/services/profile_service.dart';
import 'dart:io';

class ProfileProvider with ChangeNotifier {
  final ProfileService _profileService = ProfileService();

  // State variables
  Map<String, dynamic>? _profileData;
  bool _isLoading = false;
  String? _errorMessage;
  bool _isUpdating = false;

  // Getters
  Map<String, dynamic>? get profileData => _profileData;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isUpdating => _isUpdating;

  // Clear error
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // ==================== LOAD PROFILE ====================

  /// Load user profile data
  Future<void> loadProfile(String role) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final data = await _profileService.getUserProfile(role);
      _profileData = data;
      _errorMessage = null;
    } catch (e) {
      _errorMessage = e.toString();
      _profileData = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Refresh profile data
  Future<void> refreshProfile(String role) async {
    try {
      final data = await _profileService.getUserProfile(role);
      _profileData = data;
      _errorMessage = null;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  // ==================== UPDATE PROFILE ====================

  /// Update patient profile
  Future<bool> updatePatientProfile(Map<String, dynamic> data) async {
    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Validate data
      final validationError = _validatePatientData(data);
      if (validationError != null) {
        _errorMessage = validationError;
        _isUpdating = false;
        notifyListeners();
        return false;
      }

      final success = await _profileService.updatePatientProfile(data);

      if (success) {
        // Refresh profile data
        await refreshProfile('patient');
        _errorMessage = null;
      }

      return success;
    } catch (e) {
      _errorMessage = _formatErrorMessage(e.toString());
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Update family member profile
  Future<bool> updateFamilyProfile(Map<String, dynamic> data) async {
    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Validate data
      final validationError = _validateFamilyData(data);
      if (validationError != null) {
        _errorMessage = validationError;
        _isUpdating = false;
        notifyListeners();
        return false;
      }

      final success = await _profileService.updateFamilyProfile(data);

      if (success) {
        // Refresh profile data
        await refreshProfile('family');
        _errorMessage = null;
      }

      return success;
    } catch (e) {
      _errorMessage = _formatErrorMessage(e.toString());
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Update nurse profile
  Future<bool> updateNurseProfile(Map<String, dynamic> data) async {
    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Validate data
      final validationError = _validateNurseData(data);
      if (validationError != null) {
        _errorMessage = validationError;
        _isUpdating = false;
        notifyListeners();
        return false;
      }

      final success = await _profileService.updateNurseProfile(data);

      if (success) {
        // Refresh profile data
        await refreshProfile('nurse');
        _errorMessage = null;
      }

      return success;
    } catch (e) {
      _errorMessage = _formatErrorMessage(e.toString());
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  // ==================== PROFILE PICTURE ====================

  /// Upload profile picture
  Future<String?> uploadProfilePicture(File imageFile) async {
    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final url = await _profileService.uploadProfilePicture(imageFile);

      if (url != null && _profileData != null) {
        // Update local profile data
        _profileData!['profilePictureUrl'] = url;
      }

      return url;
    } catch (e) {
      _errorMessage = _formatErrorMessage(e.toString());
      return null;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Delete profile picture
  Future<bool> deleteProfilePicture() async {
    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final success = await _profileService.deleteProfilePicture();

      if (success && _profileData != null) {
        // Update local profile data
        _profileData!.remove('profilePictureUrl');
      }

      return success;
    } catch (e) {
      _errorMessage = _formatErrorMessage(e.toString());
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  // ==================== PASSWORD ====================

  /// Update password
  Future<bool> updatePassword(String currentPassword, String newPassword) async {
    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Validate passwords
      if (currentPassword.isEmpty || newPassword.isEmpty) {
        _errorMessage = 'Passwords cannot be empty';
        _isUpdating = false;
        notifyListeners();
        return false;
      }

      if (newPassword.length < 6) {
        _errorMessage = 'New password must be at least 6 characters';
        _isUpdating = false;
        notifyListeners();
        return false;
      }

      final success = await _profileService.updatePassword(currentPassword, newPassword);

      if (!success) {
        _errorMessage = 'Failed to update password';
      }

      return success;
    } catch (e) {
      _errorMessage = _formatErrorMessage(e.toString());
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  // ==================== ACCOUNT DELETION ====================

  /// Delete account
  Future<bool> deleteAccount(String password) async {
    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (password.isEmpty) {
        _errorMessage = 'Password is required';
        _isUpdating = false;
        notifyListeners();
        return false;
      }

      final success = await _profileService.deleteAccount(password);

      if (success) {
        _profileData = null;
      }

      return success;
    } catch (e) {
      _errorMessage = _formatErrorMessage(e.toString());
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  // ==================== VALIDATION ====================

  /// Validate patient data
  String? _validatePatientData(Map<String, dynamic> data) {
    if (data['fullName'] == null || data['fullName'].toString().trim().isEmpty) {
      return 'Full name is required';
    }

    if (data['phoneNumber'] == null || data['phone'].toString().trim().isEmpty) {
      return 'Phone number is required';
    }

    if (data['address'] == null || data['address'].toString().trim().isEmpty) {
      return 'Address is required';
    }

    if (data['city'] == null || data['city'].toString().trim().isEmpty) {
      return 'City is required';
    }

    if (data['state'] == null || data['state'].toString().trim().isEmpty) {
      return 'State is required';
    }

    if (data['postcode'] == null || data['postcode'].toString().trim().isEmpty) {
      return 'Postcode is required';
    }

    return null;
  }

  /// Validate family data
  String? _validateFamilyData(Map<String, dynamic> data) {
    if (data['fullName'] == null || data['fullName'].toString().trim().isEmpty) {
      return 'Full name is required';
    }

    if (data['phoneNumber'] == null || data['phone'].toString().trim().isEmpty) {
      return 'Phone number is required';
    }

    if (data['address'] == null || data['address'].toString().trim().isEmpty) {
      return 'Address is required';
    }

    if (data['city'] == null || data['city'].toString().trim().isEmpty) {
      return 'City is required';
    }

    if (data['state'] == null || data['state'].toString().trim().isEmpty) {
      return 'State is required';
    }

    if (data['postcode'] == null || data['postcode'].toString().trim().isEmpty) {
      return 'Postcode is required';
    }

    return null;
  }

  /// Validate nurse data
  String? _validateNurseData(Map<String, dynamic> data) {
    if (data['fullName'] == null || data['fullName'].toString().trim().isEmpty) {
      return 'Full name is required';
    }

    if (data['phoneNumber'] == null || data['phone'].toString().trim().isEmpty) {
      return 'Phone number is required';
    }

    if (data['address'] == null || data['address'].toString().trim().isEmpty) {
      return 'Address is required';
    }

    if (data['city'] == null || data['city'].toString().trim().isEmpty) {
      return 'City is required';
    }

    if (data['state'] == null || data['state'].toString().trim().isEmpty) {
      return 'State is required';
    }

    if (data['postcode'] == null || data['postcode'].toString().trim().isEmpty) {
      return 'Postcode is required';
    }

    if (data['certificateNumber'] == null || data['certificateNumber'].toString().trim().isEmpty) {
      return 'Certificate number is required';
    }

    return null;
  }

  /// Format error message
  String _formatErrorMessage(String error) {
    // Remove common Firebase error prefixes
    error = error.replaceAll('Exception:', '').trim();
    error = error.replaceAll('[firebase_auth/', '').trim();

    // Handle common errors
    if (error.contains('wrong-password')) {
      return 'Incorrect password';
    }
    if (error.contains('user-not-found')) {
      return 'User not found';
    }
    if (error.contains('network')) {
      return 'Network error. Please check your connection';
    }
    if (error.contains('permission-denied')) {
      return 'Permission denied. Please try again';
    }

    return error;
  }

  // ==================== ADDITIONAL INFO ====================

  /// Get linked family members count
  Future<int> getLinkedFamilyMembersCount() async {
    return await _profileService.getLinkedFamilyMembersCount();
  }

  /// Get linked patients count
  Future<int> getLinkedPatientsCount() async {
    return await _profileService.getLinkedPatientsCount();
  }

  /// Get assigned patients count
  Future<int> getAssignedPatientsCount() async {
    return await _profileService.getAssignedPatientsCount();
  }
}