import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/components/app_surface_card.dart';
import '../models/checkup.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/date_utils.dart';

/// Redesigned doctor checkup card composing Forui buttons and badges with
/// Clinical Minimalism spacing and clear reminder status.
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

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppSurfaceCard(
        borderColor: isUrgent
            ? AppColors.warning.withValues(alpha: 0.45)
            : AppColors.border,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: isPast ? AppColors.surfaceMuted : AppColors.infoBg,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    FLucideIcons.stethoscope,
                    size: 22,
                    color: isPast ? AppColors.textSecondary : AppColors.info,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          FBadge(
                            child: Text(checkup.parentName),
                          ),
                          FBadge(
                            variant: isUrgent ? .destructive : .secondary,
                            child: Text(
                              AppDateUtils.checkupCountdownLabel(
                                checkup.appointmentDateTime,
                                fromDate: referenceDate,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        checkup.checkupTitle,
                        style: AppTypography.subtitle.copyWith(fontSize: 16.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        checkup.doctorOrHospital,
                        style: AppTypography.bodyMuted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        FLucideIcons.calendarClock,
                        size: 16,
                        color: AppColors.forestGreen,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          AppDateUtils.formatDateTime(
                            checkup.appointmentDateTime,
                          ),
                          style: AppTypography.bodyMedium.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Reminders: 3 days before, 1 day before & appointment day',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (checkup.notes != null && checkup.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Notes: ${checkup.notes!}',
                style: AppTypography.bodyMuted,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FButton(
                  variant: .outline,
                  size: .sm,
                  onPress: onEdit,
                  prefix: const Icon(FLucideIcons.pencil, size: 14),
                  child: const Text('Edit'),
                ),
                const SizedBox(width: AppSpacing.xs),
                FButton(
                  variant: .destructive,
                  size: .sm,
                  onPress: onDelete,
                  prefix: const Icon(FLucideIcons.trash2, size: 14),
                  child: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
