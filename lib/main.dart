import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app/app.dart';
import 'core/di/app_dependencies.dart';
import 'core/network/embedded_mock_api_server.dart';
import 'core/theme/theme_cubit.dart';
import 'core/utils/company_clock.dart';
import 'domain/repositories/attendance_repository.dart';
import 'domain/repositories/employee_repository.dart';
import 'domain/repositories/leave_repository.dart';
import 'domain/usecases/check_attendance_location.dart';
import 'domain/usecases/configure_test_office_location.dart';
import 'core/location/location_service.dart';
import 'domain/usecases/load_attendance_data.dart';
import 'domain/usecases/record_attendance_action.dart';
import 'presentation/attendance/sync/attendance_sync_cubit.dart';
import 'domain/usecases/get_dashboard_data.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  CompanyClock.initialize();
  late final AppDependencies dependencies;
  try {
    dependencies = await AppDependencies.create();
  } catch (error) {
    runApp(_StartupFailureApp(error: error));
    return;
  }
  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<GetDashboardData>.value(
          value: dependencies.getDashboardData,
        ),
        RepositoryProvider<EmbeddedMockApiServer>.value(
          value: dependencies.embeddedApiServer,
        ),
        RepositoryProvider<CheckAttendanceLocation>.value(
          value: dependencies.checkAttendanceLocation,
        ),
        RepositoryProvider<ConfigureTestOfficeLocation>.value(
          value: dependencies.configureTestOfficeLocation,
        ),
        RepositoryProvider<EmployeeRepository>.value(
          value: dependencies.employeeRepository,
        ),
        RepositoryProvider<AttendanceRepository>.value(
          value: dependencies.attendanceRepository,
        ),
        RepositoryProvider<LeaveRepository>.value(
          value: dependencies.leaveRepository,
        ),
        RepositoryProvider<LocationService>.value(
          value: dependencies.locationService,
        ),
        RepositoryProvider<LoadAttendanceData>.value(
          value: dependencies.loadAttendanceData,
        ),
        RepositoryProvider<RecordAttendanceAction>.value(
          value: dependencies.recordAttendanceAction,
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => ThemeCubit()),
          BlocProvider(
            create: (_) => AttendanceSyncCubit(
              syncPendingEvents: dependencies.syncPendingAttendanceEvents,
              connectivityMonitor: dependencies.connectivityMonitor,
            ),
          ),
        ],
        child: const RebsApp(),
      ),
    ),
  );
}

class _StartupFailureApp extends StatelessWidget {
  const _StartupFailureApp({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'The local demo API could not start. Restart the app or check '
            'whether port ${const String.fromEnvironment('MOCK_API_PORT', defaultValue: '8765')} is available.\n\n$error',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
