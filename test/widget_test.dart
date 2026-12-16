import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hrmsapp/app/app.dart';
import 'package:hrmsapp/core/theme/theme_cubit.dart';
import 'package:hrmsapp/domain/entities/attendance_record.dart';
import 'package:hrmsapp/domain/entities/attendance_snapshot.dart';
import 'package:hrmsapp/domain/entities/dashboard_data.dart';
import 'package:hrmsapp/domain/entities/data_result.dart';
import 'package:hrmsapp/domain/entities/employee.dart';
import 'package:hrmsapp/domain/entities/leave_balance.dart';
import 'package:hrmsapp/domain/entities/leave_request.dart';
import 'package:hrmsapp/domain/repositories/dashboard_repository.dart';
import 'package:hrmsapp/domain/repositories/leave_repository.dart';
import 'package:hrmsapp/domain/usecases/get_dashboard_data.dart';

class _TestDashboardRepository implements DashboardRepository {
  @override
  Future<DataResult<DashboardData>> loadDashboard({
    bool forceRefresh = false,
  }) async => DataResult(
    isFromCache: false,
    data: DashboardData(
      employee: const Employee(
        id: 'EMP-1001',
        employeeCode: 'REBS-1001',
        firstName: 'Aarav',
        lastName: 'Mehta',
        fullName: 'Aarav Mehta',
        email: 'aarav@example.com',
        phone: '+91 98765 43210',
        jobTitle: 'Associate',
        department: 'People & Culture',
        manager: 'Nisha Kapoor',
        office: OfficeLocation(
          name: 'REBS Corporate Office',
          address: 'Bengaluru',
          latitude: 12.9716,
          longitude: 77.5946,
          allowedRadiusMeters: 200,
          timeZone: 'Asia/Kolkata',
        ),
      ),
      attendance: AttendanceSnapshot(
        records: const [],
        today: AttendanceRecord(date: '2026-12-16', status: 'not_started'),
      ),
      leaveBalance: const LeaveBalance(
        casual: LeaveTypeBalance(
          total: 12,
          approved: 0,
          pending: 0,
          available: 12,
        ),
        sick: LeaveTypeBalance(
          total: 10,
          approved: 0,
          pending: 0,
          available: 10,
        ),
      ),
    ),
  );
}

class _TestLeaveRepository implements LeaveRepository {
  @override
  Future<DataResult<LeaveBalance>> getBalance({
    bool forceRefresh = false,
  }) async => const DataResult(
    data: LeaveBalance(
      casual: LeaveTypeBalance(
        total: 12,
        approved: 0,
        pending: 0,
        available: 12,
      ),
      sick: LeaveTypeBalance(total: 10, approved: 0, pending: 0, available: 10),
    ),
    isFromCache: false,
  );

  @override
  Future<DataResult<List<LeaveRequest>>> getRequests({
    bool forceRefresh = false,
  }) async => const DataResult(data: <LeaveRequest>[], isFromCache: false);

  @override
  Future<LeaveRequest> submitRequest({
    required LeaveType type,
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
  }) => throw UnimplementedError();
}

void main() {
  testWidgets('foundation launches and bottom navigation switches tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<GetDashboardData>.value(
            value: GetDashboardData(_TestDashboardRepository()),
          ),
          RepositoryProvider<LeaveRepository>.value(
            value: _TestLeaveRepository(),
          ),
        ],
        child: BlocProvider(
          create: (_) => ThemeCubit(),
          child: const RebsApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('REBS Workspace'), findsOneWidget);
    expect(find.textContaining('Aarav'), findsOneWidget);

    await tester.tap(find.text('Leave').last);
    await tester.pumpAndSettle();
    expect(find.text('Leave management'), findsOneWidget);
  });
}
