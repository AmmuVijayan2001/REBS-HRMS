import '../entities/attendance_event.dart';
import '../entities/attendance_snapshot.dart';
import '../entities/data_result.dart';

abstract interface class AttendanceRepository {
  Future<DataResult<AttendanceSnapshot>> getAttendance({
    required DateTime month,
    required String companyTimeZone,
    bool forceRefresh = false,
  });

  /// Writes to the durable outbox before returning to the caller.
  Future<void> saveAttendanceEvent(AttendanceEvent event);

  Future<List<AttendanceEvent>> getPendingAttendanceEvents();

  Future<List<AttendanceEvent>> getAttendanceEvents();

  Future<void> sendAttendanceEvent(AttendanceEvent event);

  Future<void> updateAttendanceEventStatus(
    String eventId,
    AttendanceSyncStatus status, {
    String? rejectionReason,
  });
}
