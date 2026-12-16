import 'package:equatable/equatable.dart';

enum LeaveType { casual, sick }

class LeaveRequest extends Equatable {
  const LeaveRequest({
    required this.id,
    required this.employeeId,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.numberOfDays,
    required this.reason,
    required this.status,
    required this.submittedAt,
  });

  final String id;
  final String employeeId;
  final LeaveType type;
  final DateTime startDate;
  final DateTime endDate;
  final int numberOfDays;
  final String reason;
  final String status;
  final DateTime submittedAt;

  @override
  List<Object?> get props => [
    id,
    employeeId,
    type,
    startDate,
    endDate,
    numberOfDays,
    reason,
    status,
    submittedAt,
  ];
}
