import 'package:flutter_svg/flutter_svg.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/medicine.dart';
import '../../services/database_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../../utils/date_utils.dart';
import '../motion/app_motion.dart';
import 'organic_patterns.dart';

/// A single scheduled dose entry rendered inside Today's Medication Timeline.
class _TimelineDose {
  const _TimelineDose({
    required this.medicine,
    required this.slot,
    required this.minutes,
    required this.isTaken,
  });

  final Medicine medicine;
  final String slot;
  final int minutes;
  final bool isTaken;

  String get slotLabel => slot == AppConstants.slotAfternoon ? 'Evening' : slot;
}

/// Home centerpiece that adapts purposefully to real data:
/// - **When medicines exist:** Deep Forest-green daily overview hero with an
///   animated Electric Lime [DoseProgressRing], bold next-dose callout, and an
///   open-canvas chronological **Today's Timeline** with Hive-backed logging.
/// - **When no medicines exist:** Intentional, calm onboarding card with custom
///   SVG artwork and a single prominent **Add first medicine** CTA — never an
///   empty "0 doses / 0 Morning / 0 Evening / 0 Night" placeholder card.
class DailyMedicationSummary extends StatelessWidget {
  const DailyMedicationSummary({
    super.key,
    required this.parentName,
    required this.todaysMedicines,
    required this.totalDosesCount,
    required this.now,
    required this.onTapMedicine,
    required this.onViewAll,
    required this.onAddMedicine,
    this.onToggleSlot,
  });

  final String parentName;
  final List<Medicine> todaysMedicines;
  final int totalDosesCount;
  final DateTime now;
  final ValueChanged<Medicine> onTapMedicine;
  final VoidCallback onViewAll;
  final VoidCallback onAddMedicine;
  final void Function(Medicine medicine, String slot, bool nextTaken)?
  onToggleSlot;

