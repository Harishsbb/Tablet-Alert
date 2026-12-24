import 'package:flutter/services.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// Centralized Forui + Material bridge theme for Tablet Alert.
class AppTheme {
  AppTheme._();

  /// Primary light Forui theme adapted to Forest Green + Electric Lime.
  static FThemeData get foruiLight {
    final base = FTheme.neutral.light.touch;
    final colors = base.colors.copyWith(
      brightness: Brightness.light,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      background: AppColors.background,
      foreground: AppColors.textPrimary,
      primary: AppColors.forestGreen,
      primaryForeground: AppColors.textOnDark,
      secondary: AppColors.surfaceMuted,
      secondaryForeground: AppColors.textPrimary,
      muted: AppColors.surfaceMuted,
      mutedForeground: AppColors.textSecondary,
      destructive: AppColors.error,
      destructiveForeground: AppColors.textOnDark,
      error: AppColors.error,
      errorForeground: AppColors.textOnDark,
      card: AppColors.surface,
      border: AppColors.border,
    );

    return FThemeData(
      colors: colors,
      touch: true,
    );
  }

  /// Approximate Material 3 theme derived from [foruiLight] for platform
  /// overlays (date/time pickers, snackbars, dialogs) used alongside Forui.
  static ThemeData get materialLight {
    final base = foruiLight.toApproximateMaterialTheme();
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.forestGreen,
      brightness: Brightness.light,
      primary: AppColors.forestGreen,
      onPrimary: AppColors.textOnDark,
      secondary: AppColors.electricLime,
      onSecondary: AppColors.textOnLime,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      error: AppColors.error,
      onError: AppColors.textOnDark,
      outline: AppColors.border,
    );

    return base.copyWith(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      dividerColor: AppColors.border,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.forestGreen,
        foregroundColor: AppColors.textOnDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppColors.textOnDark,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.electricLime,
          foregroundColor: AppColors.textOnLime,
          elevation: 0,
          minimumSize: const Size(120, AppSpacing.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: AppTypography.button,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.forestGreen,
          backgroundColor: AppColors.surface,
          minimumSize: const Size(100, AppSpacing.minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: const BorderSide(color: AppColors.borderStrong, width: 1.2),
          textStyle: AppTypography.button,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.forestGreen,
          minimumSize: const Size(48, AppSpacing.minTouchTarget),
          textStyle: AppTypography.button,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        labelStyle: AppTypography.label.copyWith(fontSize: 14),
        hintStyle: AppTypography.bodyMuted.copyWith(
          color: AppColors.textDisabled,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.border, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.border, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(
            color: AppColors.forestGreen,
            width: 1.8,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.error, width: 1.4),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusHeader),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: AppTypography.display,
        headlineSmall: AppTypography.headline,
        titleLarge: AppTypography.title,
        titleMedium: AppTypography.subtitle,
        bodyLarge: AppTypography.bodyMedium,
        bodyMedium: AppTypography.bodyMuted,
        labelLarge: AppTypography.button,
      ),
    );
  }
}
