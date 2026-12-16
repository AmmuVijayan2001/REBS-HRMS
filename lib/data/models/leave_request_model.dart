import '../../domain/entities/leave_request.dart';

class LeaveRequestModel extends LeaveRequest {
  const LeaveRequestModel({
    required super.id,
    required super.employeeId,
    required super.type,
    required super.startDate,
    required super.endDate,
    required super.numberOfDays,
    required super.reason,
    required super.status,
    required super.submittedAt,
  });

  factory LeaveRequestModel.fromJson(Map<String, dynamic> json) =>
      LeaveRequestModel(
        id: json['id'] as String,
        employeeId: json['employeeId'] as String,
        type: LeaveType.values.byName(json['type'] as String),
        startDate: DateTime.parse(json['startDate'] as String),
        endDate: DateTime.parse(json['endDate'] as String),
        numberOfDays: (json['numberOfDays'] as num).toInt(),
        reason: json['reason'] as String,
        status: json['status'] as String,
        submittedAt: DateTime.parse(json['submittedAt'] as String),
      );

  factory LeaveRequestModel.fromMap(Map<String, Object?> row) =>
      LeaveRequestModel(
        id: row['id'] as String,
        employeeId: row['employee_id'] as String,
        type: LeaveType.values.byName(row['type'] as String),
        startDate: DateTime.parse(row['start_date'] as String),
        endDate: DateTime.parse(row['end_date'] as String),
        numberOfDays: (row['number_of_days'] as num).toInt(),
        reason: row['reason'] as String,
        status: row['status'] as String,
        submittedAt: DateTime.parse(row['submitted_at'] as String),
      );

  factory LeaveRequestModel.fromEntity(LeaveRequest request) =>
      LeaveRequestModel(
        id: request.id,
        employeeId: request.employeeId,
        type: request.type,
        startDate: request.startDate,
        endDate: request.endDate,
        numberOfDays: request.numberOfDays,
        reason: request.reason,
        status: request.status,
        submittedAt: request.submittedAt,
      );

  Map<String, Object?> toMap() => {
    'id': id,
    'employee_id': employeeId,
    'type': type.name,
    'start_date': _dateOnly(startDate),
    'end_date': _dateOnly(endDate),
    'number_of_days': numberOfDays,
    'reason': reason,
    'status': status,
    'submitted_at': submittedAt.toUtc().toIso8601String(),
  };

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
