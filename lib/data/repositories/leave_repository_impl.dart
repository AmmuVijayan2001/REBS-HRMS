import 'package:dio/dio.dart';

import '../../domain/entities/data_result.dart';
import '../../domain/entities/leave_balance.dart';
import '../../domain/entities/leave_request.dart';
import '../../domain/repositories/leave_repository.dart';
import '../datasources/local/hrms_local_data_source.dart';
import '../datasources/remote/hrms_remote_data_source.dart';

class LeaveRepositoryImpl implements LeaveRepository {
  const LeaveRepositoryImpl({
    required this.remote,
    required this.local,
    required this.employeeId,
  });

  final HrmsRemoteDataSource remote;
  final HrmsLocalDataSource local;
  final String employeeId;

  @override
  Future<DataResult<LeaveBalance>> getBalance({
    bool forceRefresh = false,
  }) async {
    try {
      final balance = await remote.getLeaveBalance();
      await local.saveLeaveBalance(employeeId: employeeId, balance: balance);
      return DataResult(data: balance, isFromCache: false);
    } on DioException {
      final cached = await local.getLeaveBalance(employeeId);
      if (cached == null) rethrow;
      return DataResult(data: cached, isFromCache: true);
    }
  }

  @override
  Future<DataResult<List<LeaveRequest>>> getRequests({
    bool forceRefresh = false,
  }) async {
    try {
      final requests = await remote.getLeaveRequests();
      await local.saveLeaveRequests(requests);
      return DataResult(data: requests, isFromCache: false);
    } on DioException {
      final cached = await local.getLeaveRequests();
      if (cached == null) rethrow;
      return DataResult(data: cached, isFromCache: true);
    }
  }

  @override
  Future<LeaveRequest> submitRequest({
    required LeaveType type,
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
  }) async {
    // There is deliberately no offline queue for leave applications.
    final request = await remote.submitLeaveRequest(
      type: type,
      startDate: startDate,
      endDate: endDate,
      reason: reason,
    );
    await local.saveLeaveRequest(request);
    return request;
  }
}
