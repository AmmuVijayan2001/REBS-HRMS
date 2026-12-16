import 'package:equatable/equatable.dart';

class DeviceLocation extends Equatable {
  const DeviceLocation({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;

  @override
  List<Object?> get props => [latitude, longitude, accuracyMeters];
}
