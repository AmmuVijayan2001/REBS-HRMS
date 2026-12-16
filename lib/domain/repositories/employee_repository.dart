import '../entities/data_result.dart';
import '../entities/employee.dart';

abstract interface class EmployeeRepository {
  Future<DataResult<Employee>> getEmployee({bool forceRefresh = false});
}
