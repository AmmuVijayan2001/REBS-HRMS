import 'package:equatable/equatable.dart';

import 'attendance_event.dart';

class AttendanceActionResult extends Equatable {
  const AttendanceActionResult({
    required this.event,
    required this.distanceFromOfficeMeters,
  });

  final AttendanceEvent event;
  final double distanceFromOfficeMeters;

  @override
  List<Object?> get props => [event, distanceFromOfficeMeters];
}
