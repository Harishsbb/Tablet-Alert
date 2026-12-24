import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'app_surface_card.dart';

/// Chronological reminder item used in the Reminders tab for dose reminders,
/// 6-day refill countdown alerts, and doctor checkups.
class ReminderTimelineItem extends StatelessWidget {
  const ReminderTimelineItem({
    super.key,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.dateLabel,
    required this.isUrgent,
    required this.isToday,
    required this.onTap,
  });

  /// 'Medicine', 'Expiry', or 'Checkup'
  final String kind;
  final String title;
  final String subtitle;
  final String dateLabel;
  final bool isUrgent;
  final bool isToday;
  final VoidCallback onTap;

  IconData get _icon {
    if (kind == 'Checkup') return FLucideIcons.hospital;
    if (isUrgent) return FLucideIcons.triangleAlert;
    return FLucideIcons.pill;
  }

  Color get _accent {
    if (isUrgent) return AppColors.error;
    if (kind == 'Checkup') return AppColors.info;
    return AppColors.forestGreen;
  }

  Color get _tint {
    if (isUrgent) return AppColors.errorBg;
    if (kind == 'Checkup') return AppColors.infoBg;
    return AppColors.limeTint;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: AppSurfaceCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.sm),
        backgroundColor: isUrgent && isToday
            ? AppColors.errorBg
            : AppColors.surface,
        borderColor: isUrgent && isToday
            ? AppColors.error.withValues(alpha: 0.35)
            : AppColors.border,
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _tint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(_icon, size: 19, color: _accent),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.subtitle.copyWith(fontSize: 15),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isUrgent ? FontWeight.w700 : FontWeight.w400,
                      color: isUrgent
                          ? AppColors.error
                          : AppColors.textSecondary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: isToday
                    ? (isUrgent ? AppColors.error : AppColors.forestGreen)
                    : AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              ),
              child: Text(
                dateLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isToday
                      ? AppColors.textOnDark
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
