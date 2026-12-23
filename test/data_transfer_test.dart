import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mom_dad_health_reminder/models/checkup.dart';
import 'package:mom_dad_health_reminder/models/medicine.dart';
import 'package:mom_dad_health_reminder/services/data_transfer_service.dart';
import 'package:mom_dad_health_reminder/services/database_service.dart';
import 'package:mom_dad_health_reminder/utils/constants.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('health_reminder_export_');
    await DatabaseService.instance.initForTesting(tempDir.path);
  });

  tearDown(() async {
    await DatabaseService.instance.closeForTesting();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('exports and restores medicines, checkups, and prescriptions offline', () async {
    final db = DatabaseService.instance;
    final today = DateTime(2026, 12, 23);

    // Create a dummy prescription file in tempDir.
    final rxFile = File('${tempDir.path}/sample_rx.pdf');
    await rxFile.writeAsBytes([0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x34]);

    await db.setParentPrescriptionPaths(AppConstants.parentMom, [rxFile.path]);
    await db.saveMedicine(
      Medicine(
        id: 'exp-1',
        parentName: AppConstants.parentMom,
        medicineName: 'DILNIP 20MG',
        dosage: '1 Tablet',
        hour: 8,
        minute: 0,
        repeatFrequency: AppConstants.freqDaily,
        customDays: const [],
        startDate: today,
        endDate: today.add(const Duration(days: 29)),
        timeSlots: const [AppConstants.slotMorning, AppConstants.slotNight],
        slotTimes: const {
          AppConstants.slotMorning: 8 * 60,
          AppConstants.slotNight: 21 * 60,
        },
      ),
    );
    await db.saveCheckup(
      Checkup(
        id: 'chk-exp-1',
        parentName: AppConstants.parentDad,
        checkupTitle: 'Sugar Review',
        doctorOrHospital: 'Dr. Nair Clinic',
        appointmentDateTime: today.add(const Duration(days: 4, hours: 10)),
      ),
    );

    final backupBytes = await DataTransferService.instance.buildBackupJsonBytes();
    expect(backupBytes.isNotEmpty, isTrue);

    // Clear database and restore from backup bytes.
    await db.deleteMedicine('exp-1');
    await db.deleteCheckup('chk-exp-1');
    await db.setParentPrescriptionPaths(AppConstants.parentMom, const []);
    expect(db.getAllMedicines(), isEmpty);
    expect(db.getAllCheckups(), isEmpty);

    int counter = 0;
    final summary = await DataTransferService.instance.restoreFromBackupBytes(
      backupBytes,
      rescheduleNotifications: false,
      savePrescriptionBytes: (Uint8List data, String ext) async {
        counter++;
        final out = File('${tempDir.path}/restored_$counter$ext');
        await out.writeAsBytes(data, flush: true);
        return out.path;
      },
    );

    expect(summary.medicinesRestored, 1);
    expect(summary.checkupsRestored, 1);
    expect(summary.prescriptionFilesRestored, 1);
    expect(db.getAllMedicines().first.medicineName, 'DILNIP 20MG');
    expect(db.getAllMedicines().first.effectiveTimeSlots, [
      AppConstants.slotMorning,
      AppConstants.slotNight,
    ]);
    expect(db.getAllCheckups().first.checkupTitle, 'Sugar Review');
    expect(db.getParentPrescriptionPaths(AppConstants.parentMom).length, 1);
  });

  test('builds a valid PDF health report for Mom & Dad', () async {
    final db = DatabaseService.instance;
    final today = DateTime(2026, 12, 23);

    await db.saveMedicine(
      Medicine(
        id: 'pdf-1',
        parentName: AppConstants.parentMom,
        medicineName: 'BP Tablet',
        dosage: '1 Tablet',
        hour: 8,
        minute: 0,
        repeatFrequency: AppConstants.freqDaily,
        customDays: const [],
        startDate: today,
        endDate: today.add(const Duration(days: 15)),
      ),
    );
    await db.saveCheckup(
      Checkup(
        id: 'pdf-chk-1',
        parentName: AppConstants.parentMom,
        checkupTitle: 'Cardiology',
        doctorOrHospital: 'City Hospital',
        appointmentDateTime: today.add(const Duration(days: 3, hours: 11)),
      ),
    );

    final pdfBytes = await DataTransferService.instance
        .buildHealthReportPdfBytes(includePrescriptions: false);

    expect(pdfBytes.length, greaterThan(500));
    // Valid PDF starts with "%PDF-"
    expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
  });

  test('restored backup medicines automatically populate Morning, Evening, and Night slots', () async {
    final db = DatabaseService.instance;
    final today = DateTime(2026, 12, 23);

    final backupJson = jsonEncode({
      'version': 1,
      'medicines': [
        {
          'id': 'slot-test-1',
          'parentName': AppConstants.parentMom,
          'medicineName': 'DILNIP 20MG',
          'dosage': '1 Tablet',
          'hour': 8,
          'minute': 0,
          'repeatFrequency': AppConstants.freqDaily,
          'customDays': [],
          'startDate': today.toIso8601String(),
          'endDate': today.add(const Duration(days: 10)).toIso8601String(),
          'timeSlots': ['morning', 'Evening', 'NIGHT'],
        },
      ],
      'checkups': [],
      'prescriptions': {},
    });

    await DataTransferService.instance.restoreFromBackupBytes(
      Uint8List.fromList(utf8.encode(backupJson)),
      rescheduleNotifications: false,
    );

    final counts = db.getSlotTabletCountsForParent(
      AppConstants.parentMom,
      date: today,
    );
    expect(counts[AppConstants.slotMorning], 1);
    expect(counts[AppConstants.slotAfternoon], 1);
    expect(counts[AppConstants.slotNight], 1);
  });

  test('exported PDF contains embedded backup that re-imports medicines, slots, and checkups', () async {
    final db = DatabaseService.instance;
    final today = DateTime(2026, 12, 23);

    await db.saveMedicine(
      Medicine(
        id: 'pdf-roundtrip-med-1',
        parentName: AppConstants.parentMom,
        medicineName: 'BP Tablet',
        dosage: '1 Tablet',
        hour: 8,
        minute: 0,
        repeatFrequency: AppConstants.freqDaily,
        customDays: const [],
        startDate: today,
        endDate: today.add(const Duration(days: 15)),
        timeSlots: const [AppConstants.slotMorning],
      ),
    );
    await db.saveCheckup(
      Checkup(
        id: 'pdf-roundtrip-chk-1',
        parentName: AppConstants.parentMom,
        checkupTitle: 'Cardiology',
        doctorOrHospital: 'City Hospital',
        appointmentDateTime: today.add(const Duration(days: 3, hours: 11)),
      ),
    );

    final pdfBytes = await DataTransferService.instance
        .buildHealthReportPdfBytes(includePrescriptions: false);

    // Clear existing records to simulate importing on another device.
    await db.deleteMedicine('pdf-roundtrip-med-1');
    await db.deleteCheckup('pdf-roundtrip-chk-1');
    expect(db.getAllMedicines(), isEmpty);
    expect(db.getAllCheckups(), isEmpty);

    final extracted = DataTransferService.instance
        .extractBackupBytesFromPdf(pdfBytes);
    expect(extracted, isNotNull);

    final summary = await DataTransferService.instance.restoreFromBackupBytes(
      extracted!,
      rescheduleNotifications: false,
    );
    expect(summary.medicinesRestored, 1);
    expect(summary.checkupsRestored, 1);

    final restoredMedicines = db.getMedicinesForParent(AppConstants.parentMom);
    expect(restoredMedicines.length, 1);
    expect(restoredMedicines.first.medicineName, 'BP Tablet');

    final restoredCheckups = db.getCheckupsForParent(AppConstants.parentMom);
    expect(restoredCheckups.length, 1);
    expect(restoredCheckups.first.checkupTitle, 'Cardiology');

    final counts = db.getSlotTabletCountsForParent(
      AppConstants.parentMom,
      date: today,
    );
    expect(counts[AppConstants.slotMorning], 1);
  });

  test('legacy Tablet Alert PDF without keywords parses medicines, slots, and checkups', () async {
    final db = DatabaseService.instance;
    final today = DateTime(2026, 12, 23);

    final doc = pw.Document(title: 'Tablet Alert - Legacy Report');
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Text('Tablet Alert - Health & Medicine Report'),
          pw.Text("Mom's Health Schedule"),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Medicine',
              'Dosage',
              'Timings',
              'Repeat',
              'Duration',
              'Status',
            ],
            data: const [
              [
                'harish\n(after food)',
                '2',
                'Morning (8:00 AM)\nNight (9:00 PM)',
                'Daily',
                '23 Dec 2026 - 21 Jan 2027',
                '29 days left',
              ],
            ],
          ),
          pw.Text("Mom's Doctor Checkups"),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Checkup',
              'Doctor / Hospital',
              'Appointment Date & Time',
              'Notes',
            ],
            data: const [
              [
                'Eye Exam',
                'Dr. Mehta',
                '26 Dec 2026 at 10:30 AM',
                'Bring glasses',
              ],
            ],
          ),
        ],
      ),
    );
    final legacyPdfBytes = await doc.save();

    final extracted = DataTransferService.instance
        .extractBackupBytesFromPdf(legacyPdfBytes);
    expect(extracted, isNotNull);

    final summary = await DataTransferService.instance.restoreFromBackupBytes(
      extracted!,
      rescheduleNotifications: false,
    );
    expect(summary.medicinesRestored, 1);
    expect(summary.checkupsRestored, 1);

    final meds = db.getMedicinesForParent(AppConstants.parentMom);
    expect(meds.length, 1);
    expect(meds.first.medicineName, 'harish');
    expect(meds.first.notes, 'after food');
    expect(meds.first.dosage, '2');

    final counts = db.getSlotTabletCountsForParent(
      AppConstants.parentMom,
      date: today,
    );
    expect(counts[AppConstants.slotMorning], 1);
    expect(counts[AppConstants.slotAfternoon], 0);
    expect(counts[AppConstants.slotNight], 1);

    final chks = db.getCheckupsForParent(AppConstants.parentMom);
    expect(chks.length, 1);
    expect(chks.first.checkupTitle, 'Eye Exam');
    expect(chks.first.doctorOrHospital, 'Dr. Mehta');
    expect(chks.first.notes, 'Bring glasses');
  });
}
