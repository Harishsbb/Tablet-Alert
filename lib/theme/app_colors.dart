import 'package:material_ui/material_ui.dart';

/// Centralized color tokens for Tablet Alert's Clinical Minimalism design system:
/// Forest Green + Electric Lime + Warm Off-White surfaces.
///
/// Screens and domain components should always reference these tokens (or
/// `context.theme.colors`) instead of hardcoding hex literals.
class AppColors {
  AppColors._();

  // Brand Core
  static const Color forestGreen = Color(0xFF263B32);
  static const Color deepGreen = Color(0xFF1D3028);
  static const Color electricLime = Color(0xFF8AD414);
  static const Color softLime = Color(0xFFB5EB69);
  static const Color limeTint = Color(0xFFEFF9DF);

  // Neutral Surfaces
  static const Color background = Color(0xFFF5F6F3);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFEEF1EC);
  static const Color forestSurfaceElevated = Color(0xFF314A3F);

  // Typography
  static const Color textPrimary = Color(0xFF26332D);
  static const Color textSecondary = Color(0xFF77847D);
  static const Color textDisabled = Color(0xFFA5ADA7);
  static const Color textOnDark = Color(0xFFFFFFFF);
  static const Color textOnDarkMuted = Color(0xFFC5D0CA);
  static const Color textOnLime = Color(0xFF1D3028);

  // Borders & Dividers
  static const Color border = Color(0xFFE7EBE7);
  static const Color borderStrong = Color(0xFFD2DAD3);
  static const Color borderOnDark = Color(0xFF3B5549);

  // Status Semantics (pair with icons and labels — never rely on color alone)
  static const Color success = Color(0xFF278568);
  static const Color successBg = Color(0xFFE6F3EE);
  static const Color warning = Color(0xFFD69B43);
  static const Color warningBg = Color(0xFFFBF3E4);
  static const Color error = Color(0xFFC85B5B);
  static const Color errorBg = Color(0xFFFAEAEA);
  static const Color info = Color(0xFF648CA0);
  static const Color infoBg = Color(0xFFECF2F5);

  // Subtle ambient shadow for elevated white cards
  static const Color shadow = Color(0x0D1D3028);
  static const Color navShadow = Color(0x2E1D3028);
}
