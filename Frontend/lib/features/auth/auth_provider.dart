import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/auth_repository.dart';

/// Sesi login aktif: berisi profil user, atau `null` bila belum login.
final authStateProvider =
    NotifierProvider<AuthNotifier, AsyncValue<Map<String, dynamic>?>>(
      AuthNotifier.new,
    );

class AuthNotifier extends Notifier<AsyncValue<Map<String, dynamic>?>> {
  @override
  AsyncValue<Map<String, dynamic>?> build() {
    Future.microtask(_restoreSession);
    return const AsyncValue.loading();
  }

  /// Muat `/me` saat app dibuka untuk memulihkan sesi dari token tersimpan.
  Future<void> _restoreSession() async {
    try {
      final user = await ref.read(authRepositoryProvider).me();
      state = AsyncData(user);
    } catch (_) {
      // Gangguan jaringan/server: jangan hapus token, tapi tampilkan sebagai
      // belum login supaya pengguna bisa mencoba masuk lagi.
      state = const AsyncData(null);
    }
  }

  /// Muat ulang profil dari server, mis. setelah gangguan jaringan.
  Future<void> refresh() async {
    state = const AsyncValue.loading();
    await _restoreSession();
  }

  Future<void> signUpStudent({
    required String email,
    required String password,
    required String fullName,
  }) async {
    final user = await ref
        .read(authRepositoryProvider)
        .registerStudent(name: fullName, email: email, password: password);
    state = AsyncData(user);
  }

  /// Daftarkan tutor baru. Akun berstatus pending, jadi token tidak disimpan
  /// dan state login tidak berubah.
  Future<Map<String, dynamic>> signUpTutor({
    required String email,
    required String password,
    required String fullName,
    required String institution,
    required String education,
    required String bio,
    required List<String> expertiseSubjects,
  }) {
    return ref
        .read(authRepositoryProvider)
        .registerTutor(
          name: fullName,
          email: email,
          password: password,
          institution: institution,
          education: education,
          bio: bio,
          expertiseSubjects: expertiseSubjects,
        );
  }

  Future<void> signIn({required String email, required String password}) async {
    final user = await ref
        .read(authRepositoryProvider)
        .login(email: email, password: password);
    state = AsyncData(user);
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(null);
  }

  /// Ajukan ulang verifikasi tutor yang ditolak.
  Future<void> resubmitTutor() async {
    final user = await ref.read(authRepositoryProvider).resubmitTutor();
    state = AsyncData(user);
  }

  /// Simpan perubahan profil dan sinkronkan state supaya seluruh layar
  /// (Akun, Beranda, Jadwal) langsung memakai data terbaru.
  Future<void> updateProfile({
    String? name,
    String? bio,
    String? institution,
    String? education,
    String? gradeLevel,
    bool clearGradeLevel = false,
    List<String>? expertiseSubjects,
    List<String>? interestSubjects,
  }) async {
    final user = await ref
        .read(authRepositoryProvider)
        .updateProfile(
          name: name,
          bio: bio,
          institution: institution,
          education: education,
          gradeLevel: gradeLevel,
          clearGradeLevel: clearGradeLevel,
          expertiseSubjects: expertiseSubjects,
          interestSubjects: interestSubjects,
        );
    state = AsyncData(user);
  }

  Future<void> uploadAvatar(Uint8List jpegBytes) async {
    final user = await ref.read(authRepositoryProvider).uploadAvatar(jpegBytes);
    state = AsyncData(_withFreshAvatarVersion(user));
  }

  Future<void> deleteAvatar() async {
    final user = await ref.read(authRepositoryProvider).deleteAvatar();
    state = AsyncData(user);
  }
}

/// Pastikan URL avatar di state aktif berbeda dari URL lama, sehingga
/// `Image.network` di halaman Akun, top bar, dan sesi live langsung memuat
/// foto terbaru tanpa menunggu cache browser kedaluwarsa.
Map<String, dynamic> _withFreshAvatarVersion(Map<String, dynamic> user) {
  final url = user['avatar_url'];

  if (url is! String || url.trim().isEmpty) {
    return user;
  }

  final uri = Uri.tryParse(url);
  if (uri == null) {
    return user;
  }

  return {
    ...user,
    'avatar_url': uri
        .replace(
          queryParameters: {
            ...uri.queryParameters,
            'v': DateTime.now().microsecondsSinceEpoch.toString(),
          },
        )
        .toString(),
  };
}

/// Profil user yang sedang login, mengikuti [authStateProvider].
final profileProvider = Provider<AsyncValue<Map<String, dynamic>?>>(
  (ref) => ref.watch(authStateProvider),
);

/// Data ringkas user yang sedang login.
final currentUserProvider = Provider<Map<String, dynamic>?>(
  (ref) => ref.watch(authStateProvider).value,
);
