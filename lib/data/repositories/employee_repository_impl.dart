import 'package:dio/dio.dart';

import '../../domain/entities/data_result.dart';
import '../../domain/entities/employee.dart';
import '../../domain/repositories/employee_repository.dart';
import '../datasources/local/hrms_local_data_source.dart';
import '../datasources/remote/hrms_remote_data_source.dart';

class EmployeeRepositoryImpl implements EmployeeRepository {
  const EmployeeRepositoryImpl({required this.remote, required this.local});

  final HrmsRemoteDataSource remote;
  final HrmsLocalDataSource local;

  @override
  Future<DataResult<Employee>> getEmployee({bool forceRefresh = false}) async {
    try {
      final employee = await remote.getEmployee();
      await local.saveEmployee(employee);
      return DataResult(data: employee, isFromCache: false);
    } on DioException {
      final cached = await local.getEmployee();
      if (cached == null) rethrow;
      return DataResult(data: cached, isFromCache: true);
    }
  }
}
