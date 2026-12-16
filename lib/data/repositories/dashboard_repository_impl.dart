import '../../core/utils/company_clock.dart';
import '../../domain/entities/dashboard_data.dart';
import '../../domain/entities/data_result.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../../domain/repositories/employee_repository.dart';
import '../../domain/repositories/leave_repository.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  const DashboardRepositoryImpl({
    required this.employees,
    required this.attendance,
    required this.leave,
  });

  final EmployeeRepository employees;
  final AttendanceRepository attendance;
  final LeaveRepository leave;

  @override
  Future<DataResult<DashboardData>> loadDashboard({
    bool forceRefresh = false,
  }) async {
    final employeeResult = await employees.getEmployee(
      forceRefresh: forceRefresh,
    );
    final now = DateTime.now();
    final companyDate = CompanyClock.dateAt(
      now,
      employeeResult.data.office.timeZone,
    );
    final localDate = DateTime.parse(companyDate);
    final attendanceResult = await attendance.getAttendance(
      month: DateTime(localDate.year, localDate.month),
      companyTimeZone: employeeResult.data.office.timeZone,
      forceRefresh: forceRefresh,
    );
    final leaveResult = await leave.getBalance(forceRefresh: forceRefresh);

    final records = attendanceResult.data.records.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final today = attendanceResult.data.today;
    if (!records.any((record) => record.date == today.date)) {
      records.insert(0, today);
    }

    final dashboard = DashboardData(
      employee: employeeResult.data,
      attendance: attendanceResult.data.copyWith(records: records),
      leaveBalance: leaveResult.data,
    );
    return DataResult(
      data: dashboard,
      isFromCache:
          employeeResult.isFromCache ||
          attendanceResult.isFromCache ||
          leaveResult.isFromCache,
    );
  }
}
