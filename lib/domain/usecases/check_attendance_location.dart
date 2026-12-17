import 'package:geolocator/geolocator.dart';

import '../../core/location/location_service.dart';
import '../entities/attendance_location_check.dart';
import '../repositories/employee_repository.dart';

class CheckAttendanceLocation {
  const CheckAttendanceLocation({
    required this.employeeRepository,
    required this.locationService,
  });

  final EmployeeRepository employeeRepository;
  final LocationService locationService;

  Future<AttendanceLocationCheck> call() async {
    final employee = await employeeRepository.getEmployee();
    final deviceLocation = await locationService.getCurrentLocation();
    final office = employee.data.office;
    final distance = Geolocator.distanceBetween(
      deviceLocation.latitude,
      deviceLocation.longitude,
      office.latitude,
      office.longitude,
    );
    return AttendanceLocationCheck(
      deviceLocation: deviceLocation,
      distanceFromOfficeMeters: distance,
    );
  }
}
