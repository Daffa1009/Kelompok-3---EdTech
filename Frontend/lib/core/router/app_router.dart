import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_provider.dart';
import '../../features/auth/login_screen.dart';
import '../../features/account/account_screen.dart';
import '../../features/account/account_activity_screen.dart';
import '../../features/account/edit_profile_screen.dart';
import '../../features/sessions/my_sessions_screen.dart';
import '../../features/sessions/home_screen.dart';
import '../../features/sessions/create_session_screen.dart';
import '../../features/sessions/session_detail_screen.dart';
import '../../features/live_class/live_class_screen.dart';
import '../../features/live_class/live_classes_screen.dart';
import '../../features/payment/checkout_screen.dart';
import '../../features/payment/payment_status_screen.dart';
import '../../features/reviews/review_form_screen.dart';
import '../../features/tutors/tutor_profile_screen.dart';
import 'app_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/beranda',
    redirect: (context, state) {
      final loggedIn = authState.value != null;
      final onLogin = state.matchedLocation == '/login';

      if (!loggedIn && !onLogin) return '/login';
      if (loggedIn && onLogin) return '/beranda';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      ShellRoute(
        builder: (context, state, child) {
          final location = state.matchedLocation;
          int index = 0;
          if (location.startsWith('/jadwal')) index = 1;
          if (location.startsWith('/kelas-live')) index = 2;
          if (location.startsWith('/akun')) index = 3;

          return AppShell(
            currentIndex: index,
            onTap: (i) {
              const paths = ['/beranda', '/jadwal', '/kelas-live', '/akun'];
              context.go(paths[i]);
            },
            child: child,
          );
        },
        routes: [
          GoRoute(
            path: '/beranda',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: HomeScreen()),
          ),
          GoRoute(
            path: '/jadwal',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: MySessionsScreen()),
          ),
          GoRoute(
            path: '/kelas-live',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: LiveClassesScreen()),
          ),
          GoRoute(
            path: '/akun',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: AccountScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/akun/edit',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/akun/aktivitas',
        builder: (context, state) {
          final extra = state.extra;
          final params = extra is Map ? extra : const {};
          final mode = params['mode'] == 'tutor' ? 'tutor' : 'student';
          final kind = params['kind'] == 'reviews'
              ? AccountActivityKind.reviews
              : AccountActivityKind.sessions;

          return AccountActivityScreen(mode: mode, kind: kind);
        },
      ),
      GoRoute(
        path: '/buat-sesi',
        builder: (context, state) => const CreateSessionScreen(),
      ),
      GoRoute(
        path: '/sesi/:id',
        builder: (context, state) =>
            SessionDetailScreen(sessionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/tutor/:id',
        builder: (context, state) =>
            TutorProfileScreen(tutorId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/checkout/:id',
        builder: (context, state) =>
            CheckoutScreen(sessionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/pembayaran/:id',
        builder: (context, state) {
          final extra = state.extra;
          return PaymentStatusScreen(
            enrollmentId: state.pathParameters['id']!,
            initialData: extra is Map<String, dynamic> ? extra : null,
          );
        },
      ),
      GoRoute(
        path: '/live/:id',
        builder: (context, state) =>
            LiveClassScreen(sessionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/review',
        builder: (context, state) =>
            ReviewFormScreen(session: state.extra as Map<String, dynamic>),
      ),
    ],
  );
});
