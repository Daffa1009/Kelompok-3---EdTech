import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/network/api_client.dart';
import 'core/network/api_status_badge.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_colors.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  if (apiBaseUrl.isEmpty) {
    throw FlutterError(
      'API_BASE_URL belum diisi.\n'
      'Jalankan dengan: flutter run --dart-define-from-file=.env.json\n'
      'Atau gunakan konfigurasi "Ajarin (dev)" di VS Code.',
    );
  }

  runApp(const ProviderScope(child: AjarinApp()));
}

class AjarinApp extends ConsumerWidget {
  const AjarinApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'Ajarin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
      ),
      routerConfig: router,
      builder: (context, child) => Stack(
        children: [
          child ?? const SizedBox.shrink(),
          if (kDebugMode)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(child: Center(child: ApiStatusBadge())),
            ),
        ],
      ),
    );
  }
}
