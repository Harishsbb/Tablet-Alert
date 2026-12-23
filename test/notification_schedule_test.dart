import 'package:flutter_test/flutter_test.dart';
import 'package:mom_dad_health_reminder/models/checkup.dart';
import 'package:mom_dad_health_reminder/models/medicine.dart';
import 'package:mom_dad_health_reminder/services/notification_service.dart';
import 'package:mom_dad_health_reminder/utils/constants.dart';

void main() {
  group('Medicine end-date 6-day countdown notifications', () {
    test('schedules exact 6 final-day notifications for BP Tablet ending 20 Dec 2026', () {
      final medicine = Medicine(
        id: 'med-bp-1',
        parentName: AppConstants.parentMom,
        medicineName: 'BP Tablet',
        dosage: '1 Tablet',
        hour: 8,
        minute: 0,
        repeatFrequency: AppConstants.freqDaily,
        customDays: const [],
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 20),
      );

      final now = DateTime(2026, 12, 14, 8, 0);
      final specs = NotificationService.buildMedicineEndDateSpecs(
        medicine,
        now: now,
      );

      expect(specs.length, 6);

      final expected = <({DateTime date, String snippet})>[
        (date: DateTime(2026, 12, 15, 9, 0), snippet: 'Only 5 days left.'),
        (date: DateTime(2026, 12, 16, 9, 0), snippet: 'Only 4 days left.'),
        (date: DateTime(2026, 12, 17, 9, 0), snippet: 'Only 3 days left.'),
        (date: DateTime(2026, 12, 18, 9, 0), snippet: 'Only 2 days left.'),
        (date: DateTime(2026, 12, 19, 9, 0), snippet: 'Only 1 day left.'),
        (date: DateTime(2026, 12, 20, 9, 0), snippet: 'Medicine ends today!'),
      ];

      for (int i = 0; i < expected.length; i++) {
        expect(specs[i].scheduledAt, expected[i].date);
        expect(specs[i].title, contains('Mom'));
        expect(specs[i].title, contains('BP Tablet'));
        expect(specs[i].body, contains('Mom'));
        expect(specs[i].body, contains('BP Tablet'));
        expect(specs[i].body, contains(expected[i].snippet));
      }

      // Deterministic IDs prevent duplicate notifications across restarts.
      final secondPass = NotificationService.buildMedicineEndDateSpecs(
        medicine,
        now: now,
      );
      expect(
        specs.map((s) => s.id).toList(),
        secondPass.map((s) => s.id).toList(),
      );
    });

    test('never schedules before startDate or after endDate', () {
      final shortCourse = Medicine(
        id: 'med-short',
        parentName: AppConstants.parentDad,
        medicineName: 'Antibiotic',
        dosage: '500 mg',
        hour: 9,
        minute: 0,
        repeatFrequency: AppConstants.freqDaily,
        customDays: const [],
        startDate: DateTime(2026, 12, 18),
        endDate: DateTime(2026, 12, 20),
      );

      final specs = NotificationService.buildMedicineEndDateSpecs(
        shortCourse,
        now: DateTime(2026, 12, 14, 10, 0),
      );

      expect(specs.length, 3);
      expect(specs.first.scheduledAt, DateTime(2026, 12, 18, 9, 0));
      expect(specs.last.scheduledAt, DateTime(2026, 12, 20, 9, 0));
    });

    test('skips past countdown days and returns empty after endDate', () {
      final med = Medicine(
        id: 'med-past',
        parentName: AppConstants.parentMom,
        medicineName: 'Vitamin D',
        dosage: '1 Capsule',
        hour: 8,
        minute: 0,
        repeatFrequency: AppConstants.freqDaily,
        customDays: const [],
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 20),
      );

      final on18thAfternoon = NotificationService.buildMedicineEndDateSpecs(
        med,
        now: DateTime(2026, 12, 18, 12, 0),
      );
      expect(on18thAfternoon.length, 2); // 19th and 20th only

      final afterEnd = NotificationService.buildMedicineEndDateSpecs(
        med,
        now: DateTime(2026, 12, 21, 9, 0),
      );
      expect(afterEnd, isEmpty);
    });
  });

  group('Medicine dose schedule notifications', () {
    test('does not schedule doses after endDate and respects custom weekdays', () {
      final med = Medicine(
        id: 'med-custom',
        parentName: AppConstants.parentDad,
        medicineName: 'Calcium',
        dosage: '1 Tablet',
        hour: 20,
        minute: 0,
        repeatFrequency: AppConstants.freqCustom,
        customDays: const [DateTime.monday, DateTime.wednesday],
        startDate: DateTime(2026, 12, 14), // Monday
        endDate: DateTime(2026, 12, 17), // Thursday
      );

      final specs = NotificationService.buildMedicineDoseSpecs(
        med,
        now: DateTime(2026, 12, 14, 10, 0),
      );

      expect(specs.length, 2);
      expect(specs[0].scheduledAt, DateTime(2026, 12, 14, 20, 0));
      expect(specs[1].scheduledAt, DateTime(2026, 12, 16, 20, 0));
    });

    test('schedules Morning, Afternoon, and Night doses for multi-slot medicine', () {
      final med = Medicine(
        id: 'med-multislot',
        parentName: AppConstants.parentMom,
        medicineName: 'DILNIP 20MG',
        dosage: '1 Tablet',
        hour: 8,
        minute: 0,
        repeatFrequency: AppConstants.freqDaily,
        customDays: const [],
        startDate: DateTime(2026, 12, 14),
        endDate: DateTime(2026, 12, 15),
        timeSlots: const [
          AppConstants.slotMorning,
          AppConstants.slotAfternoon,
          AppConstants.slotNight,
        ],
        slotTimes: const {
          AppConstants.slotMorning: 8 * 60,
          AppConstants.slotAfternoon: 13 * 60,
          AppConstants.slotNight: 21 * 60,
        },
      );

      final specs = NotificationService.buildMedicineDoseSpecs(
        med,
        now: DateTime(2026, 12, 14, 7, 0),
      );

      expect(specs.length, 6);
      expect(specs[0].scheduledAt, DateTime(2026, 12, 14, 8, 0));
      expect(specs[1].scheduledAt, DateTime(2026, 12, 14, 13, 0));
      expect(specs[2].scheduledAt, DateTime(2026, 12, 14, 21, 0));
      expect(specs[3].scheduledAt, DateTime(2026, 12, 15, 8, 0));
      expect(specs.map((s) => s.id).toSet().length, 6);
    });
  });

  group('Doctor checkup reminder notifications', () {
    test('schedules 3 days before, 1 day before, and appointment day', () {
      final checkup = Checkup(
        id: 'chk-1',
        parentName: AppConstants.parentDad,
        checkupTitle: 'Cardiology Review',
        doctorOrHospital: 'City Heart Clinic',
        appointmentDateTime: DateTime(2026, 12, 24, 11, 30),
      );

      final specs = NotificationService.buildCheckupReminderSpecs(
        checkup,
        now: DateTime(2026, 12, 14, 10, 0),
      );

      expect(specs.length, 3);
      expect(specs[0].scheduledAt, DateTime(2026, 12, 21, 9, 0));
      expect(specs[0].body, contains('in 3 days'));
      expect(specs[1].scheduledAt, DateTime(2026, 12, 23, 9, 0));
      expect(specs[1].body, contains('tomorrow'));
      expect(specs[2].scheduledAt, DateTime(2026, 12, 24, 8, 0));
      expect(specs[2].body, contains('today'));
    });
  });
}
