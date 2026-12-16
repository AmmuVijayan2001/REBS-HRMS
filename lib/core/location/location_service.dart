import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as permissions;

import 'device_location.dart';

enum LocationFailure {
  serviceDisabled,
  permissionDenied,
  permissionPermanentlyDenied,
  unavailable,
}

class LocationServiceException implements Exception {
  const LocationServiceException(this.failure, this.message);

  final LocationFailure failure;
  final String message;

  @override
  String toString() => message;
}

class LocationService {
  const LocationService();

  Future<DeviceLocation> getCurrentLocation() async {
    try {
      var permission = await permissions.Permission.locationWhenInUse.status;
      if (permission.isDenied) {
        permission = await permissions.Permission.locationWhenInUse.request();
      }
      if (permission.isPermanentlyDenied || permission.isRestricted) {
        throw const LocationServiceException(
          LocationFailure.permissionPermanentlyDenied,
          'Location permission is blocked. Open app settings and allow location while using the app.',
        );
      }
      if (!permission.isGranted) {
        throw const LocationServiceException(
          LocationFailure.permissionDenied,
          'Location permission was denied. Allow it to record attendance.',
        );
      }

      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationServiceException(
          LocationFailure.serviceDisabled,
          'Turn on Location Services to record attendance.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return DeviceLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
      );
    } on LocationServiceException {
      rethrow;
    } catch (_) {
      throw const LocationServiceException(
        LocationFailure.unavailable,
        'We could not get a GPS location. Check location settings and try again.',
      );
    }
  }

  Future<bool> openAppSettings() => permissions.openAppSettings();

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}
