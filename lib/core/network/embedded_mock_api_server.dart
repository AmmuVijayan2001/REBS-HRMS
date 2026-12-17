import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/utils/company_clock.dart';
import '../../data/datasources/local/hrms_local_data_source.dart';

/// Runs the assessment REST API on the device loopback interface.
class EmbeddedMockApiServer {
  EmbeddedMockApiServer._(this._localDataSource, {required this.timeoutDelay});

  static const int defaultPort = int.fromEnvironment(
    'MOCK_API_PORT',
    defaultValue: 8765,
  );
  static const String _stateKey = 'embedded_api_v1';
  static const String _companyTimeZone = String.fromEnvironment(
    'COMPANY_TIME_ZONE',
    defaultValue: 'Asia/Kolkata',
  );
  static final double _officeLatitude =
      double.tryParse(const String.fromEnvironment('OFFICE_LATITUDE')) ??
      10.0211;
  static final double _officeLongitude =
      double.tryParse(const String.fromEnvironment('OFFICE_LONGITUDE')) ??
      76.9424;
  static final double _officeRadiusMeters =
      double.tryParse(const String.fromEnvironment('OFFICE_RADIUS_METERS')) ??
      200;

  static EmbeddedMockApiServer? _instance;
  static Future<EmbeddedMockApiServer>? _starting;

  final HrmsLocalDataSource _localDataSource;
  final Duration timeoutDelay;
  HttpServer? _server;
  Map<String, dynamic> _state = {};
  bool _apiAvailable = true;

  static EmbeddedMockApiServer? get instance => _instance;
  bool get isApiAvailable => _apiAvailable;
  int get port => _server?.port ?? defaultPort;
  String get baseUrl => 'http://127.0.0.1:$port';

  static Future<EmbeddedMockApiServer> start({
    required HrmsLocalDataSource localDataSource,
    int port = defaultPort,
    Duration timeoutDelay = const Duration(seconds: 15),
  }) async {
    final running = _instance;
    if (running != null) return running;
    final starting = _starting;
    if (starting != null) return starting;

    final future = _start(localDataSource, port, timeoutDelay);
    _starting = future;
    try {
      final server = await future;
      _instance = server;
      return server;
    } finally {
      _starting = null;
    }
  }

  static Future<EmbeddedMockApiServer> _start(
    HrmsLocalDataSource localDataSource,
    int port,
    Duration timeoutDelay,
  ) async {
    CompanyClock.initialize();
    final embedded = EmbeddedMockApiServer._(
      localDataSource,
      timeoutDelay: timeoutDelay,
    );
    await embedded._loadState();
    try {
      embedded._server = await shelf_io.serve(
        embedded._handler,
        InternetAddress.loopbackIPv4,
        port,
        shared: false,
      );
    } on SocketException catch (error) {
      throw StateError(
        'Could not start the embedded API on 127.0.0.1:$port: $error',
      );
    }
    return embedded;
  }

  void setApiAvailable(bool available) => _apiAvailable = available;

  Future<void> close() async {
    final server = _server;
    _server = null;
    if (identical(_instance, this)) _instance = null;
    await server?.close(force: true);
  }

  Future<void> _loadState() async {
    final saved = await _localDataSource.getMockApiState(_stateKey);
    if (saved != null) {
      _state = Map<String, dynamic>.from(jsonDecode(saved) as Map);
      return;
    }

    final today = CompanyClock.dateAt(DateTime.now(), _companyTimeZone);
    final records = <Map<String, dynamic>>[];
    const history = [
      (1, '09:02', '18:06'),
      (2, '09:11', '18:18'),
      (3, '08:56', '17:52'),
      (4, '09:07', '18:02'),
      (5, '09:00', '17:45'),
    ];
    for (final (daysAgo, checkIn, checkOut) in history) {
      final date = _shiftDate(today, -daysAgo);
      records.add({
        'date': date,
        'checkIn': _timestampAt(date, checkIn),
        'checkOut': _timestampAt(date, checkOut),
        'status': 'complete',
      });
    }

    _state = {
      'attendanceRecords': records,
      'leaveRequests': <Map<String, dynamic>>[
        {
          'id': 'LEV-2001',
          'employeeId': 'EMP-1001',
          'type': 'casual',
          'startDate': _shiftDate(today, 8),
          'endDate': _shiftDate(today, 9),
          'numberOfDays': 2,
          'reason': 'Family commitment out of town',
          'status': 'pending',
          'submittedAt': _timestampAt(today, '10:15'),
        },
        {
          'id': 'LEV-1994',
          'employeeId': 'EMP-1001',
          'type': 'sick',
          'startDate': _shiftDate(today, -10),
          'endDate': _shiftDate(today, -10),
          'numberOfDays': 1,
          'reason': 'Recovery from seasonal fever',
          'status': 'approved',
          'submittedAt': _timestampAt(_shiftDate(today, -12), '11:20'),
        },
      ],
      'attendanceEventResults': <String, dynamic>{},
    };
    await _saveState();
  }

