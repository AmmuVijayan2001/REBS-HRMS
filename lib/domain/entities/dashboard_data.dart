import 'package:equatable/equatable.dart';

import 'attendance_record.dart';
import 'attendance_snapshot.dart';
import 'employee.dart';
import 'leave_balance.dart';

class DashboardData extends Equatable {
  const DashboardData({
    required this.employee,
    required this.attendance,
    required this.leaveBalance,
  });

  final Employee employee;
  final AttendanceSnapshot attendance;
  final LeaveBalance leaveBalance;

  AttendanceRecord get todayAttendance => attendance.today;

  List<AttendanceRecord> get latestAttendance => attendance.records
      .where((record) => record.status != 'not_started')
      .take(5)
      .toList();

  @override
  List<Object?> get props => [employee, attendance, leaveBalance];
}
