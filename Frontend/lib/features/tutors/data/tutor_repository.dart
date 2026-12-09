import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

final tutorRepositoryProvider = Provider<TutorRepository>(
  (ref) => TutorRepository(ref.watch(apiClientProvider)),
);

/// Sumber data profil tutor publik.
class TutorRepository {
  TutorRepository(this._client);

  final ApiClient _client;

  static const _invalidResponse = ApiException(
    message: 'Data tutor tidak valid.',
    code: 'invalid_response',
  );

  /// `GET /tutors/{id}` — profil publik + sesi mendatang (maks 10).
  Future<Map<String, dynamic>> profile(String id) async {
    final data = await _client.get('/tutors/$id');

    if (data is Map && data['data'] is Map) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }

    throw _invalidResponse;
  }

  /// `GET /tutors/{id}/reviews?page=` — ulasan publik berpaginasi.
  Future<TutorReviewsPage> reviews(String id, {int page = 1}) async {
    final data = await _client.get(
      '/tutors/$id/reviews',
      query: {'page': page},
    );

    if (data is Map) {
      return TutorReviewsPage.fromResponse(Map<String, dynamic>.from(data));
    }

    throw _invalidResponse;
  }
}

/// Satu halaman ulasan tutor, sudah dirapikan untuk UI.
class TutorReviewsPage {
  final List<Map<String, dynamic>> items;
  final int page;
  final int lastPage;
  final int total;

  const TutorReviewsPage({
    required this.items,
    required this.page,
    required this.lastPage,
    required this.total,
  });

  factory TutorReviewsPage.fromResponse(Map<String, dynamic> response) {
    return TutorReviewsPage(
      items: _list(response['data']),
      page: _int(_map(response['meta'])['current_page'], fallback: 1),
      lastPage: _int(_map(response['meta'])['last_page'], fallback: 1),
      total: _int(_map(response['meta'])['total']),
    );
  }
}

final tutorProfileProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) async {
      return ref.watch(tutorRepositoryProvider).profile(id);
    });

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
