import 'package:flutter/material.dart';

import '../models/medicine.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';
import 'rx_image.dart';

/// Clean, responsive mobile-first medicine card:
/// Row 1: Prescription thumbnail/icon + full-width medicine name & dosage + chevron
/// Row 2: Selected time slots (Morning/Afternoon/Night) + end-date countdown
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

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppConstants.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isEndingUrgent
              ? AppConstants.urgentOrange.withValues(alpha: 0.45)
              : AppConstants.lavenderBorder,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppConstants.primaryPurple.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTapDetails,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Thumbnail + Full-width Medicine Name & Dosage + Chevron
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _buildThumbnail(hasPrescription, effectiveRxPaths),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          medicine.medicineName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppConstants.textDark,
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${medicine.dosage} • ${AppDateUtils.formatRepeatSchedule(medicine)}',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                            color: AppConstants.textMuted,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 26,
                    color: AppConstants.textMuted,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Row 2: Selected time slots + End-date countdown chip
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ...slots.map((slot) {
                    final mins = medicine.minutesForSlot(slot);
                    final label = slot == AppConstants.slotAfternoon
                        ? 'Evening'
                        : slot;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppConstants.lightPurple,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _iconForSlot(slot),
                            size: 15,
                            color: AppConstants.primaryPurple,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '$label • ${AppDateUtils.formatMinutes(mins)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppConstants.deepPurple,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: hasEnded
                          ? Colors.grey.shade200
                          : isEndingUrgent
                          ? AppConstants.urgentRedBg
                          : AppConstants.softLavender,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: hasEnded
                            ? Colors.grey.shade300
                            : isEndingUrgent
                            ? AppConstants.urgentRed.withValues(alpha: 0.35)
                            : AppConstants.lavenderBorder,
                      ),
                    ),
                    child: Text(
                      'Ends ${AppDateUtils.formatDayMonth(medicine.endDate)} • ${AppDateUtils.remainingDaysLabel(medicine.endDate, fromDate: referenceDate)}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: hasEnded
                            ? AppConstants.textMuted
                            : isEndingUrgent
                            ? AppConstants.urgentRed
                            : AppConstants.primaryPurple,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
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
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: AppConstants.urgentRedBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppConstants.urgentRed.withValues(alpha: 0.35),
                  ),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.picture_as_pdf_rounded,
                      size: 26,
                      color: AppConstants.urgentRed,
                    ),
                    Text(
                      'PDF',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppConstants.urgentRed,
                      ),
                    ),
                  ],
                ),
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: RxImage(
                  path: firstPath,
                  width: 58,
                  height: 58,
                  fit: BoxFit.cover,
                ),
              ),
            if (effectiveRxPaths.length > 1)
              Positioned(
                left: 3,
                top: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppConstants.primaryPurple.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${effectiveRxPaths.length}P',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            Positioned(
              right: 3,
              bottom: 3,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.68),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(
                  Icons.zoom_in,
                  size: 13,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        color: AppConstants.lightPurple,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Icon(
        Icons.medication_rounded,
        size: 30,
        color: AppConstants.primaryPurple,
      ),
    );
  }

  static IconData _iconForSlot(String slot) {
    switch (slot) {
      case AppConstants.slotMorning:
        return Icons.wb_sunny_outlined;
      case AppConstants.slotAfternoon:
        return Icons.light_mode_outlined;
      case AppConstants.slotNight:
        return Icons.nights_stay_outlined;
      default:
        return Icons.access_time_rounded;
    }
  }
}
