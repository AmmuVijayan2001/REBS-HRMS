import '../../core/location/device_location.dart';

abstract interface class OfficeLocationOverrideRepository {
  Future<DeviceLocation?> getTestOfficeLocation();

  Future<void> setTestOfficeLocation(DeviceLocation location);

  Future<void> resetTestOfficeLocation();
}
