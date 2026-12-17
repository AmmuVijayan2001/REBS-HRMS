import '../../domain/entities/employee.dart';

class EmployeeModel extends Employee {
  const EmployeeModel({
    required super.id,
    required super.employeeCode,
    required super.firstName,
    required super.lastName,
    required super.fullName,
    required super.email,
    required super.phone,
    required super.jobTitle,
    required super.department,
    required super.manager,
    required super.office,
  });

  factory EmployeeModel.fromJson(Map<String, dynamic> json) {
    final officeJson = Map<String, dynamic>.from(json['office'] as Map);
    return EmployeeModel(
      id: json['id'] as String,
      employeeCode: json['employeeCode'] as String,
      firstName: json['firstName'] as String,
      lastName: json['lastName'] as String,
      fullName: json['fullName'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String,
      jobTitle: json['jobTitle'] as String,
      department: json['department'] as String,
      manager: json['manager'] as String,
      office: OfficeLocation(
        name: officeJson['name'] as String,
        address: officeJson['address'] as String,
        latitude: (officeJson['latitude'] as num).toDouble(),
        longitude: (officeJson['longitude'] as num).toDouble(),
        allowedRadiusMeters: (officeJson['allowedRadiusMeters'] as num)
            .toDouble(),
        timeZone: officeJson['timeZone'] as String,
        isTestLocation: officeJson['isTestLocation'] as bool? ?? false,
      ),
    );
  }

  factory EmployeeModel.fromEntity(Employee employee) => EmployeeModel(
    id: employee.id,
    employeeCode: employee.employeeCode,
    firstName: employee.firstName,
    lastName: employee.lastName,
    fullName: employee.fullName,
    email: employee.email,
    phone: employee.phone,
    jobTitle: employee.jobTitle,
    department: employee.department,
    manager: employee.manager,
    office: employee.office,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'employeeCode': employeeCode,
    'firstName': firstName,
    'lastName': lastName,
    'fullName': fullName,
    'email': email,
    'phone': phone,
    'jobTitle': jobTitle,
    'department': department,
    'manager': manager,
    'office': {
      'name': office.name,
      'address': office.address,
      'latitude': office.latitude,
      'longitude': office.longitude,
      'allowedRadiusMeters': office.allowedRadiusMeters,
      'timeZone': office.timeZone,
      'isTestLocation': office.isTestLocation,
    },
  };
}
