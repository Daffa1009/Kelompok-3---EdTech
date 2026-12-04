import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppText {
  static TextStyle _base(double size, double height, FontWeight w,
          {double ls = 0}) =>
      GoogleFonts.spaceGrotesk(
        fontSize: size,
        height: height / size,
        fontWeight: w,
        letterSpacing: ls,
        color: AppColors.black,
      );

  static final headlineXl = _base(28, 34, FontWeight.w700, ls: -0.03 * 28);
  static final headlineLg = _base(22, 28, FontWeight.w700, ls: -0.02 * 22);
  static final headlineMd = _base(20, 26, FontWeight.w700, ls: -0.01 * 20);
  static final bodyLg = _base(16, 24, FontWeight.w500);
  static final bodyMd = _base(14, 20, FontWeight.w500);
  static final bodySm = _base(12, 16, FontWeight.w500);
  static final labelLg = _base(14, 18, FontWeight.w700, ls: 0.02 * 14);
  static final labelMd = _base(12, 16, FontWeight.w700, ls: 0.04 * 12);
  static final labelSm = _base(10, 12, FontWeight.w700, ls: 0.06 * 10);
}
