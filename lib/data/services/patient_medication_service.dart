import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:careconnect/data/models/user_model.dart' as user_model;
import 'package:firebase_auth/firebase_auth.dart';

class PatientService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String _parseCreatedAt(dynamic value) {
    if (value == null) {
      return DateTime.now().toIso8601String();
    }
    if (value is Timestamp) {
      return value.toDate().toIso8601String();
    }
    if (value is String) {
      return value;
    }
    return DateTime.now().toIso8601String();
  }

  Stream<List<user_model.UserModel>> getLinkedPatientsForCurrentNurse() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return Stream.value([]);
    }

    final nurseUid = currentUser.uid;

    return _firestore
        .collection('patientLinks')
        .where('linkedUserId', isEqualTo: nurseUid)
        .where('linkedUserType', isEqualTo: 'nurse')
        .where('status', isEqualTo: 'approved')
        .snapshots()
        .asyncMap((linkSnapshot) async {
      final List<user_model.UserModel> patients = [];

      for (var linkDoc in linkSnapshot.docs) {
        final linkData = linkDoc.data();
        final patientId = linkData['patientId'] as String?;

        if (patientId == null) continue;

        try {
          final patientDoc =
          await _firestore.collection('patients').doc(patientId).get();

          if (patientDoc.exists) {
            final patientData = patientDoc.data() as Map<String, dynamic>;

            final userMap = {
              'uid': patientDoc.id,
              'email': patientData['email'] ?? '',
              'name': patientData['name'] ?? patientData['fullName'] ?? 'No Name',
              'phone': patientData['phone'] ?? '',
              'role': 'patient',
              'createdAt': _parseCreatedAt(patientData['createdAt']),
            };

            patients.add(user_model.UserModel.fromMap(userMap));
          }
        } catch (e) {
          print('Error fetching patient $patientId: $e');
        }
      }

      return patients;
    });
  }

  // Get patient by ID
  Future<user_model.UserModel?> getPatient(String patientId) async {
    try {
      final doc = await _firestore.collection('users').doc(patientId).get();
      if (!doc.exists) return null;

      final data = doc.data() as Map<String, dynamic>;
      final userMap = {
        'uid': doc.id,
        'email': data['email'] ?? '',
        'name': data['name'] ?? '',
        'phone': data['phone'] ?? '',
        'role': data['role'] ?? 'patient',
        'createdAt': _parseCreatedAt(data['createdAt']),
      };
      return user_model.UserModel.fromMap(userMap);
    } catch (e) {
      print('Error getting patient: $e');
      return null;
    }
  }
}