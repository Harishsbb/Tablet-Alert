import 'package:hive/hive.dart';

/// Tracks whether a scheduled medicine dose on a specific date was taken.
class MedicineHistory {
  MedicineHistory({
    required this.id,
    required this.medicineId,
    required this.scheduledDateTime,
    required this.isTaken,
    this.takenTimestamp,
  });

  /// Deterministic composite key: `<medicineId>_<yyyy-MM-dd>`
  final String id;
  final String medicineId;
  final DateTime scheduledDateTime;
  final bool isTaken;
  final DateTime? takenTimestamp;

  MedicineHistory copyWith({
    String? id,
    String? medicineId,
    DateTime? scheduledDateTime,
    bool? isTaken,
    DateTime? takenTimestamp,
    bool clearTakenTimestamp = false,
  }) {
    return MedicineHistory(
      id: id ?? this.id,
      medicineId: medicineId ?? this.medicineId,
      scheduledDateTime: scheduledDateTime ?? this.scheduledDateTime,
      isTaken: isTaken ?? this.isTaken,
      takenTimestamp: clearTakenTimestamp
          ? null
          : (takenTimestamp ?? this.takenTimestamp),
    );
  }
}

/// Manual Hive TypeAdapter for [MedicineHistory].
class MedicineHistoryAdapter extends TypeAdapter<MedicineHistory> {
  @override
  final int typeId = 1;

  @override
  MedicineHistory read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return MedicineHistory(
      id: fields[0] as String,
      medicineId: fields[1] as String,
      scheduledDateTime: fields[2] as DateTime,
      isTaken: (fields[3] as bool?) ?? false,
      takenTimestamp: fields[4] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, MedicineHistory obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.medicineId)
      ..writeByte(2)
      ..write(obj.scheduledDateTime)
      ..writeByte(3)
      ..write(obj.isTaken)
      ..writeByte(4)
      ..write(obj.takenTimestamp);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MedicineHistoryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
