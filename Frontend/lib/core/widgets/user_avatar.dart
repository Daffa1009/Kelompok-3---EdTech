import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Avatar user bersama sesuai styleguide (border hitam 3px, fallback inisial).
class UserAvatar extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  final double size;
  final bool circle;
  final double borderWidth;
  final double shadowOffset;
  final Color backgroundColor;
  final Color textColor;
  final VoidCallback? onTap;

  const UserAvatar({
    super.key,
    required this.name,
    this.avatarUrl,
    this.size = 48,
    this.circle = true,
    this.borderWidth = 3,
    this.shadowOffset = 0,
    this.backgroundColor = AppColors.secondary,
    this.textColor = AppColors.white,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final trimmedUrl = avatarUrl?.trim();
    final hasImage = trimmedUrl != null && trimmedUrl.isNotEmpty;

    final fallback = Center(
      child: Text(
        _initials(name),
        style: AppText.labelLg.copyWith(
          color: textColor,
          fontSize: (size * 0.36).clamp(11.0, 30.0).toDouble(),
          height: 1,
        ),
      ),
    );

    final content = hasImage
        ? Image.network(
            trimmedUrl,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return fallback;
            },
          )
        : fallback;

    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(4),
        border: Border.all(color: AppColors.black, width: borderWidth),
        boxShadow: shadowOffset > 0
            ? [
                BoxShadow(
                  color: AppColors.black,
                  offset: Offset(shadowOffset, shadowOffset),
                ),
              ]
            : null,
      ),
      child: circle
          ? ClipOval(child: content)
          : ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: content,
            ),
    );

    if (onTap == null) return avatar;

    return GestureDetector(onTap: onTap, child: avatar);
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList(growable: false);

  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();

  return (parts.first.substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}
