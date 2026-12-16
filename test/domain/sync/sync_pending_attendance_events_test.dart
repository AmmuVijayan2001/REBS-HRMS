import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hrmsapp/domain/entities/attendance_event.dart';
import 'package:hrmsapp/domain/entities/attendance_snapshot.dart';
import 'package:hrmsapp/domain/entities/data_result.dart';
import 'package:hrmsapp/domain/repositories/attendance_repository.dart';
import 'package:hrmsapp/domain/usecases/sync_pending_attendance_events.dart';

void main() {
  test(
    'sends events sequentially and marks each synced after its response',
    () async {
      final checkIn = _event(1, AttendanceEventType.checkIn);
      final checkOut = _event(2, AttendanceEventType.checkOut);
      final repository = _FakeAttendanceRepository([checkIn, checkOut]);

      final result = await SyncPendingAttendanceEvents(repository)();

      expect(repository.sentIds, [checkIn.eventId, checkOut.eventId]);
      expect(repository.events.map((event) => event.syncStatus), [
        AttendanceSyncStatus.synced,
        AttendanceSyncStatus.synced,
      ]);
      expect(result.syncedCount, 2);
      expect(result.pendingCount, 0);
    },
  );

  test(
    'keeps a timed-out event pending and retries with the same UUID',
    () async {
      final event = _event(3, AttendanceEventType.checkIn);
      final repository = _FakeAttendanceRepository([event])
        ..failFirstSendAfterServerAccept = true;
      final sync = SyncPendingAttendanceEvents(repository);

      final firstAttempt = await sync();
      expect(firstAttempt.pendingCount, 1);
      expect(repository.events.single.syncStatus, AttendanceSyncStatus.pending);

      final secondAttempt = await sync();
      expect(repository.sentIds, [event.eventId, event.eventId]);
      expect(secondAttempt.syncedCount, 1);
      expect(repository.events.single.syncStatus, AttendanceSyncStatus.synced);
    },
  );

  test(
    'rejects an event conflict and does not send its dependent check-out',
    () async {
      final checkIn = _event(4, AttendanceEventType.checkIn);
      final checkOut = _event(5, AttendanceEventType.checkOut);
      final repository = _FakeAttendanceRepository([checkIn, checkOut])
        ..failureForFirstSend = DioException(
          requestOptions: RequestOptions(path: '/attendance/events'),
          response: Response(
            requestOptions: RequestOptions(path: '/attendance/events'),
            statusCode: 409,
            data: {
              'success': false,
              'error': {'message': 'A check-in already exists.'},
            },
          ),
          type: DioExceptionType.badResponse,
        );

      final result = await SyncPendingAttendanceEvents(repository)();

      expect(repository.sentIds, [checkIn.eventId]);
      expect(result.rejectedCount, 2);
      expect(result.pendingCount, 0);
      expect(repository.events.map((event) => event.syncStatus), [
        AttendanceSyncStatus.rejected,
        AttendanceSyncStatus.rejected,
      ]);
      expect(
        repository.events.last.rejectionReason,
        contains('depends on a check-in'),
      );
    },
  );

  test('keeps server failures pending and stops before later events', () async {
    final first = _event(6, AttendanceEventType.checkIn);
    final second = _event(7, AttendanceEventType.checkOut);
    final repository = _FakeAttendanceRepository([first, second])
      ..failureForFirstSend = DioException(
        requestOptions: RequestOptions(path: '/attendance/events'),
        response: Response(
          requestOptions: RequestOptions(path: '/attendance/events'),
          statusCode: 500,
        ),
        type: DioExceptionType.badResponse,
      );

    final result = await SyncPendingAttendanceEvents(repository)();

    expect(repository.sentIds, [first.eventId]);
    expect(result.pendingCount, 2);
    expect(
      repository.events.every(
        (event) => event.syncStatus == AttendanceSyncStatus.pending,
      ),
      isTrue,
    );
  });

  test(
    'prevents concurrent calls from running a second synchronization loop',
    () async {
      final event = _event(8, AttendanceEventType.checkIn);
      final repository = _FakeAttendanceRepository([event])
        ..holdFirstSend = true;
      final sync = SyncPendingAttendanceEvents(repository);

      final firstAttempt = sync();
      await repository.firstSendStarted.future;
      final concurrentAttempt = await sync();
      expect(concurrentAttempt.alreadyRunning, isTrue);
      expect(repository.sentIds, [event.eventId]);

      repository.releaseFirstSend.complete();
      await firstAttempt;
    },
  );
}

AttendanceEvent _event(int number, AttendanceEventType type) => AttendanceEvent(
  eventId: '00000000-0000-4000-8000-${number.toString().padLeft(12, '0')}',
  employeeId: 'EMP-1001',
  type: type,
  timestamp: DateTime.utc(2026, 12, 16, 3, number),
  localDate: '2026-12-16',
  latitude: 12.9716,
  longitude: 77.5946,
  syncStatus: AttendanceSyncStatus.pending,
);

class _FakeAttendanceRepository implements AttendanceRepository {
  _FakeAttendanceRepository(this.events);

  final List<AttendanceEvent> events;
  final sentIds = <String>[];
  bool failFirstSendAfterServerAccept = false;
  DioException? failureForFirstSend;
  bool holdFirstSend = false;
  final firstSendStarted = Completer<void>();
  final releaseFirstSend = Completer<void>();

  @override
  Future<DataResult<AttendanceSnapshot>> getAttendance({
    required DateTime month,
    required String companyTimeZone,
    bool forceRefresh = false,
  }) async => throw UnimplementedError();

  @override
  Future<void> saveAttendanceEvent(AttendanceEvent event) async =>
      events.add(event);

  @override
  Future<List<AttendanceEvent>> getPendingAttendanceEvents() async => events
      .where((event) => event.syncStatus == AttendanceSyncStatus.pending)
      .toList();

  @override
  Future<List<AttendanceEvent>> getAttendanceEvents() async => events;

  @override
  Future<void> sendAttendanceEvent(AttendanceEvent event) async {
    sentIds.add(event.eventId);
    if (sentIds.length == 1 && holdFirstSend) {
      firstSendStarted.complete();
      await releaseFirstSend.future;
    }
    if (sentIds.length == 1 && failureForFirstSend != null) {
      throw failureForFirstSend!;
    }
    if (sentIds.length == 1 && failFirstSendAfterServerAccept) {
      failFirstSendAfterServerAccept = false;
      throw DioException(
        requestOptions: RequestOptions(path: '/attendance/events'),
        type: DioExceptionType.receiveTimeout,
      );
    }
  }

  @override
  Future<void> updateAttendanceEventStatus(
    String eventId,
    AttendanceSyncStatus status, {
    String? rejectionReason,
  }) async {
    final index = events.indexWhere((event) => event.eventId == eventId);
    final event = events[index];
    events[index] = AttendanceEvent(
      eventId: event.eventId,
      employeeId: event.employeeId,
      type: event.type,
      timestamp: event.timestamp,
      localDate: event.localDate,
      latitude: event.latitude,
      longitude: event.longitude,
      syncStatus: status,
      rejectionReason: rejectionReason,
    );
  }
}
