import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/review_repository.dart';

final submitReviewProvider = FutureProvider.family
    .autoDispose<void, Map<String, dynamic>>((ref, params) async {
      await ref
          .watch(reviewRepositoryProvider)
          .submit(
            sessionId: (params['session_id'] ?? params['id']).toString(),
            rating: (params['rating'] as num).toInt(),
            comment: params['comment'] as String?,
          );
    });
