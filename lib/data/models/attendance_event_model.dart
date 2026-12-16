import '../../domain/entities/attendance_event.dart';

class AttendanceEventModel extends AttendanceEvent {
  const AttendanceEventModel({
    required super.eventId,
    required super.employeeId,
    required super.type,
    required super.timestamp,
    required super.localDate,
    required super.latitude,
    required super.longitude,
    required super.syncStatus,
    super.rejectionReason,
  });

  factory AttendanceEventModel.fromEntity(AttendanceEvent event) =>
      AttendanceEventModel(
        eventId: event.eventId,
        employeeId: event.employeeId,
        type: event.type,
        timestamp: event.timestamp,
        localDate: event.localDate,
        latitude: event.latitude,
        longitude: event.longitude,
        syncStatus: event.syncStatus,
        rejectionReason: event.rejectionReason,
      );

  factory AttendanceEventModel.fromMap(Map<String, Object?> row) =>
      AttendanceEventModel(
        eventId: row['event_id'] as String,
        employeeId: row['employee_id'] as String,
        type: row['type'] == 'check_in'
            ? AttendanceEventType.checkIn
            : AttendanceEventType.checkOut,
        timestamp: DateTime.parse(row['timestamp'] as String),
        localDate: row['local_date'] as String,
        latitude: (row['latitude'] as num).toDouble(),
        longitude: (row['longitude'] as num).toDouble(),
        syncStatus: AttendanceSyncStatus.values.byName(
          row['sync_status'] as String,
        ),
        rejectionReason: row['rejection_reason'] as String?,
      );

  Map<String, Object?> toMap() => {
    'event_id': eventId,
    'employee_id': employeeId,
    'type': type == AttendanceEventType.checkIn ? 'check_in' : 'check_out',
    'timestamp': timestamp.toUtc().toIso8601String(),
    'local_date': localDate,
    'latitude': latitude,
    'longitude': longitude,
    'sync_status': syncStatus.name,
    'rejection_reason': rejectionReason,
  };

  Map<String, dynamic> toApiJson() => {
    'eventId': eventId,
    'employeeId': employeeId,
    'type': type == AttendanceEventType.checkIn ? 'check_in' : 'check_out',
    'timestamp': timestamp.toUtc().toIso8601String(),
    'localDate': localDate,
    'latitude': latitude,
    'longitude': longitude,
  };
}
