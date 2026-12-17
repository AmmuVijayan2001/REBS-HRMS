import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../domain/entities/attendance_event.dart';
import '../../../domain/entities/attendance_snapshot.dart';
import '../../../domain/entities/leave_request.dart';
import '../../models/attendance_event_model.dart';
import '../../models/attendance_record_model.dart';
import '../../models/employee_model.dart';
import '../../models/leave_balance_model.dart';
import '../../models/leave_request_model.dart';
import 'hrms_database.dart';

class HrmsLocalDataSource {
  const HrmsLocalDataSource(this._database);

  final HrmsDatabase _database;

  Future<String?> getMockApiState(String key) async {
    final db = await _database.database;
    final rows = await db.query(
      'mock_api_state',
      columns: ['payload'],
      where: 'state_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['payload'] as String;
  }

  Future<void> saveMockApiState(String key, String payload) async {
    final db = await _database.database;
    await db.insert('mock_api_state', {
      'state_key': key,
      'payload': payload,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, double>?> getTestOfficeLocation() async {
    final payload = await getMockApiState('test_office_location');
    if (payload == null) return null;
    final values = Map<String, dynamic>.from(jsonDecode(payload) as Map);
    return {
      'latitude': (values['latitude'] as num).toDouble(),
      'longitude': (values['longitude'] as num).toDouble(),
    };
  }

  Future<void> saveTestOfficeLocation({
    required double latitude,
    required double longitude,
  }) => saveMockApiState(
    'test_office_location',
    jsonEncode({'latitude': latitude, 'longitude': longitude}),
  );

  Future<void> resetTestOfficeLocation() async {
    final db = await _database.database;
    await db.delete(
      'mock_api_state',
      where: 'state_key = ?',
      whereArgs: ['test_office_location'],
    );
  }

  Future<void> saveEmployee(EmployeeModel employee) async {
    final db = await _database.database;
    await db.insert('employees', {
      'id': employee.id,
      'payload': jsonEncode(employee.toJson()),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<EmployeeModel?> getEmployee() async {
    final db = await _database.database;
    final rows = await db.query('employees', limit: 1);
    if (rows.isEmpty) return null;
    return EmployeeModel.fromJson(
      Map<String, dynamic>.from(
        jsonDecode(rows.first['payload'] as String) as Map,
      ),
    );
  }

  Future<void> saveAttendance({
    required String month,
    required AttendanceSnapshot snapshot,
  }) async {
    final db = await _database.database;
    final recordsByDate = <String, AttendanceRecordModel>{
      for (final record in snapshot.records)
        record.date: AttendanceRecordModel(
          date: record.date,
          status: record.status,
          checkIn: record.checkIn,
          checkOut: record.checkOut,
        ),
      snapshot.today.date: AttendanceRecordModel(
        date: snapshot.today.date,
        status: snapshot.today.status,
        checkIn: snapshot.today.checkIn,
        checkOut: snapshot.today.checkOut,
      ),
    };

    await db.transaction((txn) async {
      for (final record in recordsByDate.values) {
        await txn.insert(
          'attendance',
          record.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await txn.insert('cache_metadata', {
        'cache_key': 'attendance_$month',
        'cached_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<AttendanceSnapshot?> getAttendance({
    required String month,
    required String todayDate,
  }) async {
    final db = await _database.database;
    final rows = await db.query(
      'attendance',
      where: 'date LIKE ?',
      whereArgs: ['$month-%'],
      orderBy: 'date DESC',
    );
    final cacheRows = await db.query(
      'cache_metadata',
      where: 'cache_key = ?',
      whereArgs: ['attendance_$month'],
      limit: 1,
    );
    if (rows.isEmpty && cacheRows.isEmpty) return null;

    AttendanceRecordModel? today;
    final records = rows.map((row) {
      final record = AttendanceRecordModel.fromMap(row);
      if (record.date == todayDate) today = record;
      return record;
    }).toList();

    today ??= AttendanceRecordModel(date: todayDate, status: 'not_started');
    return AttendanceSnapshot(records: records, today: today!);
  }

  Future<void> saveAttendanceEvent(AttendanceEvent event) async {
    final db = await _database.database;
    await db.insert(
      'attendance_events',
      AttendanceEventModel.fromEntity(event).toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<AttendanceEventModel>> getPendingAttendanceEvents() async {
    final db = await _database.database;
    final rows = await db.query(
      'attendance_events',
      where: 'sync_status = ?',
      whereArgs: [AttendanceSyncStatus.pending.name],
      orderBy: 'sequence ASC',
    );
    return rows.map(AttendanceEventModel.fromMap).toList();
  }

  Future<void> updateAttendanceEventStatus({
    required String eventId,
    required AttendanceSyncStatus status,
    String? rejectionReason,
  }) async {
    final db = await _database.database;
    final changed = await db.update(
      'attendance_events',
      {
        'sync_status': status.name,
        'rejection_reason': status == AttendanceSyncStatus.rejected
            ? rejectionReason
            : null,
      },
      where: 'event_id = ?',
      whereArgs: [eventId],
    );
    if (changed == 0) {
      throw StateError('Attendance event $eventId was not found.');
    }
  }

  Future<List<AttendanceEventModel>> getAllAttendanceEvents() async {
    final db = await _database.database;
    final rows = await db.query('attendance_events', orderBy: 'sequence ASC');
    return rows.map(AttendanceEventModel.fromMap).toList();
  }

  Future<void> saveLeaveBalance({
    required String employeeId,
    required LeaveBalanceModel balance,
  }) async {
    final db = await _database.database;
    await db.insert('leave_balances', {
      'employee_id': employeeId,
      'payload': jsonEncode(balance.toStoredJson()),
      'cached_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<LeaveBalanceModel?> getLeaveBalance(String employeeId) async {
    final db = await _database.database;
    final rows = await db.query(
      'leave_balances',
      where: 'employee_id = ?',
      whereArgs: [employeeId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return LeaveBalanceModel.fromStoredJson(rows.first['payload'] as String);
  }

  Future<void> saveLeaveRequests(List<LeaveRequestModel> requests) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.delete('leave_requests');
      final batch = txn.batch();
      for (final request in requests) {
        batch.insert(
          'leave_requests',
          request.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
      await txn.insert('cache_metadata', {
        'cache_key': 'leave_requests',
        'cached_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> saveLeaveRequest(LeaveRequest request) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.insert(
        'leave_requests',
        LeaveRequestModel.fromEntity(request).toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert('cache_metadata', {
        'cache_key': 'leave_requests',
        'cached_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<List<LeaveRequestModel>?> getLeaveRequests() async {
    final db = await _database.database;
    final rows = await db.query('leave_requests', orderBy: 'submitted_at DESC');
    if (rows.isEmpty) {
      final cacheRows = await db.query(
        'cache_metadata',
        where: 'cache_key = ?',
        whereArgs: ['leave_requests'],
        limit: 1,
      );
      return cacheRows.isEmpty ? null : <LeaveRequestModel>[];
    }
    return rows.map(LeaveRequestModel.fromMap).toList();
  }
}
