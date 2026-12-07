import 'dart:convert';

import 'package:dio/dio.dart';

/// Transformer JSON yang tetap bisa membaca respons walau ada peringatan
/// PHP/HTML yang tercetak sebelum body JSON.
///
/// Di server pengembangan, `display_errors` kadang menulis `<br />Warning...`
/// sebelum JSON Laravel. Tanpa transformer ini Dio menganggap body bukan JSON,
/// melempar `FormatException`, lalu semua error tampil sebagai pesan generik.
class LenientJsonTransformer extends SyncTransformer {
  LenientJsonTransformer() : super(jsonDecodeCallback: _decodeLenientJson);

  static dynamic _decodeLenientJson(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      final object = _extractObject(text);
      if (object != null) {
        return jsonDecode(object);
      }

      final array = _extractArray(text);
      if (array != null) {
        return jsonDecode(array);
      }

      rethrow;
    }
  }

  static String? _extractObject(String text) {
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');

    if (start < 0 || end <= start) return null;
    return text.substring(start, end + 1);
  }

  static String? _extractArray(String text) {
    final start = text.indexOf('[');
    final end = text.lastIndexOf(']');

    if (start < 0 || end <= start) return null;
    return text.substring(start, end + 1);
  }
}
