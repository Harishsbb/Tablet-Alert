import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/components/app_surface_card.dart';
import '../design_system/components/medication_time_indicator.dart';
import '../models/medicine.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/date_utils.dart';
import 'rx_image.dart';

/// Redesigned MedicationCard composing Forui surfaces, badges, and Lucide
/// icons. Displays name, dosage, repeat schedule, daily slots, remaining
/// supply countdown, and optional linked prescription thumbnail.
class MedicineCard extends StatelessWidget {
  const MedicineCard({
    super.key,
    required this.medicine,
    required this.referenceDate,
    required this.onTapDetails,
    this.onViewPrescription,
  });

  final Medicine medicine;
  final DateTime referenceDate;
  final VoidCallback onTapDetails;
  final VoidCallback? onViewPrescription;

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

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppSurfaceCard(
        onTap: onTapDetails,
        borderColor: isEndingUrgent
            ? AppColors.error.withValues(alpha: 0.4)
            : AppColors.border,
        padding: const EdgeInsets.all(AppSpacing.md),
        semanticsLabel:
            '${medicine.medicineName}, ${medicine.dosage}, ${AppDateUtils.remainingDaysLabel(medicine.endDate, fromDate: referenceDate)}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildThumbnail(hasPrescription, effectiveRxPaths),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        medicine.medicineName,
                        style: AppTypography.subtitle.copyWith(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${medicine.dosage} · ${AppDateUtils.formatRepeatSchedule(medicine)}',
                        style: AppTypography.bodyMuted,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  FLucideIcons.chevronRight,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                ...slots.map(
                  (slot) => MedicationTimeIndicator(
                    slot: slot,
                    minutesSinceMidnight: medicine.minutesForSlot(slot),
                    compact: true,
                  ),
                ),
                _buildSupplyChip(daysLeft, isEndingUrgent, hasEnded),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSupplyChip(int daysLeft, bool isEndingUrgent, bool hasEnded) {
    final Color bg;
    final Color fg;
    final Color border;
    final IconData icon;

    if (hasEnded) {
      bg = AppColors.surfaceMuted;
      fg = AppColors.textSecondary;
      border = AppColors.border;
      icon = FLucideIcons.clock;
    } else if (isEndingUrgent) {
      bg = AppColors.errorBg;
      fg = AppColors.error;
      border = AppColors.error.withValues(alpha: 0.35);
      icon = FLucideIcons.triangleAlert;
    } else {
      bg = AppColors.limeTint;
      fg = AppColors.forestGreen;
      border = AppColors.electricLime.withValues(alpha: 0.45);
      icon = FLucideIcons.calendarCheck;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              'Ends ${AppDateUtils.formatDayMonth(medicine.endDate)} · ${AppDateUtils.remainingDaysLabel(medicine.endDate, fromDate: referenceDate)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnail(bool hasPrescription, List<String> effectiveRxPaths) {
    if (hasPrescription && effectiveRxPaths.isNotEmpty) {
      final firstPath = effectiveRxPaths.first;
      final isPdf = ImageService.isPdfPath(firstPath);
      return GestureDetector(
        onTap: onViewPrescription ?? onTapDetails,
        child: Stack(
          children: [
            if (isPdf)
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: AppColors.errorBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.3),
                  ),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      FLucideIcons.fileText,
                      size: 20,
                      color: AppColors.error,
                    ),
                    Text(
                      'PDF',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ),
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: RxImage(
                  path: firstPath,
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                ),
              ),
            if (effectiveRxPaths.length > 1)
              Positioned(
                left: 2,
                top: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.forestGreen,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '${effectiveRxPaths.length}P',
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textOnDark,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: AppColors.limeTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.electricLime.withValues(alpha: 0.35),
        ),
      ),
      child: const Icon(
        FLucideIcons.pill,
        size: 22,
        color: AppColors.forestGreen,
      ),
    );
  }
}
