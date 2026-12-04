import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => SessionRepository(ref.watch(apiClientProvider)),
);

/// Daftar sesi + waktu server saat respons dibuat.
class SessionListResult {
  final List<Map<String, dynamic>> items;
  final DateTime serverTime;

  const SessionListResult({required this.items, required this.serverTime});
}

/// Sumber data sesi belajar.
///
/// Milestone 2 mengaktifkan pembuatan, perubahan, pembatalan, dan daftar sesi
/// milik tutor. Daftar publik & detail sesi dikerjakan pada Milestone 3–4.
class SessionRepository {
  SessionRepository(this._client);

  final ApiClient _client;

  static const _invalidResponse = ApiException(
    message: 'Respons server tidak valid.',
    code: 'invalid_response',
  );

  Future<List<Map<String, dynamic>>> list({String? subject, String? q}) async {
    final data = await _client.get(
      '/class-sessions',
      query: {'subject': ?subject, 'q': ?q},
    );
    return _listFrom(data);
  }

  Future<SessionListResult> mine({bool asTutor = false}) async {
    if (!asTutor) {
      return SessionListResult(items: const [], serverTime: DateTime.now());
    }

    final data = await _client.get('/me/class-sessions');
    return SessionListResult(
      items: _listFrom(data),
      serverTime: _serverTimeFrom(data),
    );
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final data = await _client.get('/class-sessions/$id');
    return _objectFrom(data);
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> payload) async {
    final data = await _client.post('/class-sessions', data: payload);
    return _objectFrom(data);
  }

  Future<Map<String, dynamic>> update(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final data = await _client.patch('/class-sessions/$id', data: payload);
    return _objectFrom(data);
  }

  Future<void> cancel(String id) async {
    await _client.post('/class-sessions/$id/cancel');
  }

  /// Menerima envelope `{data: {...}}`.
  Map<String, dynamic> _objectFrom(dynamic data) {
    if (data is Map && data['data'] is Map) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }
    throw _invalidResponse;
  }

  /// Menerima envelope `{data: [...]}`.
  List<Map<String, dynamic>> _listFrom(dynamic data) {
    if (data is Map && data['data'] is List) {
      return (data['data'] as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    throw _invalidResponse;
  }

  DateTime _serverTimeFrom(dynamic data) {
    if (data is Map && data['meta'] is Map) {
      final raw = (data['meta'] as Map)['server_time'];
      if (raw is String) {
        final parsed = DateTime.tryParse(raw);
        if (parsed != null) return parsed;
      }
    }

    return DateTime.now();
  }
}
