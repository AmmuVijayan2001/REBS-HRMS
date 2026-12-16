import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hrmsapp/data/datasources/local/hrms_database.dart';
import 'package:hrmsapp/data/datasources/local/hrms_local_data_source.dart';
import 'package:hrmsapp/domain/entities/attendance_event.dart';

void main() {
  late Directory temporaryDirectory;
  late String databasePath;
  late HrmsDatabase database;
  late HrmsLocalDataSource local;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp('rebs_hrms_');
    databasePath = path.join(temporaryDirectory.path, 'hrms_test.db');
    database = HrmsDatabase(
      factory: databaseFactoryFfi,
      databasePath: databasePath,
    );
    local = HrmsLocalDataSource(database);
    await database.database;
  });

  tearDown(() async {
    await database.close();
    await temporaryDirectory.delete(recursive: true);
  });

  test(
    'creates employee, attendance, event, leave, and cache tables',
    () async {
      final db = await database.database;
      final rows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final names = rows.map((row) => row['name']).toSet();

      expect(
        names,
        containsAll([
          'employees',
          'attendance',
          'attendance_events',
          'leave_balances',
          'leave_requests',
          'cache_metadata',
        ]),
      );
    },
  );

  test(
    'pending attendance persists and keeps insertion order after reopen',
    () async {
      final checkIn = _event(
        id: '00000000-0000-4000-8000-000000000001',
        type: AttendanceEventType.checkIn,
        minute: 0,
      );
      final checkOut = _event(
        id: '00000000-0000-4000-8000-000000000002',
        type: AttendanceEventType.checkOut,
        minute: 1,
      );

      await local.saveAttendanceEvent(checkIn);
      await local.saveAttendanceEvent(checkOut);
      await database.close();

      database = HrmsDatabase(
        factory: databaseFactoryFfi,
        databasePath: databasePath,
      );
      local = HrmsLocalDataSource(database);

      final pending = await local.getPendingAttendanceEvents();
      expect(pending.map((event) => event.eventId).toList(), [
        checkIn.eventId,
        checkOut.eventId,
      ]);
      expect(
        pending.every(
          (event) => event.syncStatus == AttendanceSyncStatus.pending,
        ),
        isTrue,
      );
    },
  );

  test(
    'saving the same event UUID twice does not create a second row',
    () async {
      final event = _event(
        id: '00000000-0000-4000-8000-000000000003',
        type: AttendanceEventType.checkIn,
        minute: 0,
      );

      await local.saveAttendanceEvent(event);
      await local.saveAttendanceEvent(event);

      expect(await local.getAllAttendanceEvents(), hasLength(1));
    },
  );
}

AttendanceEvent _event({
  required String id,
  required AttendanceEventType type,
  required int minute,
}) => AttendanceEvent(
  eventId: id,
  employeeId: 'EMP-1001',
  type: type,
  timestamp: DateTime.utc(2026, 12, 16, 3, minute),
  localDate: '2026-12-16',
  latitude: 12.9716,
  longitude: 77.5946,
  syncStatus: AttendanceSyncStatus.pending,
);