  @override
  Widget build(BuildContext context) {
    final nowMinutes = now.hour * 60 + now.minute;
    final today = AppDateUtils.dateOnly(now);
    final db = DatabaseService.instance;

    // Flatten today's medicines into chronologically sorted dose entries.
    final doses = <_TimelineDose>[];
    for (final med in todaysMedicines) {
      for (final slot in med.effectiveTimeSlots) {
        final taken = db.isInitialized
            ? db.isMedicineSlotTakenOnDate(med, today, slot)
            : false;
        doses.add(
          _TimelineDose(
            medicine: med,
            slot: slot,
            minutes: med.minutesForSlot(slot),
            isTaken: taken,
          ),
        );
      }
    }
    doses.sort((a, b) {
      final byTime = a.minutes.compareTo(b.minutes);
      if (byTime != 0) return byTime;
      return a.medicine.medicineName.compareTo(b.medicine.medicineName);
    });

    // Empty state: single composed onboarding moment, zero fake/empty stats.
    if (doses.isEmpty) {
      return _EmptyCarePlanOnboarding(
        parentName: parentName,
        onAddMedicine: onAddMedicine,
      );
    }

    final loggedCount = doses.where((d) => d.isTaken).length;
    final nextDose = doses.cast<_TimelineDose?>().firstWhere(
      (d) => d != null && !d.isTaken && d.minutes >= nowMinutes,
      orElse: () => doses.cast<_TimelineDose?>().firstWhere(
        (d) => d != null && !d.isTaken,
        orElse: () => doses.first,
      ),
    );

    final slotCounts = <String, int>{
      for (final slot in AppConstants.timeSlots)
        slot: doses.where((d) => d.slot == slot).length,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _NextDoseFocalCard(
          nextDose: nextDose!,
          loggedCount: loggedCount,
          totalDoses: doses.length,
          slotCounts: slotCounts,
          onTap: () => onTapMedicine(nextDose.medicine),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Open-canvas Care Timeline header
        Row(
          children: [
            const Expanded(
              child: Text(
                "TODAY'S TIMELINE",
                style: AppTypography.eyebrow,
              ),
            ),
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
        const SizedBox(height: AppSpacing.xs),

        Column(
          children: List.generate(doses.length, (i) {
            final dose = doses[i];
            final isLast = i == doses.length - 1;
            final isNext = identical(dose, nextDose) && !dose.isTaken;
            final isPastUnlogged = !dose.isTaken && dose.minutes < nowMinutes;

            return _TimelineRow(
              dose: dose,
              isNext: isNext,
              isPastUnlogged: isPastUnlogged,
              isLast: isLast,
              onTap: () => onTapMedicine(dose.medicine),
              onToggle: onToggleSlot == null
                  ? null
                  : () => onToggleSlot!(
                      dose.medicine,
                      dose.slot,
                      !dose.isTaken,
                    ),
            );
          }),
        ),
      ],
    );
  }
}

/// Intentional onboarding moment shown when the selected parent has no doses
/// scheduled today — clean typography, custom SVG artwork, and one clear CTA.
class _EmptyCarePlanOnboarding extends StatelessWidget {
  const _EmptyCarePlanOnboarding({
    required this.parentName,
    required this.onAddMedicine,
  });

  final String parentName;
  final VoidCallback onAddMedicine;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.limeTint,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusPill,
                        ),
                      ),
                      child: const Text(
                        'GETTING STARTED',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: AppColors.forestGreen,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Start $parentName's daily care plan",
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.35,
                        height: 1.2,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              ExcludeSemantics(
                child: SvgPicture.asset(
                  AppSvgAssets.emptyMeds,
                  width: 88,
                  height: 76,
                  fit: BoxFit.contain,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Add medicines with Morning, Evening, or Night timings to unlock the daily timeline and 6-day refill alerts.',
            style: AppTypography.bodyMuted,
          ),
          const SizedBox(height: AppSpacing.md),
          PressScale(
            child: SizedBox(
              width: double.infinity,
              height: AppSpacing.buttonHeight,
              child: ElevatedButton.icon(
                onPressed: onAddMedicine,
                icon: const Icon(FLucideIcons.plus, size: 18),
                label: Text("Add $parentName's first medicine"),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NextDoseFocalCard extends StatelessWidget {
  const _NextDoseFocalCard({
    required this.nextDose,
    required this.loggedCount,
    required this.totalDoses,
    required this.slotCounts,
    required this.onTap,
  });

  final _TimelineDose nextDose;
  final int loggedCount;
  final int totalDoses;
  final Map<String, int> slotCounts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final allLogged = totalDoses > 0 && loggedCount >= totalDoses;

    return Semantics(
      button: true,
      label: allLogged
          ? 'All $totalDoses doses logged today.'
          : 'Next dose: ${nextDose.medicine.medicineName}, ${nextDose.medicine.dosage}, at ${AppDateUtils.formatMinutes(nextDose.minutes)}',
      child: PressScale(
        child: Material(
          color: AppColors.forestGreen,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                const Positioned(
                  right: -20,
                  top: -18,
                  child: OrganicCornerPattern(
                    assetPath: AppSvgAssets.patternLime,
                    width: 210,
                  ),
                ),
                Padding(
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
                                color: allLogged
                                    ? AppColors.softLime
                                    : AppColors.electricLime,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusPill,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    allLogged
                                        ? FLucideIcons.check
                                        : FLucideIcons.clock,
                                    size: 11.5,
                                    color: AppColors.textOnLime,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      allLogged
                                          ? 'ALL LOGGED TODAY'
                                          : 'NEXT · ${AppDateUtils.formatMinutes(nextDose.minutes)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                        color: AppColors.textOnLime,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedCounter(
                            value: totalDoses - loggedCount,
                            builder: (context, remaining) => Text(
                              allLogged
                                  ? 'Complete'
                                  : '$remaining remaining',
                              style: const TextStyle(
                                fontSize: 12,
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
                                  allLogged
                                      ? 'Today’s doses recorded'
                                      : nextDose.medicine.medicineName,
                                  style: const TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textOnDark,
                                    letterSpacing: -0.4,
                                    height: 1.18,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  allLogged
                                      ? 'Tap any item below to review or undo'
                                      : '${nextDose.medicine.dosage} · ${nextDose.slotLabel}',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: AppColors.textOnDarkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          DoseProgressRing(
                            logged: loggedCount,
                            total: totalDoses,
                            size: 52,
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
              ],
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
    required this.isPastUnlogged,
    required this.isLast,
    required this.onTap,
    this.onToggle,
  });

  final _TimelineDose dose;
  final bool isNext;
  final bool isPastUnlogged;
  final bool isLast;
  final VoidCallback onTap;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final taken = dose.isTaken;
    final dur = AppMotion.duration(context, AppMotion.fast);

    final Color dotColor;
    final Color dotBorderColor;
    if (taken) {
      dotColor = AppColors.success;
      dotBorderColor = AppColors.success;
    } else if (isNext) {
      dotColor = AppColors.electricLime;
      dotBorderColor = AppColors.forestGreen;
    } else if (isPastUnlogged) {
      dotColor = AppColors.warningBg;
      dotBorderColor = AppColors.warning;
    } else {
      dotColor = AppColors.surface;
      dotBorderColor = AppColors.borderStrong;
    }

    final statusLabel = taken
        ? 'Logged'
        : (isNext
              ? 'Next'
              : (isPastUnlogged ? 'Not logged' : 'Scheduled'));

    final statusFg = taken
        ? AppColors.success
        : (isNext
              ? AppColors.forestGreen
              : (isPastUnlogged
                    ? AppColors.warning
                    : AppColors.textSecondary));

    final statusBg = taken
        ? AppColors.successBg
        : (isNext
              ? AppColors.limeTint
              : (isPastUnlogged
                    ? AppColors.warningBg
                    : Colors.transparent));

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 66,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                AppDateUtils.formatMinutes(dose.minutes),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
                  color: taken
                      ? AppColors.textDisabled
                      : (isNext
                            ? AppColors.forestGreen
                            : AppColors.textSecondary),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 22,
            child: Column(
              children: [
                const SizedBox(height: 16),
                AnimatedContainer(
                  duration: dur,
                  curve: AppMotion.easeStandard,
                  width: isNext || taken ? 12 : 9,
                  height: isNext || taken ? 12 : 9,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: dotBorderColor,
                      width: isNext ? 2 : 1.5,
                    ),
                  ),
                  child: taken
                      ? const Icon(
                          FLucideIcons.check,
                          size: 7.5,
                          color: AppColors.textOnDark,
                        )
                      : null,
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
          const SizedBox(width: 6),
          Expanded(
            child: AnimatedContainer(
              duration: dur,
              curve: AppMotion.easeStandard,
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
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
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
                                decoration: taken
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                                color: taken
                                    ? AppColors.textSecondary
                                    : AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Wrap(
                              spacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  '${dose.medicine.dosage} · ${dose.slotLabel}',
                                  style: AppTypography.bodyMuted.copyWith(
                                    fontSize: 12,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusBg,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: statusFg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (onToggle != null)
                    Semantics(
                      button: true,
                      toggled: taken,
                      label: taken
                          ? 'Undo logged dose for ${dose.medicine.medicineName} ${dose.slotLabel}'
                          : 'Log dose for ${dose.medicine.medicineName} ${dose.slotLabel}',
                      child: InkWell(
                        onTap: onToggle,
                        borderRadius: BorderRadius.circular(99),
                        child: SizedBox(
                          width: AppSpacing.minTouchTarget,
                          height: AppSpacing.minTouchTarget,
                          child: Center(
                            child: AnimatedContainer(
                              duration: dur,
                              curve: AppMotion.easeStandard,
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: taken
                                    ? AppColors.forestGreen
                                    : AppColors.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: taken
                                      ? AppColors.forestGreen
                                      : (isNext
                                            ? AppColors.forestGreen
                                            : AppColors.borderStrong),
                                  width: 1.6,
                                ),
                              ),
                              child: AnimatedScale(
                                scale: taken ? 1.0 : 0.0,
                                duration: dur,
                                curve: AppMotion.easeStandard,
                                child: const Icon(
                                  FLucideIcons.check,
                                  size: 13,
                                  color: AppColors.electricLime,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
