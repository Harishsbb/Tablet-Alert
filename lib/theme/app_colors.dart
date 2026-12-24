import 'package:material_ui/material_ui.dart';

/// Centralized color tokens for Tablet Alert's Editorial Clinical Minimalism:
/// Warm off-white canvas, flat white grouped surfaces, hairline borders,
/// restrained Forest Green focal anchor, and Electric Lime action highlights.
class AppColors {
  AppColors._();

  // Brand Core
  static const Color forestGreen = Color(0xFF263B32);
  static const Color deepGreen = Color(0xFF1D3028);
  static const Color electricLime = Color(0xFF8AD414);
  static const Color softLime = Color(0xFFB5EB69);
  static const Color limeTint = Color(0xFFEFF8E0);

  // Neutral Surfaces
  static const Color background = Color(0xFFF5F6F3);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFECEFE9);
  static const Color surfaceSubtle = Color(0xFFF9FAF8);
  static const Color forestSurfaceElevated = Color(0xFF30493E);

  // Typography
  static const Color textPrimary = Color(0xFF1F2B26);
  static const Color textSecondary = Color(0xFF6B7770);
  static const Color textDisabled = Color(0xFFA2ABA5);
  static const Color textOnDark = Color(0xFFFFFFFF);
  static const Color textOnDarkMuted = Color(0xFFBFCCC5);
  static const Color textOnLime = Color(0xFF1A2B23);

  // Hairline Borders & Dividers
  static const Color border = Color(0xFFE4E8E2);
  static const Color borderStrong = Color(0xFFCFD6CE);
  static const Color borderOnDark = Color(0xFF385247);

  // Status Semantics (always paired with icon + text label)
  static const Color success = Color(0xFF237A5E);
  static const Color successBg = Color(0xFFE7F3EE);
  static const Color warning = Color(0xFFC48A2D);
  static const Color warningBg = Color(0xFFFAF2E3);
  static const Color error = Color(0xFFBE4E4E);
  static const Color errorBg = Color(0xFFF9ECEC);
  static const Color info = Color(0xFF567D92);
  static const Color infoBg = Color(0xFFECF2F5);

  // Minimal ambient shadow reserved strictly for focal elements / overlays
  static const Color shadow = Color(0x0A1D3028);
  static const Color navShadow = Color(0x141D3028);
}
