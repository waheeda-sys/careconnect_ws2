import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:careconnect/data/services/auth_service.dart';
import 'package:careconnect/data/models/auth_models.dart';
import 'package:careconnect/data/services/link_code_service.dart';

class AuthProvider with ChangeNotifier {
  final AuthService _authService = AuthService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LinkCodeService _linkCodeService = LinkCodeService();

  bool _isLoading = false;
  String? _errorMessage;
  UserModel? _currentUser;
  User? _firebaseUser;
  bool _hasCheckedAuth = false;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UserModel? get currentUser => _currentUser;
  User? get firebaseUser => _firebaseUser;
  bool get isAuthenticated => _firebaseUser != null;
  bool get hasCheckedAuth => _hasCheckedAuth;

  AuthProvider() {
    _auth.authStateChanges().listen((User? user) {
      _firebaseUser = user;
      if (user != null) {
        print('🔵 Auth state changed: User logged in (${user.email})');
        loadCurrentUser();
      } else {
        print('🔵 Auth state changed: User logged out');
        _currentUser = null;
        notifyListeners();
      }
    });
  }

  Future<void> checkCurrentUser() async {
    print('🔵 Checking for current user...');
    _hasCheckedAuth = true;

    final user = _auth.currentUser;
    if (user != null) {
      print('🟢 Found current user: ${user.email}');
      _firebaseUser = user;
      await loadCurrentUser();
    } else {
      print('🔴 No current user found');
      _currentUser = null;
      notifyListeners();
    }
  }

  // ==================== REGISTRATION ====================

