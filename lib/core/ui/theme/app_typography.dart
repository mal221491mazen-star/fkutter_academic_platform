import 'package:flutter/material.dart';

/// Cairo variable font typography scale ported from Kotlin `core/ui/theme/Type.kt`.
abstract final class AppTypography {
  static const String fontFamily = 'Cairo';

  static TextStyle _cairo({
    required double fontSize,
    required double lineHeight,
    required FontWeight fontWeight,
    required double weightAxis,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      height: lineHeight / fontSize,
      fontWeight: fontWeight,
      fontVariations: [FontVariation('wght', weightAxis)],
    );
  }

  static TextTheme get textTheme => TextTheme(
        displayLarge: _cairo(
          fontSize: 57,
          lineHeight: 64,
          fontWeight: FontWeight.w700,
          weightAxis: 700,
        ),
        displayMedium: _cairo(
          fontSize: 45,
          lineHeight: 52,
          fontWeight: FontWeight.w700,
          weightAxis: 700,
        ),
        displaySmall: _cairo(
          fontSize: 30,
          lineHeight: 38,
          fontWeight: FontWeight.w700,
          weightAxis: 700,
        ),
        headlineLarge: _cairo(
          fontSize: 32,
          lineHeight: 40,
          fontWeight: FontWeight.w700,
          weightAxis: 700,
        ),
        headlineMedium: _cairo(
          fontSize: 24,
          lineHeight: 32,
          fontWeight: FontWeight.w700,
          weightAxis: 700,
        ),
        headlineSmall: _cairo(
          fontSize: 20,
          lineHeight: 28,
          fontWeight: FontWeight.w700,
          weightAxis: 700,
        ),
        titleLarge: _cairo(
          fontSize: 18,
          lineHeight: 26,
          fontWeight: FontWeight.w600,
          weightAxis: 600,
        ),
        titleMedium: _cairo(
          fontSize: 16,
          lineHeight: 24,
          fontWeight: FontWeight.w600,
          weightAxis: 600,
        ),
        titleSmall: _cairo(
          fontSize: 14,
          lineHeight: 20,
          fontWeight: FontWeight.w500,
          weightAxis: 500,
        ),
        bodyLarge: _cairo(
          fontSize: 16,
          lineHeight: 24,
          fontWeight: FontWeight.w400,
          weightAxis: 400,
        ),
        bodyMedium: _cairo(
          fontSize: 14,
          lineHeight: 22,
          fontWeight: FontWeight.w400,
          weightAxis: 400,
        ),
        bodySmall: _cairo(
          fontSize: 12,
          lineHeight: 18,
          fontWeight: FontWeight.w400,
          weightAxis: 400,
        ),
        labelLarge: _cairo(
          fontSize: 14,
          lineHeight: 20,
          fontWeight: FontWeight.w600,
          weightAxis: 600,
        ),
        labelMedium: _cairo(
          fontSize: 12,
          lineHeight: 16,
          fontWeight: FontWeight.w500,
          weightAxis: 500,
        ),
        labelSmall: _cairo(
          fontSize: 11,
          lineHeight: 16,
          fontWeight: FontWeight.w500,
          weightAxis: 500,
        ),
      );
}
