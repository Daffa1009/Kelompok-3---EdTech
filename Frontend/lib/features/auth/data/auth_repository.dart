import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/token_storage.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStorageProvider),
  ),
);

/// Sumber data autentikasi ke Laravel.
///
/// Semua method mengembalikan profil user dalam bentuk map sesuai
/// `UserResource` backend, sehingga UI tidak perlu tahu bentuk respons mentah.
class AuthRepository {
  AuthRepository(this._client, this._tokenStorage);

  final ApiClient _client;
  final TokenStorage _tokenStorage;

  static const _invalidResponse = ApiException(
    message: 'Respons server tidak valid.',
    code: 'invalid_response',
  );

  Future<Map<String, dynamic>> registerStudent({
    required String name,
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      '/auth/register/student',
      data: {'name': name, 'email': email, 'password': password},
    );
    return _persistAuthPayload(data);
  }

  /// Tutor baru selalu berstatus pending. Token dari respons sengaja tidak
  /// disimpan supaya pengguna kembali ke layar masuk setelah mendaftar dan
  /// baru bisa memakai akun setelah admin menyetujui.
  Future<Map<String, dynamic>> registerTutor({
    required String name,
    required String email,
    required String password,
    required String institution,
    required String education,
    required String bio,
    required List<String> expertiseSubjects,
  }) async {
    final data = await _client.post(
      '/auth/register/tutor',
      data: {
        'name': name,
        'email': email,
        'password': password,
        'institution': institution,
        'education': education,
        'bio': bio,
        'expertise_subjects': expertiseSubjects,
      },
    );
    return _userFrom(data);
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      '/auth/login',
      data: {'email': email, 'password': password},
    );
    return _persistAuthPayload(data);
  }

  /// Logout selalu membersihkan token lokal, termasuk saat server tidak bisa
  /// dihubungi, supaya pengguna tetap bisa keluar dari perangkat ini.
  Future<void> logout() async {
    try {
      await _client.post('/auth/logout');
    } on ApiException {
      // Token mungkin sudah tidak valid di server; tetap lanjut bersihkan.
    } finally {
      await _tokenStorage.clear();
    }
  }

  /// Mengembalikan profil user untuk token tersimpan, atau `null` bila belum
  /// login / token sudah tidak berlaku.
  Future<Map<String, dynamic>?> me() async {
    final token = await _tokenStorage.read();
    if (token == null || token.isEmpty) return null;

    try {
      final data = await _client.get('/me');
      return _userFrom(data);
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await _tokenStorage.clear();
        return null;
      }
      rethrow;
    }
  }

  /// Perbarui profil. Field yang tidak dikirim tidak diubah backend, termasuk
  /// daftar mapel. Kirim daftar kosong untuk menghapus semua mapel sejenis.
  /// [clearGradeLevel] mengirim `grade_level: null` secara eksplisit.
  Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? bio,
    String? institution,
    String? education,
    String? gradeLevel,
    bool clearGradeLevel = false,
    List<String>? expertiseSubjects,
    List<String>? interestSubjects,
  }) async {
    final payload = <String, dynamic>{
      'name': ?name,
      'bio': ?bio,
      'institution': ?institution,
      'education': ?education,
      'grade_level': ?gradeLevel,
      'expertise_subjects': ?expertiseSubjects,
      'interest_subjects': ?interestSubjects,
    };

    if (clearGradeLevel) {
      payload['grade_level'] = null;
    }

    final data = await _client.patch('/me', data: payload);
    return _userFrom(data);
  }

  /// Ajukan ulang verifikasi untuk tutor yang ditolak.
  Future<Map<String, dynamic>> resubmitTutor() async {
    final data = await _client.post('/me/resubmit');
    return _userFrom(data);
  }

  Future<Map<String, dynamic>> uploadAvatar(Uint8List jpegBytes) async {
    final formData = FormData.fromMap({
      'avatar': MultipartFile.fromBytes(
        jpegBytes,
        filename: 'avatar.jpg',
        contentType: DioMediaType('image', 'jpeg'),
      ),
    });
    final data = await _client.postMultipart('/me/avatar', formData);
    return _userFrom(data);
  }

  Future<Map<String, dynamic>> deleteAvatar() async {
    final data = await _client.delete('/me/avatar');
    return _userFrom(data);
  }

  Future<Map<String, dynamic>> _persistAuthPayload(dynamic data) async {
    final user = _userFrom(data);
    final token = data is Map ? data['token'] : null;

    if (token is! String || token.isEmpty) {
      throw _invalidResponse;
    }

    await _tokenStorage.write(token);
    return user;
  }

  /// Menerima `{user: ...}` (register/login) atau `{data: ...}` (GET/PATCH /me).
  Map<String, dynamic> _userFrom(dynamic data) {
    if (data is Map) {
      final user = data['user'] ?? data['data'];
      if (user is Map) return Map<String, dynamic>.from(user);
    }
    throw _invalidResponse;
  }
}
