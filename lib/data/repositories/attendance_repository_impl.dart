import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

import '../../core/utils/company_clock.dart';
import '../../domain/entities/attendance_event.dart';
import '../../domain/entities/attendance_snapshot.dart';
import '../../domain/entities/data_result.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../datasources/local/hrms_local_data_source.dart';
import '../datasources/remote/hrms_remote_data_source.dart';
import '../models/attendance_event_model.dart';

class AttendanceRepositoryImpl implements AttendanceRepository {
  const AttendanceRepositoryImpl({required this.remote, required this.local});

  final HrmsRemoteDataSource remote;
  final HrmsLocalDataSource local;

  @override
  Future<DataResult<AttendanceSnapshot>> getAttendance({
    required DateTime month,
    required String companyTimeZone,
    bool forceRefresh = false,
  }) async {
    final monthKey = DateFormat('yyyy-MM').format(month);
    final todayDate = CompanyClock.dateAt(DateTime.now(), companyTimeZone);
    try {
      final snapshot = await remote.getAttendance(month: month);
      await local.saveAttendance(month: monthKey, snapshot: snapshot);
      return DataResult(data: snapshot, isFromCache: false);
    } on DioException {
      final cached = await local.getAttendance(
        month: monthKey,
        todayDate: todayDate,
      );
      if (cached == null) rethrow;
      return DataResult(data: cached, isFromCache: true);
    }
  }

  @override
  Future<void> saveAttendanceEvent(AttendanceEvent event) =>
      local.saveAttendanceEvent(event);

  @override
  Future<List<AttendanceEvent>> getPendingAttendanceEvents() async =>
      local.getPendingAttendanceEvents();

  @override
  Future<List<AttendanceEvent>> getAttendanceEvents() async =>
      local.getAllAttendanceEvents();

  @override
  Future<void> updateAttendanceEventStatus(
    String eventId,
    AttendanceSyncStatus status, {
    String? rejectionReason,
  }) => local.updateAttendanceEventStatus(
    eventId: eventId,
    status: status,
    rejectionReason: rejectionReason,
  );

  /// Sends one outbox item. Synchronization ordering/retries are owned by Phase 6.
  @override
  Future<void> sendAttendanceEvent(AttendanceEvent event) =>
      remote.sendAttendanceEvent(AttendanceEventModel.fromEntity(event));
}
