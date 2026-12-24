import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// Clean chronological reminder row designed for grouped hairline lists.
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

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 12,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isUrgent
                    ? AppColors.errorBg
                    : (kind == 'Checkup'
                          ? AppColors.infoBg
                          : AppColors.surfaceMuted),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(_icon, size: 16, color: _accent),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.subtitle.copyWith(fontSize: 14.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isUrgent ? FontWeight.w600 : FontWeight.w400,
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
            Text(
              dateLabel,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: isToday
                    ? (isUrgent ? AppColors.error : AppColors.forestGreen)
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
