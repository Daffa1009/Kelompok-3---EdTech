import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'ping_provider.dart';

/// Badge kecil hasil pengecekan `/api/ping`. Hanya tampil di mode debug.
class ApiStatusBadge extends ConsumerWidget {
  const ApiStatusBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!kDebugMode) return const SizedBox.shrink();

    final ping = ref.watch(pingProvider);

    return IgnorePointer(
      child: ping.when(
        loading: () => const _Badge(
          text: 'MENGHUBUNGI API...',
          color: AppColors.white,
        ),
        error: (_, _) => const _Badge(
          text: 'API OFFLINE',
          color: AppColors.alert,
        ),
        data: (status) => _Badge(
          text: 'API ${status.toUpperCase()}',
          color: AppColors.success,
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: AppColors.black, width: 2),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
        ],
      ),
      child: Text(text, style: AppText.labelSm),
    );
  }
}
