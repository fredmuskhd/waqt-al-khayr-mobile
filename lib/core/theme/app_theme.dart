import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

abstract final class AppColors {
  static const forest = Color(0xFF176B53);
  static const green = Color(0xFF27856A);
  static const ivory = Color(0xFFF3EFE5);
  static const gold = Color(0xFFD9A85C);
  static const ink = Color(0xFF172B26);
  static const muted = Color(0xFF71807B);
  static const line = Color(0xFFE5E9E6);
  static const surface = Color(0xFFFFFFFF);
  static const error = Color(0xFFB34343);
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;
}

abstract final class AppRadii {
  static const sm = 10.0;
  static const md = 16.0;
  static const lg = 22.0;
  static const xl = 28.0;
}

abstract final class AppTypography {
  static const family = 'Inter';

  static const headlineLarge = TextStyle(
    fontFamily: family,
    color: AppColors.ink,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 1.12,
  );
  static const headlineMedium = TextStyle(
    fontFamily: family,
    color: AppColors.ink,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  static const titleLarge = TextStyle(
    fontFamily: family,
    color: AppColors.ink,
    fontSize: 18,
    fontWeight: FontWeight.w700,
  );
  static const bodyLarge = TextStyle(
    fontFamily: family,
    color: AppColors.ink,
    fontSize: 15,
    height: 1.5,
  );
  static const bodyMedium = TextStyle(
    fontFamily: family,
    color: AppColors.muted,
    fontSize: 14,
    height: 1.45,
  );
}

abstract final class AppTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.forest,
      primary: AppColors.forest,
      secondary: AppColors.gold,
      surface: AppColors.surface,
      error: AppColors.error,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.ivory,
      cupertinoOverrideTheme: const CupertinoThemeData(
        primaryColor: AppColors.forest,
        scaffoldBackgroundColor: AppColors.ivory,
        barBackgroundColor: AppColors.surface,
        textTheme: CupertinoTextThemeData(
          textStyle: AppTypography.bodyLarge,
          navTitleTextStyle: AppTypography.titleLarge,
          navLargeTitleTextStyle: AppTypography.headlineLarge,
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: AppTypography.headlineLarge,
        headlineMedium: AppTypography.headlineMedium,
        titleLarge: AppTypography.titleLarge,
        bodyLarge: AppTypography.bodyLarge,
        bodyMedium: AppTypography.bodyMedium,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: const TextStyle(color: AppColors.muted),
        prefixIconColor: AppColors.muted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.green, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.forest,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
    );
  }
}
