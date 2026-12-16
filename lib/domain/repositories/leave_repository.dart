import '../entities/data_result.dart';
import '../entities/leave_balance.dart';
import '../entities/leave_request.dart';

abstract interface class LeaveRepository {
  Future<DataResult<LeaveBalance>> getBalance({bool forceRefresh = false});

  Future<DataResult<List<LeaveRequest>>> getRequests({
    bool forceRefresh = false,
  });

  /// Submission always calls the server. It never queues a leave request.
  Future<LeaveRequest> submitRequest({
    required LeaveType type,
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
  });
}
