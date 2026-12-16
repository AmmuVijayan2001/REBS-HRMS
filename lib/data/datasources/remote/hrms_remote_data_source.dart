import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

import '../../../domain/entities/attendance_snapshot.dart';
import '../../../domain/entities/leave_request.dart';
import '../../models/attendance_event_model.dart';
import '../../models/attendance_record_model.dart';
import '../../models/employee_model.dart';
import '../../models/leave_balance_model.dart';
import '../../models/leave_request_model.dart';
import 'hrms_api_client.dart';

class HrmsRemoteDataSource {
  const HrmsRemoteDataSource(this._client);

  final HrmsApiClient _client;

  Future<EmployeeModel> getEmployee() async {
    final json = _data(await _client.dio.get<Object?>('/employee/me'));
    return EmployeeModel.fromJson(json);
  }

  Future<AttendanceSnapshot> getAttendance({required DateTime month}) async {
    final json = _data(
      await _client.dio.get<Object?>(
        '/attendance',
        queryParameters: {'month': DateFormat('yyyy-MM').format(month)},
      ),
    );
    final records = (json['records'] as List<dynamic>)
        .map(
          (item) => AttendanceRecordModel.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
    final today = AttendanceRecordModel.fromJson(
      Map<String, dynamic>.from(json['today'] as Map),
    );
    return AttendanceSnapshot(records: records, today: today);
  }

  Future<LeaveBalanceModel> getLeaveBalance() async {
    final json = _data(await _client.dio.get<Object?>('/leave/balance'));
    return LeaveBalanceModel.fromJson(json);
  }

  Future<List<LeaveRequestModel>> getLeaveRequests() async {
    final json = _data(await _client.dio.get<Object?>('/leave/requests'));
    return (json['requests'] as List<dynamic>)
        .map(
          (item) => LeaveRequestModel.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  Future<void> sendAttendanceEvent(AttendanceEventModel event) async {
    await _client.dio.post<Object?>(
      '/attendance/events',
      data: event.toApiJson(),
      options: Options(headers: {'Idempotency-Key': event.eventId}),
    );
  }

  Future<LeaveRequestModel> submitLeaveRequest({
    required LeaveType type,
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
  }) async {
    final response = await _client.dio.post<Object?>(
      '/leave/requests',
      data: {
        'type': type.name,
        'startDate': DateFormat('yyyy-MM-dd').format(startDate),
        'endDate': DateFormat('yyyy-MM-dd').format(endDate),
        'reason': reason,
      },
    );
    return LeaveRequestModel.fromJson(_data(response));
  }

  Map<String, dynamic> _data(Response<Object?> response) {
    final body = response.data;
    if (body is! Map) {
      throw const FormatException('The API response must be a JSON object.');
    }
    if (body['success'] != true || body['data'] is! Map) {
      final error = body['error'];
      final message = error is Map ? error['message'] : null;
      throw FormatException(
        message as String? ?? 'The API response was invalid.',
      );
    }
    return Map<String, dynamic>.from(body['data'] as Map);
  }
}
