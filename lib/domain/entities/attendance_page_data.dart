import 'package:equatable/equatable.dart';

import 'attendance_event.dart';
import 'attendance_record.dart';
import 'employee.dart';

class AttendancePageData extends Equatable {
  const AttendancePageData({
    required this.employee,
    required this.today,
    required this.events,
    required this.isFromCache,
  });

  final Employee employee;
  final AttendanceRecord today;
  final List<AttendanceEvent> events;
  final bool isFromCache;

  AttendanceRecord get displayedToday {
    DateTime? checkIn = today.checkIn;
    DateTime? checkOut = today.checkOut;
    for (final event in events) {
      if (event.localDate != today.date ||
          event.syncStatus == AttendanceSyncStatus.rejected) {
        continue;
      }
      if (event.type == AttendanceEventType.checkIn) {
        checkIn ??= event.timestamp;
      }
      if (event.type == AttendanceEventType.checkOut) {
        checkOut ??= event.timestamp;
      }
    }
    return AttendanceRecord(
      date: today.date,
      checkIn: checkIn,
      checkOut: checkOut,
      status: checkOut != null
          ? 'complete'
          : checkIn != null
          ? 'in_progress'
          : 'not_started',
    );
  }

  List<AttendanceEvent> get recentEvents => events.reversed.take(10).toList();

  @override
  List<Object?> get props => [employee, today, events, isFromCache];
}
