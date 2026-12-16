import '../../core/utils/company_clock.dart';
import '../entities/attendance_page_data.dart';
import '../repositories/attendance_repository.dart';
import '../repositories/employee_repository.dart';

class LoadAttendanceData {
  const LoadAttendanceData({
    required this.employeeRepository,
    required this.attendanceRepository,
  });

  final EmployeeRepository employeeRepository;
  final AttendanceRepository attendanceRepository;

  Future<AttendancePageData> call() async {
    final employeeResult = await employeeRepository.getEmployee();
    final timeZone = employeeResult.data.office.timeZone;
    final todayDate = CompanyClock.dateAt(DateTime.now(), timeZone);
    final companyDate = DateTime.parse(todayDate);
    final attendanceResult = await attendanceRepository.getAttendance(
      month: DateTime(companyDate.year, companyDate.month),
      companyTimeZone: timeZone,
    );
    final events = await attendanceRepository.getAttendanceEvents();
    return AttendancePageData(
      employee: employeeResult.data,
      today: attendanceResult.data.today,
      events: events,
      isFromCache: employeeResult.isFromCache || attendanceResult.isFromCache,
    );
  }
}
