import 'package:flutter/material.dart';

import '../models/medicine.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';
import '../services/notification_service.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';
import '../widgets/rx_image.dart';
import 'add_medicine_screen.dart';
import 'prescription_view_screen.dart';

/// Medicine Details screen showing parent, status badge, dosage, all selected
/// time slots (Morning, Afternoon/Evening, Night), start/end dates, shared
/// parent prescription thumbnail, and end-date alert banner.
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
    final isEndingUrgent = daysLeft >= 0 && daysLeft <= 5;
    final hasEnded = daysLeft < 0;

    final effectiveRxPaths = db
        .getEffectivePrescriptionPaths(medicine)
        .where((p) => ImageService.instance.imageExists(p))
        .toList();
    final hasPrescription = effectiveRxPaths.isNotEmpty;

    final formattedSlots = slots
        .map((s) {
          final label = s == AppConstants.slotAfternoon ? 'Evening' : s;
          return '$label (${AppDateUtils.formatMinutes(medicine.minutesForSlot(s))})';
        })
        .join(', ');

    return Scaffold(
      backgroundColor: AppConstants.softLavender,
      appBar: AppBar(
        title: const Text('Medicine Details'),
        actions: [
          IconButton(
            tooltip: 'Edit medicine',
            icon: const Icon(Icons.edit_outlined, size: 26),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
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
            icon: const Icon(Icons.delete_outline, size: 26),
            onPressed: () => _confirmDelete(medicine),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppConstants.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppConstants.lavenderBorder,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppConstants.primaryPurple.withValues(
                            alpha: 0.08,
                          ),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: AppConstants.lightPurple,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.medication_rounded,
                                size: 28,
                                color: AppConstants.primaryPurple,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${medicine.medicineName} (${medicine.parentName})',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppConstants.textDark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: hasEnded
                                    ? Colors.grey.shade200
                                    : AppConstants.successGreenBg,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                hasEnded ? 'Ended' : 'Active',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: hasEnded
                                      ? AppConstants.textMuted
                                      : AppConstants.successGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 26),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final infoColumn = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _DetailRow(
                                  icon: Icons.medical_information_outlined,
                                  label: 'Dosage',
                                  value: medicine.dosage,
                                ),
                                const SizedBox(height: 14),
                                _DetailRow(
                                  icon: Icons.access_time_filled,
                                  label:
                                      'Selected Times (${AppDateUtils.formatRepeatSchedule(medicine)})',
                                  value: formattedSlots,
                                ),
                                const SizedBox(height: 14),
                                _DetailRow(
                                  icon: Icons.calendar_today_rounded,
                                  label: 'Start Date',
                                  value: AppDateUtils.formatShortDate(
                                    medicine.startDate,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                _DetailRow(
                                  icon: Icons.event_available_rounded,
                                  label: 'End Date',
                                  value: AppDateUtils.formatShortDate(
                                    medicine.endDate,
                                  ),
                                ),
                              ],
                            );

                            final rxPreview = hasPrescription
                                ? GestureDetector(
                                    onTap: () => _openFullPrescription(
                                      effectiveRxPaths,
                                      medicine.parentName,
                                    ),
                                    child: Stack(
                                      alignment: Alignment.bottomRight,
                                      children: [
                                        if (ImageService.isPdfPath(
                                          effectiveRxPaths.first,
                                        ))
                                          Container(
                                            width: 210,
                                            height: 180,
                                            padding: const EdgeInsets.all(16),
                                            decoration: BoxDecoration(
                                              color: AppConstants.urgentRedBg,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              border: Border.all(
                                                color: AppConstants.urgentRed
                                                    .withValues(alpha: 0.35),
                                              ),
                                            ),
                                            child: const Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons.picture_as_pdf_rounded,
                                                  size: 56,
                                                  color: AppConstants.urgentRed,
                                                ),
                                                SizedBox(height: 10),
                                                Text(
                                                  'PDF Prescription\nTap to View',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w800,
                                                    color: AppConstants.textDark,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          )
                                        else
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            child: RxImage(
                                              path: effectiveRxPaths.first,
                                              width: 210,
                                              height: 220,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                        if (effectiveRxPaths.length > 1)
                                          Positioned(
                                            left: 10,
                                            top: 10,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color:
                                                    AppConstants.primaryPurple,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                '${effectiveRxPaths.length} pages',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                        Container(
                                          margin: const EdgeInsets.all(10),
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(
                                              alpha: 0.7,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.open_in_full_rounded,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : Container(
                                    width: 200,
                                    height: 150,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppConstants.softLavender,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: AppConstants.lavenderBorder,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.description_outlined,
                                          size: 36,
                                          color: AppConstants.primaryPurple,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'No prescription uploaded for ${medicine.parentName} yet',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: AppConstants.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );

                            if (constraints.maxWidth >= 520) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: infoColumn),
                                  const SizedBox(width: 20),
                                  rxPreview,
                                ],
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                infoColumn,
                                const SizedBox(height: 18),
                                Center(child: rxPreview),
                              ],
                            );
                          },
                        ),
                        if (medicine.notes != null &&
                            medicine.notes!.trim().isNotEmpty) ...[
                          const Divider(height: 26),
                          _DetailRow(
                            icon: Icons.notes_rounded,
                            label: 'Notes',
                            value: medicine.notes!,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Bottom End-Date Alert Banner
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: hasEnded
                          ? Colors.grey.shade200
                          : isEndingUrgent
                          ? AppConstants.urgentRedBg
                          : AppConstants.lightPurple,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: hasEnded
                            ? Colors.grey.shade400
                            : isEndingUrgent
                            ? AppConstants.urgentRed.withValues(alpha: 0.4)
                            : AppConstants.lavenderBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: AppConstants.white,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.event_note_rounded,
                            size: 26,
                            color: hasEnded
                                ? AppConstants.textMuted
                                : isEndingUrgent
                                ? AppConstants.urgentRed
                                : AppConstants.primaryPurple,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppDateUtils.remainingDaysLabel(
                                  medicine.endDate,
                                  fromDate: today,
                                ),
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: hasEnded
                                      ? AppConstants.textDark
                                      : isEndingUrgent
                                      ? AppConstants.urgentRed
                                      : AppConstants.deepPurple,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Medicine ends on ${AppDateUtils.formatShortDate(medicine.endDate)}.',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppConstants.textDark,
                                ),
                              ),
                            ],
                          ),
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
      MaterialPageRoute<void>(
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
        title: const Text(
          'Delete Medicine?',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Remove "${medicine.medicineName}" for ${medicine.parentName}? Scheduled reminders will also be cancelled.',
          style: const TextStyle(fontSize: 17),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(fontSize: 17)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.urgentRed,
            ),
            child: const Text('Delete', style: TextStyle(fontSize: 17)),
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
        Icon(icon, size: 22, color: AppConstants.primaryPurple),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppConstants.textDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
