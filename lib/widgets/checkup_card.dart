import 'package:flutter/material.dart';

import '../models/checkup.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';

/// Elderly-friendly card displaying a doctor checkup appointment and its
/// scheduled reminder details.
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
    final bool isUrgent = daysUntil >= 0 && daysUntil <= 3;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppConstants.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isUrgent
              ? AppConstants.urgentOrange.withValues(alpha: 0.5)
              : AppConstants.lavenderBorder,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppConstants.primaryPurple.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppConstants.checkupBlueTint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.medical_information_rounded,
                    size: 28,
                    color: AppConstants.primaryPurple,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppConstants.primaryPurple,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              checkup.parentName,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppConstants.white,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isUrgent
                                  ? AppConstants.urgentBg
                                  : AppConstants.lightPurple,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              AppDateUtils.checkupCountdownLabel(
                                checkup.appointmentDateTime,
                                fromDate: referenceDate,
                              ),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isUrgent
                                    ? AppConstants.urgentOrange
                                    : AppConstants.primaryPurple,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        checkup.checkupTitle,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppConstants.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        checkup.doctorOrHospital,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppConstants.softLavender,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_month_rounded,
                        size: 18,
                        color: AppConstants.primaryPurple,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppDateUtils.formatDateTime(
                            checkup.appointmentDateTime,
                          ),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppConstants.textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Reminders: 3 days before, 1 day before & on appointment day',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppConstants.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (checkup.notes != null && checkup.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Notes: ${checkup.notes!}',
                style: const TextStyle(
                  fontSize: 14.5,
                  color: AppConstants.textMuted,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: onEdit,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(100, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 19),
                  label: const Text('Edit'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: onDelete,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(100, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    foregroundColor: AppConstants.urgentRed,
                    side: BorderSide(
                      color: AppConstants.urgentRed.withValues(alpha: 0.45),
                    ),
                  ),
                  icon: const Icon(Icons.delete_outline, size: 19),
                  label: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
