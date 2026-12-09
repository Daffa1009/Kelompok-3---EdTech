import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_provider.dart';
import 'data/account_repository.dart';

/// Statistik akun untuk kedua mode. UI memilih blok sesuai mode aktif.
final accountStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  final loggedIn = ref.watch(authStateProvider).value != null;
  if (!loggedIn) return const <String, dynamic>{};

  return ref.watch(accountRepositoryProvider).stats();
});

/// Aktivitas halaman pertama sesuai mode aktif user.
final accountActivityProvider = FutureProvider.autoDispose<AccountActivityData>(
  (ref) async {
    final profile = ref.watch(profileProvider).value;
    final mode = profile?['is_tutor'] == true ? 'tutor' : 'student';

    final response = await ref
        .watch(accountRepositoryProvider)
        .activity(mode: mode);

    return AccountActivityData.fromResponse(response, mode);
  },
);
