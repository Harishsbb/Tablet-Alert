import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:mom_dad_health_reminder/main.dart';
import 'package:mom_dad_health_reminder/theme/app_theme.dart';
import 'package:mom_dad_health_reminder/models/checkup.dart';
import 'package:mom_dad_health_reminder/models/medicine.dart';
import 'package:mom_dad_health_reminder/screens/add_medicine_screen.dart';
import 'package:mom_dad_health_reminder/services/database_service.dart';
import 'package:mom_dad_health_reminder/utils/constants.dart';
import 'package:mom_dad_health_reminder/utils/date_utils.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('health_reminder_ui_test_');
    await DatabaseService.instance.initForTesting(tempDir.path);
  });

  tearDown(() async {
    await DatabaseService.instance.closeForTesting();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets(
    'mobile layout renders cleanly without overflow, shows prescription section & Test Notification',
    timeout: const Timeout(Duration(seconds: 15)),
    (WidgetTester tester) async {
      // Simulate narrow mobile phone screen (360x780).
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final today = AppDateUtils.dateOnly(DateTime.now());
      final db = DatabaseService.instance;

      await tester.runAsync(() async {
        await db.saveMedicine(
          Medicine(
            id: 'ui-mom-1',
            parentName: AppConstants.parentMom,
            medicineName: 'DILNIP 20MG',
            dosage: '1 tablet',
            hour: 8,
            minute: 0,
            repeatFrequency: AppConstants.freqDaily,
            customDays: const [],
            startDate: today.subtract(const Duration(days: 2)),
            endDate: today.add(const Duration(days: 14)),
            timeSlots: const [AppConstants.slotMorning],
          ),
        );
        await db.saveMedicine(
          Medicine(
            id: 'ui-mom-2',
            parentName: AppConstants.parentMom,
            medicineName: 'ETILOF CR 1.5MG',
            dosage: '1 tablet',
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
            id: 'ui-dad-1',
            parentName: AppConstants.parentDad,
            checkupTitle: 'Dental Checkup',
            doctorOrHospital: 'Dr. Rao Clinic',
            appointmentDateTime: today.add(const Duration(days: 5, hours: 10)),
          ),
        );
      });

      await tester.pumpWidget(const MomDadHealthReminderApp());
      await tester.pump(const Duration(milliseconds: 300));

      await tester.pumpAndSettle();
      expect(find.textContaining("Mom's care plan"), findsOneWidget);
      expect(find.text("MOM'S PRESCRIPTION"), findsOneWidget);
      expect(find.text("TODAY'S TIMELINE"), findsOneWidget);
      expect(find.textContaining('Morning'), findsWidgets);
      expect(find.textContaining('Evening'), findsWidgets);
      expect(find.textContaining('Night'), findsWidgets);
      expect(find.text('DILNIP 20MG'), findsWidgets);
      expect(find.text('ETILOF CR 1.5MG'), findsWidgets);
      expect(find.text('Test Notification'), findsOneWidget);
      expect(find.text('PDF / Backup Data'), findsOneWidget);
      expect(find.text('Insert PDF'), findsOneWidget);
      expect(find.text('Mark Taken'), findsNothing);

      // Switch to Medications tab and verify clean layout without clipping or Mark Taken.
      await tester.tap(find.bySemanticsLabel('Medications'));
      await tester.pumpAndSettle();
      expect(find.text('DILNIP 20MG'), findsOneWidget);
      expect(find.text('ETILOF CR 1.5MG'), findsOneWidget);
      expect(find.text('Mark Taken'), findsNothing);

      // Switch back to Home, test Mom → Dad → Mom → Dad rapid switching!
      await tester.tap(find.bySemanticsLabel('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dad'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('Mom'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('Dad'));
      await tester.pumpAndSettle();
      expect(find.textContaining("Dad's care plan"), findsOneWidget);
      expect(find.text("DAD'S PRESCRIPTION"), findsOneWidget);
      expect(find.text('DILNIP 20MG'), findsNothing);
      await tester.ensureVisible(find.text('Dental Checkup'));
      expect(find.text('Dental Checkup'), findsOneWidget);

      // Open "+ Add Medicine / Checkup" sheet and verify Import PDF / Backup Data option.
      await tester.ensureVisible(find.text('Add Medicine / Checkup'));
      await tester.tap(find.text('Add Medicine / Checkup'));
      await tester.pumpAndSettle();
      expect(find.text('Add Reminder for Dad'), findsOneWidget);
      expect(find.text('Import PDF / Backup Data'), findsOneWidget);
      Navigator.of(tester.element(find.text('Add Reminder for Dad'))).pop();
      await tester.pumpAndSettle();

      // Open Reminders tab and verify Medicine Reminders view renders.
      await tester.tap(find.bySemanticsLabel('Reminders'));
      await tester.pumpAndSettle();
      expect(find.text('Medicine Reminders'), findsOneWidget);
      expect(find.text('UPCOMING ALERTS'), findsOneWidget);
    },
  );

  testWidgets('AddMedicineScreen supports Morning, Afternoon, Night multi-selection and 1 Month chip', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: FLocalizations.localizationsDelegates,
        supportedLocales: FLocalizations.supportedLocales,
        theme: AppTheme.materialLight,
        builder: (context, child) => FTheme(
          data: AppTheme.foruiLight,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const AddMedicineScreen(initialParent: AppConstants.parentMom),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Morning'), findsOneWidget);
    expect(find.text('Afternoon / Evening'), findsOneWidget);
    expect(find.text('Night'), findsOneWidget);

    // Select Afternoon / Evening and Night in addition to Morning.
    await tester.tap(find.text('Afternoon / Evening'));
    await tester.tap(find.text('Night'));
    await tester.pump(const Duration(milliseconds: 200));

    // Verify 1 Month supply chip sets 30-day course.
    await tester.ensureVisible(find.text('1 Month'));
    await tester.tap(find.text('1 Month'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('30-day course'), findsOneWidget);

    // Verify per-tablet prescription upload is NOT asked again.
    expect(find.text("Using Mom's Saved Prescription"), findsNothing);
    expect(find.text("Mom's Prescription"), findsOneWidget);
  });
}
