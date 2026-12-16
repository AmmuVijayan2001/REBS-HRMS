import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hrmsapp/domain/entities/dashboard_data.dart';
import 'package:hrmsapp/domain/entities/data_result.dart';
import 'package:hrmsapp/domain/repositories/dashboard_repository.dart';
import 'package:hrmsapp/domain/usecases/get_dashboard_data.dart';
import 'package:hrmsapp/presentation/dashboard/dashboard_screen.dart';

class _DelayedDashboardRepository implements DashboardRepository {
  final completer = Completer<DataResult<DashboardData>>();

  @override
  Future<DataResult<DashboardData>> loadDashboard({
    bool forceRefresh = false,
  }) => completer.future;
}

void main() {
  testWidgets('shows dashboard loading skeleton while data is being loaded', (
    tester,
  ) async {
    final repository = _DelayedDashboardRepository();
    await tester.pumpWidget(
      RepositoryProvider<GetDashboardData>.value(
        value: GetDashboardData(repository),
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('dashboard-loading')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
