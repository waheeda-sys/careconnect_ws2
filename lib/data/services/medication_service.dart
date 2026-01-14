import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:careconnect/data/models/medication_model.dart';
import 'package:careconnect/data/services/notification_service.dart';


class MedicationService {
  final CollectionReference meds = FirebaseFirestore.instance.collection(
      'medicine');
  final CollectionReference users = FirebaseFirestore.instance.collection(
      'users');
  final CollectionReference patientFamily = FirebaseFirestore.instance
      .collection('patientFamily');

  // ================= Nurse Functions =================
  Future<void> addMedication(Medication med) async {
    final data = med.toJson();
    Map<String, bool> initialStatus = {};
    for (var time in med.times) {
      initialStatus[time.trim()] = false;
    }

    data['completionStatus'] = initialStatus;
    await meds.add(data);
    await NotificationService().scheduleMedicationNotifications(med.patientId);
  }

  Future<void> updateMedication(String id, Map<String, dynamic> data) async {
    if (data.containsKey('times')) {
      List<String> newTimes = List<String>.from(data['times']);
      Map<String, bool> newStatus = {};

      for (var time in newTimes) {
        newStatus[time.trim()] = false; // Reset semua jadi belum ambil
      }

      data['completionStatus'] = newStatus;
    }
    await meds.doc(id).update(data);
    if (data['patientId'] != null) {
      await NotificationService().scheduleMedicationNotifications(
          data['patientId'] as String
      );
    }
  }

  Future<void> deleteMedication(String medicationId) async {
    try {
      // Get medication data first to find patientId
      final doc = await meds.doc(medicationId).get();
      final data = doc.data() as Map<String, dynamic>?;

      // Delete the medication
      await meds.doc(medicationId).delete();
      print('✅ Medication deleted: $medicationId');

      // Reschedule notifications
      if (data != null && data['patientId'] != null) {
        await NotificationService().scheduleMedicationNotifications(
            data['patientId'] as String
        );
      }
    } catch (e) {
      print('❌ Delete error: $e');
      rethrow;
    }
  }

  // ================= Patient Functions =================
  // Fetch ubat untuk patient ini sahaja
  Future<List<Medication>> fetchMedications(String patientId) async {
    final snapshot = await meds.where('patientId', isEqualTo: patientId).get();
    print('Query for patientId: $patientId'); // Add this
    print('Snapshot docs count: ${snapshot.docs.length}'); // Add this
    return snapshot.docs.map((d) {
      final data = d.data() as Map<String, dynamic>;

      // Migrate old data if completionStatus doesn't exist
      if (data['completionStatus'] == null) {
        final times = List<String>.from(data['times'] ?? []);
        data['completionStatus'] = {
          for (var time in times) time: data['isCompleted'] ?? false
        };
      }

      return Medication.fromJson(data, d.id);
    }).toList();
  }

  // Patient hanya boleh tick ubat
  Future<void> markAsTaken(String medicationId, String time,
      bool isTaken) async {
    try {
      print(
          'Updating medication: $medicationId, time: $time, isTaken: $isTaken');

      // Update using dot notation for nested field
      await meds.doc(medicationId).update({
        'completionStatus.$time': isTaken,
      });

      print('Successfully updated Firestore');
    } catch (e) {
      print('Error updating Firestore: $e');
      rethrow;
    }
  }

  Stream<List<Medication>> streamMedicationsForPatient(String patientId) {
    return meds
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snap) =>
        snap.docs
            .map((d) =>
            Medication.fromJson(d.data() as Map<String, dynamic>, d.id))
            .toList());
  }

  Future<List<Medication>> getMedicationsForPatient(String patientId) async {
    final snapshot = await meds.where('patientId', isEqualTo: patientId).get();
    return snapshot.docs
        .map((d) => Medication.fromJson(d.data() as Map<String, dynamic>, d.id))
        .toList();
  }

  Stream<List<Medication>> streamAllMedications() {
    return meds.snapshots().map((snap) =>
        snap.docs
            .map((d) =>
            Medication.fromJson(d.data() as Map<String, dynamic>, d.id))
            .toList());
  }

  // ================= Family Functions =================
  /// 🔑 GET LINKED PATIENT IDS FOR FAMILY
  Future<List<String>> getLinkedPatientIds(String familyId) async {
    try {
      print('🔍 Fetching linked patients for family: $familyId');

      // Query patientLinks collection (from Firestore screenshot)
      final snapshot = await FirebaseFirestore.instance
          .collection('patientLinks')
          .where('linkedUserId', isEqualTo: familyId)
          .where('status', isEqualTo: 'approved')
          .get();

      print('📊 Found ${snapshot.docs.length} approved patient links');

      final patientIds = snapshot.docs.map((doc) {
        final data = doc.data();
        final patientId = data['patientId'] as String;
        print('👤 Linked patient: $patientId');
        return patientId;
      }).toList();

      print('✅ Total linked patient IDs: ${patientIds.length}');
      print('📋 Patient IDs: $patientIds');

      return patientIds;

    } catch (e, stackTrace) {
      print('❌ Error in getLinkedPatientIds: $e');
      print('📍 Stack trace: $stackTrace');
      return [];
    }
  }

  // Ambil meds untuk beberapa patient
  Future<List<Medication>> getMedicationsForPatients(List<String> patientIds) async {
    if (patientIds.isEmpty) {
      print('⚠️ No patient IDs provided to getMedicationsForPatients');
      return [];
    }

    print('💊 Fetching medications for ${patientIds.length} patients: $patientIds');

    try {
      final snapshot = await meds.where('patientId', whereIn: patientIds).get();

      print('📊 Found ${snapshot.docs.length} medications total');

      final medications = snapshot.docs.map((d) {
        final data = d.data() as Map<String, dynamic>;

        // Migrate old data if completionStatus doesn't exist
        if (data['completionStatus'] == null) {
          final times = List<String>.from(data['times'] ?? []);
          data['completionStatus'] = {
            for (var time in times) time: data['isCompleted'] ?? false
          };
        }

        return Medication.fromJson(data, d.id);
      }).toList();

      print('✅ Loaded ${medications.length} medications');
      return medications;

    } catch (e, stackTrace) {
      print('❌ Error in getMedicationsForPatients: $e');
      print('📍 Stack trace: $stackTrace');
      return [];
    }
  }

  // Ambil patient data (nama, dsb)
  Future<Map<String, dynamic>> getPatientData(String patientId) async {
    try {
      print('👤 Fetching patient data for: $patientId');

      final doc = await users.doc(patientId).get();

      if (!doc.exists) {
        print('❌ Patient document not found');
        return {'name': 'Unknown Patient'};
      }

      final data = doc.data() as Map<String, dynamic>;
      print('✅ Patient data: ${data['name']}');

      return data;

    } catch (e) {
      print('❌ Error fetching patient data: $e');
      return {'name': 'Unknown Patient'};
    }
  }
}
