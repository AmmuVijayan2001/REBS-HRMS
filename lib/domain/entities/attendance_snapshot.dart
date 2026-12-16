import 'package:equatable/equatable.dart';

import 'attendance_record.dart';

class AttendanceSnapshot extends Equatable {
  const AttendanceSnapshot({required this.records, required this.today});

  final List<AttendanceRecord> records;
  final AttendanceRecord today;

  AttendanceSnapshot copyWith({List<AttendanceRecord>? records}) =>
      AttendanceSnapshot(records: records ?? this.records, today: today);

  @override
  List<Object?> get props => [records, today];
}
