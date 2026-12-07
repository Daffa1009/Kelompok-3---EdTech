import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Titik patah (breakpoint) layout Ajarin.
///
/// Mobile  : < 768px
/// Tablet  : 768px - 1023px
/// Desktop : >= 1024px
class AppBreakpoints {
  static const double tablet = 768;
  static const double desktop = 1024;
  static const double maxContentWidth = 1100;
}

extension AppResponsiveContext on BuildContext {
  double get appWidth => MediaQuery.sizeOf(this).width;

  bool get isMobileLayout => appWidth < AppBreakpoints.tablet;

  bool get isTabletLayout =>
      appWidth >= AppBreakpoints.tablet && appWidth < AppBreakpoints.desktop;

  bool get isDesktopLayout => appWidth >= AppBreakpoints.desktop;

  bool get isWideLayout => appWidth >= AppBreakpoints.tablet;
}

/// Lebar konten yang sudah dipotong ke [maxWidth].
double appContentWidth(
  BuildContext context, {
  double maxWidth = AppBreakpoints.maxContentWidth,
}) {
  return math.min(MediaQuery.sizeOf(context).width, maxWidth);
}

/// Jumlah kolom untuk daftar kartu di dalam konten utama.
int appGridColumns(
  BuildContext context, {
  double maxWidth = AppBreakpoints.maxContentWidth,
}) {
  final width = appContentWidth(context, maxWidth: maxWidth);

  if (width >= AppBreakpoints.desktop) return 3;
  if (width >= AppBreakpoints.tablet) return 2;
  return 1;
}

/// Membungkus halaman agar kontennya tidak melebar penuh di desktop.
class CenteredMaxWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final Alignment alignment;

  const CenteredMaxWidth({
    super.key,
    required this.child,
    this.maxWidth = AppBreakpoints.maxContentWidth,
    this.alignment = Alignment.topCenter,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
