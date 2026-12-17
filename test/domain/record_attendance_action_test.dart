import 'package:flutter_test/flutter_test.dart';
import 'package:hrmsapp/core/location/device_location.dart';
import 'package:hrmsapp/core/location/location_service.dart';
import 'package:hrmsapp/core/utils/company_clock.dart';
import 'package:hrmsapp/domain/entities/attendance_event.dart';
import 'package:hrmsapp/domain/entities/attendance_record.dart';
import 'package:hrmsapp/domain/entities/attendance_snapshot.dart';
import 'package:hrmsapp/domain/entities/data_result.dart';
import 'package:hrmsapp/domain/entities/employee.dart';
import 'package:hrmsapp/domain/repositories/attendance_repository.dart';
import 'package:hrmsapp/domain/repositories/employee_repository.dart';
import 'package:hrmsapp/domain/usecases/record_attendance_action.dart';

void main() {
  setUpAll(CompanyClock.initialize);

  test('rejects check-out before check-in without requesting GPS', () async {
    final attendance = _FakeAttendanceRepository(_today());
    final location = _FakeLocationService();
    final action = _action(attendance, location);

    await expectLater(
      action(AttendanceEventType.checkOut),
      throwsA(isA<AttendanceRuleException>()),
    );

    expect(location.requests, 0);
    expect(attendance.events, isEmpty);
  });

  test('allows one check-in and prevents a second pending check-in', () async {
    final attendance = _FakeAttendanceRepository(_today());
    final location = _FakeLocationService();
    final action = _action(attendance, location);

    final accepted = await action(AttendanceEventType.checkIn);
    expect(accepted.event.syncStatus, AttendanceSyncStatus.pending);
    expect(
      accepted.event.eventId,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          caseSensitive: false,
        ),
      ),
    );
    expect(attendance.events, hasLength(1));

    await expectLater(
      action(AttendanceEventType.checkIn),
      throwsA(isA<AttendanceRuleException>()),
    );
    expect(attendance.events, hasLength(1));
  });

  test('allows check-out after a locally pending check-in', () async {
    final attendance = _FakeAttendanceRepository(_today());
    final action = _action(attendance, _FakeLocationService());

    await action(AttendanceEventType.checkIn);
    final checkOut = await action(AttendanceEventType.checkOut);

    expect(checkOut.event.type, AttendanceEventType.checkOut);
    expect(attendance.events, hasLength(2));
    expect(attendance.events.map((event) => event.type), [
      AttendanceEventType.checkIn,
      AttendanceEventType.checkOut,
    ]);
  });

  test('rejects a repeated check-out without saving a duplicate', () async {
    final attendance = _FakeAttendanceRepository(_today());
    final action = _action(attendance, _FakeLocationService());
    await action(AttendanceEventType.checkIn);
    await action(AttendanceEventType.checkOut);

    await expectLater(
      action(AttendanceEventType.checkOut),
      throwsA(isA<AttendanceRuleException>()),
    );
    expect(attendance.events, hasLength(2));
  });

  test('rejects a device outside the configured office radius', () async {
    final attendance = _FakeAttendanceRepository(_today());
    final location = _FakeLocationService(
      position: const DeviceLocation(
        latitude: 13.1,
        longitude: 77.7,
        accuracyMeters: 5,
      ),
    );

    await expectLater(
      _action(attendance, location).call(AttendanceEventType.checkIn),
      throwsA(
        isA<AttendanceRuleException>()
            .having(
              (error) => error.deviceLocation,
              'device location',
              isNotNull,
            )
            .having(
              (error) => error.distanceFromOfficeMeters,
              'distance',
              greaterThan(200),
            ),
      ),
    );
    expect(attendance.events, isEmpty);
  });

  test(
    'permission and GPS failures do not create an attendance event',
    () async {
      final attendance = _FakeAttendanceRepository(_today());
      final location = _FakeLocationService(
        failure: const LocationServiceException(
          LocationFailure.permissionDenied,
          'Location permission was denied.',
        ),
      );

      await expectLater(
        _action(attendance, location).call(AttendanceEventType.checkIn),
        throwsA(isA<LocationServiceException>()),
      );
      expect(attendance.events, isEmpty);
    },
  );
}

RecordAttendanceAction _action(
  _FakeAttendanceRepository attendance,
  _FakeLocationService location,
) => RecordAttendanceAction(
  attendanceRepository: attendance,
  employeeRepository: _FakeEmployeeRepository(),
  locationService: location,
);

AttendanceRecord _today() => AttendanceRecord(
  date: CompanyClock.dateAt(DateTime.now(), 'Asia/Kolkata'),
  status: 'not_started',
);

class _FakeEmployeeRepository implements EmployeeRepository {
  @override
  Future<DataResult<Employee>> getEmployee({bool forceRefresh = false}) async =>
      const DataResult(data: _testEmployee, isFromCache: false);
}

const _testEmployee = Employee(
  id: 'EMP-1001',
  employeeCode: 'REBS-1001',
  firstName: 'Aarav',
  lastName: 'Mehta',
  fullName: 'Aarav Mehta',
  email: 'aarav@example.com',
  phone: '+91 98765 43210',
  jobTitle: 'Associate',
  department: 'People & Culture',
  manager: 'Nisha Kapoor',
  office: OfficeLocation(
    name: 'REBS Corporate Office',
    address: 'Bengaluru',
    latitude: 12.9716,
    longitude: 77.5946,
    allowedRadiusMeters: 200,
    timeZone: 'Asia/Kolkata',
  ),
);

class _FakeAttendanceRepository implements AttendanceRepository {
  _FakeAttendanceRepository(this.today);

  final AttendanceRecord today;
  final List<AttendanceEvent> events = [];

  @override
  Future<DataResult<AttendanceSnapshot>> getAttendance({
    required DateTime month,
    required String companyTimeZone,
    bool forceRefresh = false,
  }) async => DataResult(
    data: AttendanceSnapshot(records: [today], today: today),
    isFromCache: false,
  );

  @override
  Future<void> saveAttendanceEvent(AttendanceEvent event) async {
    if (!events.any((item) => item.eventId == event.eventId)) events.add(event);
  }

  @override
  Future<List<AttendanceEvent>> getPendingAttendanceEvents() async => events
      .where((event) => event.syncStatus == AttendanceSyncStatus.pending)
      .toList();

  @override
  Future<List<AttendanceEvent>> getAttendanceEvents() async => events;

  @override
  Future<void> sendAttendanceEvent(AttendanceEvent event) async {}

  @override
  Future<void> updateAttendanceEventStatus(
    String eventId,
    AttendanceSyncStatus status, {
    String? rejectionReason,
  }) async {}
}

class _FakeLocationService extends LocationService {
  _FakeLocationService({
    this.position = const DeviceLocation(
      latitude: 12.9716,
      longitude: 77.5946,
      accuracyMeters: 5,
    ),
    this.failure,
  });

  final DeviceLocation position;
  final LocationServiceException? failure;
  var requests = 0;

  @override
  Future<DeviceLocation> getCurrentLocation() async {
    requests++;
    if (failure case final error?) throw error;
    return position;
  }
}
