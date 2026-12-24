import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import 'app_surface_card.dart';

/// Today's medication summary showing total medicines/doses, Morning / Evening
/// / Night tablet counts, and an optional next-dose hint.
class DailyMedicationSummary extends StatelessWidget {
  const DailyMedicationSummary({
    super.key,
    required this.todaysMedicineCount,
    required this.totalDosesCount,
    required this.morningCount,
    required this.eveningCount,
    required this.nightCount,
    this.nextDoseLabel,
    this.onTap,
  });

  final int todaysMedicineCount;
  final int totalDosesCount;
  final int morningCount;
  final int eveningCount;
  final int nightCount;
  final String? nextDoseLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      semanticsLabel:
          "Today's tablet count: $morningCount morning, $eveningCount evening, $nightCount night",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.limeTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  FLucideIcons.pill,
                  size: 18,
                  color: AppColors.forestGreen,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Today's Tablet Count",
                      style: AppTypography.label,
                    ),
                    Text(
                      '$todaysMedicineCount ${todaysMedicineCount == 1 ? 'tablet' : 'tablets'} · $totalDosesCount ${totalDosesCount == 1 ? 'dose' : 'doses'}',
                      style: AppTypography.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (nextDoseLabel != null)
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.forestGreen,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusPill,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          FLucideIcons.clock,
                          size: 12,
                          color: AppColors.electricLime,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            nextDoseLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textOnDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _SlotMetricTile(
                  icon: FLucideIcons.sunrise,
                  label: AppConstants.slotMorning,
                  count: morningCount,
                  iconColor: AppColors.warning,
                  tintColor: AppColors.warningBg,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _SlotMetricTile(
                  icon: FLucideIcons.sun,
                  label: 'Evening',
                  count: eveningCount,
                  iconColor: AppColors.success,
                  tintColor: AppColors.successBg,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _SlotMetricTile(
                  icon: FLucideIcons.moon,
                  label: AppConstants.slotNight,
                  count: nightCount,
                  iconColor: AppColors.info,
                  tintColor: AppColors.infoBg,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SlotMetricTile extends StatelessWidget {
  const _SlotMetricTile({
    required this.icon,
    required this.label,
    required this.count,
    required this.iconColor,
    required this.tintColor,
  });

  final IconData icon;
  final String label;
  final int count;
  final Color iconColor;
  final Color tintColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: tintColor,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 15, color: iconColor),
          ),
          const SizedBox(height: 6),
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
