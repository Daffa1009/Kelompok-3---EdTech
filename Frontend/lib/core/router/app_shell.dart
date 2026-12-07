import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/responsive_content.dart';

class AppShell extends StatelessWidget {
  final int currentIndex;
  final Widget child;
  final ValueChanged<int> onTap;

  const AppShell({
    super.key,
    required this.currentIndex,
    required this.child,
    required this.onTap,
  });

  static const _items = [
    (icon: Icons.home_outlined, activeIcon: Icons.home, label: 'BERANDA'),
    (
      icon: Icons.calendar_month_outlined,
      activeIcon: Icons.calendar_month,
      label: 'JADWAL',
    ),
    (
      icon: Icons.videocam_outlined,
      activeIcon: Icons.videocam,
      label: 'KELAS LIVE',
    ),
    (icon: Icons.person_outlined, activeIcon: Icons.person, label: 'AKUN'),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useDesktopNav = constraints.maxWidth >= AppBreakpoints.tablet;

        if (useDesktopNav) {
          return Scaffold(
            backgroundColor: AppColors.background,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _TopNavigation(
                    currentIndex: currentIndex,
                    onTap: onTap,
                    items: _items,
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          body: child,
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              color: AppColors.background,
              border: Border(top: BorderSide(color: AppColors.black, width: 3)),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(_items.length, (index) {
                    final item = _items[index];
                    return _Tab(
                      icon: item.icon,
                      label: item.label,
                      active: currentIndex == index,
                      onTap: () => onTap(index),
                    );
                  }),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TopNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<({IconData icon, IconData activeIcon, String label})> items;

  const _TopNavigation({
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.black, width: 3)),
        boxShadow: [BoxShadow(color: AppColors.black, offset: Offset(0, 4))],
      ),
      child: SafeArea(
        bottom: false,
        child: CenteredMaxWidth(
          maxWidth: AppBreakpoints.maxContentWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    border: Border.all(color: AppColors.black, width: 3),
                    boxShadow: const [
                      BoxShadow(color: AppColors.black, offset: Offset(3, 3)),
                    ],
                  ),
                  child: Text(
                    'AJARIN.ID',
                    style: AppText.labelLg.copyWith(color: AppColors.white),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(items.length, (index) {
                        final item = items[index];
                        final active = currentIndex == index;

                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: GestureDetector(
                            onTap: () => onTap(index),
                            behavior: HitTestBehavior.opaque,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 120),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.primary
                                    : Colors.transparent,
                                border: Border.all(
                                  color: active
                                      ? AppColors.black
                                      : Colors.transparent,
                                  width: 3,
                                ),
                                borderRadius: BorderRadius.circular(4),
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
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    active ? item.activeIcon : item.icon,
                                    size: 18,
                                    color: active
                                        ? AppColors.white
                                        : AppColors.black,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    item.label,
                                    style: AppText.labelMd.copyWith(
                                      color: active
                                          ? AppColors.white
                                          : AppColors.black,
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
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _Tab({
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
              size: 22,
              color: active ? AppColors.white : AppColors.black,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppText.labelSm.copyWith(
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