  Future<void> _saveState() =>
      _localDataSource.saveMockApiState(_stateKey, jsonEncode(_state));

  Handler get _handler {
    final router = Router()
      ..get('/health', _health)
      ..get('/employee/me', _getEmployee)
      ..get('/attendance', _getAttendance)
      ..post('/attendance/events', _postAttendanceEvent)
      ..get('/leave/balance', _getLeaveBalance)
      ..get('/leave/requests', _getLeaveRequests)
      ..post('/leave/requests', _postLeaveRequest)
      ..all('/<ignored|.*>', _notFound);

    return Pipeline()
        .addMiddleware(_scenarioMiddleware)
        .addHandler(router.call);
  }

  Middleware get _scenarioMiddleware => (Handler inner) {
    return (Request request) async {
      final scenario =
          (request.headers['x-mock-scenario'] ??
                  request.url.queryParameters['scenario'] ??
                  'success')
              .trim()
              .toLowerCase();
      final route = request.url.path.replaceFirst(RegExp(r'^/+'), '');

      if (!_apiAvailable || scenario == 'offline') {
        return _error(
          503,
          'MOCK_API_UNAVAILABLE',
          'The demo API is switched off. Pending attendance remains saved.',
        );
      }
      if (scenario == 'server_error' || scenario == 'http_500') {
        return _error(500, 'MOCK_SERVER_ERROR', 'Simulated server error.');
      }
      if ([
            'duplicate_conflict',
            'duplicate_attendance_conflict',
          ].contains(scenario) &&
          request.method == 'POST' &&
          route == 'attendance/events') {
        return _error(
          409,
          'DUPLICATE_ATTENDANCE_EVENT',
          'The scenario simulates an attendance event conflict.',
        );
      }
      if (scenario == 'leave_validation_rejection' &&
          request.method == 'POST' &&
          route == 'leave/requests') {
        return _error(
          422,
          'LEAVE_VALIDATION_REJECTED',
          'The scenario simulates a leave validation rejection.',
        );
      }

      final delay = switch (scenario) {
        'slow' || 'slow_response' => const Duration(seconds: 2),
        'timeout' => timeoutDelay,
        _ => Duration.zero,
      };
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      return inner(request);
    };
  };

  Response _health(Request request) =>
      _success({'status': 'ok', 'timeZone': _companyTimeZone});

  Future<Response> _getEmployee(Request request) async {
    final office = await _officeConfiguration();
    return _success({
      'id': 'EMP-1001',
      'employeeCode': 'REBS-1001',
      'firstName': 'Aarav',
      'lastName': 'Mehta',
      'fullName': 'Aarav Mehta',
      'email': 'aarav.mehta@example.com',
      'phone': '+91 98765 43210',
      'jobTitle': 'People Operations Associate',
      'department': 'People & Culture',
      'manager': 'Nisha Kapoor',
      'office': {
        'name': const String.fromEnvironment(
          'OFFICE_NAME',
          defaultValue: 'REBS Corporate Office',
        ),
        'address': const String.fromEnvironment(
          'OFFICE_ADDRESS',
          defaultValue: 'Demo office GPS location (10.0211, 76.9424)',
        ),
        ...office,
      },
    });
  }

