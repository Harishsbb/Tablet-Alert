import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/medicine.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../../utils/date_utils.dart';
import '../motion/app_motion.dart';

/// A single scheduled dose entry rendered inside Today's Medication Timeline.
class _TimelineDose {
  const _TimelineDose({
    required this.medicine,
    required this.slot,
    required this.minutes,
  });

  final Medicine medicine;
  final String slot;
  final int minutes;

  String get slotLabel => slot == AppConstants.slotAfternoon ? 'Evening' : slot;
}

/// Signature Home centerpiece replacing generic 3-box tablet counts with:
/// 1. A single restrained Forest-green **Next Dose** focal anchor.
/// 2. An open-canvas **Today's Medication Timeline** (Morning / Evening / Night)
///    with a vertical hairline rail, tabular times, and tappable dose rows.
class DailyMedicationSummary extends StatelessWidget {
  const DailyMedicationSummary({
    super.key,
    required this.todaysMedicines,
    required this.totalDosesCount,
    required this.now,
    required this.onTapMedicine,
    required this.onViewAll,
    required this.onAddMedicine,
  });

  final List<Medicine> todaysMedicines;
  final int totalDosesCount;
  final DateTime now;
  final ValueChanged<Medicine> onTapMedicine;
  final VoidCallback onViewAll;
  final VoidCallback onAddMedicine;

