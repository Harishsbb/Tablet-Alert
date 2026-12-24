import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../models/checkup.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/date_utils.dart';

/// Editorial doctor checkup row with a crisp calendar date block on the left,
/// clear appointment hierarchy, and compact Edit/Delete actions.
class CheckupCard extends StatelessWidget {
  const CheckupCard({
    super.key,
    required this.checkup,
    required this.referenceDate,
    required this.onEdit,
    required this.onDelete,
  });

  final Checkup checkup;
  final DateTime referenceDate;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final daysUntil = AppDateUtils.dateOnly(checkup.appointmentDateTime)
        .difference(AppDateUtils.dateOnly(referenceDate))
        .inDays;
    final bool isPast = daysUntil < 0;
    final bool isUrgent = daysUntil >= 0 && daysUntil <= 3;

    final monthShort = AppDateUtils.formatDayMonth(checkup.appointmentDateTime)
        .split(' ')
        .last
        .toUpperCase();
    final dayNum = checkup.appointmentDateTime.day.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(
          color: isUrgent
              ? AppColors.warning.withValues(alpha: 0.45)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Editorial date block
              Container(
                width: 50,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isPast
                      ? AppColors.surfaceMuted
                      : (isUrgent
                            ? AppColors.warningBg
                            : AppColors.limeTint),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      monthShort,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: isPast
                            ? AppColors.textSecondary
                            : (isUrgent
                                  ? AppColors.warning
                                  : AppColors.forestGreen),
                      ),
                    ),
                    Text(
                      dayNum,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1.05,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: isPast
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            checkup.checkupTitle,
                            style: AppTypography.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppDateUtils.checkupCountdownLabel(
                            checkup.appointmentDateTime,
                            fromDate: referenceDate,
                          ),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isUrgent
                                ? AppColors.warning
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      checkup.doctorOrHospital,
                      style: AppTypography.bodyMuted,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppDateUtils.formatTime(
                        checkup.appointmentDateTime.hour,
                        checkup.appointmentDateTime.minute,
                      ),
                      style: AppTypography.time.copyWith(
                        fontSize: 12,
                        color: AppColors.forestGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (checkup.notes != null && checkup.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              checkup.notes!,
              style: AppTypography.bodyMuted.copyWith(fontSize: 12.5),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          const FDivider(
            style: .delta(padding: .value(EdgeInsets.zero)),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              const Icon(
                FLucideIcons.bell,
                size: 13,
                color: AppColors.textDisabled,
              ),
              const SizedBox(width: 5),
              const Expanded(
                child: Text(
                  '3d, 1d & same-day reminders',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              FButton(
                variant: .ghost,
                size: .sm,
                onPress: onEdit,
                child: const Text('Edit'),
              ),
              FButton(
                variant: .ghost,
                size: .sm,
                onPress: onDelete,
                child: const Text(
                  'Delete',
                  style: TextStyle(color: AppColors.error),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
