import 'package:flutter/material.dart';

/// App-wide constants, accessible color palette, bundled asset paths, and
/// elderly-friendly Material 3 theme matching the Mom & Dad Health Reminder UI.
class AppConstants {
  AppConstants._();

  static const String appName = 'Tablet Alert';

  static const String parentMom = 'Mom';
  static const String parentDad = 'Dad';
  static const List<String> parents = [parentMom, parentDad];

  static const String freqDaily = 'Daily';
  static const String freqWeekly = 'Weekly';
  static const String freqCustom = 'Custom';
  static const List<String> repeatFrequencies = [
    freqDaily,
    freqWeekly,
    freqCustom,
  ];

  // Time-of-day slots for multi-time medicine schedules
  static const String slotMorning = 'Morning';
  static const String slotAfternoon = 'Afternoon';
  static const String slotNight = 'Night';
  static const List<String> timeSlots = [
    slotMorning,
    slotAfternoon,
    slotNight,
  ];

  static const Map<String, int> defaultSlotMinutes = {
    slotMorning: 8 * 60, // 8:00 AM
    slotAfternoon: 13 * 60, // 1:00 PM
    slotNight: 21 * 60, // 9:00 PM
  };

  // Bundled offline UI illustrations
  static const String appLogoAsset = 'assets/images/app_logo.png';
  static const String parentsHeaderAsset = 'assets/images/parents_header.png';
  static const String momAvatarAsset = 'assets/images/mom_avatar.png';
  static const String dadAvatarAsset = 'assets/images/dad_avatar.png';

  // Hive box names
  static const String medicinesBoxName = 'medicines_box';
  static const String historyBoxName = 'medicine_history_box';
  static const String checkupsBoxName = 'checkups_box';
  static const String settingsBoxName = 'app_settings_box';

  // Purple-and-white palette with high-contrast semantic colors
  static const Color primaryPurple = Color(0xFF6A1B9A);
  static const Color vividPurple = Color(0xFF7B2CBF);
  static const Color deepPurple = Color(0xFF4A148C);
  static const Color lightPurple = Color(0xFFF2EBF9);
  static const Color softLavender = Color(0xFFF7F4FB);
  static const Color lavenderBorder = Color(0xFFE3D5F2);
  static const Color white = Color(0xFFFFFFFF);
  static const Color textDark = Color(0xFF1F1629);
  static const Color textMuted = Color(0xFF625673);

  static const Color successGreen = Color(0xFF238636);
  static const Color successGreenBg = Color(0xFFE3F5E8);

  static const Color checkupBlueTint = Color(0xFFEAF0FA);
  static const Color checkupBlueAccent = Color(0xFF3949AB);

  static const Color urgentRed = Color(0xFFC62828);
  static const Color urgentOrange = Color(0xFFD84315);
  static const Color urgentBg = Color(0xFFFCEEE6);
  static const Color urgentRedBg = Color(0xFFFDEAEA);

  static ThemeData buildTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryPurple,
      primary: primaryPurple,
      secondary: vividPurple,
      surface: white,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: softLavender,
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryPurple,
        foregroundColor: white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: white,
        ),
      ),
      cardTheme: CardThemeData(
        color: white,
        elevation: 2,
        shadowColor: primaryPurple.withValues(alpha: 0.10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: lavenderBorder, width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryPurple,
          foregroundColor: white,
          minimumSize: const Size(140, 56),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryPurple,
          minimumSize: const Size(120, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          side: const BorderSide(color: primaryPurple, width: 1.5),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        labelStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: textMuted,
        ),
        hintStyle: TextStyle(
          fontSize: 16,
          color: textMuted.withValues(alpha: 0.65),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: lavenderBorder, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: lavenderBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: primaryPurple, width: 2.2),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: textDark,
        ),
        headlineSmall: TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.w700,
          color: textDark,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: textDark,
        ),
        titleMedium: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: textDark,
        ),
        bodyLarge: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w500,
          color: textDark,
        ),
        bodyMedium: TextStyle(
          fontSize: 15,
          color: textMuted,
        ),
      ),
    );
  }
}
