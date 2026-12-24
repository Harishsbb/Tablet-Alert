import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// App-wide constants, Hive box keys, asset paths, and theme aliases.
/// Visual tokens live in `lib/theme/` (`AppColors`, `AppSpacing`, `AppTypography`,
/// `AppTheme`).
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

  // Legacy color aliases forwarded to centralized AppColors tokens.
  static const Color white = AppColors.surface;
  static const Color textDark = AppColors.textPrimary;
  static const Color textMuted = AppColors.textSecondary;
  static const Color successGreen = AppColors.success;
  static const Color successGreenBg = AppColors.successBg;
  static const Color urgentRed = AppColors.error;
  static const Color urgentOrange = AppColors.warning;
  static const Color urgentBg = AppColors.warningBg;
  static const Color urgentRedBg = AppColors.errorBg;

  static ThemeData buildTheme() => AppTheme.materialLight;
}
