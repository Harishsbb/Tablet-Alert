import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/checkup.dart';
import '../models/medicine.dart';
import '../models/medicine_history.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';

/// Offline local persistence service backed by Hive.
class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  bool _initialized = false;

  late Box<Medicine> _medicinesBox;
  late Box<MedicineHistory> _historyBox;
  late Box<Checkup> _checkupsBox;
  late Box<String> _settingsBox;

  Box<Medicine> get medicinesBox => _medicinesBox;
  Box<MedicineHistory> get historyBox => _historyBox;
  Box<Checkup> get checkupsBox => _checkupsBox;
  Box<String> get settingsBox => _settingsBox;

  bool get isInitialized => _initialized;

  /// Initializes Hive using Flutter's app documents directory.
  Future<void> init() async {
    if (_initialized) return;
    await Hive.initFlutter();
    await _registerAdaptersAndOpenBoxes();
  }

  /// Initializes Hive at a custom [directoryPath] (used in automated tests).
  @visibleForTesting
  Future<void> initForTesting(String directoryPath) async {
    Hive.init(directoryPath);
    await _registerAdaptersAndOpenBoxes();
  }

  Future<void> _registerAdaptersAndOpenBoxes() async {
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(MedicineAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(MedicineHistoryAdapter());
    }
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter(CheckupAdapter());
    }

    _medicinesBox = await Hive.openBox<Medicine>(AppConstants.medicinesBoxName);
    _historyBox = await Hive.openBox<MedicineHistory>(
      AppConstants.historyBoxName,
    );
    _checkupsBox = await Hive.openBox<Checkup>(AppConstants.checkupsBoxName);
    _settingsBox = await Hive.openBox<String>(AppConstants.settingsBoxName);
    _initialized = true;
  }

  /// Closes boxes (useful in tests).
  @visibleForTesting
  Future<void> closeForTesting() async {
    if (!_initialized) return;
    await _medicinesBox.close();
    await _historyBox.close();
    await _checkupsBox.close();
    await _settingsBox.close();
    _initialized = false;
  }

  // ---------------------------------------------------------------------------
  // Per-Parent Shared Prescriptions (Supports Multiple Pages Per Person)
  // ---------------------------------------------------------------------------

  String _prescriptionKey(String parentName) => 'prescription_$parentName';
  String _prescriptionPagesKey(String parentName) =>
      'prescription_pages_$parentName';

  /// Returns all saved prescription page paths for [parentName] in page order.
  /// Automatically migrates any single-page or legacy per-medicine path.
  List<String> getParentPrescriptionPaths(String parentName) {
    final encoded = _settingsBox.get(_prescriptionPagesKey(parentName));
    if (encoded != null && encoded.isNotEmpty) {
      try {
        final decoded = (jsonDecode(encoded) as List).cast<String>();
        return decoded.where((p) => p.isNotEmpty).toList();
      } catch (_) {
        // Fallback below if malformed.
      }
    }

    final single = _settingsBox.get(_prescriptionKey(parentName));
    if (single != null && single.isNotEmpty) {
      return [single];
    }

    for (final med in getMedicinesForParent(parentName)) {
      if (med.prescriptionImagePath != null &&
          med.prescriptionImagePath!.isNotEmpty) {
        return [med.prescriptionImagePath!];
      }
    }
    return const [];
  }

  /// Returns the primary (first) prescription image path for [parentName].
  String? getParentPrescriptionPath(String parentName) {
    final pages = getParentPrescriptionPaths(parentName);
    return pages.isEmpty ? null : pages.first;
  }

  /// Replaces the full list of prescription pages for [parentName].
  Future<void> setParentPrescriptionPaths(
    String parentName,
    List<String> paths,
  ) async {
    final clean = paths.where((p) => p.isNotEmpty).toList();
    final pagesKey = _prescriptionPagesKey(parentName);
    final singleKey = _prescriptionKey(parentName);

    if (clean.isEmpty) {
      await _settingsBox.delete(pagesKey);
      await _settingsBox.delete(singleKey);
      for (final med in getMedicinesForParent(parentName)) {
        if (med.prescriptionImagePath != null) {
          await _medicinesBox.put(
            med.id,
            med.copyWith(clearPrescriptionImage: true),
          );
        }
      }
    } else {
      await _settingsBox.put(pagesKey, jsonEncode(clean));
      await _settingsBox.put(singleKey, clean.first);
    }
  }

  /// Saves or clears a single prescription path for [parentName].
  Future<void> setParentPrescriptionPath(
    String parentName,
    String? path,
  ) async {
    if (path == null || path.isEmpty) {
      await setParentPrescriptionPaths(parentName, const []);
    } else {
      await setParentPrescriptionPaths(parentName, [path]);
    }
  }

  /// Appends one or more prescription pages for [parentName].
  Future<void> addParentPrescriptionPages(
    String parentName,
    List<String> newPaths,
  ) async {
    if (newPaths.isEmpty) return;
    final current = List<String>.from(getParentPrescriptionPaths(parentName));
    current.addAll(newPaths.where((p) => p.isNotEmpty));
    await setParentPrescriptionPaths(parentName, current);
  }

  /// Replaces page at [index] for [parentName] and returns the replaced path.
  Future<String?> replaceParentPrescriptionPage(
    String parentName,
    int index,
    String newPath,
  ) async {
    final current = List<String>.from(getParentPrescriptionPaths(parentName));
    if (index < 0 || index >= current.length) {
      current.add(newPath);
      await setParentPrescriptionPaths(parentName, current);
      return null;
    }
    final oldPath = current[index];
    current[index] = newPath;
    await setParentPrescriptionPaths(parentName, current);
    return oldPath;
  }

  /// Removes page at [index] for [parentName] and returns the removed path.
  Future<String?> removeParentPrescriptionPage(
    String parentName,
    int index,
  ) async {
    final current = List<String>.from(getParentPrescriptionPaths(parentName));
    if (index < 0 || index >= current.length) return null;
    final removed = current.removeAt(index);
    await setParentPrescriptionPaths(parentName, current);
    return removed;
  }

  /// Resolves all prescription page paths for [medicine], preferring the
  /// parent's shared prescription pages.
  List<String> getEffectivePrescriptionPaths(Medicine medicine) {
    final parentPages = getParentPrescriptionPaths(medicine.parentName);
    if (parentPages.isNotEmpty) return parentPages;
    if (medicine.prescriptionImagePath != null &&
        medicine.prescriptionImagePath!.isNotEmpty) {
      return [medicine.prescriptionImagePath!];
    }
    return const [];
  }

  /// Resolves the primary prescription path to display for [medicine].
  String? getEffectivePrescriptionPath(Medicine medicine) {
    final pages = getEffectivePrescriptionPaths(medicine);
    return pages.isEmpty ? null : pages.first;
  }

  // ---------------------------------------------------------------------------
  // Medicines
  // ---------------------------------------------------------------------------

  List<Medicine> getAllMedicines() {
    return _medicinesBox.values.toList()..sort(_compareTime);
  }

  List<Medicine> getMedicinesForParent(String parentName) {
    return _medicinesBox.values
        .where((m) => m.parentName == parentName)
        .toList()
      ..sort(_compareTime);
  }

  /// Returns medicines scheduled on [date] (defaults to today) for [parentName].
  List<Medicine> getScheduledMedicinesForParent(
    String parentName, {
    DateTime? date,
  }) {
    final targetDate = date ?? DateTime.now();
    return _medicinesBox.values
        .where(
          (m) =>
              m.parentName == parentName &&
              AppDateUtils.isMedicineScheduledOnDate(m, targetDate),
        )
        .toList()
      ..sort(_compareTime);
  }

  Future<void> saveMedicine(Medicine medicine) async {
    await _medicinesBox.put(medicine.id, medicine);
  }

  Future<void> deleteMedicine(String medicineId) async {
    await _medicinesBox.delete(medicineId);
    final historyKeysToDelete = _historyBox.values
        .where((h) => h.medicineId == medicineId)
        .map((h) => h.id)
        .toList();
    if (historyKeysToDelete.isNotEmpty) {
      await _historyBox.deleteAll(historyKeysToDelete);
    }
  }

  // ---------------------------------------------------------------------------
  // Medicine History (Slot-Aware Taken / Not Taken per day)
  // ---------------------------------------------------------------------------

  MedicineHistory? getHistoryForMedicineOnDate(
    String medicineId,
    DateTime date,
  ) {
    final key = AppDateUtils.historyKey(medicineId, date);
    return _historyBox.get(key);
  }

  bool isMedicineTakenOnDate(String medicineId, DateTime date) {
    final med = _medicinesBox.get(medicineId);
    if (med != null) {
      return isMedicineFullyTakenOnDate(med, date);
    }
    return getHistoryForMedicineOnDate(medicineId, date)?.isTaken ?? false;
  }

  bool isMedicineSlotTakenOnDate(
    Medicine medicine,
    DateTime date,
    String slot,
  ) {
    final slotKey = AppDateUtils.historyKeyForSlot(medicine.id, date, slot);
    final slotHistory = _historyBox.get(slotKey);
    if (slotHistory != null) {
      return slotHistory.isTaken;
    }
    // Backwards-compatibility with single-slot legacy history entries.
    if (medicine.effectiveTimeSlots.length == 1) {
      return _historyBox
              .get(AppDateUtils.historyKey(medicine.id, date))
              ?.isTaken ??
          false;
    }
    return false;
  }

  bool isMedicineFullyTakenOnDate(Medicine medicine, DateTime date) {
    return medicine.effectiveTimeSlots.every(
      (slot) => isMedicineSlotTakenOnDate(medicine, date, slot),
    );
  }

  Future<void> setMedicineSlotTaken(
    Medicine medicine,
    DateTime date,
    String slot,
    bool isTaken,
  ) async {
    final mins = medicine.minutesForSlot(slot);
    final slotKey = AppDateUtils.historyKeyForSlot(medicine.id, date, slot);
    final scheduledDateTime = DateTime(
      date.year,
      date.month,
      date.day,
      mins ~/ 60,
      mins % 60,
    );
    final entry = MedicineHistory(
      id: slotKey,
      medicineId: medicine.id,
      scheduledDateTime: scheduledDateTime,
      isTaken: isTaken,
      takenTimestamp: isTaken ? DateTime.now() : null,
    );
    await _historyBox.put(slotKey, entry);

    // Keep legacy key synchronized for single-slot medicines.
    if (medicine.effectiveTimeSlots.length == 1) {
      final legacyKey = AppDateUtils.historyKey(medicine.id, date);
      await _historyBox.put(
        legacyKey,
        entry.copyWith(id: legacyKey),
      );
    }
  }

  Future<void> setMedicineTaken(
    Medicine medicine,
    DateTime date,
    bool isTaken,
  ) async {
    for (final slot in medicine.effectiveTimeSlots) {
      await setMedicineSlotTaken(medicine, date, slot, isTaken);
    }
  }

  int getTotalDosesCount(String parentName, {DateTime? date}) {
    final targetDate = date ?? DateTime.now();
    final scheduled = getScheduledMedicinesForParent(
      parentName,
      date: targetDate,
    );
    int total = 0;
    for (final med in scheduled) {
      total += med.effectiveTimeSlots.length;
    }
    return total;
  }

  /// Counts how many tablets are scheduled in Morning, Afternoon/Evening,
  /// and Night for [parentName] on [date].
  Map<String, int> getSlotTabletCountsForParent(
    String parentName, {
    DateTime? date,
  }) {
    final targetDate = date ?? DateTime.now();
    final scheduled = getScheduledMedicinesForParent(
      parentName,
      date: targetDate,
    );
    int morning = 0;
    int afternoon = 0;
    int night = 0;

    for (final med in scheduled) {
      final slots = med.effectiveTimeSlots;
      if (slots.contains(AppConstants.slotMorning)) morning++;
      if (slots.contains(AppConstants.slotAfternoon) ||
          slots.contains('Evening')) {
        afternoon++;
      }
      if (slots.contains(AppConstants.slotNight)) night++;
    }

    return {
      AppConstants.slotMorning: morning,
      AppConstants.slotAfternoon: afternoon,
      AppConstants.slotNight: night,
    };
  }

  int getPendingDosesCount(String parentName, {DateTime? date}) {
    final targetDate = date ?? DateTime.now();
    final scheduled = getScheduledMedicinesForParent(
      parentName,
      date: targetDate,
    );
    int pending = 0;
    for (final med in scheduled) {
      for (final slot in med.effectiveTimeSlots) {
        if (!isMedicineSlotTakenOnDate(med, targetDate, slot)) {
          pending++;
        }
      }
    }
    return pending;
  }

  int getTakenDosesCount(String parentName, {DateTime? date}) {
    final targetDate = date ?? DateTime.now();
    final scheduled = getScheduledMedicinesForParent(
      parentName,
      date: targetDate,
    );
    int taken = 0;
    for (final med in scheduled) {
      for (final slot in med.effectiveTimeSlots) {
        if (isMedicineSlotTakenOnDate(med, targetDate, slot)) {
          taken++;
        }
      }
    }
    return taken;
  }

  // ---------------------------------------------------------------------------
  // Checkups
  // ---------------------------------------------------------------------------

  List<Checkup> getAllCheckups() {
    return _checkupsBox.values.toList()
      ..sort((a, b) => a.appointmentDateTime.compareTo(b.appointmentDateTime));
  }

  List<Checkup> getCheckupsForParent(String parentName) {
    return _checkupsBox.values
        .where((c) => c.parentName == parentName)
        .toList()
      ..sort((a, b) => a.appointmentDateTime.compareTo(b.appointmentDateTime));
  }

  /// Returns checkups from the start of [from]'s calendar day onward.
  List<Checkup> getUpcomingCheckupsForParent(
    String parentName, {
    DateTime? from,
  }) {
    final todayStart = AppDateUtils.dateOnly(from ?? DateTime.now());
    return _checkupsBox.values
        .where(
          (c) =>
              c.parentName == parentName &&
              !c.appointmentDateTime.isBefore(todayStart),
        )
        .toList()
      ..sort((a, b) => a.appointmentDateTime.compareTo(b.appointmentDateTime));
  }

  Checkup? getNextUpcomingCheckup(String parentName, {DateTime? from}) {
    final upcoming = getUpcomingCheckupsForParent(parentName, from: from);
    if (upcoming.isEmpty) return null;
    return upcoming.first;
  }

  Future<void> saveCheckup(Checkup checkup) async {
    await _checkupsBox.put(checkup.id, checkup);
  }

  Future<void> deleteCheckup(String checkupId) async {
    await _checkupsBox.delete(checkupId);
  }

  int _compareTime(Medicine a, Medicine b) {
    final aMinutes = a.earliestMinutes;
    final bMinutes = b.earliestMinutes;
    if (aMinutes != bMinutes) return aMinutes.compareTo(bMinutes);
    return a.medicineName.toLowerCase().compareTo(b.medicineName.toLowerCase());
  }
}
