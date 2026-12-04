import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/session_repository.dart';

final sessionDetailProvider = FutureProvider.family
    .autoDispose<Map<String, dynamic>, String>((ref, sessionId) async {
      return ref.watch(sessionRepositoryProvider).detail(sessionId);
    });