  Future<bool> register(Map<String, dynamic> userData) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      // 1. Create Firebase Auth user
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: userData['email'],
        password: userData['password'],
      );

      final userId = userCredential.user!.uid;
      userData['userId'] = userId;

      // 2. Handle role-specific logic
      if (userData['role'] == 'patient') {
        // Generate link code for patient
        final linkCode = await _linkCodeService.generateUniqueLinkCode();
        userData['linkCode'] = linkCode;
        userData['linkCodeExpiry'] = DateTime.now()
            .add(const Duration(hours: 24))
            .toIso8601String();

        // Store link code in separate collection
        await _linkCodeService.storeLinkCode(
          code: linkCode,
          seniorId: userId,
          expiryHours: 24,
        );

        // Create patient document
        await _createPatientDocument(userId, userData);

      } else if (userData['role'] == 'family') {
        // Verify and link to patient
        if (userData['patientLinkCode'] != null) {
          try {
            final patientId = await _linkCodeService.verifyLinkCode(
              userData['patientLinkCode'],
            );

            if (patientId == null) {
              _errorMessage = 'Invalid link code. Please check and try again.';
              await userCredential.user!.delete();
              _isLoading = false;
              notifyListeners();
              return false;
            }

            // Create family member document
            await _createFamilyDocument(userId, userData);

            // Create link request using new linkUserToPatient method
            await _linkCodeService.linkUserToPatient(
              patientId: patientId,
              userId: userId,
              code: userData['patientLinkCode'],
              relationship: userData['relationshipType'],
            );

          } catch (e) {
            _errorMessage = e.toString();
            await userCredential.user!.delete();
            _isLoading = false;
            notifyListeners();
            return false;
          }
        } else {
          // Family member without patient link
          await _createFamilyDocument(userId, userData);
        }

      } else if (userData['role'] == 'nurse') {
        // Create nurse document
        await _createNurseDocument(userId, userData);
      }

      // 3. Create user document (common for all roles)
      userData.remove('password'); // Don't store password
      userData.remove('patientLinkCode'); // Don't store the code itself
      await _firestore.collection('users').doc(userId).set(userData);

      // 4. Load the newly created user data
      _firebaseUser = userCredential.user;
      await loadCurrentUser();

      _isLoading = false;
      notifyListeners();
      return true;

    } on FirebaseAuthException catch (e) {
      _isLoading = false;

      switch (e.code) {
        case 'email-already-in-use':
          _errorMessage = 'This email is already registered';
          break;
        case 'weak-password':
          _errorMessage = 'Password is too weak';
          break;
        case 'invalid-email':
          _errorMessage = 'Invalid email address';
          break;
        default:
          _errorMessage = 'Registration failed: ${e.message}';
      }

      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  // ==================== DOCUMENT CREATION METHODS ====================

  Future<void> _createPatientDocument(String userId, Map<String, dynamic> data) async {
    final patientData = {
      'patientId': userId,
      'userProfilePic': data['userProfilePic'],
      'fullName': data['fullName'],
      'gender': data['gender'],
      'race': data['race'],
      'religion': data['religion'],
      'address': data['address'],
      'state': data['state'],
      'city': data['city'],
      'postcode': data['postcode'],
      'height': data['height'],
      'weight': data['weight'],
      'phoneNumber': data['phoneNumber'],
      'familyPicture': data['familyPicture'],
      'location': data['location'],
      'linkCode': data['linkCode'],
      'linkCodeExpiry': data['linkCodeExpiry'],
      'assignedNurses': [], // NEW: For nurse assignments
      'familyMembers': [],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _firestore.collection('patients').doc(userId).set(patientData);
  }

  Future<void> _createFamilyDocument(String userId, Map<String, dynamic> data) async {
    final familyData = {
      'familyId': userId,
      'userProfilePic': data['userProfilePic'],
      'fullName': data['fullName'],
      'email': data['email'], // NEW: Added email field
      'gender': data['gender'],
      'race': data['race'],
      'religion': data['religion'],
      'address': data['address'],
      'state': data['state'],
      'city': data['city'],
      'postcode': data['postcode'],
      'phoneNumber': data['phoneNumber'],
      'location': data['location'],
      'linkedPatients': [], // Will be populated after patient approval
      'notificationPreferences': data['notificationPreferences'],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _firestore.collection('familyMembers').doc(userId).set(familyData);
  }

  Future<void> _createNurseDocument(String userId, Map<String, dynamic> data) async {
    final nurseData = {
      'nurseId': userId,
      'userProfilePic': data['userProfilePic'],
      'fullName': data['fullName'],
      'email': data['email'], // NEW: Added email field
      'gender': data['gender'],
      'race': data['race'],
      'religion': data['religion'],
      'address': data['address'],
      'state': data['state'],
      'city': data['city'],
      'postcode': data['postcode'],
      'phoneNumber': data['phoneNumber'],
      'certificate': data['certificate'],
      'assignedPatients': [],
      'linkedPatients': [], // NEW: For patient assignments
      'currentCaseload': 0,
      'maxCaseload': 10,
      'rating': 0.0,
      'totalReviews': 0,
      'isVerified': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _firestore.collection('nurses').doc(userId).set(nurseData);
  }

  // ==================== LINK CODE MANAGEMENT ====================

  Future<String?> getMyLinkCode() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;

      // Check if user is a patient
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      if (userDoc.data()?['role'] != 'patient') {
        return null; // Only patients have link codes
      }

      // Get link code
      String? code = await _linkCodeService.getSeniorLinkCode(user.uid);

      // If no code exists, generate one
      if (code == null) {
        code = await _linkCodeService.generateUniqueLinkCode();
        await _linkCodeService.storeLinkCode(
          code: code,
          seniorId: user.uid,
          expiryHours: 24,
        );
      }

      return code;
    } catch (e) {
      print('Error getting link code: $e');
      return null;
    }
  }

  Future<String?> regenerateLinkCode() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;

      _isLoading = true;
      notifyListeners();

      final newCode = await _linkCodeService.regenerateLinkCode(user.uid);

      // Update patient document with new code
      await _firestore.collection('patients').doc(user.uid).update({
        'linkCode': newCode,
        'linkCodeExpiry': DateTime.now().add(const Duration(hours: 24)).toIso8601String(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      _isLoading = false;
      notifyListeners();

      return newCode;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Failed to regenerate code';
      notifyListeners();
      return null;
    }
  }

  // ==================== LINK REQUESTS (FAMILY + NURSES) ====================

  /// Get pending link requests for current user (patient)
  /// This now includes BOTH family and nurse requests
  Stream<List<Map<String, dynamic>>> getPendingLinkRequests() {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value([]);
    }

    // Use the new patientLinks collection instead of patientFamily
    return _linkCodeService.getPendingRequestsStream(user.uid);
  }

  /// Approve a link request (works for both family and nurses)
  Future<bool> approveLinkRequest(String requestId) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      // Use LinkCodeService to handle approval
      await _linkCodeService.approveLinkRequest(requestId);

      // Reload current user data
      if (_firebaseUser != null) {
        _currentUser = await _authService.getUserData(_firebaseUser!.uid);
      }

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Failed to approve request: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  /// Reject a link request (works for both family and nurses)
  Future<bool> rejectLinkRequest(String requestId, {String reason = 'Request declined'}) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      // Use LinkCodeService to handle rejection
      await _linkCodeService.rejectLinkRequest(requestId, reason);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Failed to reject request: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  // ==================== GET LINKED USERS ====================

  /// Get linked patients for a family member or nurse
  Future<List<Map<String, dynamic>>> getLinkedPatients() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return [];

      // Use LinkCodeService to get approved patients
      return await _linkCodeService.getApprovedPatients(user.uid);
    } catch (e) {
      print('Error getting linked patients: $e');
      return [];
    }
  }

  /// Get all linked family members for a patient
  Future<List<Map<String, dynamic>>> getLinkedFamilyMembers() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return [];

      // Get only family members (not nurses)
      return await _linkCodeService.getApprovedLinkedUsers(
        user.uid,
        userType: 'family',
      );
    } catch (e) {
      print('Error getting linked family members: $e');
      return [];
    }
  }

  /// Get all assigned nurses for a patient
  Future<List<Map<String, dynamic>>> getAssignedNurses() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return [];

      // Get only nurses (not family)
      return await _linkCodeService.getApprovedLinkedUsers(
        user.uid,
        userType: 'nurse',
      );
    } catch (e) {
      print('Error getting assigned nurses: $e');
      return [];
    }
  }

  /// Get all linked users (both family and nurses) for a patient
  Future<List<Map<String, dynamic>>> getAllLinkedUsers() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return [];

      // Get all linked users (family + nurses)
      return await _linkCodeService.getApprovedLinkedUsers(user.uid);
    } catch (e) {
      print('Error getting all linked users: $e');
      return [];
    }
  }

  /// Remove a link (works for both family and nurses)
  Future<bool> removeLink(String linkedUserId) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      final user = _auth.currentUser;
      if (user == null) {
        _errorMessage = 'User not logged in';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Use LinkCodeService to remove the link
      await _linkCodeService.removeLink(user.uid, linkedUserId);

      // Reload current user data
      _currentUser = await _authService.getUserData(user.uid);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Failed to remove link: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  // ==================== LOGIN ====================

  Future<bool> signIn(String email, String password) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      print('🔵 Starting Firebase authentication...');
      final UserCredential userCredential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email, password: password);

      if (userCredential.user != null) {
        print('🟢 Firebase auth successful!');
        _firebaseUser = userCredential.user;

        print('🔵 Loading user data from Firestore...');
        _currentUser = await _authService.getUserData(userCredential.user!.uid);

        if (_currentUser != null) {
          print('🟢 User data loaded successfully');
          print('🟢 User name: ${_currentUser?.name}');
          print('🟢 User role: ${_currentUser?.role}');
        }

        _setLoading(false);
        return true;
      }

      _errorMessage = 'Login failed. Please try again.';
      _setLoading(false);
      return false;
    } on FirebaseAuthException catch (e) {
      print('🔴 Firebase Auth Error: ${e.code}');
      _errorMessage = _handleFirebaseAuthError(e);
      _setLoading(false);
      return false;
    } catch (e) {
      print('🔴 Unexpected error during login: $e');
      _errorMessage = 'An unexpected error occurred.';
      _setLoading(false);
      return false;
    }
  }

  Future<bool> login(String email, String password) async {
    return signIn(email, password);
  }

  // ==================== PASSWORD RESET ====================

  Future<bool> sendPasswordResetEmail(String email) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _auth.sendPasswordResetEmail(
          email: email,
          actionCodeSettings: ActionCodeSettings(
            url: 'https://careconnect-31783.firebaseapp.com',
            handleCodeInApp: false,
            androidPackageName: 'com.careconnect.app',
            androidInstallApp: false,
          ));
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;

      switch (e.code) {
        case 'user-not-found':
          _errorMessage = 'No account found with this email address';
          break;
        case 'invalid-email':
          _errorMessage = 'Invalid email address format';
          break;
        case 'too-many-requests':
          _errorMessage = 'Too many attempts. Please try again later';
          break;
        default:
          _errorMessage = 'Failed to send reset email: ${e.message}';
      }

      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'An unexpected error occurred';
      notifyListeners();
      return false;
    }
  }

  // ==================== USER MANAGEMENT ====================

  Future<void> loadCurrentUser() async {
    _firebaseUser = FirebaseAuth.instance.currentUser;

    if (_firebaseUser != null) {
      _currentUser = await _authService.getUserData(_firebaseUser!.uid);
      notifyListeners();
    }
  }

  Future<bool> updateProfile(Map<String, dynamic> updates) async {
    if (_firebaseUser == null) return false;

    _setLoading(true);
    try {
      await _authService.updateUserProfile(_firebaseUser!.uid, updates);
      await loadCurrentUser();
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _setLoading(false);
      return false;
    }
  }

  // ==================== LOGOUT ====================

  Future<void> signOut() async {
    await _authService.signOut();
    _firebaseUser = null;
    _currentUser = null;
    _hasCheckedAuth = false;
    notifyListeners();
  }

  Future<void> logout() async {
    return signOut();
  }

  // ==================== HELPER METHODS ====================

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  String _handleFirebaseAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-email':
        return 'Invalid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Please check your connection.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }

  void checkAuthState() {
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      _firebaseUser = user;
      if (user != null) {
        loadCurrentUser();
      } else {
        _currentUser = null;
      }
      notifyListeners();
    });
  }

  Future<bool> checkAuthStatus() async {
    _firebaseUser = FirebaseAuth.instance.currentUser;

    if (_firebaseUser != null) {
      _currentUser = await _authService.getUserData(_firebaseUser!.uid);
      notifyListeners();
      return true;
    }

    return false;
  }
}