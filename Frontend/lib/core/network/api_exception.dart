import 'package:dio/dio.dart';

/// Error dari API Laravel yang sudah dipetakan ke pesan aman untuk UI.
///
/// Backend mengirim `{ "message": ..., "code": ..., "errors": ... }`.
/// Lihat architecture.md §5.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.code,
    this.statusCode,
    this.fieldErrors = const {},
  });

  /// Pesan berbahasa Indonesia yang aman ditampilkan ke pengguna.
  final String message;

  /// Kode stabil dari backend, mis. `quota_full`, `already_enrolled`.
  final String? code;

  final int? statusCode;

  /// Error validasi 422 per field.
  final Map<String, List<String>> fieldErrors;

  String get firstFieldError =>
      fieldErrors.values.isEmpty ? message : fieldErrors.values.first.first;

  factory ApiException.fromDio(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return const ApiException(
          message: 'Tidak ada koneksi internet. Periksa jaringanmu.',
          code: 'network_error',
        );
      case DioExceptionType.badCertificate:
        return const ApiException(
          message: 'Koneksi ke server tidak aman.',
          code: 'bad_certificate',
        );
      case DioExceptionType.cancel:
        return const ApiException(
          message: 'Permintaan dibatalkan.',
          code: 'cancelled',
        );
      case DioExceptionType.badResponse:
        return ApiException._fromResponse(error.response);
      case DioExceptionType.unknown:
        return const ApiException(
          message: 'Terjadi kesalahan. Silakan coba lagi.',
          code: 'unknown_error',
        );
    }
  }

  factory ApiException._fromResponse(Response<dynamic>? response) {
    final status = response?.statusCode;
    final data = response?.data;

    String? message;
    String? code;
    final fields = <String, List<String>>{};

    if (data is Map) {
      final rawMessage = data['message'];
      if (rawMessage is String && rawMessage.trim().isNotEmpty) {
        message = rawMessage;
      }

      final rawCode = data['code'];
      if (rawCode is String) code = rawCode;

      final rawErrors = data['errors'];
      if (rawErrors is Map) {
        rawErrors.forEach((key, value) {
          if (value is List) {
            fields[key.toString()] =
                value.map((item) => item.toString()).toList();
          } else if (value != null) {
            fields[key.toString()] = [value.toString()];
          }
        });
      }
    }

    message ??= switch (status) {
      401 => 'Sesi berakhir. Silakan masuk kembali.',
      403 => 'Kamu tidak punya akses ke aksi ini.',
      404 => 'Data yang diminta tidak ditemukan.',
      422 => 'Data yang dikirim tidak valid.',
      429 => 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.',
      _ => 'Terjadi kesalahan pada server.',
    };

    return ApiException(
      message: message,
      code: code,
      statusCode: status,
      fieldErrors: fields,
    );
  }

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}
