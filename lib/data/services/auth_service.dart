import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:careconnect/data/models/auth_models.dart';
import 'dart:math';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Collection references
  final CollectionReference _usersCollection =
  FirebaseFirestore.instance.collection('users');
  final CollectionReference _seniorsCollection =
  FirebaseFirestore.instance.collection('seniors');
  final CollectionReference _resetCodesCollection =
  FirebaseFirestore.instance.collection('reset_codes');

  // ==================== REGISTRATION ====================

  Future<UserCredential?> registerUser(Map<String, dynamic> userData) async {
    try {
      // 1. Create Firebase Auth user
      final UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: userData['email'],
        password: userData['password'],
      );

      final User? user = userCredential.user;
      if (user == null) throw Exception('User creation failed');

      // 2. Create user document in Firestore
      final UserModel userModel = UserModel(
        uid: user.uid,
        email: userData['email'],
        name: userData['name'],
        phone: userData['phone'],
        role: userData['role'],
        createdAt: DateTime.now(),
        isActive: true,
        metadata: {
          'emailVerified': user.emailVerified,
          'lastLoginAt': DateTime.now().toIso8601String(),
        },
      );

      await _usersCollection.doc(user.uid).set(userModel.toFirestore());

      // 3. If family member is registering a patient, create patient profile
      if (userData['role'] == 'family' && userData['seniorData'] != null) {
        await _createSeniorProfile(user.uid, userData['seniorData']);
      }

      // 4. Send email verification
      await user.sendEmailVerification();

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw Exception('Registration failed: ${e.toString()}');
    }
  }

  Future<void> _createSeniorProfile(
      String familyMemberId,
      Map<String, dynamic> seniorData,
      ) async {
    try {
      final String seniorId = _firestore.collection('seniors').doc().id;

      final SeniorProfile seniorProfile = SeniorProfile(
        id: seniorId,
        familyMemberId: familyMemberId,
        name: seniorData['name'],
        dateOfBirth: seniorData['dateOfBirth'],
        medicalConditions: seniorData['medicalConditions'],
        createdAt: DateTime.now(),
      );

      await _seniorsCollection.doc(seniorId).set(seniorProfile.toFirestore());

      // Update family member's document with patient reference
      await _usersCollection.doc(familyMemberId).update({
        'seniorIds': FieldValue.arrayUnion([seniorId]),
      });
    } catch (e) {
      print('Error creating patient profile: $e');
      // Don't throw error here to not block registration
    }
  }

  // ==================== PASSWORD RESET ====================

  Future<bool> sendPasswordResetCode(
      String emailOrPhone,
      VerificationMethod method,
      ) async {
    try {
      // Generate 6-digit code
      final String code = _generateResetCode();
      final DateTime expiryTime = DateTime.now().add(const Duration(minutes: 3));

      if (method == VerificationMethod.email) {
        // For email, use Firebase's built-in password reset
        await _auth.sendPasswordResetEmail(email: emailOrPhone);

        // Store code in Firestore for verification
        await _storeResetCode(emailOrPhone, code, expiryTime, method);

        return true;
      } else {
        // For phone, you'll need to implement SMS service
        // Store code in Firestore
        await _storeResetCode(emailOrPhone, code, expiryTime, method);

        // Send SMS using your SMS service (Twilio, Firebase Phone Auth, etc.)
        await _sendSMS(emailOrPhone, code);

        return true;
      }
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw Exception('Failed to send reset code: ${e.toString()}');
    }
  }

  Future<void> _storeResetCode(
      String identifier,
      String code,
      DateTime expiryTime,
      VerificationMethod method,
      ) async {
    await _resetCodesCollection.doc(identifier).set({
      'code': code,
      'identifier': identifier,
      'method': method.toString().split('.').last,
      'expiryTime': Timestamp.fromDate(expiryTime),
      'createdAt': FieldValue.serverTimestamp(),
      'verified': false,
      'attempts': 0,
    });
  }

  String _generateResetCode() {
    final Random random = Random();
    return List.generate(6, (_) => random.nextInt(10)).join();
  }

  Future<void> _sendSMS(String phoneNumber, String code) async {
    // TODO: Implement SMS sending using your preferred service
    // Example services: Twilio, AWS SNS, Firebase Phone Auth

    // For now, just print (replace with actual SMS implementation)
    print('SMS Code for $phoneNumber: $code');

    // Example Twilio implementation:
    // final twilioService = TwilioService();
    // await twilioService.sendSMS(
    //   to: phoneNumber,
    //   message: 'Your CareConnect verification code is: $code. Valid for 3 minutes.',
    // );
  }

  Future<bool> verifyResetCode(
      String emailOrPhone,
      String code,
      VerificationMethod method,
      ) async {
    try {
      final DocumentSnapshot doc = await _resetCodesCollection.doc(emailOrPhone).get();

      if (!doc.exists) {
        throw Exception('No reset code found. Please request a new one.');
      }

      final data = doc.data() as Map<String, dynamic>;
      final storedCode = data['code'] as String;
      final expiryTime = (data['expiryTime'] as Timestamp).toDate();
      final verified = data['verified'] as bool;
      final attempts = data['attempts'] as int;

      // Check if already verified
      if (verified) {
        throw Exception('This code has already been used.');
      }

      // Check attempts limit
      if (attempts >= 5) {
        await _resetCodesCollection.doc(emailOrPhone).delete();
        throw Exception('Too many attempts. Please request a new code.');
      }

      // Check if expired
      if (DateTime.now().isAfter(expiryTime)) {
        await _resetCodesCollection.doc(emailOrPhone).delete();
        throw Exception('Code has expired. Please request a new one.');
      }

      // Verify code
      if (storedCode != code) {
        // Increment attempts
        await _resetCodesCollection.doc(emailOrPhone).update({
          'attempts': FieldValue.increment(1),
        });
        throw Exception('Invalid code. Please try again.');
      }

      // Mark as verified
      await _resetCodesCollection.doc(emailOrPhone).update({
        'verified': true,
        'verifiedAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  Future<bool> resetPassword(
      String emailOrPhone,
      String code,
      String newPassword,
      VerificationMethod method,
      ) async {
    try {
      // Verify the code one more time
      final DocumentSnapshot doc = await _resetCodesCollection.doc(emailOrPhone).get();

      if (!doc.exists) {
        throw Exception('Reset session not found. Please start over.');
      }

      final data = doc.data() as Map<String, dynamic>;
      final verified = data['verified'] as bool;
      final expiryTime = (data['expiryTime'] as Timestamp).toDate();

      if (!verified) {
        throw Exception('Code not verified. Please verify the code first.');
      }

      if (DateTime.now().isAfter(expiryTime)) {
        await _resetCodesCollection.doc(emailOrPhone).delete();
        throw Exception('Session expired. Please start over.');
      }

      // For email method, use Firebase Auth to update password
      if (method == VerificationMethod.email) {
        final User? user = _auth.currentUser;
        if (user != null) {
          await user.updatePassword(newPassword);
        } else {
          // If user is not logged in, they need to use the password reset link
          throw Exception('Please use the password reset link sent to your email.');
        }
      } else {
        // For phone method, find user by phone and update password
        final QuerySnapshot userQuery = await _usersCollection
            .where('phone', isEqualTo: emailOrPhone)
            .limit(1)
            .get();

        if (userQuery.docs.isEmpty) {
          throw Exception('No user found with this phone number.');
        }

        final String email = userQuery.docs.first.get('email');

        // Sign in with temporary token or implement phone auth
        // This part depends on your phone authentication implementation
      }

      // Delete the reset code document
      await _resetCodesCollection.doc(emailOrPhone).delete();

      return true;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw Exception('Failed to reset password: ${e.toString()}');
    }
  }

  // ==================== HELPER METHODS ====================

  Future<UserModel?> getUserData(String uid) async {
    try {
      print('🔵 Fetching user document for UID: $uid');

      final DocumentSnapshot doc = await _usersCollection.doc(uid).get();

      print('🔵 Document exists: ${doc.exists}');
      print('🔵 Document data: ${doc.data()}');

      if (doc.exists) {
        print('🟢 Parsing UserModel from document...');

        final userData = UserModel.fromJson(doc.data() as Map<String, dynamic>);

        print('🟢 UserModel parsed successfully!');
        print('🟢 Name: ${userData.name}');
        print('🟢 Email: ${userData.email}');
        print('🟢 Role: ${userData.role}');

        return userData;
      }

      print('🔴 Document does not exist in Firestore!');
      return null;

    } catch (e, stackTrace) {
      print('🔴 Error getting user data: $e');
      print('🔴 Stack trace: $stackTrace');
      return null;
    }
  }

  Future<List<SeniorProfile>> getUserSeniors(String familyMemberId) async {
    try {
      final QuerySnapshot snapshot = await _seniorsCollection
          .where('familyMemberId', isEqualTo: familyMemberId)
          .get();

      return snapshot.docs
          .map((doc) => SeniorProfile.fromJson(doc.data() as Map<String, dynamic>))
          .toList();
    } catch (e) {
      print('Error getting seniors: $e');
      return [];
    }
  }

  Future<void> updateUserProfile(String uid, Map<String, dynamic> updates) async {
    try {
      await _usersCollection.doc(uid).update({
        ...updates,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to update profile: ${e.toString()}');
    }
  }

  Future<void> cleanupExpiredResetCodes() async {
    try {
      final QuerySnapshot expiredCodes = await _resetCodesCollection
          .where('expiryTime', isLessThan: Timestamp.now())
          .get();

      final WriteBatch batch = _firestore.batch();
      for (var doc in expiredCodes.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    } catch (e) {
      print('Error cleaning up expired codes: $e');
    }
  }

  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'weak-password':
        return 'The password is too weak.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'invalid-email':
        return 'The email address is invalid.';
      case 'operation-not-allowed':
        return 'This operation is not allowed.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
        return 'Incorrect password.';
      default:
        return 'An error occurred: ${e.message}';
    }
  }

  // Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Get current user
  User? getCurrentUser() {
    return _auth.currentUser;
  }

  // Check if user is authenticated
  bool isAuthenticated() {
    return _auth.currentUser != null;
  }

}