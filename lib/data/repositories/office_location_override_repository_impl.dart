import '../../core/location/device_location.dart';
import '../../domain/repositories/office_location_override_repository.dart';
import '../datasources/local/hrms_local_data_source.dart';

class OfficeLocationOverrideRepositoryImpl
    implements OfficeLocationOverrideRepository {
  const OfficeLocationOverrideRepositoryImpl(this.local);

  final HrmsLocalDataSource local;

  @override
  Future<DeviceLocation?> getTestOfficeLocation() async {
    final coordinates = await local.getTestOfficeLocation();
    if (coordinates == null) return null;
    return DeviceLocation(
      latitude: coordinates['latitude']!,
      longitude: coordinates['longitude']!,
      accuracyMeters: 0,
    );
  }

  @override
  Future<void> setTestOfficeLocation(DeviceLocation location) =>
      local.saveTestOfficeLocation(
        latitude: location.latitude,
        longitude: location.longitude,
      );

  @override
  Future<void> resetTestOfficeLocation() =>
      local.resetTestOfficeLocation();
}
