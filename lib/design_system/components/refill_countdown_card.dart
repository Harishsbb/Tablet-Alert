import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/medicine.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/date_utils.dart';

/// Restrained left-accented alert banner for medicines ending within the
/// 6-day refill window — avoids stacking another rounded white card.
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
    if (soonest == null) {
      return InkWell(
        onTap: onViewAll,
        borderRadius: BorderRadius.circular(10),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              Icon(
                FLucideIcons.circleCheck,
                size: 15,
                color: AppColors.success,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'All active medicine supplies have more than 6 days left.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Material(
      color: AppColors.errorBg,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onTapMedicine(soonest),
        child: Container(
          decoration: const BoxDecoration(
            border: Border(
              left: BorderSide(color: AppColors.error, width: 3.5),
            ),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 11,
          ),
          child: Row(
            children: [
              const Icon(
                FLucideIcons.triangleAlert,
                size: 17,
                color: AppColors.error,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Refill due · ${soonest.medicineName} (${soonest.parentName})',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${AppDateUtils.remainingDaysLabel(soonest.endDate, fromDate: referenceDate)}'
                      '${endingSoon.length > 1 ? ' · +${endingSoon.length - 1} more' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                FLucideIcons.chevronRight,
                size: 16,
                color: AppColors.error,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
