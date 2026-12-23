import 'package:intl/intl.dart';

import '../models/medicine.dart';
import 'constants.dart';

/// Date, schedule, and formatting utilities used across database, notifications, and UI.
class AppDateUtils {
  AppDateUtils._();

  static final DateFormat _fullDateFormat = DateFormat('EEEE, d MMMM yyyy');
  static final DateFormat _chipDateFormat = DateFormat('EEE, d MMM yyyy');
  static final DateFormat _shortDateFormat = DateFormat('d MMM yyyy');
  static final DateFormat _dayMonthFormat = DateFormat('d MMM');
  static final DateFormat _keyDateFormat = DateFormat('yyyy-MM-dd');

  /// Strips the time component, returning midnight in local time.
  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Returns true when [a] and [b] fall on the same calendar date.
  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Dynamic warm greeting based on local hour.
  static String greetingForTime(DateTime dt) {
    if (dt.hour < 12) return 'Good Morning!';
    if (dt.hour < 17) return 'Good Afternoon!';
    return 'Good Evening!';
  }

  /// Formats a full human-readable header date, e.g. "Monday, 14 December 2026".
  static String formatFullDate(DateTime dt) => _fullDateFormat.format(dt);

  /// Formats a compact header pill date, e.g. "Tue, 15 Dec 2026".
  static String formatChipDate(DateTime dt) => _chipDateFormat.format(dt);

  /// Formats a concise date, e.g. "20 Dec 2026".
  static String formatShortDate(DateTime dt) => _shortDateFormat.format(dt);

  /// Formats day + month, e.g. "17 Dec".
  static String formatDayMonth(DateTime dt) => _dayMonthFormat.format(dt);

  /// Formats 24-hour [hour] and [minute] to 12-hour AM/PM string, e.g. "8:00 AM".
  static String formatTime(int hour, int minute) {
    final dt = DateTime(2026, 1, 1, hour, minute);
    return DateFormat('h:mm a').format(dt);
  }

  /// Formats minutes-since-midnight (0..1439) to 12-hour AM/PM string.
  static String formatMinutes(int totalMinutes) {
    final clamped = totalMinutes.clamp(0, 1439);
    return formatTime(clamped ~/ 60, clamped % 60);
  }

  /// Formats a full date and time, e.g. "20 Dec 2026 at 10:30 AM".
  static String formatDateTime(DateTime dt) {
    return '${_shortDateFormat.format(dt)} at ${DateFormat('h:mm a').format(dt)}';
  }

  /// Deterministic daily history key: `<medicineId>_<yyyy-MM-dd>`.
  static String historyKey(String medicineId, DateTime date) {
    return '${medicineId}_${_keyDateFormat.format(date)}';
  }

  /// Slot-specific daily history key: `<medicineId>_<yyyy-MM-dd>_<slot>`.
  static String historyKeyForSlot(
    String medicineId,
    DateTime date,
    String slot,
  ) {
    return '${medicineId}_${_keyDateFormat.format(date)}_$slot';
  }

  /// Calculates remaining days from [fromDate] (default today) until [endDate].
  /// Example: End Date 20 Dec, fromDate 15 Dec -> 5 days remaining.
  /// End Date 20 Dec, fromDate 20 Dec -> 0 (ends today).
  static int remainingDays(DateTime endDate, {DateTime? fromDate}) {
    final base = dateOnly(fromDate ?? DateTime.now());
    final end = dateOnly(endDate);
    return end.difference(base).inDays;
  }

  /// Human-friendly label for remaining days of a medicine.
  static String remainingDaysLabel(DateTime endDate, {DateTime? fromDate}) {
    final days = remainingDays(endDate, fromDate: fromDate);
    if (days < 0) {
      final ago = days.abs();
      return ago == 1 ? 'Ended yesterday' : 'Ended $ago days ago';
    }
    if (days == 0) {
      return 'Medicine ends today!';
    }
    if (days == 1) {
      return 'Only 1 day left!';
    }
    if (days <= 5) {
      return 'Only $days days left';
    }
    return '$days days left';
  }

  /// Returns true if [medicine] is scheduled to be taken on calendar [date].
  static bool isMedicineScheduledOnDate(Medicine medicine, DateTime date) {
    if (!medicine.isActive) return false;

    final target = dateOnly(date);
    final start = dateOnly(medicine.startDate);
    final end = dateOnly(medicine.endDate);

    if (target.isBefore(start) || target.isAfter(end)) {
      return false;
    }

    switch (medicine.repeatFrequency) {
      case AppConstants.freqDaily:
        return true;
      case AppConstants.freqWeekly:
        final weekdays = medicine.customDays.isNotEmpty
            ? medicine.customDays
            : [start.weekday];
        return weekdays.contains(target.weekday);
      case AppConstants.freqCustom:
        if (medicine.customDays.isEmpty) return false;
        return medicine.customDays.contains(target.weekday);
      default:
        return true;
    }
  }

  /// Human-readable weekday short names (1=Mon .. 7=Sun).
  static String weekdayShort(int weekday) {
    const names = {
      DateTime.monday: 'Mon',
      DateTime.tuesday: 'Tue',
      DateTime.wednesday: 'Wed',
      DateTime.thursday: 'Thu',
      DateTime.friday: 'Fri',
      DateTime.saturday: 'Sat',
      DateTime.sunday: 'Sun',
    };
    return names[weekday] ?? '';
  }

  /// Formats a medicine's repeat schedule for display.
  static String formatRepeatSchedule(Medicine medicine) {
    if (medicine.repeatFrequency == AppConstants.freqDaily) {
      return 'Daily';
    }
    if (medicine.repeatFrequency == AppConstants.freqWeekly) {
      final day = medicine.customDays.isNotEmpty
          ? medicine.customDays.first
          : medicine.startDate.weekday;
      return 'Weekly (${weekdayShort(day)})';
    }
    if (medicine.customDays.isEmpty) {
      return 'Custom';
    }
    final sorted = List<int>.from(medicine.customDays)..sort();
    return sorted.map(weekdayShort).join(', ');
  }

  /// Human-readable countdown for an upcoming checkup appointment.
  static String checkupCountdownLabel(
    DateTime appointmentDateTime, {
    DateTime? fromDate,
  }) {
    final now = fromDate ?? DateTime.now();
    final days = dateOnly(appointmentDateTime).difference(dateOnly(now)).inDays;
    if (days < 0) {
      return 'Past appointment';
    }
    if (days == 0) {
      return 'Today';
    }
    if (days == 1) {
      return 'Tomorrow';
    }
    return '$days days left';
  }

  /// Friendly relative date label for the Reminders list ("Today", "Tomorrow", "17 Dec").
  static String relativeReminderDate(DateTime date, {DateTime? fromDate}) {
    final now = fromDate ?? DateTime.now();
    final diff = dateOnly(date).difference(dateOnly(now)).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    return formatDayMonth(date);
  }
}
