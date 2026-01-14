import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String email;
  final String name;
  final String phone;
  final String role;
  final String? nric; // NEW: Malaysian IC number
  final DateTime createdAt;
  final bool isActive;
  final Map<String, dynamic>? metadata;

  UserModel({
    required this.uid,
    required this.email,
    required this.name,
    required this.phone,
    required this.role,
    this.nric, // NEW: Optional NRIC
    required this.createdAt,
    required this.isActive,
    this.metadata,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      uid: json['userId'] ?? json['uid'] ?? '',
      email: json['email'] ?? '',
      name: json['fullName'] ?? json['name'] ?? '',
      phone: json['phoneNumber'] ?? json['phone'] ?? '',
      role: json['role'] ?? '',
      nric: json['nric'], // NEW: Parse NRIC
      createdAt: _parseDateTime(json['createdAt']),
      isActive: json['isActive'] ?? true,
      metadata: json['metadata'],
    );
  }

  // Helper method to parse different datetime formats
  static DateTime _parseDateTime(dynamic dateValue) {
    if (dateValue == null) {
      return DateTime.now();
    }

    if (dateValue is Timestamp) {
      return dateValue.toDate();
    }

    if (dateValue is String) {
      try {
        return DateTime.parse(dateValue);
      } catch (e) {
        return DateTime.now();
      }
    }

    return DateTime.now();
  }

  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'phone': phone,
      'role': role,
      'nric': nric, // NEW: Include NRIC
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
      'metadata': metadata,
    };
  }

  // NEW: Calculate age from NRIC
  int? getAgeFromNRIC() {
    if (nric == null || nric!.length < 6) return null;

    try {
      // Malaysian NRIC format: YYMMDD-PB-###G
      final yearStr = nric!.substring(0, 2);
      final monthStr = nric!.substring(2, 4);
      final dayStr = nric!.substring(4, 6);

      int year = int.parse(yearStr);
      // Assume < 30 means 2000s, >= 30 means 1900s
      year = year < 30 ? 2000 + year : 1900 + year;

      final month = int.parse(monthStr);
      final day = int.parse(dayStr);

      final birthDate = DateTime(year, month, day);
      final now = DateTime.now();

      int age = now.year - birthDate.year;
      if (now.month < birthDate.month ||
          (now.month == birthDate.month && now.day < birthDate.day)) {
        age--;
      }

      return age;
    } catch (e) {
      return null;
    }
  }

  // NEW: Get birth date from NRIC
  DateTime? getBirthDateFromNRIC() {
    if (nric == null || nric!.length < 6) return null;

    try {
      final yearStr = nric!.substring(0, 2);
      final monthStr = nric!.substring(2, 4);
      final dayStr = nric!.substring(4, 6);

      int year = int.parse(yearStr);
      year = year < 30 ? 2000 + year : 1900 + year;

      final month = int.parse(monthStr);
      final day = int.parse(dayStr);

      return DateTime(year, month, day);
    } catch (e) {
      return null;
    }
  }
}

enum VerificationMethod { email, phone }

class SeniorProfile {
  final String id;
  final String familyMemberId;
  final String name;
  final String? nric; // NEW: NRIC for senior
  final String dateOfBirth;
  final String medicalConditions;
  final DateTime createdAt;

  SeniorProfile({
    required this.id,
    required this.familyMemberId,
    required this.name,
    this.nric, // NEW
    required this.dateOfBirth,
    required this.medicalConditions,
    required this.createdAt,
  });

  factory SeniorProfile.fromJson(Map<String, dynamic> json) {
    return SeniorProfile(
      id: json['id'] ?? '',
      familyMemberId: json['familyMemberId'] ?? '',
      name: json['name'] ?? '',
      nric: json['nric'], // NEW
      dateOfBirth: json['dateOfBirth'] ?? '',
      medicalConditions: json['medicalConditions'] ?? '',
      createdAt: json['createdAt'] is Timestamp
          ? (json['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'familyMemberId': familyMemberId,
      'name': name,
      'nric': nric, // NEW
      'dateOfBirth': dateOfBirth,
      'medicalConditions': medicalConditions,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}