import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/responsive_content.dart';
import '../auth/auth_provider.dart';

class AdminShell extends ConsumerWidget {
  final String location;
  final Widget child;

  const AdminShell({super.key, required this.location, required this.child});

  static const _items = [
    (
      path: '/admin',
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard,
      label: 'DASHBOARD',
    ),
    (
      path: '/admin/verifikasi',
      icon: Icons.verified_user_outlined,
      activeIcon: Icons.verified_user,
      label: 'VERIFIKASI',
    ),
    (
      path: '/admin/pengguna',
      icon: Icons.people_outline,
      activeIcon: Icons.people,
      label: 'PENGGUNA',
    ),
    (
      path: '/admin/sesi',
      icon: Icons.calendar_month_outlined,
      activeIcon: Icons.calendar_month,
      label: 'SESI',
    ),
    (
      path: '/admin/transaksi',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long,
      label: 'TRANSAKSI',
    ),
  ];

  int get _currentIndex {
    for (var i = _items.length - 1; i >= 0; i--) {
      final path = _items[i].path;
      if (path == '/admin' ? location == '/admin' : location.startsWith(path)) {
        return i;
      }
    }
    return 0;
  }

  String get _title => _items[_currentIndex].label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final email = user?['email']?.toString() ?? 'admin@ajarin.id';
    final name = user?['name']?.toString() ?? 'Admin';

    Future<void> signOut() => ref.read(authStateProvider.notifier).signOut();

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= AppBreakpoints.desktop;

        if (!desktop) {
          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              backgroundColor: AppColors.white,
              elevation: 0,
              automaticallyImplyLeading: false,
              shape: const Border(
                bottom: BorderSide(color: AppColors.black, width: 3),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.alert,
                      border: Border.all(color: AppColors.black, width: 2),
                    ),
                    child: Text(
                      'ADMIN',
                      style: AppText.labelSm.copyWith(color: AppColors.white),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(_title, style: AppText.headlineMd),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Keluar',
                  onPressed: signOut,
                  icon: const Icon(Icons.logout, color: AppColors.black),
                ),
                const SizedBox(width: 4),
              ],
            ),
            body: SafeArea(top: false, child: child),
            bottomNavigationBar: Container(
              decoration: const BoxDecoration(
                color: AppColors.background,
                border: Border(
                  top: BorderSide(color: AppColors.black, width: 3),
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: List.generate(_items.length, (index) {
                      final item = _items[index];
                      return _AdminTab(
                        icon: index == _currentIndex
                            ? item.activeIcon
                            : item.icon,
                        label: item.label,
                        active: index == _currentIndex,
                        onTap: () => context.go(item.path),
                      );
                    }),
                  ),
                ),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Sidebar(
                  currentIndex: _currentIndex,
                  name: name,
                  email: email,
                  onTap: (index) => context.go(_items[index].path),
                  onSignOut: signOut,
                ),
                Expanded(child: CenteredMaxWidth(maxWidth: 1400, child: child)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Sidebar extends StatelessWidget {
  final int currentIndex;
  final String name;
  final String email;
  final ValueChanged<int> onTap;
  final VoidCallback onSignOut;

  const _Sidebar({
    required this.currentIndex,
    required this.name,
    required this.email,
    required this.onTap,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 236,
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(right: BorderSide(color: AppColors.black, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.alert,
                    border: Border.all(color: AppColors.black, width: 3),
                    boxShadow: const [
                      BoxShadow(color: AppColors.black, offset: Offset(3, 3)),
                    ],
                  ),
                  child: Text(
                    'ADMIN',
                    style: AppText.labelLg.copyWith(color: AppColors.white),
                  ),
                ),
                const SizedBox(width: 10),
                Text('AJARIN', style: AppText.headlineMd),
              ],
            ),
          ),
          const Divider(height: 3, thickness: 3, color: AppColors.black),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: List.generate(AdminShell._items.length, (index) {
                final item = AdminShell._items[index];
                final active = currentIndex == index;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: GestureDetector(
                    onTap: () => onTap(index),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: active ? AppColors.primary : Colors.transparent,
                        border: Border.all(
                          color: active ? AppColors.black : Colors.transparent,
                          width: 3,
                        ),
                        boxShadow: active
                            ? const [
                                BoxShadow(
                                  color: AppColors.black,
                                  offset: Offset(3, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            active ? item.activeIcon : item.icon,
                            size: 20,
                            color: active ? AppColors.white : AppColors.black,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.label,
                              style: AppText.labelMd.copyWith(
                                color: active
                                    ? AppColors.white
                                    : AppColors.black,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const Divider(height: 3, thickness: 3, color: AppColors.black),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  name,
                  style: AppText.labelLg,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  email,
                  style: AppText.bodySm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),
                NeoBoxWhiteButton(
                  label: 'KELUAR',
                  icon: Icons.logout,
                  onTap: onSignOut,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tombol putih berbingkai untuk aksi sekunder di sidebar admin.
class NeoBoxWhiteButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const NeoBoxWhiteButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border.all(color: AppColors.black, width: 2),
          boxShadow: const [
            BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16),
            const SizedBox(width: 8),
            Text(label, style: AppText.labelMd),
          ],
        ),
      ),
    );
  }
}

class _AdminTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _AdminTab({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 32,
            decoration: BoxDecoration(
              color: active ? AppColors.primary : Colors.transparent,
              border: Border.all(
                color: active ? AppColors.black : Colors.transparent,
                width: active ? 3 : 0,
              ),
              borderRadius: BorderRadius.circular(4),
              boxShadow: active
                  ? const [
                      BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
                    ]
                  : [],
            ),
            child: Icon(
              icon,
              size: 20,
              color: active ? AppColors.white : AppColors.black,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppText.labelSm.copyWith(
              fontSize: 9,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
