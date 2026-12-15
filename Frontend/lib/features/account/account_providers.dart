import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_provider.dart';
import '../auth/user_role.dart';
import 'data/account_repository.dart';

/// Statistik akun; UI memilih blok sesuai role pengguna.
final accountStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  final loggedIn = ref.watch(authStateProvider).value != null;
  if (!loggedIn) return const <String, dynamic>{};

  return ref.watch(accountRepositoryProvider).stats();
});

/// Aktivitas halaman pertama mengikuti role pengguna, bukan mode pilihan.
final accountActivityProvider = FutureProvider.autoDispose<AccountActivityData>(
  (ref) async {
    final role = userRoleOf(ref.watch(profileProvider).value);

    final response = await ref.watch(accountRepositoryProvider).activity();

    return AccountActivityData.fromResponse(
      response,
      role.isTutor ? 'tutor' : 'student',
    );
  },
);
