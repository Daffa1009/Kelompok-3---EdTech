import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../core/network/api_exception.dart';

/// Memetakan error autentikasi ke pesan Indonesia yang aman ditampilkan.
///
/// Backend mengirim `{ message, code, errors }`; Flutter memetakan `code`
/// dan status, bukan menampilkan teks mentah (architecture.md §5).
String mapAuthError(Object error) {
  debugPrint('Auth error: $error');

  if (error is ApiException) {
    if (error.fieldErrors.isNotEmpty) {
      return error.firstFieldError;
    }

    switch (error.statusCode) {
      case 401:
        return 'Sesi berakhir. Silakan masuk kembali.';
      case 429:
        return 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.';
    }

    switch (error.code) {
      case 'email_taken':
      case 'email_exists':
        return 'Email ini sudah terdaftar. Silakan masuk.';
      case 'weak_password':
        return 'Password terlalu lemah. Gunakan minimal 6 karakter.';
      case 'invalid_credentials':
        return 'Email atau password salah.';
      case 'unauthenticated':
        return 'Sesi berakhir. Silakan masuk kembali.';
      case 'too_many_requests':
        return 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.';
      case 'network_error':
        return 'Tidak ada koneksi internet. Periksa jaringanmu.';
    }

    return error.message;
  }

  if (error is SocketException) {
    return 'Tidak ada koneksi internet. Periksa jaringanmu.';
  }

  return 'Terjadi kesalahan. Silakan coba lagi.';
}

/// Memetakan error unggah/hapus foto profil ke pesan Indonesia yang jelas.
String mapAvatarError(Object error) {
  debugPrint('Avatar error: $error');

  if (error is ApiException) {
    if (error.fieldErrors.isNotEmpty) {
      return error.firstFieldError;
    }

    switch (error.statusCode) {
      case 401:
        return 'Sesi berakhir. Silakan masuk kembali.';
      case 413:
        return 'Ukuran foto terlalu besar. Maksimal 2 MB.';
      case 429:
        return 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.';
    }

    switch (error.code) {
      case 'file_too_large':
        return 'Ukuran foto terlalu besar. Maksimal 2 MB.';
      case 'invalid_image':
        return 'File harus berupa gambar JPG, PNG, atau WebP.';
      case 'image_too_small':
        return 'Dimensi foto minimal 100x100 piksel.';
      case 'network_error':
        return 'Tidak ada koneksi internet. Periksa jaringanmu.';
      case 'unauthenticated':
        return 'Sesi berakhir. Silakan masuk kembali.';
      case 'too_many_requests':
        return 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.';
    }

    return error.message;
  }

  if (error is SocketException) {
    return 'Tidak ada koneksi internet. Periksa jaringanmu.';
  }

  return 'Gagal memproses foto profil. Silakan coba lagi.';
}
