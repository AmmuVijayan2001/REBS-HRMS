import 'package:geolocator/geolocator.dart';
import 'package:uuid/uuid.dart';

import '../../core/location/location_service.dart';
import '../../core/location/device_location.dart';
import '../../core/utils/company_clock.dart';
import '../entities/attendance_action_result.dart';
import '../entities/attendance_event.dart';
import '../entities/attendance_record.dart';
import '../repositories/attendance_repository.dart';
import '../repositories/employee_repository.dart';

class AttendanceRuleException implements Exception {
  const AttendanceRuleException(
    this.message, {
    this.deviceLocation,
    this.distanceFromOfficeMeters,
  });

  final String message;
  final DeviceLocation? deviceLocation;
  final double? distanceFromOfficeMeters;

  @override
  String toString() => message;
}

class RecordAttendanceAction {
  RecordAttendanceAction({
    required this.attendanceRepository,
    required this.employeeRepository,
    required this.locationService,
    this.uuid = const Uuid(),
  });

  final AttendanceRepository attendanceRepository;
  final EmployeeRepository employeeRepository;
  final LocationService locationService;
  final Uuid uuid;

  Future<AttendanceActionResult> call(AttendanceEventType type) async {
    final employeeResult = await employeeRepository.getEmployee();
    final office = employeeResult.data.office;
    final now = DateTime.now();
    final localDate = CompanyClock.dateAt(now, office.timeZone);
    final localDay = DateTime.parse(localDate);

    final snapshot = await attendanceRepository.getAttendance(
      month: DateTime(localDay.year, localDay.month),
      companyTimeZone: office.timeZone,
    );
    final pending = await attendanceRepository.getPendingAttendanceEvents();
    _validateAction(
      type: type,
      today: snapshot.data.today,
      pendingEvents: pending.where((event) => event.localDate == localDate),
    );

    final position = await locationService.getCurrentLocation();
    final distanceMeters = Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      office.latitude,
      office.longitude,
    );
    if (distanceMeters > office.allowedRadiusMeters) {
      throw AttendanceRuleException(
        'You are ${distanceMeters.round()} m from the office. Move within ${office.allowedRadiusMeters.round()} m to record attendance.',
        deviceLocation: position,
        distanceFromOfficeMeters: distanceMeters,
      );
    }

    final event = AttendanceEvent(
      eventId: uuid.v4(),
      employeeId: employeeResult.data.id,
      type: type,
      timestamp: now.toUtc(),
      localDate: localDate,
      latitude: position.latitude,
      longitude: position.longitude,
      syncStatus: AttendanceSyncStatus.pending,
    );

    // The event is committed to SQLite before the UI reports success.
    await attendanceRepository.saveAttendanceEvent(event);
    return AttendanceActionResult(
      event: event,
      distanceFromOfficeMeters: distanceMeters,
    );
  }

  void _validateAction({
    required AttendanceEventType type,
    required AttendanceRecord today,
    required Iterable<AttendanceEvent> pendingEvents,
  }) {
    var hasCheckIn = today.checkIn != null;
    var hasCheckOut = today.checkOut != null;
    for (final event in pendingEvents) {
      if (event.type == AttendanceEventType.checkIn) hasCheckIn = true;
      if (event.type == AttendanceEventType.checkOut) hasCheckOut = true;
    }

    if (type == AttendanceEventType.checkIn && hasCheckIn) {
      throw const AttendanceRuleException(
        'A check-in is already recorded for today.',
      );
    }
    if (type == AttendanceEventType.checkOut && !hasCheckIn) {
      throw const AttendanceRuleException('Check in before checking out.');
    }
    if (type == AttendanceEventType.checkOut && hasCheckOut) {
      throw const AttendanceRuleException(
        'A check-out is already recorded for today.',
      );
    }
  }
}
