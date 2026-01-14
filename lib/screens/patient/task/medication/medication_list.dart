import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:careconnect/data/models/task_model.dart';

class MedicationTaskService {
  static Future<List<TaskItem>> fetchPatientMedicationTasks() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];

    final snapshot = await FirebaseFirestore.instance
        .collection('medicine')
        .where('patientId', isEqualTo: user.uid)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();

      final timeParts = (data['time'] as String).split(':');

      return TaskItem(
        id: doc.id,
        title: 'Take Medication',
        subtitle: '${data['name']} ${data['dosage']}',
        category: TaskCategory.medication,
        time: TimeOfDay(
          hour: int.parse(timeParts[0]),
          minute: int.parse(timeParts[1]),
        ),
        isCompleted: data['isCompleted'] ?? false,
        icon: LucideIcons.pill,
        color: Colors.orange,
      );
    }).toList();
  }
}
