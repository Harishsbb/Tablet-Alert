import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mom_dad_health_reminder/models/checkup.dart';
import 'package:mom_dad_health_reminder/models/medicine.dart';
import 'package:mom_dad_health_reminder/services/database_service.dart';
import 'package:mom_dad_health_reminder/utils/constants.dart';
import 'package:mom_dad_health_reminder/utils/date_utils.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('health_reminder_db_test_');
    await DatabaseService.instance.initForTesting(tempDir.path);
  });

  tearDown(() async {
    await DatabaseService.instance.closeForTesting();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('persists medicines, taken history, and checkups across restarts', () async {
    final db = DatabaseService.instance;
    final today = DateTime(2026, 12, 14);

    final momMed = Medicine(
      id: 'm1',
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
    final dadMed = Medicine(
      id: 'd1',
      parentName: AppConstants.parentDad,
      medicineName: 'Sugar Pill',
      dosage: '500 mg',
      hour: 9,
      minute: 30,
      repeatFrequency: AppConstants.freqWeekly,
      customDays: const [DateTime.monday], // 14 Dec 2026 is Monday
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 30),
    );
    final checkup = Checkup(
      id: 'c1',
      parentName: AppConstants.parentMom,
      checkupTitle: 'Eye Checkup',
      doctorOrHospital: 'Vision Care',
      appointmentDateTime: DateTime(2026, 12, 22, 10, 30),
    );

    await db.saveMedicine(momMed);
    await db.saveMedicine(dadMed);
    await db.saveCheckup(checkup);
    await db.setMedicineTaken(momMed, today, true);

    expect(db.getScheduledMedicinesForParent(AppConstants.parentMom, date: today).length, 1);
    expect(db.getScheduledMedicinesForParent(AppConstants.parentDad, date: today).length, 1);
    expect(db.getPendingDosesCount(AppConstants.parentMom, date: today), 0);
    expect(db.getPendingDosesCount(AppConstants.parentDad, date: today), 1);

    // Simulate app restart by closing and reopening Hive boxes.
    await db.closeForTesting();
    await db.initForTesting(tempDir.path);

    final reloadedMomMeds = db.getMedicinesForParent(AppConstants.parentMom);
    expect(reloadedMomMeds.length, 1);
    expect(reloadedMomMeds.first.medicineName, 'BP Tablet');
    expect(db.isMedicineTakenOnDate('m1', today), isTrue);

    final reloadedCheckup = db.getNextUpcomingCheckup(
      AppConstants.parentMom,
      from: today,
    );
    expect(reloadedCheckup, isNotNull);
    expect(reloadedCheckup!.checkupTitle, 'Eye Checkup');
  });

  test('remaining days helper matches 6-day countdown math', () {
    final end = DateTime(2026, 12, 20);
    expect(AppDateUtils.remainingDays(end, fromDate: DateTime(2026, 12, 15)), 5);
    expect(AppDateUtils.remainingDays(end, fromDate: DateTime(2026, 12, 19)), 1);
    expect(AppDateUtils.remainingDays(end, fromDate: DateTime(2026, 12, 20)), 0);
    expect(AppDateUtils.remainingDaysLabel(end, fromDate: DateTime(2026, 12, 20)), 'Medicine ends today!');
    expect(AppDateUtils.remainingDaysLabel(end, fromDate: DateTime(2026, 12, 19)), 'Only 1 day left!');
    expect(AppDateUtils.remainingDaysLabel(end, fromDate: DateTime(2026, 12, 15)), 'Only 5 days left');
  });

  test('stores separate multi-page prescriptions for Mom and Dad and tracks multi-slot doses', () async {
    final db = DatabaseService.instance;
    final today = DateTime(2026, 12, 14);

    await db.addParentPrescriptionPages(
      AppConstants.parentMom,
      ['/rx/mom_page1.jpg', '/rx/mom_page2.jpg'],
    );
    await db.setParentPrescriptionPath(AppConstants.parentDad, '/rx/dad.jpg');

    final med1 = Medicine(
      id: 'multi-1',
      parentName: AppConstants.parentMom,
      medicineName: 'DILNIP 20MG',
      dosage: '1 Tablet',
      hour: 8,
      minute: 0,
      repeatFrequency: AppConstants.freqDaily,
      customDays: const [],
      startDate: today,
      endDate: today.add(const Duration(days: 10)),
      timeSlots: const [AppConstants.slotMorning, AppConstants.slotNight],
      slotTimes: const {
        AppConstants.slotMorning: 8 * 60,
        AppConstants.slotNight: 21 * 60,
      },
    );
    await db.saveMedicine(med1);

    expect(db.getEffectivePrescriptionPaths(med1), [
      '/rx/mom_page1.jpg',
      '/rx/mom_page2.jpg',
    ]);
    expect(db.getParentPrescriptionPaths(AppConstants.parentDad), [
      '/rx/dad.jpg',
    ]);
    expect(db.getTotalDosesCount(AppConstants.parentMom, date: today), 2);
    expect(db.getPendingDosesCount(AppConstants.parentMom, date: today), 2);

    final slotCounts = db.getSlotTabletCountsForParent(
      AppConstants.parentMom,
      date: today,
    );
    expect(slotCounts[AppConstants.slotMorning], 1);
    expect(slotCounts[AppConstants.slotAfternoon], 0);
    expect(slotCounts[AppConstants.slotNight], 1);

    // Replace page 2 and verify persistence across restart.
    final oldReplaced = await db.replaceParentPrescriptionPage(
      AppConstants.parentMom,
      1,
      '/rx/mom_page2_v2.jpg',
    );
    expect(oldReplaced, '/rx/mom_page2.jpg');

    await db.setMedicineSlotTaken(med1, today, AppConstants.slotMorning, true);
    expect(db.getTakenDosesCount(AppConstants.parentMom, date: today), 1);
    expect(db.getPendingDosesCount(AppConstants.parentMom, date: today), 1);

    // Reopen Hive boxes to verify persistence across restart.
    await db.closeForTesting();
    await db.initForTesting(tempDir.path);

    expect(db.getParentPrescriptionPaths(AppConstants.parentMom), [
      '/rx/mom_page1.jpg',
      '/rx/mom_page2_v2.jpg',
    ]);
    expect(db.getTakenDosesCount(AppConstants.parentMom, date: today), 1);
  });
}
