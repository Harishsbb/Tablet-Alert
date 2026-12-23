import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/checkup.dart';
import '../models/medicine.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';

/// Pure specification for a scheduled local notification, separated from plugin
/// platform calls so scheduling math can be unit tested deterministically.
class ScheduledNotificationSpec {
  const ScheduledNotificationSpec({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    required this.channelId,
    required this.channelName,
    required this.channelDescription,
    this.payload,
  });

  final int id;
  final String title;
  final String body;
  final DateTime scheduledAt;
  final String channelId;
  final String channelName;
  final String channelDescription;
  final String? payload;
}

/// Manages local offline notifications for medicine end-date countdowns,
/// multi-slot medicine doses (Morning/Afternoon/Night), doctor checkups,
/// and instant test notifications.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String endDateChannelId = 'medicine_end_date_channel';
  static const String endDateChannelName = 'Medicine End-Date Alerts';
  static const String endDateChannelDesc =
      'Alerts during the final 6 days before a medicine course ends';

  static const String doseChannelId = 'medicine_dose_channel';
  static const String doseChannelName = 'Medicine Dose Reminders';
  static const String doseChannelDesc =
      'Morning, afternoon, and night medicine schedule reminders';

  static const String checkupChannelId = 'checkup_reminder_channel';
  static const String checkupChannelName = 'Doctor Checkup Reminders';
  static const String checkupChannelDesc =
      'Reminders 3 days before, 1 day before, and on checkup day';

  /// Number of days ahead to schedule individual dose alerts on Android.
  static const int doseScheduleHorizonDays = 14;

  static const int testNotificationId = 999999;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _notificationsGranted = false;
  bool _exactAlarmsGranted = false;

  bool get isInitialized => _initialized;
  bool get notificationsGranted => _notificationsGranted;
  bool get exactAlarmsGranted => _exactAlarmsGranted;

  /// Initializes timezone database and `flutter_local_notifications`.
  Future<void> init() async {
    if (_initialized) return;

    await _initTimeZone();

    if (kIsWeb) {
      _notificationsGranted = true;
      _initialized = true;
      return;
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(settings: initSettings);
    await _createNotificationChannels();
    await refreshPermissionStatus();

    _initialized = true;
  }

  Future<void> _initTimeZone() async {
    tz_data.initializeTimeZones();
    try {
      final timezoneInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));
    } catch (e) {
      debugPrint('NotificationService: falling back to UTC timezone ($e)');
      tz.setLocalLocation(tz.UTC);
    }
  }

  Future<void> _createNotificationChannels() async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin == null) return;

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        endDateChannelId,
        endDateChannelName,
        description: endDateChannelDesc,
        importance: Importance.high,
      ),
    );
    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        doseChannelId,
        doseChannelName,
        description: doseChannelDesc,
        importance: Importance.high,
      ),
    );
    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        checkupChannelId,
        checkupChannelName,
        description: checkupChannelDesc,
        importance: Importance.high,
      ),
    );
  }

  /// Requests Android 13+ notification permission and checks exact alarm status.
  Future<bool> requestPermissions({bool requestExactAlarms = false}) async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin == null) return true;

    try {
      final granted = await androidPlugin.requestNotificationsPermission();
      _notificationsGranted = granted ?? true;

      if (requestExactAlarms) {
        final canExact = await androidPlugin.canScheduleExactNotifications();
        if (canExact == false) {
          await androidPlugin.requestExactAlarmsPermission();
        }
      }
      await refreshPermissionStatus();
      return _notificationsGranted;
    } catch (e) {
      debugPrint('NotificationService.requestPermissions error: $e');
      return false;
    }
  }

  Future<void> refreshPermissionStatus() async {
    if (!_initialized || kIsWeb) return;
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin == null) return;

    try {
      _notificationsGranted =
          (await androidPlugin.areNotificationsEnabled()) ?? true;
      _exactAlarmsGranted =
          (await androidPlugin.canScheduleExactNotifications()) ?? false;
    } catch (e) {
      debugPrint('NotificationService.refreshPermissionStatus error: $e');
    }
  }

  /// Triggers an immediate sample medicine reminder notification so users can
  /// verify alerts, sound, and permissions on their device.
  Future<bool> showTestNotification({String parentName = 'Mom'}) async {
    try {
      if (!_initialized) {
        await init();
      }
      final granted = await requestPermissions();
      if (!granted) return false;

      const body =
          'Sample Medicine Reminder: BP Tablet (1 Tablet) • Notifications are working!';
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          doseChannelId,
          doseChannelName,
          channelDescription: doseChannelDesc,
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(body),
        ),
      );

      await _plugin.show(
        id: testNotificationId,
        title: '${AppConstants.appName} ($parentName)',
        body: body,
        notificationDetails: details,
        payload: 'test_notification',
      );
      return true;
    } catch (e) {
      debugPrint('NotificationService.showTestNotification error: $e');
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Pure schedule builders (tested directly in unit tests)
  // ---------------------------------------------------------------------------

  /// Builds the 6 final-day notifications for [medicine]:
  /// - 5 days before endDate: "Only 5 days left."
  /// - 4 days before endDate: "Only 4 days left."
  /// - 3 days before endDate: "Only 3 days left."
  /// - 2 days before endDate: "Only 2 days left."
  /// - 1 day before endDate: "Only 1 day left."
  /// - On endDate: "Medicine ends today!"
  static List<ScheduledNotificationSpec> buildMedicineEndDateSpecs(
    Medicine medicine, {
    DateTime? now,
  }) {
    if (!medicine.isActive) return const [];

    final current = now ?? DateTime.now();
    final start = AppDateUtils.dateOnly(medicine.startDate);
    final end = AppDateUtils.dateOnly(medicine.endDate);
    final specs = <ScheduledNotificationSpec>[];

    for (int daysLeft = 5; daysLeft >= 0; daysLeft--) {
      final alertDay = end.subtract(Duration(days: daysLeft));

      if (alertDay.isBefore(start) || alertDay.isAfter(end)) {
        continue;
      }

      final triggerTime = DateTime(
        alertDay.year,
        alertDay.month,
        alertDay.day,
        9,
        0,
      );

      if (!triggerTime.isAfter(current)) {
        continue;
      }

      final String countdownMsg;
      if (daysLeft == 0) {
        countdownMsg = 'Medicine ends today!';
      } else if (daysLeft == 1) {
        countdownMsg = 'Only 1 day left.';
      } else {
        countdownMsg = 'Only $daysLeft days left.';
      }

      specs.add(
        ScheduledNotificationSpec(
          id: medicineEndDateNotificationId(medicine.id, daysLeft),
          title: '${medicine.parentName}: ${medicine.medicineName}',
          body:
              '${medicine.medicineName} (${medicine.parentName}) — $countdownMsg',
          scheduledAt: triggerTime,
          channelId: endDateChannelId,
          channelName: endDateChannelName,
          channelDescription: endDateChannelDesc,
          payload: 'medicine_end:${medicine.id}',
        ),
      );
    }

    return specs;
  }

  /// Builds upcoming dose reminder notifications for all selected slots
  /// (Morning, Afternoon, Night) of [medicine] over [doseScheduleHorizonDays]
  /// days without ever scheduling past `endDate`.
  static List<ScheduledNotificationSpec> buildMedicineDoseSpecs(
    Medicine medicine, {
    DateTime? now,
  }) {
    if (!medicine.isActive) return const [];

    final current = now ?? DateTime.now();
    final today = AppDateUtils.dateOnly(current);
    final specs = <ScheduledNotificationSpec>[];
    final slots = medicine.effectiveTimeSlots;

    for (int offset = 0; offset < doseScheduleHorizonDays; offset++) {
      final day = today.add(Duration(days: offset));
      if (!AppDateUtils.isMedicineScheduledOnDate(medicine, day)) {
        continue;
      }

      for (int slotIndex = 0; slotIndex < slots.length; slotIndex++) {
        final slot = slots[slotIndex];
        final totalMinutes = medicine.minutesForSlot(slot);
        final triggerTime = DateTime(
          day.year,
          day.month,
          day.day,
          totalMinutes ~/ 60,
          totalMinutes % 60,
        );

        if (!triggerTime.isAfter(current)) {
          continue;
        }

        specs.add(
          ScheduledNotificationSpec(
            id: medicineDoseNotificationId(medicine.id, slotIndex, offset),
            title: '$slot Medicine for ${medicine.parentName}',
            body:
                'Time to take ${medicine.medicineName} (${medicine.dosage}).',
            scheduledAt: triggerTime,
            channelId: doseChannelId,
            channelName: doseChannelName,
            channelDescription: doseChannelDesc,
            payload: 'medicine_dose:${medicine.id}:$slot',
          ),
        );
      }
    }

    return specs;
  }

  /// Builds the 3 doctor checkup notifications:
  /// - 3 days before appointment
  /// - 1 day before appointment
  /// - On appointment day
  static List<ScheduledNotificationSpec> buildCheckupReminderSpecs(
    Checkup checkup, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final appt = checkup.appointmentDateTime;
    final apptDay = AppDateUtils.dateOnly(appt);
    final timeStr = AppDateUtils.formatTime(appt.hour, appt.minute);
    final specs = <ScheduledNotificationSpec>[];

    final offsets = <({int daysBefore, int slot, String label})>[
      (daysBefore: 3, slot: 0, label: 'in 3 days'),
      (daysBefore: 1, slot: 1, label: 'tomorrow'),
      (daysBefore: 0, slot: 2, label: 'today'),
    ];

    for (final item in offsets) {
      final targetDay = apptDay.subtract(Duration(days: item.daysBefore));
      DateTime triggerTime;

      if (item.daysBefore == 0) {
        final morningReminder = DateTime(
          targetDay.year,
          targetDay.month,
          targetDay.day,
          8,
          0,
        );
        final oneHourBefore = appt.subtract(const Duration(hours: 1));
        triggerTime = appt.hour < 9 ? oneHourBefore : morningReminder;
      } else {
        triggerTime = DateTime(
          targetDay.year,
          targetDay.month,
          targetDay.day,
          9,
          0,
        );
      }

      if (!triggerTime.isAfter(current)) {
        continue;
      }

      specs.add(
        ScheduledNotificationSpec(
          id: checkupNotificationId(checkup.id, item.slot),
          title:
              'Checkup Reminder (${checkup.parentName}): ${checkup.checkupTitle}',
          body:
              '${checkup.parentName} has ${checkup.checkupTitle} at ${checkup.doctorOrHospital} ${item.label} ($timeStr).',
          scheduledAt: triggerTime,
          channelId: checkupChannelId,
          channelName: checkupChannelName,
          channelDescription: checkupChannelDesc,
          payload: 'checkup:${checkup.id}',
        ),
      );
    }

    return specs;
  }

  // ---------------------------------------------------------------------------
  // Scheduling & cancellation
  // ---------------------------------------------------------------------------

  Future<void> scheduleMedicineNotifications(Medicine medicine) async {
    if (kIsWeb) return;
    await cancelMedicineNotifications(medicine.id);
    if (!medicine.isActive) return;

    final endDateSpecs = buildMedicineEndDateSpecs(medicine);
    final doseSpecs = buildMedicineDoseSpecs(medicine);

    for (final spec in [...endDateSpecs, ...doseSpecs]) {
      await _scheduleSpec(spec);
    }
  }

  Future<void> cancelMedicineNotifications(String medicineId) async {
    if (kIsWeb) return;
    for (int daysLeft = 0; daysLeft <= 5; daysLeft++) {
      await _safeCancel(medicineEndDateNotificationId(medicineId, daysLeft));
    }
    for (int slotIndex = 0; slotIndex < 3; slotIndex++) {
      for (int offset = 0; offset < doseScheduleHorizonDays; offset++) {
        await _safeCancel(
          medicineDoseNotificationId(medicineId, slotIndex, offset),
        );
      }
    }
    // Cancel any legacy single-slot dose IDs from earlier versions.
    for (int offset = 0; offset < doseScheduleHorizonDays; offset++) {
      await _safeCancel(_stableId('med_dose_${medicineId}_$offset'));
    }
  }

  Future<void> scheduleCheckupNotifications(Checkup checkup) async {
    if (kIsWeb) return;
    await cancelCheckupNotifications(checkup.id);
    final specs = buildCheckupReminderSpecs(checkup);
    for (final spec in specs) {
      await _scheduleSpec(spec);
    }
  }

  Future<void> cancelCheckupNotifications(String checkupId) async {
    if (kIsWeb) return;
    for (int slot = 0; slot < 3; slot++) {
      await _safeCancel(checkupNotificationId(checkupId, slot));
    }
  }

  /// Clears and reschedules all active medicine and checkup notifications.
  Future<void> rescheduleAllNotifications({
    required List<Medicine> medicines,
    required List<Checkup> checkups,
  }) async {
    if (!_initialized) {
      await init();
    }
    if (kIsWeb) return;
    await refreshPermissionStatus();

    try {
      await _plugin.cancelAllPendingNotifications();
    } catch (e) {
      debugPrint('NotificationService.cancelAllPendingNotifications error: $e');
    }

    for (final medicine in medicines) {
      if (medicine.isActive) {
        final endDateSpecs = buildMedicineEndDateSpecs(medicine);
        final doseSpecs = buildMedicineDoseSpecs(medicine);
        for (final spec in [...endDateSpecs, ...doseSpecs]) {
          await _scheduleSpec(spec);
        }
      }
    }

    for (final checkup in checkups) {
      final specs = buildCheckupReminderSpecs(checkup);
      for (final spec in specs) {
        await _scheduleSpec(spec);
      }
    }
  }

  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    try {
      return await _plugin.pendingNotificationRequests();
    } catch (e) {
      debugPrint('NotificationService.getPendingNotifications error: $e');
      return const [];
    }
  }

  Future<void> _scheduleSpec(ScheduledNotificationSpec spec) async {
    if (kIsWeb) return;
    try {
      final tzScheduledDate = tz.TZDateTime.from(spec.scheduledAt, tz.local);
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          spec.channelId,
          spec.channelName,
          channelDescription: spec.channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(spec.body),
        ),
      );

      final mode = _exactAlarmsGranted
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      await _plugin.zonedSchedule(
        id: spec.id,
        title: spec.title,
        body: spec.body,
        scheduledDate: tzScheduledDate,
        notificationDetails: details,
        androidScheduleMode: mode,
        payload: spec.payload,
      );
    } catch (e) {
      debugPrint('NotificationService._scheduleSpec error (${spec.id}): $e');
    }
  }

  Future<void> _safeCancel(int id) async {
    try {
      await _plugin.cancel(id: id);
    } catch (e) {
      debugPrint('NotificationService._safeCancel error ($id): $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Deterministic 31-bit notification IDs
  // ---------------------------------------------------------------------------

  static int medicineEndDateNotificationId(String medicineId, int daysLeft) {
    return _stableId('med_end_${medicineId}_$daysLeft');
  }

  static int medicineDoseNotificationId(
    String medicineId,
    int slotIndex,
    int dayOffset,
  ) {
    return _stableId('med_dose_${medicineId}_s${slotIndex}_$dayOffset');
  }

  static int checkupNotificationId(String checkupId, int slot) {
    return _stableId('checkup_${checkupId}_$slot');
  }

  /// FNV-1a 32-bit hash masked to positive 31-bit signed integer.
  static int _stableId(String key) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < key.length; i++) {
      hash ^= key.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    final positive = hash & 0x7FFFFFFF;
    return positive == 0 ? 1 : positive;
  }
}
