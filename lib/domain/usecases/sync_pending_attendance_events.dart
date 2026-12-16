import 'package:dio/dio.dart';

import '../entities/attendance_event.dart';
import '../entities/attendance_sync_summary.dart';
import '../repositories/attendance_repository.dart';

class SyncPendingAttendanceEvents {
  SyncPendingAttendanceEvents(this.repository);

  final AttendanceRepository repository;
  bool _isSyncing = false;

  Future<AttendanceSyncSummary> call() async {
    if (_isSyncing) {
      return const AttendanceSyncSummary(
        syncedCount: 0,
        rejectedCount: 0,
        pendingCount: 0,
        alreadyRunning: true,
      );
    }

    _isSyncing = true;
    var syncedCount = 0;
    var rejectedCount = 0;
    String? errorMessage;
    try {
      final pending = await repository.getPendingAttendanceEvents();
      final rejectedDependencies = <String>{};
      for (var index = 0; index < pending.length; index++) {
        final event = pending[index];
        if (rejectedDependencies.contains(event.eventId)) continue;
        try {
          // The same UUID is sent on every retry. A timeout may have happened
          // after the server committed the event, so never mint a replacement.
          await repository.sendAttendanceEvent(event);
          await repository.updateAttendanceEventStatus(
            event.eventId,
            AttendanceSyncStatus.synced,
          );
          syncedCount++;
        } on DioException catch (error) {
          final statusCode = error.response?.statusCode;
          if (_isPermanentRejection(statusCode)) {
            final message =
                _serverMessage(error) ??
                'The server rejected this attendance event.';
            await repository.updateAttendanceEventStatus(
              event.eventId,
              AttendanceSyncStatus.rejected,
              rejectionReason: message,
            );
            rejectedCount++;

            if (event.type == AttendanceEventType.checkIn) {
              for (final dependent in pending.skip(index + 1)) {
                if (dependent.localDate == event.localDate &&
                    dependent.type == AttendanceEventType.checkOut) {
                  await repository.updateAttendanceEventStatus(
                    dependent.eventId,
                    AttendanceSyncStatus.rejected,
                    rejectionReason:
                        'This check-out depends on a check-in the server rejected.',
                  );
                  rejectedDependencies.add(dependent.eventId);
                  rejectedCount++;
                }
              }
            }
            continue;
          }

          // Network failures, timeouts, 408/429, and 5xx responses remain
          // pending. Stop here so later events cannot pass this one in order.
          errorMessage =
              _serverMessage(error) ??
              'Sync paused. Your event is still saved and will be retried.';
          break;
        } catch (_) {
          // A local status write can fail after the server accepted the event.
          // Leave it pending; retrying its original UUID is idempotent.
          errorMessage =
              'Sync paused. Your event is still saved and will be retried.';
          break;
        }
      }

      final remaining = await repository.getPendingAttendanceEvents();
      return AttendanceSyncSummary(
        syncedCount: syncedCount,
        rejectedCount: rejectedCount,
        pendingCount: remaining.length,
        errorMessage: errorMessage,
      );
    } finally {
      _isSyncing = false;
    }
  }

  bool _isPermanentRejection(int? statusCode) =>
      statusCode != null &&
      statusCode >= 400 &&
      statusCode < 500 &&
      statusCode != 408 &&
      statusCode != 429;

  String? _serverMessage(DioException error) {
    final body = error.response?.data;
    if (body is Map && body['error'] is Map) {
      final message = (body['error'] as Map)['message'];
      if (message is String) return message;
    }
    return null;
  }
}
