import '../../core/location/device_location.dart';
import '../../core/location/location_service.dart';
import '../repositories/office_location_override_repository.dart';

class ConfigureTestOfficeLocation {
  const ConfigureTestOfficeLocation({
    required this.locationService,
    required this.officeLocationRepository,
  });

  final LocationService locationService;
  final OfficeLocationOverrideRepository officeLocationRepository;

  Future<DeviceLocation> setCurrentLocation() async {
    final location = await locationService.getCurrentLocation();
    await officeLocationRepository.setTestOfficeLocation(location);
    return location;
  }

  Future<void> reset() => officeLocationRepository.resetTestOfficeLocation();
}
