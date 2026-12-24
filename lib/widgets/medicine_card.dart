import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../models/medicine.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';
import 'rx_image.dart';

/// Refined flat medicine list row — clean hairline styling without heavy drop
/// shadows or cluttered chip clouds.
class MedicineCard extends StatelessWidget {
  const MedicineCard({
    super.key,
    required this.medicine,
    required this.referenceDate,
    required this.onTapDetails,
    this.onViewPrescription,
    this.grouped = false,
  });

  final Medicine medicine;
  final DateTime referenceDate;
  final VoidCallback onTapDetails;
  final VoidCallback? onViewPrescription;

  /// When true, renders flush inside a [GroupedListContainer] without its own
  /// outer border/margin.
  final bool grouped;

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;
    final slots = medicine.effectiveTimeSlots;
    final daysLeft = AppDateUtils.remainingDays(
      medicine.endDate,
      fromDate: referenceDate,
    );
    final bool isEndingUrgent = daysLeft >= 0 && daysLeft <= 5;
    final bool hasEnded = daysLeft < 0;

    final effectiveRxPaths = db
        .getEffectivePrescriptionPaths(medicine)
        .where((p) => ImageService.instance.imageExists(p))
        .toList();
    final hasPrescription = effectiveRxPaths.isNotEmpty;

    final scheduleText = slots
        .map((s) {
          final label = s == AppConstants.slotAfternoon ? 'Evening' : s;
          return '$label ${AppDateUtils.formatMinutes(medicine.minutesForSlot(s))}';
        })
        .join(' · ');

    final content = InkWell(
      onTap: onTapDetails,
      borderRadius: grouped
          ? BorderRadius.zero
          : BorderRadius.circular(AppSpacing.radiusMd),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 13,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildLeadingThumb(hasPrescription, effectiveRxPaths),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          medicine.medicineName,
                          style: AppTypography.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isEndingUrgent) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.errorBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            daysLeft == 0 ? 'Ends today' : '${daysLeft}d left',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.error,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ] else if (hasEnded) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Ended',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${medicine.dosage} · ${AppDateUtils.formatRepeatSchedule(medicine)}',
                    style: AppTypography.bodyMuted.copyWith(fontSize: 12.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(
                        FLucideIcons.clock,
                        size: 11.5,
                        color: AppColors.textDisabled,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '$scheduleText · Ends ${AppDateUtils.formatDayMonth(medicine.endDate)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              FLucideIcons.chevronRight,
              size: 16,
              color: AppColors.textDisabled,
            ),
          ],
        ),
      ),
    );

    if (grouped) return content;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: isEndingUrgent
                  ? AppColors.error.withValues(alpha: 0.35)
                  : AppColors.border,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: content,
        ),
      ),
    );
  }

  Widget _buildLeadingThumb(
    bool hasPrescription,
    List<String> effectiveRxPaths,
  ) {
    if (hasPrescription && effectiveRxPaths.isNotEmpty) {
      final firstPath = effectiveRxPaths.first;
      final isPdf = ImageService.isPdfPath(firstPath);
      return GestureDetector(
        onTap: onViewPrescription ?? onTapDetails,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: isPdf ? AppColors.errorBg : AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: isPdf
                ? const Center(
                    child: Icon(
                      FLucideIcons.fileText,
                      size: 18,
                      color: AppColors.error,
                    ),
                  )
                : RxImage(
                    path: firstPath,
                    width: 42,
                    height: 42,
                    fit: BoxFit.cover,
                  ),
          ),
        ),
      );
    }

    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(
        FLucideIcons.pill,
        size: 18,
        color: AppColors.forestGreen,
      ),
    );
  }
}
