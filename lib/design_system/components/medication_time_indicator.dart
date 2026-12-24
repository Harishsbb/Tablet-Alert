import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/constants.dart';
import '../../utils/date_utils.dart';

/// Displays a medication time-of-day slot (Morning / Evening / Night) using
/// a consistent Lucide outline icon, slot label, and formatted clock time.
class MedicationTimeIndicator extends StatelessWidget {
  const MedicationTimeIndicator({
    super.key,
    required this.slot,
    required this.minutesSinceMidnight,
    this.compact = false,
  });

  final String slot;
  final int minutesSinceMidnight;
  final bool compact;

  String get _displayLabel =>
      slot == AppConstants.slotAfternoon ? 'Evening' : slot;

  IconData get _icon {
    switch (slot) {
      case AppConstants.slotMorning:
        return FLucideIcons.sunrise;
      case AppConstants.slotAfternoon:
        return FLucideIcons.sun;
      case AppConstants.slotNight:
        return FLucideIcons.moon;
      default:
        return FLucideIcons.clock;
    }
  }

  Color get _iconColor {
    switch (slot) {
      case AppConstants.slotMorning:
        return AppColors.warning;
      case AppConstants.slotAfternoon:
        return AppColors.success;
      case AppConstants.slotNight:
        return AppColors.info;
      default:
        return AppColors.forestGreen;
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeText = AppDateUtils.formatMinutes(minutesSinceMidnight);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.xs : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: compact ? 13 : 14, color: _iconColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              '$_displayLabel · $timeText',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 11.5 : 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Helper exposing the canonical Lucide icon for any slot name.
  static IconData iconForSlot(String slot) {
    switch (slot) {
      case AppConstants.slotMorning:
        return FLucideIcons.sunrise;
      case AppConstants.slotAfternoon:
        return FLucideIcons.sun;
      case AppConstants.slotNight:
        return FLucideIcons.moon;
      default:
        return FLucideIcons.clock;
    }
  }
}
