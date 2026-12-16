import '../../domain/entities/attendance_record.dart';

class AttendanceRecordModel extends AttendanceRecord {
  const AttendanceRecordModel({
    required super.date,
    required super.status,
    super.checkIn,
    super.checkOut,
  });

  factory AttendanceRecordModel.fromJson(Map<String, dynamic> json) =>
      AttendanceRecordModel(
        date: json['date'] as String,
        status: json['status'] as String,
        checkIn: _dateOrNull(json['checkIn']),
        checkOut: _dateOrNull(json['checkOut']),
      );

  factory AttendanceRecordModel.fromMap(Map<String, Object?> row) =>
      AttendanceRecordModel(
        date: row['date'] as String,
        status: row['status'] as String,
        checkIn: _dateOrNull(row['check_in']),
        checkOut: _dateOrNull(row['check_out']),
      );

  Map<String, Object?> toMap() => {
    'date': date,
    'check_in': checkIn?.toIso8601String(),
    'check_out': checkOut?.toIso8601String(),
    'status': status,
  };

  static DateTime? _dateOrNull(Object? value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();
}
