import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/account/account_activity_screen.dart';
import '../../features/account/account_screen.dart';
import '../../features/account/edit_profile_screen.dart';
import '../../features/admin/admin_dashboard_screen.dart';
import '../../features/admin/admin_sessions_screen.dart';
import '../../features/admin/admin_shell.dart';
import '../../features/admin/admin_transactions_screen.dart';
import '../../features/admin/admin_users_screen.dart';
import '../../features/admin/admin_verification_screen.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/user_role.dart';
import '../../features/live_class/live_class_screen.dart';
import '../../features/live_class/live_classes_screen.dart';
import '../../features/participants/participants_screen.dart';
import '../../features/payment/checkout_screen.dart';
import '../../features/payment/payment_status_screen.dart';
import '../../features/reviews/review_form_screen.dart';
import '../../features/sessions/create_session_screen.dart';
import '../../features/sessions/home_screen.dart';
import '../../features/sessions/my_sessions_screen.dart';
import '../../features/sessions/session_detail_screen.dart';
import '../../features/students/student_profile_screen.dart';
import '../../features/tutors/tutor_profile_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'app_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      // Selama sesi dipulihkan (atau refresh profil), jangan pindahkan halaman
      // supaya pengguna yang sudah login tidak terlempar ke layar masuk.
      if (authState.isLoading) return null;

      final profile = authState.value;
      final loggedIn = profile != null;
      final role = userRoleOf(profile);
      final location = state.matchedLocation;
      final isAdminArea = location.startsWith('/admin');

      if (!loggedIn) {
        return location == '/login' ? null : '/login';
      }

      if (location == '/' || location == '/login') {
        return role.isAdmin ? '/admin' : '/beranda';
      }

      if (role.isAdmin) {
        return isAdminArea ? null : '/admin';
      }

      if (isAdminArea) return '/beranda';

      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const _SplashScreen()),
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
      ShellRoute(
        builder: (context, state, child) =>
            AdminShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: '/admin',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: AdminDashboardScreen()),
          ),
          GoRoute(
            path: '/admin/verifikasi',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: AdminVerificationScreen()),
          ),
          GoRoute(
            path: '/admin/pengguna',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: AdminUsersScreen()),
          ),
          GoRoute(
            path: '/admin/sesi',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: AdminSessionsScreen()),
          ),
          GoRoute(
            path: '/admin/transaksi',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: AdminTransactionsScreen()),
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
          final kind = params['kind'] == 'reviews'
              ? AccountActivityKind.reviews
              : AccountActivityKind.sessions;

          return AccountActivityScreen(kind: kind);
        },
      ),
      GoRoute(
        path: '/buat-sesi',
        redirect: (context, state) {
          final profile = ref.read(authStateProvider).value;
          return isApprovedTutorOf(profile) ? null : '/jadwal';
        },
        builder: (context, state) => const CreateSessionScreen(),
      ),
      GoRoute(
        path: '/sesi/:id',
        builder: (context, state) =>
            SessionDetailScreen(sessionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/peserta/:id',
        builder: (context, state) =>
            ParticipantsScreen(sessionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/siswa/:id',
        builder: (context, state) =>
            StudentProfileScreen(studentId: state.pathParameters['id']!),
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

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Ajarin', style: AppText.headlineXl),
            const SizedBox(height: 16),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                color: AppColors.primary,
                strokeWidth: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
