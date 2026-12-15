import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../../features/auth/user_role.dart';
import 'user_avatar.dart';

/// Header halaman desktop: judul rata kiri, aksi opsional, dan chip akun.
class DesktopPageHeader extends StatelessWidget {
  final String title;
  final Widget? action;
  final Map<String, dynamic>? user;

  const DesktopPageHeader({
    super.key,
    required this.title,
    this.action,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppText.headlineLg,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (action != null) ...[const SizedBox(width: 16), action!],
        const SizedBox(width: 16),
        _DesktopAccountChip(user: user),
      ],
    );
  }
}

class _DesktopAccountChip extends StatelessWidget {
  final Map<String, dynamic>? user;

  const _DesktopAccountChip({required this.user});

  @override
  Widget build(BuildContext context) {
    final name = user?['name']?.toString() ?? 'Akun';
    final avatarUrl = user?['avatar_url']?.toString();
    final role = userRoleOf(user);

    return GestureDetector(
      onTap: () => context.go('/akun'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border.all(color: AppColors.black, width: 3),
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [
            BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            UserAvatar(name: name, avatarUrl: avatarUrl, size: 32),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: Text(
                name,
                style: AppText.labelMd,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: role.isTutor
                    ? AppColors.primary
                    : role.isAdmin
                    ? AppColors.alert
                    : AppColors.secondary,
                border: Border.all(color: AppColors.black, width: 2),
                borderRadius: BorderRadius.circular(2),
              ),
              child: Text(
                role.label,
                style: AppText.labelSm.copyWith(
                  color: role.isStudent ? AppColors.black : AppColors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kontrol segmen ringkas yang tidak membentang selebar halaman.
class DesktopSegmentedControl extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final double width;

  const DesktopSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.width = 360,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Row(
        children: [
          for (var index = 0; index < labels.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(index),
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selectedIndex == index
                        ? AppColors.primary
                        : AppColors.white,
                    border: Border.all(color: AppColors.black, width: 3),
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: selectedIndex == index
                        ? const [
                            BoxShadow(
                              color: AppColors.black,
                              offset: Offset(4, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    labels[index],
                    style: AppText.labelLg.copyWith(
                      color: selectedIndex == index
                          ? AppColors.white
                          : AppColors.black,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Judul bagian dengan aksen batang seperti di Beranda.
class DesktopSectionHeader extends StatelessWidget {
  final String title;
  final int count;

  const DesktopSectionHeader({super.key, required this.title, this.count = 0});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 24,
          margin: const EdgeInsets.only(right: 8),
          color: AppColors.primary,
          foregroundDecoration: BoxDecoration(
            border: Border.all(color: AppColors.black, width: 2),
          ),
        ),
        Flexible(
          child: Text(
            title,
            style: AppText.headlineMd,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (count > 0) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.secondary,
              border: Border.all(color: AppColors.black, width: 2),
            ),
            child: Text('$count', style: AppText.labelSm),
          ),
        ],
      ],
    );
  }
}
