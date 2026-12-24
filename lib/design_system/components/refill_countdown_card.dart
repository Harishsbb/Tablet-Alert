import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/medicine.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/date_utils.dart';
import 'app_surface_card.dart';

/// Refill countdown card highlighting medicines ending within the 6-day alert
/// window, paired with explicit icon and text indicators (accessibility-safe).
class RefillCountdownCard extends StatelessWidget {
  const RefillCountdownCard({
    super.key,
    required this.endingSoon,
    required this.referenceDate,
    required this.onTapMedicine,
    required this.onViewAll,
  });

  final List<Medicine> endingSoon;
  final DateTime referenceDate;
  final ValueChanged<Medicine> onTapMedicine;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final soonest = endingSoon.isNotEmpty ? endingSoon.first : null;
    final hasAlert = soonest != null;

    return AppSurfaceCard(
      backgroundColor: hasAlert ? AppColors.errorBg : AppColors.surface,
      borderColor: hasAlert
          ? AppColors.error.withValues(alpha: 0.35)
          : AppColors.border,
      onTap: hasAlert ? () => onTapMedicine(soonest) : onViewAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: hasAlert ? AppColors.surface : AppColors.successBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  hasAlert
                      ? FLucideIcons.triangleAlert
                      : FLucideIcons.circleCheck,
                  size: 18,
                  color: hasAlert ? AppColors.error : AppColors.success,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Expanded(
                child: Text(
                  'Refill Alerts',
                  style: AppTypography.subtitle,
                ),
              ),
              if (endingSoon.length > 1)
                FBadge(
                  variant: .destructive,
                  child: Text('${endingSoon.length} due'),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (!hasAlert)
            const Text(
              'All active medicines have more than 6 days of supply left.',
              style: AppTypography.bodyMuted,
            )
          else
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${soonest.medicineName} (${soonest.parentName})',
                        style: AppTypography.bodyMedium.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${AppDateUtils.remainingDaysLabel(soonest.endDate, fromDate: referenceDate)} · Ends ${AppDateUtils.formatDayMonth(soonest.endDate)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  FLucideIcons.chevronRight,
                  size: 18,
                  color: AppColors.error,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
