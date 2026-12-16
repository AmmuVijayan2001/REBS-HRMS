import 'package:equatable/equatable.dart';

enum AttendanceEventType { checkIn, checkOut }

enum AttendanceSyncStatus { pending, synced, rejected }

class AttendanceEvent extends Equatable {
  const AttendanceEvent({
    required this.eventId,
    required this.employeeId,
    required this.type,
    required this.timestamp,
    required this.localDate,
    required this.latitude,
    required this.longitude,
    required this.syncStatus,
    this.rejectionReason,
  });

  final String eventId;
  final String employeeId;
  final AttendanceEventType type;
  final DateTime timestamp;
  final String localDate;
  final double latitude;
  final double longitude;
  final AttendanceSyncStatus syncStatus;
  final String? rejectionReason;

  @override
  List<Object?> get props => [
    eventId,
    employeeId,
    type,
    timestamp,
    localDate,
    latitude,
    longitude,
    syncStatus,
    rejectionReason,
  ];
}