  Future<Map<String, dynamic>> _officeConfiguration() async {
    final testLocation = await _localDataSource.getTestOfficeLocation();
    return {
      'latitude': testLocation?['latitude'] ?? _officeLatitude,
      'longitude': testLocation?['longitude'] ?? _officeLongitude,
      'allowedRadiusMeters': _officeRadiusMeters,
      'timeZone': _companyTimeZone,
      'isTestLocation': testLocation != null,
    };
  }

  Response _getAttendance(Request request) {
    final month = request.url.queryParameters['month'];
    if (month != null && !RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(month)) {
      return _error(400, 'INVALID_MONTH', 'month must use YYYY-MM format.');
    }
    final today = CompanyClock.dateAt(DateTime.now(), _companyTimeZone);
    final records = _attendanceRecords
        .where(
          (record) =>
              month == null || (record['date'] as String).startsWith(month),
        )
        .take(30)
        .toList();
    final todayRecord = _attendanceRecords
        .cast<Map<String, dynamic>?>()
        .firstWhere((record) => record?['date'] == today, orElse: () => null);
    return _success({
      'records': records,
      'today':
          todayRecord ??
          {
            'date': today,
            'checkIn': null,
            'checkOut': null,
            'status': 'not_started',
          },
      'timeZone': _companyTimeZone,
    });
  }

  Future<Response> _postAttendanceEvent(Request request) async {
    final bodyValue = await _readBody(request);
    if (bodyValue is Response) return bodyValue;
    final body = bodyValue as Map<String, dynamic>;
    final eventId = body['eventId'];
    final type = body['type'];
    final timestamp = body['timestamp'];
    final latitude = body['latitude'];
    final longitude = body['longitude'];
    if (eventId is! String ||
        !RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          caseSensitive: false,
        ).hasMatch(eventId)) {
      return _error(400, 'INVALID_EVENT_ID', 'eventId must be a UUID.');
    }

    final prior = _attendanceEventResults[eventId];
    if (prior != null) {
      return _jsonResponse({'success': true, 'data': prior, 'replayed': true});
    }
    if (type != 'check_in' && type != 'check_out') {
      return _error(
        400,
        'INVALID_ATTENDANCE_TYPE',
        'type must be check_in or check_out.',
      );
    }
    final occurredAt = timestamp is String
        ? DateTime.tryParse(timestamp)
        : null;
    if (occurredAt == null) {
      return _error(
        400,
        'INVALID_TIMESTAMP',
        'timestamp must be a valid ISO date-time.',
      );
    }
    if (latitude is! num ||
        longitude is! num ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return _error(
        400,
        'INVALID_COORDINATES',
        'Valid latitude and longitude are required.',
      );
    }
    final office = await _officeConfiguration();
    final distance = _distanceMeters(
      latitude.toDouble(),
      longitude.toDouble(),
      office['latitude'] as double,
      office['longitude'] as double,
    );
    final allowedRadiusMeters = office['allowedRadiusMeters'] as double;
    if (distance > allowedRadiusMeters) {
      return _error(
        422,
        'OUTSIDE_OFFICE_GEOFENCE',
        'Attendance must be recorded within ${allowedRadiusMeters.round()} metres of the office.',
        details: {
          'distanceMeters': distance.round(),
          'allowedRadiusMeters': allowedRadiusMeters,
        },
      );
    }

    final date = CompanyClock.dateAt(occurredAt, _companyTimeZone);
    final suppliedDate = body['localDate'];
    if (suppliedDate is String && suppliedDate != date) {
      return _error(
        422,
        'INVALID_COMPANY_DATE',
        'localDate does not match the company timezone.',
      );
    }
    final recordIndex = _attendanceRecords.indexWhere(
      (record) => record['date'] == date,
    );
    Map<String, dynamic>? record = recordIndex < 0
        ? null
        : _attendanceRecords[recordIndex];
    if (type == 'check_in') {
      if (record?['checkIn'] != null) {
        return _error(
          409,
          'ALREADY_CHECKED_IN',
          'A check-in already exists for this working day.',
        );
      }
      record ??= {
        'date': date,
        'checkIn': null,
        'checkOut': null,
        'status': 'in_progress',
      };
      record['checkIn'] = occurredAt.toUtc().toIso8601String();
      record['status'] = 'in_progress';
      if (recordIndex < 0) _attendanceRecords.add(record);
    } else {
      if (record == null || record['checkIn'] == null) {
        return _error(
          409,
          'CHECK_IN_REQUIRED',
          'Check in before checking out.',
        );
      }
      if (record['checkOut'] != null) {
        return _error(
          409,
          'ALREADY_CHECKED_OUT',
          'A check-out already exists for this working day.',
        );
      }
      if (occurredAt.isBefore(DateTime.parse(record['checkIn'] as String))) {
        return _error(
          422,
          'CHECK_OUT_BEFORE_CHECK_IN',
          'Check-out time cannot be before check-in.',
        );
      }
      record['checkOut'] = occurredAt.toUtc().toIso8601String();
      record['status'] = 'complete';
    }
    _attendanceRecords.sort(
      (a, b) => (b['date'] as String).compareTo(a['date'] as String),
    );

