import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hrmsapp/domain/entities/data_result.dart';
import 'package:hrmsapp/domain/entities/leave_balance.dart';
import 'package:hrmsapp/domain/entities/leave_request.dart';
import 'package:hrmsapp/domain/repositories/leave_repository.dart';
import 'package:hrmsapp/presentation/leave/leave_screen.dart';

class _LeaveRepository implements LeaveRepository {
  _LeaveRepository({this.fail = false});
  final bool fail;

  static const balance = LeaveBalance(
    casual: LeaveTypeBalance(total: 12, approved: 2, pending: 2, available: 8),
    sick: LeaveTypeBalance(total: 10, approved: 1, pending: 0, available: 9),
  );
  static final requests = [
    LeaveRequest(
      id: 'LEV-1',
      employeeId: 'EMP-1001',
      type: LeaveType.casual,
      startDate: DateTime(2027, 1, 10),
      endDate: DateTime(2027, 1, 11),
      numberOfDays: 2,
      reason: 'Family visit outside the city',
      status: 'pending',
      submittedAt: DateTime(2026, 12, 1),
    ),
  ];

  void _maybeFail() {
    if (fail) throw StateError('offline');
  }

  @override
  Future<DataResult<LeaveBalance>> getBalance({
    bool forceRefresh = false,
  }) async {
    _maybeFail();
    return const DataResult(data: balance, isFromCache: true);
  }

  @override
  Future<DataResult<List<LeaveRequest>>> getRequests({
    bool forceRefresh = false,
  }) async {
    _maybeFail();
    return DataResult(data: requests, isFromCache: true);
  }

  @override
  Future<LeaveRequest> submitRequest({
    required LeaveType type,
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
  }) async => throw UnimplementedError();
}

void main() {
  testWidgets('shows cached pending leave requests offline', (tester) async {
    await tester.pumpWidget(
      RepositoryProvider<LeaveRepository>.value(
        value: _LeaveRepository(),
        child: const MaterialApp(home: LeaveScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Offline: showing your last saved'),
      findsOneWidget,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('PENDING'), findsOneWidget);
    expect(
      find.textContaining('Family visit outside the city'),
      findsOneWidget,
    );
  });

  testWidgets('shows a retryable message when leave data cannot be loaded', (
    tester,
  ) async {
    await tester.pumpWidget(
      RepositoryProvider<LeaveRepository>.value(
        value: _LeaveRepository(fail: true),
        child: const MaterialApp(home: LeaveScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Unable to load leave details'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
