import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/components/app_surface_card.dart';
import '../design_system/components/medication_time_indicator.dart';
import '../design_system/components/patient_identity_pill.dart';
import '../design_system/motion/app_motion.dart';
import '../models/medicine.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/date_utils.dart';
import '../widgets/rx_image.dart';
import 'add_medicine_screen.dart';
import 'prescription_view_screen.dart';

/// Redesigned Medicine Details screen featuring dosage, daily schedule slots,
/// supply progress bar, refill countdown banner, linked prescription preview,
/// and accessible Edit/Delete actions.
class MedicineDetailsScreen extends StatefulWidget {
  const MedicineDetailsScreen({
    super.key,
    required this.medicineId,
  });

  final String medicineId;

  @override
  State<MedicineDetailsScreen> createState() => _MedicineDetailsScreenState();
}

class _MedicineDetailsScreenState extends State<MedicineDetailsScreen> {
  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;
    final medicine = db.medicinesBox.get(widget.medicineId);

    if (medicine == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Medicine Details')),
        body: const Center(
          child: Text('This medicine has been removed.'),
        ),
      );
    }

    final today = AppDateUtils.dateOnly(DateTime.now());
    final slots = medicine.effectiveTimeSlots;
    final daysLeft = AppDateUtils.remainingDays(
      medicine.endDate,
      fromDate: today,
    );
    final totalDays =
        (AppDateUtils.dateOnly(medicine.endDate)
                    .difference(AppDateUtils.dateOnly(medicine.startDate))
                    .inDays +
                1)
            .clamp(1, 3650);
    final elapsedDays =
        today.difference(AppDateUtils.dateOnly(medicine.startDate)).inDays + 1;
    final progress = (elapsedDays / totalDays).clamp(0.0, 1.0);

    final isEndingUrgent = daysLeft >= 0 && daysLeft <= 5;
    final hasEnded = daysLeft < 0;

    final effectiveRxPaths = db
        .getEffectivePrescriptionPaths(medicine)
        .where((p) => ImageService.instance.imageExists(p))
        .toList();
    final hasPrescription = effectiveRxPaths.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(FLucideIcons.arrowLeft, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Medicine Details'),
        actions: [
          IconButton(
            tooltip: 'Edit medicine',
            icon: const Icon(FLucideIcons.pencil, size: 19),
            onPressed: () async {
              await Navigator.of(context).push(
                ClinicalPageRoute<void>(
                  builder: (_) => AddMedicineScreen(
                    initialParent: medicine.parentName,
                    existingMedicine: medicine,
                  ),
                ),
              );
              if (mounted) setState(() {});
            },
          ),
          IconButton(
            tooltip: 'Delete medicine',
            icon: const Icon(FLucideIcons.trash2, size: 19),
            onPressed: () => _confirmDelete(medicine),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxFormWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSurfaceCard(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: AppColors.limeTint,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: const Icon(
                                FLucideIcons.pill,
                                size: 22,
                                color: AppColors.forestGreen,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    medicine.medicineName,
                                    style: AppTypography.headline,
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      PatientIdentityPill(
                                        parentName: medicine.parentName,
                                      ),
                                      Text(
                                        medicine.dosage,
                                        style: AppTypography.bodyMuted,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            FBadge(
                              variant: hasEnded
                                  ? .secondary
                                  : (isEndingUrgent ? .destructive : .primary),
                              child: Text(
                                hasEnded
                                    ? 'Ended'
                                    : (isEndingUrgent
                                          ? 'Refill Soon'
                                          : 'Active'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const FDivider(),
                        const SizedBox(height: AppSpacing.md),

                        const Text(
                          'Daily Schedule',
                          style: AppTypography.label,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: slots
                              .map(
                                (slot) => MedicationTimeIndicator(
                                  slot: slot,
                                  minutesSinceMidnight:
                                      medicine.minutesForSlot(slot),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        LayoutBuilder(
                          builder: (context, constraints) {
                            final infoColumn = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _DetailRow(
                                  icon: FLucideIcons.repeat,
                                  label: 'Frequency',
                                  value: AppDateUtils.formatRepeatSchedule(
                                    medicine,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                _DetailRow(
                                  icon: FLucideIcons.calendar,
                                  label: 'Start Date',
                                  value: AppDateUtils.formatShortDate(
                                    medicine.startDate,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                _DetailRow(
                                  icon: FLucideIcons.calendarClock,
                                  label: 'End Date',
                                  value: AppDateUtils.formatShortDate(
                                    medicine.endDate,
                                  ),
                                ),
                                if (medicine.notes != null &&
                                    medicine.notes!.trim().isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  _DetailRow(
                                    icon: FLucideIcons.notepadText,
                                    label: 'Notes',
                                    value: medicine.notes!,
                                  ),
                                ],
                              ],
                            );

                            final rxPreview = hasPrescription
                                ? InkWell(
                                    onTap: () => _openFullPrescription(
                                      effectiveRxPaths,
                                      medicine.parentName,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusMd,
                                    ),
                                    child: Stack(
                                      alignment: Alignment.bottomRight,
                                      children: [
                                        if (ImageService.isPdfPath(
                                          effectiveRxPaths.first,
                                        ))
                                          Container(
                                            width: 180,
                                            height: 150,
                                            padding: const EdgeInsets.all(
                                              AppSpacing.md,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.errorBg,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    AppSpacing.radiusMd,
                                                  ),
                                              border: Border.all(
                                                color: AppColors.error
                                                    .withValues(alpha: 0.35),
                                              ),
                                            ),
                                            child: const Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  FLucideIcons.fileText,
                                                  size: 40,
                                                  color: AppColors.error,
                                                ),
                                                SizedBox(height: 8),
                                                Text(
                                                  'PDF Prescription\nTap to View',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors.error,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          )
                                        else
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              AppSpacing.radiusMd,
                                            ),
                                            child: RxImage(
                                              path: effectiveRxPaths.first,
                                              width: 180,
                                              height: 190,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                        Container(
                                          margin: const EdgeInsets.all(8),
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: AppColors.deepGreen
                                                .withValues(alpha: 0.84),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Icon(
                                            FLucideIcons.zoomIn,
                                            color: AppColors.textOnDark,
                                            size: 16,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : Container(
                                    width: 180,
                                    height: 130,
                                    padding: const EdgeInsets.all(
                                      AppSpacing.sm,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(
                                        AppSpacing.radiusMd,
                                      ),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          FLucideIcons.fileText,
                                          size: 26,
                                          color: AppColors.textSecondary,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'No prescription\nfor ${medicine.parentName}',
                                          textAlign: TextAlign.center,
                                          style: AppTypography.bodyMuted
                                              .copyWith(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  );

                            if (constraints.maxWidth >= 520) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: infoColumn),
                                  const SizedBox(width: AppSpacing.lg),
                                  rxPreview,
                                ],
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                infoColumn,
                                const SizedBox(height: AppSpacing.md),
                                Center(child: rxPreview),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Supply Progress & Refill Countdown Card
                  AppSurfaceCard(
                    backgroundColor: hasEnded
                        ? AppColors.surfaceMuted
                        : (isEndingUrgent
                              ? AppColors.errorBg
                              : AppColors.surface),
                    borderColor: hasEnded
                        ? AppColors.border
                        : (isEndingUrgent
                              ? AppColors.error.withValues(alpha: 0.35)
                              : AppColors.border),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              hasEnded
                                  ? FLucideIcons.clock
                                  : (isEndingUrgent
                                        ? FLucideIcons.triangleAlert
                                        : FLucideIcons.calendarCheck),
                              size: 20,
                              color: hasEnded
                                  ? AppColors.textSecondary
                                  : (isEndingUrgent
                                        ? AppColors.error
                                        : AppColors.success),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                AppDateUtils.remainingDaysLabel(
                                  medicine.endDate,
                                  fromDate: today,
                                ),
                                style: AppTypography.subtitle.copyWith(
                                  color: hasEnded
                                      ? AppColors.textPrimary
                                      : (isEndingUrgent
                                            ? AppColors.error
                                            : AppColors.forestGreen),
                                ),
                              ),
                            ),
                            Text(
                              '$totalDays-day course',
                              style: AppTypography.label,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 8,
                            backgroundColor: AppColors.border,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              isEndingUrgent
                                  ? AppColors.error
                                  : AppColors.electricLime,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Medicine ends on ${AppDateUtils.formatShortDate(medicine.endDate)}.',
                          style: AppTypography.bodyMuted,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openFullPrescription(List<String> paths, String parentName) {
    Navigator.of(context).push(
      ClinicalPageRoute<void>(
        builder: (_) => PrescriptionViewScreen(
          imagePaths: paths,
          title: "$parentName's Prescription",
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Medicine medicine) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            PatientIdentityPill(parentName: medicine.parentName),
            const SizedBox(height: 10),
            const Text('Delete Medicine?', style: AppTypography.headline),
          ],
        ),
        content: Text(
          'Remove "${medicine.medicineName}" for ${medicine.parentName}? Scheduled reminders will also be cancelled.',
          style: AppTypography.body,
        ),
        actions: [
          FButton(
            variant: .outline,
            onPress: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FButton(
            variant: .destructive,
            onPress: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await NotificationService.instance.cancelMedicineNotifications(
        medicine.id,
      );
      await DatabaseService.instance.deleteMedicine(medicine.id);
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: AppColors.forestGreen),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTypography.label),
              const SizedBox(height: 1),
              Text(value, style: AppTypography.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
