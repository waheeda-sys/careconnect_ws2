import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';

class ProfileService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;

  // ==================== FETCH PROFILE DATA ====================

  /// Get user profile data based on role
  Future<Map<String, dynamic>?> getUserProfile(String role) async {
    try {
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      // First get the user document to confirm role
      final userDoc = await _firestore.collection('users').doc(currentUserId).get();

      if (!userDoc.exists) {
        throw Exception('User document not found');
      }

      final userData = userDoc.data()!;

      // Get role-specific data
      String collection;
      switch (role.toLowerCase()) {
        case 'patient':
        case 'patient':
          collection = 'patients';
          break;
        case 'family':
          collection = 'familyMembers';
          break;
        case 'nurse':
          collection = 'nurses';
          break;
        default:
          throw Exception('Invalid user role: $role');
      }

      final roleDoc = await _firestore.collection(collection).doc(currentUserId).get();

      if (!roleDoc.exists) {
        throw Exception('Profile data not found');
      }

      // Merge user data with role-specific data
      final profileData = {
        ...userData,
        ...roleDoc.data()!,
        'uid': currentUserId,
      };

      return profileData;
    } catch (e) {
      print('Error fetching user profile: $e');
      rethrow;
    }
  }

  /// Stream user profile for real-time updates
  Stream<Map<String, dynamic>?> streamUserProfile(String role) {
    if (currentUserId == null) {
      return Stream.value(null);
    }

    String collection;
    switch (role.toLowerCase()) {
      case 'patient':
      case 'patient':
        collection = 'patients';
        break;
      case 'family':
        collection = 'familyMembers';
        break;
      case 'nurse':
        collection = 'nurses';
        break;
      default:
        return Stream.value(null);
    }

    return _firestore
        .collection(collection)
        .doc(currentUserId)
        .snapshots()
        .map((doc) {
      if (!doc.exists) return null;
      return {
        ...doc.data()!,
        'uid': currentUserId,
      };
    });
  }

  // ==================== UPDATE PROFILE DATA ====================

  /// Update patient profile
  Future<bool> updatePatientProfile(Map<String, dynamic> data) async {
    try {
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      // Update patients collection
      await _firestore.collection('patients').doc(currentUserId).update({
        'fullName': data['fullName'],
        'phone': data['phone'],
        'nric':data['nric'],
        'gender': data['gender'],
        'race': data['race'],
        'religion': data['religion'],
        'address': data['address'],
        'city': data['city'],
        'state': data['state'],
        'postcode': data['postcode'],
        'height': data['height'],
        'weight': data['weight'],
        'location': data['location'],
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Also update name in users collection
      await _firestore.collection('users').doc(currentUserId).update({
        'name': data['fullName'],
        'phone': data['phone'],
        'nric':data['nric'],
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      print('Error updating patient profile: $e');
      rethrow;
    }
  }

  /// Update family member profile
  Future<bool> updateFamilyProfile(Map<String, dynamic> data) async {
    try {
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      // Update familyMembers collection
      await _firestore.collection('familyMembers').doc(currentUserId).update({
        'fullName': data['fullName'],
        'phone': data['phone'],
        'nric':data['nric'],
        'gender': data['gender'],
        'race': data['race'],
        'religion': data['religion'],
        'address': data['address'],
        'city': data['city'],
        'state': data['state'],
        'postcode': data['postcode'],
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Also update name in users collection
      await _firestore.collection('users').doc(currentUserId).update({
        'name': data['fullName'],
        'phone': data['phone'],
        'nric':data['nric'],
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      print('Error updating family profile: $e');
      rethrow;
    }
  }

  /// Update nurse profile
  Future<bool> updateNurseProfile(Map<String, dynamic> data) async {
    try {
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      // Update nurses collection
      await _firestore.collection('nurses').doc(currentUserId).update({
        'fullName': data['fullName'],
        'phone': data['phone'],
        'nric':data['nric'],
        'gender': data['gender'],
        'race': data['race'],
        'religion': data['religion'],
        'address': data['address'],
        'city': data['city'],
        'state': data['state'],
        'postcode': data['postcode'],
        'certificateNumber': data['certificateNumber'],
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Also update name in users collection
      await _firestore.collection('users').doc(currentUserId).update({
        'name': data['fullName'],
        'phone': data['phone'],
        'nric':data['nric'],
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      print('Error updating nurse profile: $e');
      rethrow;
    }
  }

  // ==================== PROFILE PICTURE ====================

  /// Upload profile picture
  Future<String?> uploadProfilePicture(File imageFile) async {
    try {
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      // Create a reference to the profile picture location
      final ref = _storage.ref().child('profile_pictures/$currentUserId.jpg');

      // Upload the file
      final uploadTask = ref.putFile(imageFile);

      // Wait for upload to complete
      final snapshot = await uploadTask;

      // Get download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();

      // Update user document with profile picture URL
      await _firestore.collection('users').doc(currentUserId).update({
        'profilePictureUrl': downloadUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return downloadUrl;
    } catch (e) {
      print('Error uploading profile picture: $e');
      rethrow;
    }
  }

  /// Delete profile picture
  Future<bool> deleteProfilePicture() async {
    try {
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      // Delete from storage
      final ref = _storage.ref().child('profile_pictures/$currentUserId.jpg');
      await ref.delete();

      // Update user document
      await _firestore.collection('users').doc(currentUserId).update({
        'profilePictureUrl': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      print('Error deleting profile picture: $e');
      rethrow;
    }
  }

  // ==================== PASSWORD MANAGEMENT ====================

  /// Update password
  Future<bool> updatePassword(String currentPassword, String newPassword) async {
    try {
      final user = _auth.currentUser;
      if (user == null || user.email == null) {
        throw Exception('User not authenticated');
      }

      // Re-authenticate user
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );

      await user.reauthenticateWithCredential(credential);

      // Update password
      await user.updatePassword(newPassword);

      return true;
    } catch (e) {
      print('Error updating password: $e');
      rethrow;
    }
  }

  // ==================== ACCOUNT MANAGEMENT ====================

  /// Delete user account
  Future<bool> deleteAccount(String password) async {
    try {
      final user = _auth.currentUser;
      if (user == null || user.email == null) {
        throw Exception('User not authenticated');
      }

      // Re-authenticate user
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );

      await user.reauthenticateWithCredential(credential);

      // Delete user data from Firestore
      // Note: You should implement proper cleanup based on your data model
      await _firestore.collection('users').doc(currentUserId).delete();

      // Delete auth account
      await user.delete();

      return true;
    } catch (e) {
      print('Error deleting account: $e');
      rethrow;
    }
  }

  // ==================== ADDITIONAL INFO ====================

  /// Get linked family members count (for patients)
  Future<int> getLinkedFamilyMembersCount() async {
    try {
      if (currentUserId == null) return 0;

      final doc = await _firestore.collection('patients').doc(currentUserId).get();

      if (!doc.exists) return 0;

      final data = doc.data();
      final familyMembers = data?['familyMembers'] as List<dynamic>?;

      return familyMembers?.length ?? 0;
    } catch (e) {
      print('Error getting family members count: $e');
      return 0;
    }
  }

  /// Get linked patients count (for family members)
  Future<int> getLinkedPatientsCount() async {
    try {
      if (currentUserId == null) return 0;

      final doc = await _firestore.collection('familyMembers').doc(currentUserId).get();

      if (!doc.exists) return 0;

      final data = doc.data();
      final linkedPatients = data?['linkedPatients'] as List<dynamic>?;

      return linkedPatients?.length ?? 0;
    } catch (e) {
      print('Error getting linked patients count: $e');
      return 0;
    }
  }

  /// Get assigned patients count (for nurses)
  Future<int> getAssignedPatientsCount() async {
    try {
      if (currentUserId == null) return 0;

      final doc = await _firestore.collection('nurses').doc(currentUserId).get();

      if (!doc.exists) return 0;

      final data = doc.data();
      final assignedPatients = data?['assignedPatients'] as List<dynamic>?;

      return assignedPatients?.length ?? 0;
    } catch (e) {
      print('Error getting assigned patients count: $e');
      return 0;
    }
  }
}