    final result = {
      'eventId': eventId,
      'employeeId': body['employeeId'] ?? 'EMP-1001',
      'type': type,
      'timestamp': occurredAt.toUtc().toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'distanceFromOfficeMeters': distance.round(),
      'date': date,
      'status': 'accepted',
    };
    _attendanceEventResults[eventId] = result;
    await _saveState();
    return _jsonResponse({'success': true, 'data': result}, status: 201);
  }

  Response _getLeaveBalance(Request request) {
    final balances = <String, dynamic>{};
    for (final type in ['casual', 'sick']) {
      final matching = _leaveRequests.where(
        (item) =>
            item['type'] == type &&
            ['pending', 'approved'].contains(item['status']),
      );
      var pending = 0;
      var approved = 0;
      for (final item in matching) {
        if (item['status'] == 'pending') {
          pending += item['numberOfDays'] as int;
        } else {
          approved += item['numberOfDays'] as int;
        }
      }
      final total = type == 'casual' ? 12 : 10;
      balances[type] = {
        'total': total,
        'approved': approved,
        'pending': pending,
        'available': (total - approved - pending).clamp(0, total),
      };
    }
    return _success({'employeeId': 'EMP-1001', 'balances': balances});
  }

  Response _getLeaveRequests(Request request) =>
      _success({'requests': _leaveRequests});

  Future<Response> _postLeaveRequest(Request request) async {
    final bodyValue = await _readBody(request);
    if (bodyValue is Response) return bodyValue;
    final body = bodyValue as Map<String, dynamic>;
    final type = body['type'];
    final startDate = body['startDate'];
    final endDate = body['endDate'];
    final reason = body['reason'];
    final issues = <String>[];
    if (type != 'casual' && type != 'sick') {
      issues.add('Choose casual or sick leave.');
    }
    if (!_isRealDate(startDate) || !_isRealDate(endDate)) {
      issues.add('Start and end dates must be valid YYYY-MM-DD dates.');
    }
    if (_isRealDate(startDate) &&
        _isRealDate(endDate) &&
        startDate.compareTo(endDate) > 0) {
      issues.add('End date must be on or after start date.');
    }
    final today = CompanyClock.dateAt(DateTime.now(), _companyTimeZone);
    if (_isRealDate(startDate) && startDate.compareTo(today) < 0) {
      issues.add('Leave cannot start in the past.');
    }
    if (reason is! String || reason.trim().length < 10) {
      issues.add('Reason must contain at least 10 non-whitespace characters.');
    }
    if (issues.isNotEmpty) {
      return _error(
        422,
        'LEAVE_VALIDATION_FAILED',
        'Please correct the leave request.',
        details: issues,
      );
    }

    final start = startDate as String;
    final end = endDate as String;
    final overlap = _leaveRequests.where(
      (item) =>
          ['pending', 'approved'].contains(item['status']) &&
          start.compareTo(item['endDate'] as String) <= 0 &&
          (item['startDate'] as String).compareTo(end) <= 0,
    );
    if (overlap.isNotEmpty) {
      return _error(
        409,
        'OVERLAPPING_LEAVE',
        'The requested dates overlap a pending or approved leave request.',
        details: {'conflictingRequestId': overlap.first['id']},
      );
    }

    final numberOfDays = _inclusiveDays(start, end);
    final usage = _leaveRequests.where(
      (item) =>
          item['type'] == type &&
          ['pending', 'approved'].contains(item['status']),
    );
    var usedDays = 0;
    for (final item in usage) {
      usedDays += item['numberOfDays'] as int;
    }
    final totalDays = type == 'casual' ? 12 : 10;
    final available = math.max(0, totalDays - usedDays);
    if (numberOfDays > available) {
      return _error(
        422,
        'INSUFFICIENT_LEAVE_BALANCE',
        'The requested days exceed the available leave balance.',
        details: {'available': available, 'requested': numberOfDays},
      );
    }

    final requestValue = {
      'id': 'LEV-${DateTime.now().microsecondsSinceEpoch}',
      'employeeId': 'EMP-1001',
      'type': type,
      'startDate': start,
      'endDate': end,
      'numberOfDays': numberOfDays,
      'reason': (reason as String).trim(),
      'status': 'pending',
      'submittedAt': DateTime.now().toUtc().toIso8601String(),
    };
    _leaveRequests.insert(0, requestValue);
    await _saveState();
    return _jsonResponse({'success': true, 'data': requestValue}, status: 201);
  }

  Response _notFound(Request request) => _error(
    404,
    'NOT_FOUND',
    'No route for ${request.method} ${request.url.path}.',
  );

  Future<Object> _readBody(Request request) async {
    try {
      final text = await request.readAsString();
      if (text.length > 65536) {
        return _error(413, 'REQUEST_TOO_LARGE', 'Request body exceeds 64 KB.');
      }
      final value = jsonDecode(text);
      if (value is! Map) {
        return _error(
          400,
          'INVALID_JSON',
          'Request body must be a JSON object.',
        );
      }
      return Map<String, dynamic>.from(value);
    } on FormatException {
      return _error(400, 'INVALID_JSON', 'Request body must be valid JSON.');
    }
  }

  Response _success(Map<String, dynamic> data) =>
      _jsonResponse({'success': true, 'data': data});

  Response _error(int status, String code, String message, {Object? details}) =>
      _jsonResponse({
        'success': false,
        'error': {
          'code': code,
          'message': message,
          ...?(details == null ? null : {'details': details}),
        },
      }, status: status);

  Response _jsonResponse(Object body, {int status = 200}) => Response(
    status,
    body: jsonEncode(body),
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );

  List<Map<String, dynamic>> get _attendanceRecords =>
      (_state['attendanceRecords'] as List<dynamic>)
          .cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get _leaveRequests =>
      (_state['leaveRequests'] as List<dynamic>).cast<Map<String, dynamic>>();

  Map<String, dynamic> get _attendanceEventResults =>
      (_state['attendanceEventResults'] as Map<String, dynamic>);

  String _shiftDate(String date, int days) {
    final parts = date.split('-').map(int.parse).toList();
    final value = DateTime.utc(parts[0], parts[1], parts[2] + days);
    return '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
  }

  String _timestampAt(String date, String time) {
    final dateParts = date.split('-').map(int.parse).toList();
    final timeParts = time.split(':').map(int.parse).toList();
    return tz.TZDateTime(
      tz.getLocation(_companyTimeZone),
      dateParts[0],
      dateParts[1],
      dateParts[2],
      timeParts[0],
      timeParts[1],
    ).toUtc().toIso8601String();
  }

  bool _isRealDate(Object? value) {
    if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      return false;
    }
    final parsed = DateTime.tryParse('${value}T00:00:00Z');
    return parsed != null && parsed.toIso8601String().startsWith(value);
  }

  int _inclusiveDays(String start, String end) {
    final first = DateTime.parse('${start}T00:00:00Z');
    final last = DateTime.parse('${end}T00:00:00Z');
    return last.difference(first).inDays + 1;
  }

  double _distanceMeters(double lat1, double lon1, double lat2, double lon2) {
    const earthRadius = 6371000.0;
    double radians(double degrees) => degrees * (math.pi / 180);
    final latDelta = radians(lat2 - lat1);
    final lonDelta = radians(lon2 - lon1);
    final a =
        (math.sin(latDelta / 2) * math.sin(latDelta / 2)) +
        math.cos(radians(lat1)) *
            math.cos(radians(lat2)) *
            math.sin(lonDelta / 2) *
            math.sin(lonDelta / 2);
    return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}
