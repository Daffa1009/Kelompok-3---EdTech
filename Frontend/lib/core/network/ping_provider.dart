import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';

/// Memanggil `GET /api/ping` untuk memastikan backend terjangkau.
final pingProvider = FutureProvider<String>((ref) async {
  final data = await ref.watch(apiClientProvider).get('/ping');

  if (data is Map && data['data'] is Map) {
    final status = (data['data'] as Map)['status'];
    if (status is String) return status;
  }

  return 'ok';
});
