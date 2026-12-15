import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

final studentRepositoryProvider = Provider<StudentRepository>(
  (ref) => StudentRepository(ref.watch(apiClientProvider)),
);

final studentProfileProvider = FutureProvider.autoDispose
    .family<StudentProfile, String>((ref, id) {
      return ref.watch(studentRepositoryProvider).profile(id);
    });

class StudentProfile {
  final int id;
  final String name;
  final String? avatarUrl;
  final String? institution;
  final String? gradeLevel;
  final String? bio;
  final List<String> interestSubjects;
  final int? memberSince;
  final int classesCompleted;

  const StudentProfile({
    required this.id,
    required this.name,
    required this.interestSubjects,
    required this.classesCompleted,
    this.avatarUrl,
    this.institution,
    this.gradeLevel,
    this.bio,
    this.memberSince,
  });
}

/// Profil siswa yang hanya bisa dibaca tutor pemilik sesi terkait.
class StudentRepository {
  StudentRepository(this._client);

  final ApiClient _client;

  static const _invalidResponse = ApiException(
    message: 'Data siswa tidak valid.',
    code: 'invalid_response',
  );

  Future<StudentProfile> profile(String id) async {
    final data = await _client.get('/students/$id');

    if (data is! Map || data['data'] is! Map) {
      throw _invalidResponse;
    }

    final map = Map<String, dynamic>.from(data['data'] as Map);
    final studentId = map['id'];
    final name = map['name'];

    if (studentId is! num || name is! String) {
      throw _invalidResponse;
    }

    return StudentProfile(
      id: studentId.toInt(),
      name: name,
      avatarUrl: _string(map['avatar_url']),
      institution: _string(map['institution']),
      gradeLevel: _string(map['grade_level']),
      bio: _string(map['bio']),
      interestSubjects: map['interest_subjects'] is List
          ? (map['interest_subjects'] as List)
                .map((item) => item.toString())
                .toList(growable: false)
          : const [],
      memberSince: map['member_since'] is num
          ? (map['member_since'] as num).toInt()
          : null,
      classesCompleted: map['classes_completed'] is num
          ? (map['classes_completed'] as num).toInt()
          : 0,
    );
  }
}

String? _string(dynamic value) {
  if (value is String && value.trim().isNotEmpty) return value.trim();
  return null;
}
