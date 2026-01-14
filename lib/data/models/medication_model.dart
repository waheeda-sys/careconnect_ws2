import 'package:cloud_firestore/cloud_firestore.dart';

class Medication {
  final String? id;
  final String name;
  final String dosage;
  final String frequency;
  final List<String> times;
  final DateTime startDate;
  final DateTime endDate;
  final String instructions;
  final String createdBy;
  final String patientId;
  final Map<String, bool> completionStatus;

  Medication({
    this.id,
    required this.name,
    required this.dosage,
    required this.frequency,
    required this.times,
    required this.startDate,
    required this.endDate,
    required this.instructions,
    required this.createdBy,
    required this.patientId,
    Map<String, bool>? completionStatus,
  }) : completionStatus = completionStatus ?? {};

  // Check if specific time is completed
  bool isTimeCompleted(String time) {
    return completionStatus[time] ?? false;
  }

  Medication copyWith({
    String? id,
    String? name,
    String? dosage,
    String? frequency,
    List<String>? times,
    DateTime? startDate,
    DateTime? endDate,
    String? instructions,
    String? createdBy,
    String? patientId,
    Map<String, bool>? completionStatus,
  }) {
    return Medication(
      id: id ?? this.id,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      frequency: frequency ?? this.frequency,
      times: times ?? this.times,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      instructions: instructions ?? this.instructions,
      createdBy: createdBy ?? this.createdBy,
      patientId: patientId ?? this.patientId,
      completionStatus: completionStatus ?? this.completionStatus,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'dosage': dosage,
      'frequency': frequency,
      'times': times,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'instructions': instructions,
      'createdBy': createdBy,
      'patientId': patientId,
      'updatedAt': FieldValue.serverTimestamp(),
      'completionStatus': completionStatus,
    };
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'dosage': dosage,
    'frequency': frequency,
    'times': times,
    'startDate': Timestamp.fromDate(startDate),
    'endDate': Timestamp.fromDate(endDate),
    'instructions': instructions,
    'createdBy': createdBy,
    'patientId': patientId,
    'createdAt': Timestamp.fromDate(DateTime.now()),
    'completionStatus': completionStatus,
  };

  factory Medication.fromJson(Map<String, dynamic> json, String id) {
    DateTime parseDate(dynamic value) {
      if (value == null) return DateTime.now();
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
      return DateTime.now();
    }

    return Medication(
      id: id,
      name: json['name'] ?? '',
      dosage: json['dosage'] ?? '',
      frequency: json['frequency'] ?? '',
      times: List<String>.from(json['times'] ?? []),
      startDate: parseDate(json['startDate']),
      endDate: parseDate(json['endDate']),
      instructions: json['instructions'] ?? '',
      createdBy: json['createdBy'] ?? '',
      patientId: json['patientId'] ?? '',
      completionStatus: Map<String, bool>.from(json['completionStatus'] ?? {}),
    );
  }
}
