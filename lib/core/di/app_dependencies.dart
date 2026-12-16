import '../../data/datasources/local/hrms_database.dart';
import '../../data/datasources/local/hrms_local_data_source.dart';
import '../../data/datasources/remote/hrms_api_client.dart';
import '../../data/datasources/remote/hrms_remote_data_source.dart';
import '../../data/repositories/attendance_repository_impl.dart';
import '../../data/repositories/dashboard_repository_impl.dart';
import '../../data/repositories/employee_repository_impl.dart';
import '../../data/repositories/leave_repository_impl.dart';
import '../location/location_service.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../../domain/repositories/employee_repository.dart';
import '../../domain/repositories/leave_repository.dart';
import '../../domain/usecases/get_dashboard_data.dart';
import '../../domain/usecases/load_attendance_data.dart';
import '../../domain/usecases/record_attendance_action.dart';
import '../../domain/usecases/sync_pending_attendance_events.dart';
import '../network/connectivity_monitor.dart';

/// Composition root: creates infrastructure once and wires interface contracts.
class AppDependencies {
  AppDependencies._({
    required this.database,
    required this.apiClient,
    required this.localDataSource,
    required this.remoteDataSource,
    required this.employeeRepository,
    required this.attendanceRepository,
    required this.leaveRepository,
    required this.dashboardRepository,
    required this.getDashboardData,
    required this.locationService,
    required this.loadAttendanceData,
    required this.recordAttendanceAction,
    required this.connectivityMonitor,
    required this.syncPendingAttendanceEvents,
  });

  final HrmsDatabase database;
  final HrmsApiClient apiClient;
  final HrmsLocalDataSource localDataSource;
  final HrmsRemoteDataSource remoteDataSource;
  final EmployeeRepository employeeRepository;
  final AttendanceRepository attendanceRepository;
  final LeaveRepository leaveRepository;
  final DashboardRepository dashboardRepository;
  final GetDashboardData getDashboardData;
  final LocationService locationService;
  final LoadAttendanceData loadAttendanceData;
  final RecordAttendanceAction recordAttendanceAction;
  final ConnectivityMonitor connectivityMonitor;
  final SyncPendingAttendanceEvents syncPendingAttendanceEvents;

  static Future<AppDependencies> create({String? apiBaseUrl}) async {
    final database = HrmsDatabase();
    await database.database;

    final apiClient = HrmsApiClient(baseUrl: apiBaseUrl);
    final local = HrmsLocalDataSource(database);
    final remote = HrmsRemoteDataSource(apiClient);
    const employeeId = 'EMP-1001';

    final employeeRepository = EmployeeRepositoryImpl(
      remote: remote,
      local: local,
    );
    final attendanceRepository = AttendanceRepositoryImpl(
      remote: remote,
      local: local,
    );
    final leaveRepository = LeaveRepositoryImpl(
      remote: remote,
      local: local,
      employeeId: employeeId,
    );
    final dashboardRepository = DashboardRepositoryImpl(
      employees: employeeRepository,
      attendance: attendanceRepository,
      leave: leaveRepository,
    );
    const locationService = LocationService();
    final connectivityMonitor = ConnectivityMonitor();
    final syncPendingAttendanceEvents = SyncPendingAttendanceEvents(
      attendanceRepository,
    );

    return AppDependencies._(
      database: database,
      apiClient: apiClient,
      localDataSource: local,
      remoteDataSource: remote,
      employeeRepository: employeeRepository,
      attendanceRepository: attendanceRepository,
      leaveRepository: leaveRepository,
      dashboardRepository: dashboardRepository,
      getDashboardData: GetDashboardData(dashboardRepository),
      locationService: locationService,
      loadAttendanceData: LoadAttendanceData(
        employeeRepository: employeeRepository,
        attendanceRepository: attendanceRepository,
      ),
      recordAttendanceAction: RecordAttendanceAction(
        attendanceRepository: attendanceRepository,
        employeeRepository: employeeRepository,
        locationService: locationService,
      ),
      connectivityMonitor: connectivityMonitor,
      syncPendingAttendanceEvents: syncPendingAttendanceEvents,
    );
  }

  Future<void> close() async {
    apiClient.dio.close();
    await database.close();
  }
}
