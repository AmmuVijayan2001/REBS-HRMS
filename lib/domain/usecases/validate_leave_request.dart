import '../entities/leave_balance.dart';
import '../entities/leave_request.dart';

class LeaveRequestInput {
  const LeaveRequestInput({
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.reason,
  });

  final LeaveType type;
  final DateTime startDate;
  final DateTime endDate;
  final String reason;
}

/// Pure business rules shared by the leave form and unit tests.
class ValidateLeaveRequest {
  const ValidateLeaveRequest();

  String? call({
    required LeaveRequestInput input,
    required LeaveBalance balance,
    required List<LeaveRequest> existing,
    required DateTime today,
  }) {
    final start = _day(input.startDate);
    final end = _day(input.endDate);
    final currentDay = _day(today);
    if (end.isBefore(start)) return 'End date must be on or after start date.';
    if (start.isBefore(currentDay)) return 'Leave cannot start in the past.';
    if (input.reason.trim().length < 10) {
      return 'Reason must contain at least 10 non-whitespace characters.';
    }

    final conflict = existing.any((request) {
      if (request.status != 'pending' && request.status != 'approved') {
        return false;
      }
      final requestStart = _day(request.startDate);
      final requestEnd = _day(request.endDate);
      return !start.isAfter(requestEnd) && !requestStart.isAfter(end);
    });
    if (conflict) {
      return 'These dates overlap a pending or approved leave request.';
    }

    final days = end.difference(start).inDays + 1;
    final available = input.type == LeaveType.casual
        ? balance.casual.available
        : balance.sick.available;
    if (days > available) {
      return 'This request needs $days days, but only $available are available.';
    }
    return null;
  }

  static DateTime _day(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);
}
