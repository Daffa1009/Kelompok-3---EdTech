import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

final subjectsRepositoryProvider = Provider<SubjectsRepository>(
  (ref) => SubjectsRepository(ref.watch(apiClientProvider)),
);

/// Daftar mata pelajaran resmi dari `GET /subjects`.
class SubjectsRepository {
  SubjectsRepository(this._client);

  final ApiClient _client;

  static const _invalidResponse = ApiException(
    message: 'Daftar mata pelajaran tidak valid.',
    code: 'invalid_response',
  );

  Future<List<String>> list() async {
    final data = await _client.get('/subjects');

    if (data is Map && data['data'] is List) {
      return (data['data'] as List)
          .map((item) => item.toString())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }

    throw _invalidResponse;
  }
}

final subjectsProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref.watch(subjectsRepositoryProvider).list(),
);
