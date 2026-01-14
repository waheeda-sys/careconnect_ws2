import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';

class LinkCodeService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final CollectionReference _linkCodesCollection =
  FirebaseFirestore.instance.collection('linkCodes');

  /// Generate a unique 6-digit link code
  Future<String> generateUniqueLinkCode() async {
    String code;
    bool isUnique = false;

    do {
      // Generate random 6-digit code
      code = _generateCode();

      // Check if code already exists
      final existingCode = await _linkCodesCollection.doc(code).get();
      isUnique = !existingCode.exists;
    } while (!isUnique);

    return code;
  }

  /// Generate a random 6-digit code
  String _generateCode() {
    final Random random = Random();
    return List.generate(6, (_) => random.nextInt(10)).join();
  }

  /// Store link code in Firestore
  /// CHANGED: seniorId → patientId for consistency
  /// CHANGED: Default expiry to 72 hours (3 days) to allow multiple users
  Future<void> storeLinkCode({
    required String code,
    required String seniorId,
    required int expiryHours,
  }) async {
    final expiryTime = DateTime.now().add(Duration(hours: expiryHours));

    await _linkCodesCollection.doc(code).set({
      'code': code,
      'patientId': seniorId, // CHANGED: Use patientId instead of seniorId
      'expiryTime': Timestamp.fromDate(expiryTime),
      'createdAt': FieldValue.serverTimestamp(),
      'used': false,
      'usageCount': 0, // NEW: Track how many times code has been used
      'maxUsages': 10, // NEW: Allow multiple users to use same code
    });
  }

  /// Verify link code and return patient ID if valid
  /// FIXED: Allow multiple users to use the same code
  Future<String?> verifyLinkCode(String code) async {
    try {
      final doc = await _linkCodesCollection.doc(code).get();

      if (!doc.exists) {
        throw Exception('Invalid link code. Please check and try again.');
      }

      final data = doc.data() as Map<String, dynamic>;
      final expiryTime = (data['expiryTime'] as Timestamp).toDate();
      final usageCount = data['usageCount'] ?? 0;
      final maxUsages = data['maxUsages'] ?? 10;

      // Check if code has expired
      if (DateTime.now().isAfter(expiryTime)) {
        await _linkCodesCollection.doc(code).delete();
        throw Exception(
            'Link code has expired. Please request a new code from the patient.');
      }

      // Check if code has reached maximum usage
      if (usageCount >= maxUsages) {
        throw Exception('This link code has reached its usage limit.');
      }

      // Increment usage count instead of marking as used
      await _linkCodesCollection.doc(code).update({
        'usageCount': FieldValue.increment(1),
        'lastUsedAt': FieldValue.serverTimestamp(),
      });

      // Return patientId (was seniorId)
      return data['patientId'] as String? ?? data['seniorId'] as String; // Support both old and new field names
    } catch (e) {
      print('Error verifying link code: $e');
      rethrow;
    }
  }

  /// Get patient's current link code
  Future<String?> getSeniorLinkCode(String seniorId) async {
    try {
      // Try new field name first
      var querySnapshot = await _linkCodesCollection
          .where('patientId', isEqualTo: seniorId)
          .where('used', isEqualTo: false)
          .limit(1)
          .get();

      // Fallback to old field name if no results
      if (querySnapshot.docs.isEmpty) {
        querySnapshot = await _linkCodesCollection
            .where('seniorId', isEqualTo: seniorId)
            .where('used', isEqualTo: false)
            .limit(1)
            .get();
      }

      if (querySnapshot.docs.isEmpty) {
        return null;
      }

      final doc = querySnapshot.docs.first;
      final data = doc.data() as Map<String, dynamic>;
      final expiryTime = (data['expiryTime'] as Timestamp).toDate();

      // Check if code has expired
      if (DateTime.now().isAfter(expiryTime)) {
        await doc.reference.delete();
        return null;
      }

      return data['code'] as String;
    } catch (e) {
      print('Error getting patient link code: $e');
      return null;
    }
  }

  /// Regenerate a new link code (deletes old one)
  /// CHANGED: Default to 72 hours (3 days)
  Future<String> regenerateLinkCode(String seniorId) async {
    try {
      // Delete existing codes (check both field names)
      var existingCodes = await _linkCodesCollection
          .where('patientId', isEqualTo: seniorId)
          .get();

      if (existingCodes.docs.isEmpty) {
        existingCodes = await _linkCodesCollection
            .where('seniorId', isEqualTo: seniorId)
            .get();
      }

      for (var doc in existingCodes.docs) {
        await doc.reference.delete();
      }

      // Generate new code
      final newCode = await generateUniqueLinkCode();

      // Store new code with 72 hours expiry (3 days)
      await storeLinkCode(
        code: newCode,
        seniorId: seniorId,
        expiryHours: 72, // CHANGED: 24 hours → 72 hours
      );

      return newCode;
    } catch (e) {
      print('Error regenerating link code: $e');
      rethrow;
    }
  }

  /// Create a link request between user (family/nurse) and patient
  /// Automatically detects if user is family member or nurse
  Future<void> linkUserToPatient({
    required String patientId,
    required String userId,
    required String code,
    required String relationship,
  }) async {
    try {
      // Get user details - check both family and nurse collections
      DocumentSnapshot? userDoc;
      String userType;
      Map<String, dynamic> userData;

      // Try family collection first
      userDoc = await _firestore.collection('familyMembers').doc(userId).get();

      if (userDoc.exists) {
        userType = 'family';
        userData = userDoc.data() as Map<String, dynamic>;
      } else {
        // Try nurses collection
        userDoc = await _firestore.collection('nurses').doc(userId).get();

        if (userDoc.exists) {
          userType = 'nurse';
          userData = userDoc.data() as Map<String, dynamic>;
        } else {
          throw Exception('User not found in family or nurse records');
        }
      }

      // Create link request in patientLinks collection
      await _firestore.collection('patientLinks').add({
        'patientId': patientId,
        'linkedUserId': userId,
        'linkedUserType': userType, // 'family' or 'nurse'
        'relationshipType': relationship,
        'linkedUserName': userData['fullName'] ?? 'Unknown',
        'linkedUserPhone': userData['phoneNumber'] ?? '',
        'linkedUserEmail': userData['email'] ?? '',
        'status': 'pending',
        'requestedAt': FieldValue.serverTimestamp(),
        'approvedAt': null,
        'rejectedAt': null,
        'rejectionReason': null,
      });

      print('✅ Link request created successfully for $userType');
    } catch (e) {
      print('❌ Error creating link request: $e');
      rethrow;
    }
  }

  /// Get pending link requests for a patient (real-time)
  Stream<List<Map<String, dynamic>>> getPendingRequestsStream(String seniorId) {
    return _firestore
        .collection('patientLinks')
        .where('patientId', isEqualTo: seniorId)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['requestId'] = doc.id;
        return data;
      }).toList();
    });
  }

  /// Approve a link request
  /// FIXED: Better error handling and success feedback
  Future<void> approveLinkRequest(String requestId) async {
    try {
      print('🔵 Starting approval for request: $requestId');

      final requestDoc =
      await _firestore.collection('patientLinks').doc(requestId).get();

      if (!requestDoc.exists) {
        print('❌ Request not found');
        throw Exception('Link request not found');
      }

      final data = requestDoc.data() as Map<String, dynamic>;
      final patientId = data['patientId'];
      final linkedUserId = data['linkedUserId'];
      final linkedUserType = data['linkedUserType'];

      print('🔵 Approving link: Patient=$patientId, User=$linkedUserId, Type=$linkedUserType');

      // Update request status
      await _firestore.collection('patientLinks').doc(requestId).update({
        'status': 'approved',
        'approvedAt': FieldValue.serverTimestamp(),
      });
      print('✅ Request status updated to approved');

      // Update patient's linked users array
      final patientArrayField = linkedUserType == 'nurse' ? 'assignedNurses' : 'familyMembers';
      await _firestore.collection('patients').doc(patientId).update({
        patientArrayField: FieldValue.arrayUnion([linkedUserId]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      print('✅ Patient array updated: $patientArrayField');

      // Update user's linked patients array
      String userCollection = linkedUserType == 'nurse' ? 'nurses' : 'familyMembers';
      await _firestore.collection(userCollection).doc(linkedUserId).update({
        'linkedPatients': FieldValue.arrayUnion([patientId]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      print('✅ User array updated in $userCollection');

      print('✅✅✅ Link request approved successfully!');
    } catch (e) {
      print('❌❌❌ Error approving link request: $e');
      print('Stack trace: ${StackTrace.current}');
      rethrow;
    }
  }

  /// Reject a link request
  Future<void> rejectLinkRequest(String requestId, String reason) async {
    try {
      await _firestore.collection('patientLinks').doc(requestId).update({
        'status': 'rejected',
        'rejectedAt': FieldValue.serverTimestamp(),
        'rejectionReason': reason,
      });
      print('✅ Link request rejected successfully');
    } catch (e) {
      print('❌ Error rejecting link request: $e');
      rethrow;
    }
  }

  /// Remove a link (works for both family and nurse)
  Future<void> removeLink(String patientId, String linkedUserId) async {
    try {
      // Find the link document
      final linkSnapshot = await _firestore
          .collection('patientLinks')
          .where('patientId', isEqualTo: patientId)
          .where('linkedUserId', isEqualTo: linkedUserId)
          .where('status', isEqualTo: 'approved')
          .limit(1)
          .get();

      if (linkSnapshot.docs.isEmpty) {
        throw Exception('Link not found');
      }

      final linkDoc = linkSnapshot.docs.first;
      final linkData = linkDoc.data();
      final linkedUserType = linkData['linkedUserType'];

      // Update link status to removed
      await linkDoc.reference.update({
        'status': 'removed',
        'removedAt': FieldValue.serverTimestamp(),
      });

      // Remove from patient's array
      final patientArrayField = linkedUserType == 'nurse' ? 'assignedNurses' : 'familyMembers';
      await _firestore.collection('patients').doc(patientId).update({
        patientArrayField: FieldValue.arrayRemove([linkedUserId]),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Remove from user's array
      String userCollection = linkedUserType == 'nurse' ? 'nurses' : 'familyMembers';
      await _firestore.collection(userCollection).doc(linkedUserId).update({
        'linkedPatients': FieldValue.arrayRemove([patientId]),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      print('✅ Link removed successfully');
    } catch (e) {
      print('❌ Error removing link: $e');
      rethrow;
    }
  }

  /// Clean up expired link codes
  Future<void> cleanupExpiredCodes() async {
    try {
      final expiredCodes = await _linkCodesCollection
          .where('expiryTime', isLessThan: Timestamp.now())
          .get();

      final batch = _firestore.batch();
      for (var doc in expiredCodes.docs) {
        batch.delete(doc.reference);
      }

      await batch.commit();
      print('Cleaned up ${expiredCodes.docs.length} expired codes');
    } catch (e) {
      print('Error cleaning up expired codes: $e');
    }
  }

  /// Get all approved linked users for a patient (family + nurses)
  Future<List<Map<String, dynamic>>> getApprovedLinkedUsers(
      String patientId, {
        String? userType, // Optional: filter by 'family' or 'nurse'
      }) async {
    try {
      Query query = _firestore
          .collection('patientLinks')
          .where('patientId', isEqualTo: patientId)
          .where('status', isEqualTo: 'approved');

      // Apply user type filter if specified
      if (userType != null) {
        query = query.where('linkedUserType', isEqualTo: userType);
      }

      final linksSnapshot = await query.get();
      List<Map<String, dynamic>> linkedUsers = [];

      for (var linkDoc in linksSnapshot.docs) {
        final linkData = linkDoc.data() as Map<String, dynamic>;
        final linkedUserId = linkData['linkedUserId'];
        final linkedUserType = linkData['linkedUserType'];

        // Get user details from appropriate collection
        String userCollection =
        linkedUserType == 'nurse' ? 'nurses' : 'familyMembers';
        final userDoc =
        await _firestore.collection(userCollection).doc(linkedUserId).get();

        if (userDoc.exists) {
          final userData = userDoc.data()!;
          userData['id'] = userDoc.id;
          userData['linkedUserType'] = linkedUserType;
          userData['relationshipType'] = linkData['relationshipType'];
          userData['approvedAt'] = linkData['approvedAt'];
          linkedUsers.add(userData);
        }
      }

      return linkedUsers;
    } catch (e) {
      print('Error getting approved linked users: $e');
      return [];
    }
  }

  /// Get all approved patients for a user (family member or nurse)
  Future<List<Map<String, dynamic>>> getApprovedPatients(String userId) async {
    try {
      final linksSnapshot = await _firestore
          .collection('patientLinks')
          .where('linkedUserId', isEqualTo: userId)
          .where('status', isEqualTo: 'approved')
          .get();

      List<Map<String, dynamic>> patients = [];

      for (var linkDoc in linksSnapshot.docs) {
        final linkData = linkDoc.data();
        final patientId = linkData['patientId'];
        final patientDoc =
        await _firestore.collection('patients').doc(patientId).get();

        if (patientDoc.exists) {
          final patientData = patientDoc.data()!;
          patientData['id'] = patientDoc.id;
          patientData['relationshipType'] = linkData['relationshipType'];
          patientData['approvedAt'] = linkData['approvedAt'];
          patients.add(patientData);
        }
      }

      return patients;
    } catch (e) {
      print('Error getting approved patients: $e');
      return [];
    }
  }

  /// Check if a specific link exists and is approved
  Future<bool> isLinkApproved(String patientId, String linkedUserId) async {
    try {
      final linkSnapshot = await _firestore
          .collection('patientLinks')
          .where('patientId', isEqualTo: patientId)
          .where('linkedUserId', isEqualTo: linkedUserId)
          .where('status', isEqualTo: 'approved')
          .limit(1)
          .get();

      return linkSnapshot.docs.isNotEmpty;
    } catch (e) {
      print('Error checking link approval: $e');
      return false;
    }
  }

  /// Get statistics for a patient's links
  Future<Map<String, int>> getPatientLinkStats(String patientId) async {
    try {
      final linksSnapshot = await _firestore
          .collection('patientLinks')
          .where('patientId', isEqualTo: patientId)
          .get();

      int totalFamily = 0;
      int totalNurses = 0;
      int pending = 0;
      int approved = 0;

      for (var doc in linksSnapshot.docs) {
        final data = doc.data();
        final userType = data['linkedUserType'];
        final status = data['status'];

        if (userType == 'family') totalFamily++;
        if (userType == 'nurse') totalNurses++;
        if (status == 'pending') pending++;
        if (status == 'approved') approved++;
      }

      return {
        'totalFamily': totalFamily,
        'totalNurses': totalNurses,
        'pending': pending,
        'approved': approved,
      };
    } catch (e) {
      print('Error getting patient link stats: $e');
      return {};
    }
  }
}