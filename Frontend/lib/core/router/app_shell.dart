import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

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

  @override
  Widget build(BuildContext context) {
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
              children: [
                _Tab(
                  icon: Icons.home_outlined,
                  label: 'BERANDA',
                  active: currentIndex == 0,
                  onTap: () => onTap(0),
                ),
                _Tab(
                  icon: Icons.calendar_month_outlined,
                  label: 'JADWAL',
                  active: currentIndex == 1,
                  onTap: () => onTap(1),
                ),
                _Tab(
                  icon: Icons.videocam_outlined,
                  label: 'KELAS LIVE',
                  active: currentIndex == 2,
                  onTap: () => onTap(2),
                ),
                _Tab(
                  icon: Icons.person_outlined,
                  label: 'AKUN',
                  active: currentIndex == 3,
                  onTap: () => onTap(3),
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
