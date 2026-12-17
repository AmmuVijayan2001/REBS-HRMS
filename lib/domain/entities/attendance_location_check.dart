import 'package:equatable/equatable.dart';

import '../../core/location/device_location.dart';

class AttendanceLocationCheck extends Equatable {
  const AttendanceLocationCheck({
    required this.deviceLocation,
    required this.distanceFromOfficeMeters,
  });

  final DeviceLocation deviceLocation;
  final double distanceFromOfficeMeters;

  bool isWithinOffice(double allowedRadiusMeters) =>
      distanceFromOfficeMeters <= allowedRadiusMeters;

  @override
  List<Object?> get props => [deviceLocation, distanceFromOfficeMeters];
}
