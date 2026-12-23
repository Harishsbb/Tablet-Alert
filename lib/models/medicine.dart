import 'package:hive/hive.dart';

import '../utils/constants.dart';

/// Represents a medicine schedule for either Mom or Dad, supporting one or
/// more daily time slots (Morning, Afternoon, Night).
class Medicine {
  Medicine({
    required this.id,
    required this.parentName,
    required this.medicineName,
    required this.dosage,
    required this.hour,
    required this.minute,
    required this.repeatFrequency,
    required this.customDays,
    required this.startDate,
    required this.endDate,
    this.prescriptionImagePath,
    this.notes,
    this.isActive = true,
    DateTime? createdAt,
    List<String>? timeSlots,
    Map<String, int>? slotTimes,
  }) : createdAt = createdAt ?? DateTime.now(),
       timeSlots = timeSlots ?? [_inferSlotFromHour(hour)],
       slotTimes =
           slotTimes ??
           {
             (timeSlots != null && timeSlots.isNotEmpty)
                     ? timeSlots.first
                     : _inferSlotFromHour(hour):
                 hour * 60 + minute,
           };

  final String id;
  final String parentName;
  final String medicineName;
  final String dosage;
  final int hour;
  final int minute;

  /// 'Daily', 'Weekly', or 'Custom'
  final String repeatFrequency;

  /// Weekdays (1 = Monday .. 7 = Sunday) used for Weekly or Custom schedules.
  final List<int> customDays;

  final DateTime startDate;
  final DateTime endDate;
  final String? prescriptionImagePath;
  final String? notes;
  final bool isActive;
  final DateTime createdAt;

  /// Ordered list of selected slots from ['Morning', 'Afternoon', 'Night'].
  final List<String> timeSlots;

  /// Clock time in minutes since midnight per slot (e.g. {'Morning': 480}).
  final Map<String, int> slotTimes;

  /// Normalizes raw slot labels (e.g. 'Evening' -> 'Afternoon', case-insensitive).
  static String? normalizeSlotName(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'morning') return AppConstants.slotMorning;
    if (lower == 'afternoon' ||
        lower == 'evening' ||
        lower == 'afternoon / evening' ||
        lower == 'eve') {
      return AppConstants.slotAfternoon;
    }
    if (lower == 'night' || lower == 'bedtime') return AppConstants.slotNight;
    return null;
  }

  /// Returns ordered active time slots (`Morning`, `Afternoon`, `Night`).
  List<String> get effectiveTimeSlots {
    if (timeSlots.isEmpty) {
      return [_inferSlotFromHour(hour)];
    }
    final normalized = timeSlots
        .map(normalizeSlotName)
        .whereType<String>()
        .toSet();
    final ordered = <String>[];
    for (final slot in AppConstants.timeSlots) {
      if (normalized.contains(slot)) {
        ordered.add(slot);
      }
    }
    return ordered.isEmpty ? [_inferSlotFromHour(hour)] : ordered;
  }

  /// Returns minutes-since-midnight for [slot].
  int minutesForSlot(String slot) {
    final stored = slotTimes[slot];
    if (stored != null) return stored;
    if (effectiveTimeSlots.length == 1 && effectiveTimeSlots.first == slot) {
      return hour * 60 + minute;
    }
    return AppConstants.defaultSlotMinutes[slot] ?? (8 * 60);
  }

  /// Earliest scheduled minutes-since-midnight across all selected slots.
  int get earliestMinutes {
    final slots = effectiveTimeSlots;
    var minVal = minutesForSlot(slots.first);
    for (final s in slots.skip(1)) {
      final m = minutesForSlot(s);
      if (m < minVal) minVal = m;
    }
    return minVal;
  }

  static String _inferSlotFromHour(int hour) {
    if (hour < 12) return AppConstants.slotMorning;
    if (hour < 17) return AppConstants.slotAfternoon;
    return AppConstants.slotNight;
  }

  Medicine copyWith({
    String? id,
    String? parentName,
    String? medicineName,
    String? dosage,
    int? hour,
    int? minute,
    String? repeatFrequency,
    List<int>? customDays,
    DateTime? startDate,
    DateTime? endDate,
    String? prescriptionImagePath,
    bool clearPrescriptionImage = false,
    String? notes,
    bool clearNotes = false,
    bool? isActive,
    DateTime? createdAt,
    List<String>? timeSlots,
    Map<String, int>? slotTimes,
  }) {
    return Medicine(
      id: id ?? this.id,
      parentName: parentName ?? this.parentName,
      medicineName: medicineName ?? this.medicineName,
      dosage: dosage ?? this.dosage,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      repeatFrequency: repeatFrequency ?? this.repeatFrequency,
      customDays: customDays ?? List<int>.from(this.customDays),
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      prescriptionImagePath: clearPrescriptionImage
          ? null
          : (prescriptionImagePath ?? this.prescriptionImagePath),
      notes: clearNotes ? null : (notes ?? this.notes),
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      timeSlots: timeSlots ?? List<String>.from(this.timeSlots),
      slotTimes: slotTimes ?? Map<String, int>.from(this.slotTimes),
    );
  }
}

/// Manual Hive TypeAdapter for [Medicine] preserving fields 0..13 for existing
/// records while adding multi-slot fields 14 & 15 cleanly.
class MedicineAdapter extends TypeAdapter<Medicine> {
  @override
  final int typeId = 0;

  @override
  Medicine read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    final hour = fields[4] as int;
    final minute = fields[5] as int;
    final rawSlots = (fields[14] as List?)?.cast<String>();
    final rawSlotTimes = (fields[15] as Map?)?.map(
      (k, v) => MapEntry(k as String, v as int),
    );

    return Medicine(
      id: fields[0] as String,
      parentName: fields[1] as String,
      medicineName: fields[2] as String,
      dosage: fields[3] as String,
      hour: hour,
      minute: minute,
      repeatFrequency: fields[6] as String,
      customDays: (fields[7] as List?)?.cast<int>() ?? <int>[],
      startDate: fields[8] as DateTime,
      endDate: fields[9] as DateTime,
      prescriptionImagePath: fields[10] as String?,
      notes: fields[11] as String?,
      isActive: (fields[12] as bool?) ?? true,
      createdAt: (fields[13] as DateTime?) ?? DateTime.now(),
      timeSlots: rawSlots,
      slotTimes: rawSlotTimes,
    );
  }

  @override
  void write(BinaryWriter writer, Medicine obj) {
    writer
      ..writeByte(16)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.parentName)
      ..writeByte(2)
      ..write(obj.medicineName)
      ..writeByte(3)
      ..write(obj.dosage)
      ..writeByte(4)
      ..write(obj.hour)
      ..writeByte(5)
      ..write(obj.minute)
      ..writeByte(6)
      ..write(obj.repeatFrequency)
      ..writeByte(7)
      ..write(obj.customDays)
      ..writeByte(8)
      ..write(obj.startDate)
      ..writeByte(9)
      ..write(obj.endDate)
      ..writeByte(10)
      ..write(obj.prescriptionImagePath)
      ..writeByte(11)
      ..write(obj.notes)
      ..writeByte(12)
      ..write(obj.isActive)
      ..writeByte(13)
      ..write(obj.createdAt)
      ..writeByte(14)
      ..write(obj.timeSlots)
      ..writeByte(15)
      ..write(obj.slotTimes);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MedicineAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
