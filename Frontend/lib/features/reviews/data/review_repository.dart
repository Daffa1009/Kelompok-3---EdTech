import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

final reviewRepositoryProvider = Provider<ReviewRepository>(
  (ref) => ReviewRepository(ref.watch(apiClientProvider)),
);

/// Sumber data rating & ulasan.
class ReviewRepository {
  ReviewRepository(this._client);

  final ApiClient _client;

  static const _invalidResponse = ApiException(
    message: 'Respons review tidak valid.',
    code: 'invalid_response',
  );

  /// Kirim rating 1–5. Backend menolak non-peserta, sesi belum selesai, dan
  /// review ganda.
  Future<Map<String, dynamic>> submit({
    required String sessionId,
    required int rating,
    String? comment,
  }) async {
    final data = await _client.post(
      '/class-sessions/$sessionId/reviews',
      data: {
        'rating': rating,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      },
    );

    if (data is Map && data['data'] is Map) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }

    throw _invalidResponse;
  }
}
