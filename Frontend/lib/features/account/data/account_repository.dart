import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => AccountRepository(ref.watch(apiClientProvider)),
);

/// Sumber data statistik dan aktivitas akun.
class AccountRepository {
  AccountRepository(this._client);

  final ApiClient _client;

  static const _invalidResponse = ApiException(
    message: 'Data akun tidak valid.',
    code: 'invalid_response',
  );

  /// `GET /me/stats` — mengembalikan blok `tutor` dan `student`.
  Future<Map<String, dynamic>> stats() async {
    final data = await _client.get('/me/stats');

    if (data is Map && data['data'] is Map) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }

    throw _invalidResponse;
  }

  /// `GET /me/activity?page=` — envelope `{data, meta}`. Mode mengikuti role
  /// akun di server.
  Future<Map<String, dynamic>> activity({int page = 1}) async {
    final data = await _client.get('/me/activity', query: {'page': page});

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw _invalidResponse;
  }
}

/// Hasil satu halaman aktivitas, sudah dirapikan untuk UI.
class AccountActivityData {
  final String mode;
  final List<Map<String, dynamic>> sessions;
  final List<Map<String, dynamic>> reviews;
  final int sessionsTotal;
  final int reviewsTotal;
  final int total;
  final int page;
  final int lastPage;
  final int sessionsLastPage;
  final int reviewsLastPage;

  const AccountActivityData({
    required this.mode,
    required this.sessions,
    required this.reviews,
    required this.sessionsTotal,
    required this.reviewsTotal,
    required this.total,
    required this.page,
    required this.lastPage,
    required this.sessionsLastPage,
    required this.reviewsLastPage,
  });

  bool get isTutor => mode == 'tutor';

  factory AccountActivityData.fromResponse(
    Map<String, dynamic> response, [
    String? mode,
  ]) {
    final data = response['data'];
    final meta = _map(response['meta']);
    final resolvedMode =
        mode ?? (meta['mode'] == 'tutor' ? 'tutor' : 'student');

    if (resolvedMode == 'tutor') {
      final body = _map(data);
      return AccountActivityData(
        mode: resolvedMode,
        sessions: _list(body['sessions']),
        reviews: _list(body['reviews']),
        sessionsTotal: _int(meta['sessions_total']),
        reviewsTotal: _int(meta['reviews_total']),
        total: 0,
        page: _int(meta['page'], fallback: 1),
        lastPage: 1,
        sessionsLastPage: _int(meta['sessions_last_page'], fallback: 1),
        reviewsLastPage: _int(meta['reviews_last_page'], fallback: 1),
      );
    }

    return AccountActivityData(
      mode: resolvedMode,
      sessions: _list(data),
      reviews: const [],
      sessionsTotal: _int(meta['total']),
      reviewsTotal: 0,
      total: _int(meta['total']),
      page: _int(meta['page'], fallback: 1),
      lastPage: _int(meta['last_page'], fallback: 1),
      sessionsLastPage: _int(meta['last_page'], fallback: 1),
      reviewsLastPage: 1,
    );
  }
}

Map<String, dynamic> _map(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<Map<String, dynamic>> _list(dynamic value) {
  if (value is List) {
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }
  return const [];
}

int _int(dynamic value, {int fallback = 0}) {
  if (value is num) return value.toInt();
  return fallback;
}
