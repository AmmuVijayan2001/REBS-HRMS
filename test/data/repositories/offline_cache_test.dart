import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hrmsapp/data/datasources/local/hrms_database.dart';
import 'package:hrmsapp/data/datasources/local/hrms_local_data_source.dart';
import 'package:hrmsapp/data/datasources/remote/hrms_remote_data_source.dart';
import 'package:hrmsapp/data/models/employee_model.dart';
import 'package:hrmsapp/data/repositories/employee_repository_impl.dart';
import 'package:hrmsapp/data/repositories/leave_repository_impl.dart';
import 'package:hrmsapp/domain/entities/employee.dart';

class _MockRemoteDataSource extends Mock implements HrmsRemoteDataSource {}

void main() {
  late Directory temporaryDirectory;
  late HrmsDatabase database;
  late HrmsLocalDataSource local;
  late _MockRemoteDataSource remote;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp('rebs_cache_');
    database = HrmsDatabase(
      factory: databaseFactoryFfi,
      databasePath: path.join(temporaryDirectory.path, 'cache_test.db'),
    );
    local = HrmsLocalDataSource(database);
    remote = _MockRemoteDataSource();
    await database.database;
  });

  tearDown(() async {
    await database.close();
    await temporaryDirectory.delete(recursive: true);
  });

  test('returns a cached employee when the API is unreachable', () async {
    final employee = _employee();
    await local.saveEmployee(employee);
    when(
      () => remote.getEmployee(),
    ).thenThrow(_connectionError('/employee/me'));

    final result = await EmployeeRepositoryImpl(
      remote: remote,
      local: local,
    ).getEmployee();

    expect(result.data, employee);
    expect(result.isFromCache, isTrue);
  });

  test('an empty cached leave list remains available offline', () async {
    await local.saveLeaveRequests([]);
    when(
      () => remote.getLeaveRequests(),
    ).thenThrow(_connectionError('/leave/requests'));

    final result = await LeaveRepositoryImpl(
      remote: remote,
      local: local,
      employeeId: 'EMP-1001',
    ).getRequests();

    expect(result.data, isEmpty);
    expect(result.isFromCache, isTrue);
  });
}

DioException _connectionError(String endpoint) => DioException(
  requestOptions: RequestOptions(path: endpoint),
  type: DioExceptionType.connectionError,
  message: 'No network connection',
);

EmployeeModel _employee() => const EmployeeModel(
  id: 'EMP-1001',
  employeeCode: 'REBS-1001',
  firstName: 'Aarav',
  lastName: 'Mehta',
  fullName: 'Aarav Mehta',
  email: 'aarav@example.com',
  phone: '+91 98765 43210',
  jobTitle: 'People Operations Associate',
  department: 'People & Culture',
  manager: 'Nisha Kapoor',
  office: OfficeLocation(
    name: 'REBS Corporate Office',
    address: 'MG Road, Bengaluru',
    latitude: 12.9716,
    longitude: 77.5946,
    allowedRadiusMeters: 200,
    timeZone: 'Asia/Kolkata',
  ),
);