  @override
  Widget build(BuildContext context) {
    final nowMinutes = now.hour * 60 + now.minute;

    // Flatten today's medicines into chronologically sorted dose entries.
    final doses = <_TimelineDose>[];
    for (final med in todaysMedicines) {
      for (final slot in med.effectiveTimeSlots) {
        doses.add(
          _TimelineDose(
            medicine: med,
            slot: slot,
            minutes: med.minutesForSlot(slot),
          ),
        );
      }
    }
    doses.sort((a, b) {
      final byTime = a.minutes.compareTo(b.minutes);
      if (byTime != 0) return byTime;
      return a.medicine.medicineName.compareTo(b.medicine.medicineName);
    });

    final nextDose = doses.cast<_TimelineDose?>().firstWhere(
      (d) => d != null && d.minutes >= nowMinutes,
      orElse: () => doses.isNotEmpty ? doses.first : null,
    );

    final slotCounts = <String, int>{
      for (final slot in AppConstants.timeSlots)
        slot: doses.where((d) => d.slot == slot).length,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Single dark Forest-green focal card on the entire Home screen
        _NextDoseFocalCard(
          nextDose: nextDose,
          totalMedicines: todaysMedicines.length,
          totalDoses: totalDosesCount,
          slotCounts: slotCounts,
          onTap: nextDose != null
              ? () => onTapMedicine(nextDose.medicine)
              : onAddMedicine,
        ),
        const SizedBox(height: AppSpacing.lg),

        // Open-canvas Care Timeline (NOT wrapped in another white card!)
        Row(
          children: [
            const Expanded(
              child: Text(
                "TODAY'S TIMELINE",
                style: AppTypography.eyebrow,
              ),
            ),
            if (doses.isNotEmpty)
              InkWell(
                onTap: onViewAll,
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'All medicines',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.forestGreen,
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(
                        FLucideIcons.chevronRight,
                        size: 14,
                        color: AppColors.forestGreen,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        if (doses.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.lg,
            ),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    FLucideIcons.calendarCheck,
                    size: 19,
                    color: AppColors.forestGreen,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No doses scheduled today',
                        style: AppTypography.subtitle,
                      ),
                      SizedBox(height: 1),
                      Text(
                        'Add Morning, Evening, or Night medicines to build today’s timeline.',
                        style: AppTypography.bodyMuted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          Column(
            children: List.generate(doses.length, (i) {
              final dose = doses[i];
              final isLast = i == doses.length - 1;
              final isNext = identical(dose, nextDose) && dose.minutes >= nowMinutes;
              final isPast = dose.minutes < nowMinutes;

              return _TimelineRow(
                dose: dose,
                isNext: isNext,
                isPast: isPast,
                isLast: isLast,
                onTap: () => onTapMedicine(dose.medicine),
              );
            }),
          ),
      ],
    );
  }
}

class _NextDoseFocalCard extends StatelessWidget {
  const _NextDoseFocalCard({
    required this.nextDose,
    required this.totalMedicines,
    required this.totalDoses,
    required this.slotCounts,
    required this.onTap,
  });

  final _TimelineDose? nextDose;
  final int totalMedicines;
  final int totalDoses;
  final Map<String, int> slotCounts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dose = nextDose;

    return Semantics(
      button: true,
      label: dose == null
          ? 'No medications scheduled today. Tap to add a medicine.'
          : 'Next dose: ${dose.medicine.medicineName}, ${dose.medicine.dosage}, at ${AppDateUtils.formatMinutes(dose.minutes)}',
      child: PressScale(
        child: Material(
          color: AppColors.forestGreen,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.electricLime,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusPill,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              FLucideIcons.clock,
                              size: 11.5,
                              color: AppColors.textOnLime,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                dose == null
                                    ? 'CARE PLAN'
                                    : 'NEXT · ${AppDateUtils.formatMinutes(dose.minutes)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                  color: AppColors.textOnLime,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedCounter(
                      value: totalDoses,
                      builder: (context, count) => Text(
                        '$count ${count == 1 ? 'dose' : 'doses'} today',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textOnDarkMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dose == null
                                ? 'Ready for today’s schedule'
                                : dose.medicine.medicineName,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textOnDark,
                              letterSpacing: -0.4,
                              height: 1.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            dose == null
                                ? 'Add medicines to start daily reminders'
                                : '${dose.medicine.dosage} · ${dose.slotLabel}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textOnDarkMuted,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.forestSurfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        FLucideIcons.arrowRight,
                        size: 16,
                        color: AppColors.electricLime,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.borderOnDark,
                ),
                const SizedBox(height: AppSpacing.sm),
                // Quiet inline slot rhythm strip (Morning · Evening · Night)
                Row(
                  children: [
                    _InlineSlotStat(
                      icon: FLucideIcons.sunrise,
                      label: 'Morning',
                      count: slotCounts[AppConstants.slotMorning] ?? 0,
                    ),
                    const _InlineDivider(),
                    _InlineSlotStat(
                      icon: FLucideIcons.sun,
                      label: 'Evening',
                      count: slotCounts[AppConstants.slotAfternoon] ?? 0,
                    ),
                    const _InlineDivider(),
                    _InlineSlotStat(
                      icon: FLucideIcons.moon,
                      label: 'Night',
                      count: slotCounts[AppConstants.slotNight] ?? 0,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _InlineSlotStat extends StatelessWidget {
  const _InlineSlotStat({
    required this.icon,
    required this.label,
    required this.count,
  });

  final IconData icon;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 13, color: AppColors.softLime),
          const SizedBox(width: 5),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedCounter(
                value: count,
                builder: (context, val) => Text(
                  '$val $label',
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textOnDark,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineDivider extends StatelessWidget {
  const _InlineDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 14,
      color: AppColors.borderOnDark,
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.dose,
    required this.isNext,
    required this.isPast,
    required this.isLast,
    required this.onTap,
  });

  final _TimelineDose dose;
  final bool isNext;
  final bool isPast;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dotColor = isNext
        ? AppColors.electricLime
        : (isPast ? AppColors.forestGreen : AppColors.surface);
    final dotBorderColor = isNext
        ? AppColors.forestGreen
        : (isPast ? AppColors.forestGreen : AppColors.borderStrong);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Time column
          SizedBox(
            width: 66,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                AppDateUtils.formatMinutes(dose.minutes),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
                  color: isNext
                      ? AppColors.forestGreen
                      : AppColors.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          // Vertical timeline rail + node
          SizedBox(
            width: 22,
            child: Column(
              children: [
                const SizedBox(height: 14),
                Container(
                  width: isNext ? 12 : 9,
                  height: isNext ? 12 : 9,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: dotBorderColor,
                      width: isNext ? 2 : 1.5,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      color: AppColors.borderStrong,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Open-canvas tappable row (hairline bottom separator only!)
          Expanded(
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: isNext ? AppColors.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: isNext
                      ? Border.all(color: AppColors.borderStrong, width: 1)
                      : null,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            dose.medicine.medicineName,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: isNext
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: isPast
                                  ? AppColors.textSecondary
                                  : AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${dose.medicine.dosage} · ${dose.slotLabel}',
                            style: AppTypography.bodyMuted.copyWith(
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isNext)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.limeTint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Next',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.forestGreen,
                          ),
                        ),
                      )
                    else
                      const Icon(
                        FLucideIcons.chevronRight,
                        size: 15,
                        color: AppColors.textDisabled,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
