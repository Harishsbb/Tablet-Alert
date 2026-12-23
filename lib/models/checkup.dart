import 'package:hive/hive.dart';

/// Represents a doctor checkup appointment for Mom or Dad.
class Checkup {
  Checkup({
    required this.id,
    required this.parentName,
    required this.checkupTitle,
    required this.doctorOrHospital,
    required this.appointmentDateTime,
    this.notes,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final String parentName;
  final String checkupTitle;
  final String doctorOrHospital;
  final DateTime appointmentDateTime;
  final String? notes;
  final DateTime createdAt;

  Checkup copyWith({
    String? id,
    String? parentName,
    String? checkupTitle,
    String? doctorOrHospital,
    DateTime? appointmentDateTime,
    String? notes,
    bool clearNotes = false,
    DateTime? createdAt,
  }) {
    return Checkup(
      id: id ?? this.id,
      parentName: parentName ?? this.parentName,
      checkupTitle: checkupTitle ?? this.checkupTitle,
      doctorOrHospital: doctorOrHospital ?? this.doctorOrHospital,
      appointmentDateTime: appointmentDateTime ?? this.appointmentDateTime,
      notes: clearNotes ? null : (notes ?? this.notes),
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

/// Manual Hive TypeAdapter for [Checkup].
class CheckupAdapter extends TypeAdapter<Checkup> {
  @override
  final int typeId = 2;

  @override
  Checkup read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Checkup(
      id: fields[0] as String,
      parentName: fields[1] as String,
      checkupTitle: fields[2] as String,
      doctorOrHospital: fields[3] as String,
      appointmentDateTime: fields[4] as DateTime,
      notes: fields[5] as String?,
      createdAt: (fields[6] as DateTime?) ?? DateTime.now(),
    );
  }

  @override
  void write(BinaryWriter writer, Checkup obj) {
    writer
      ..writeByte(7)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.parentName)
      ..writeByte(2)
      ..write(obj.checkupTitle)
      ..writeByte(3)
      ..write(obj.doctorOrHospital)
      ..writeByte(4)
      ..write(obj.appointmentDateTime)
      ..writeByte(5)
      ..write(obj.notes)
      ..writeByte(6)
      ..write(obj.createdAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CheckupAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
