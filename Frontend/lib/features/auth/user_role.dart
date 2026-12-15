/// Peran akun sesuai kolom `users.role` di backend.
enum UserRole {
  student,
  tutor,
  admin;

  String get value => name;

  String get label => switch (this) {
    UserRole.student => 'SISWA',
    UserRole.tutor => 'TUTOR',
    UserRole.admin => 'ADMIN',
  };

  bool get isStudent => this == UserRole.student;

  bool get isTutor => this == UserRole.tutor;

  bool get isAdmin => this == UserRole.admin;
}

/// Baca peran dari payload `UserResource`. Data lama/tak dikenal dianggap siswa.
UserRole userRoleOf(Map<String, dynamic>? profile) {
  return switch (profile?['role']) {
    'tutor' => UserRole.tutor,
    'admin' => UserRole.admin,
    _ => UserRole.student,
  };
}

/// Status verifikasi tutor: `pending`, `approved`, `rejected`, atau null.
String? tutorStatusOf(Map<String, dynamic>? profile) {
  final status = profile?['tutor_status'];
  return status is String && status.isNotEmpty ? status : null;
}

bool isApprovedTutorOf(Map<String, dynamic>? profile) {
  return userRoleOf(profile).isTutor && tutorStatusOf(profile) == 'approved';
}
