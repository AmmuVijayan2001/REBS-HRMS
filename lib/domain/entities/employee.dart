import 'package:equatable/equatable.dart';

class OfficeLocation extends Equatable {
  const OfficeLocation({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.allowedRadiusMeters,
    required this.timeZone,
    this.isTestLocation = false,
  });

  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final double allowedRadiusMeters;
  final String timeZone;
  final bool isTestLocation;

  @override
  List<Object?> get props => [
    name,
    address,
    latitude,
    longitude,
    allowedRadiusMeters,
    timeZone,
    isTestLocation,
  ];
}

class Employee extends Equatable {
  const Employee({
    required this.id,
    required this.employeeCode,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.jobTitle,
    required this.department,
    required this.manager,
    required this.office,
  });

  final String id;
  final String employeeCode;
  final String firstName;
  final String lastName;
  final String fullName;
  final String email;
  final String phone;
  final String jobTitle;
  final String department;
  final String manager;
  final OfficeLocation office;

  @override
  List<Object?> get props => [
    id,
    employeeCode,
    firstName,
    lastName,
    fullName,
    email,
    phone,
    jobTitle,
    department,
    manager,
    office,
  ];
}
