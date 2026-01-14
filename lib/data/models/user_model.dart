class UserModel {
  final String uid;
  final String email;
  final String name;
  final String phone;
  final String? nric; // NEW: Malaysian IC number
  final String role;
  final DateTime createdAt;

  UserModel({
    required this.uid,
    required this.email,
    required this.name,
    required this.phone,
    this.nric, // NEW
    required this.role,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'phone': phone,
      'nric': nric, // NEW
      'role': role,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      email: map['email'] ?? '',
      name: map['name'] ?? '',
      phone: map['phone'] ?? '',
      nric: map['nric'], // NEW
      role: map['role'] ?? '',
      createdAt: DateTime.parse(map['createdAt']),
    );
  }

  // NEW: Calculate age from NRIC
  int? get age {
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

      int calculatedAge = now.year - birthDate.year;
      if (now.month < birthDate.month ||
          (now.month == birthDate.month && now.day < birthDate.day)) {
        calculatedAge--;
      }

      return calculatedAge;
    } catch (e) {
      return null;
    }
  }

  // NEW: Get birth date from NRIC
  DateTime? get birthDate {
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