import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Material 3 Academic Platform theme ported from Kotlin `core/ui/theme/Theme.kt`.
abstract final class AppTheme {
  static const double radiusSmall = 12;
  static const double radiusMedium = 16;
  static const double radiusLarge = 20;
  static const double radiusExtraLarge = 28;

  static ColorScheme get lightColorScheme => const ColorScheme.light(
        primary: AppColors.deepAcademicTeal,
        onPrimary: AppColors.sandstoneSurface,
        primaryContainer: AppColors.academicTealContainer,
        onPrimaryContainer: AppColors.onAcademicTealContainer,
        secondary: AppColors.warmGold,
        onSecondary: AppColors.sandstoneSurface,
        secondaryContainer: AppColors.warmGoldSoft,
        onSecondaryContainer: AppColors.onWarmGoldContainer,
        tertiary: AppColors.academicTerracotta,
        onTertiary: AppColors.sandstoneSurface,
        tertiaryContainer: AppColors.terracottaContainer,
        onTertiaryContainer: AppColors.onTerracottaContainer,
        surface: AppColors.sandstoneSurface,
        onSurface: AppColors.onSandstone,
        surfaceContainerHighest: AppColors.sandstoneSurfaceVariant,
        onSurfaceVariant: AppColors.onSandstoneMuted,
        outline: AppColors.outlineSandstone,
      );

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        fontFamily: AppTypography.fontFamily,
        colorScheme: lightColorScheme,
        scaffoldBackgroundColor: AppColors.sandstoneBackground,
        textTheme: AppTypography.textTheme.apply(
          bodyColor: AppColors.onSandstone,
          displayColor: AppColors.onSandstone,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.sandstoneBackground,
          foregroundColor: AppColors.onSandstone,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: AppColors.sandstoneSurface,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium),
            side: const BorderSide(color: AppColors.outlineSandstone),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.sandstoneSurface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusSmall),
            borderSide: const BorderSide(color: AppColors.outlineSandstone),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusSmall),
            borderSide: const BorderSide(color: AppColors.outlineSandstone),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusSmall),
            borderSide: const BorderSide(
              color: AppColors.deepAcademicTeal,
              width: 1.5,
            ),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.deepAcademicTeal,
            foregroundColor: AppColors.sandstoneSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusSmall),
            ),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: AppColors.sandstoneSurface,
          indicatorColor: AppColors.academicTealContainer,
          iconTheme: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: AppColors.deepAcademicTeal);
            }
            return const IconThemeData(color: AppColors.onSandstoneMuted);
          }),
        ),
        dividerTheme: const DividerThemeData(
          color: AppColors.outlineSandstone,
          thickness: 1,
          space: 1,
        ),
      );
}
