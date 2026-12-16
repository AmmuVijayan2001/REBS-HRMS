import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app/app.dart';
import 'core/di/app_dependencies.dart';
import 'core/theme/theme_cubit.dart';
import 'core/utils/company_clock.dart';
import 'domain/repositories/attendance_repository.dart';
import 'domain/repositories/employee_repository.dart';
import 'domain/repositories/leave_repository.dart';
import 'core/location/location_service.dart';
import 'domain/usecases/load_attendance_data.dart';
import 'domain/usecases/record_attendance_action.dart';
import 'presentation/attendance/sync/attendance_sync_cubit.dart';
import 'domain/usecases/get_dashboard_data.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  CompanyClock.initialize();
  final dependencies = await AppDependencies.create();
  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<GetDashboardData>.value(
          value: dependencies.getDashboardData,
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
