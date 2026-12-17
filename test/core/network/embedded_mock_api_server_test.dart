import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hrmsapp/core/network/embedded_mock_api_server.dart';
import 'package:hrmsapp/core/utils/company_clock.dart';
import 'package:hrmsapp/data/datasources/local/hrms_database.dart';
import 'package:hrmsapp/data/datasources/local/hrms_local_data_source.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory temporaryDirectory;
  late HrmsDatabase database;
  late HrmsLocalDataSource local;
  late EmbeddedMockApiServer server;
  late Dio dio;

  setUpAll(() {
    sqfliteFfiInit();
    CompanyClock.initialize();
  });

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp('embedded_api_');
    database = HrmsDatabase(
      factory: databaseFactoryFfi,
      databasePath: path.join(temporaryDirectory.path, 'api_test.db'),
    );
    await database.database;
    local = HrmsLocalDataSource(database);
    server = await EmbeddedMockApiServer.start(localDataSource: local, port: 0);
    dio = Dio(BaseOptions(baseUrl: server.baseUrl));
  });

  tearDown(() async {
    dio.close(force: true);
    await server.close();
    await database.close();
    await temporaryDirectory.delete(recursive: true);
  });

  test(
    'GET endpoints return existing employee, attendance and leave shapes',
    () async {
      final employee = (await dio.get<Object?>('/employee/me')).data as Map;
      expect(employee['success'], isTrue);
      expect((employee['data'] as Map)['office'], isA<Map>());

      final month = CompanyClock.monthAt(DateTime.now(), 'Asia/Kolkata');
      final attendance =
          (await dio.get<Object?>(
                '/attendance',
                queryParameters: {'month': month},
              )).data
              as Map;
      expect((attendance['data'] as Map)['today'], isA<Map>());
      expect((attendance['data'] as Map)['records'], isA<List>());

      final balance = (await dio.get<Object?>('/leave/balance')).data as Map;
      expect(
        ((balance['data'] as Map)['balances'] as Map)['casual'],
        isA<Map>(),
      );
      final requests = (await dio.get<Object?>('/leave/requests')).data as Map;
      expect((requests['data'] as Map)['requests'], isA<List>());
    },
  );

  test(
    'attendance writes are idempotent and persist across server restart',
    () async {
      final employee = (await dio.get<Object?>('/employee/me')).data as Map;
      final office = ((employee['data'] as Map)['office'] as Map);
      final now = DateTime.now().toUtc();
      final today = CompanyClock.dateAt(now, 'Asia/Kolkata');
      final checkIn = {
        'eventId': 'f1cba642-4951-4bbb-aeed-522f0ad11ea1',
        'employeeId': 'EMP-1001',
        'type': 'check_in',
        'timestamp': now.toIso8601String(),
        'localDate': today,
        'latitude': office['latitude'],
        'longitude': office['longitude'],
      };
      final accepted = await dio.post<Object?>(
        '/attendance/events',
        data: checkIn,
      );
      expect(accepted.statusCode, 201);
      final replay = await dio.post<Object?>(
        '/attendance/events',
        data: checkIn,
      );
      expect(replay.statusCode, 200);
      expect((replay.data as Map)['replayed'], isTrue);

      final checkOut = Map<String, Object?>.from(checkIn)
        ..['eventId'] = '70344df6-c198-4752-9678-87fcc6df7a08'
        ..['type'] = 'check_out'
        ..['timestamp'] = DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 2))
            .toIso8601String();
      expect(
        (await dio.post<Object?>(
          '/attendance/events',
          data: checkOut,
        )).statusCode,
        201,
      );

      await server.close();
      server = await EmbeddedMockApiServer.start(
        localDataSource: local,
        port: 0,
      );
      dio.close(force: true);
      dio = Dio(BaseOptions(baseUrl: server.baseUrl));
      final month = CompanyClock.monthAt(DateTime.now(), 'Asia/Kolkata');
      final attendance =
          (await dio.get<Object?>(
                '/attendance',
                queryParameters: {'month': month},
              )).data
              as Map;
      expect(
        ((attendance['data'] as Map)['today'] as Map)['checkOut'],
        isNotNull,
      );
      final persistedReplay = await dio.post<Object?>(
        '/attendance/events',
        data: checkIn,
      );
      expect((persistedReplay.data as Map)['replayed'], isTrue);
    },
  );

  test(
    'test office override persists, enforces geofence, and resets to original',
    () async {
      final original = (await dio.get<Object?>('/employee/me')).data as Map;
      final originalOffice = Map<String, dynamic>.from(
        ((original['data'] as Map)['office'] as Map).cast<String, dynamic>(),
      );
      expect(originalOffice['isTestLocation'], isFalse);

      // Simulate pressing “Set Test Office Location” at the device GPS position.
      const latitude = 40.7128;
      const longitude = -74.0060;
      await local.saveTestOfficeLocation(
        latitude: latitude,
        longitude: longitude,
      );
      final configured = (await dio.get<Object?>('/employee/me')).data as Map;
      final office = ((configured['data'] as Map)['office'] as Map);
      expect(office['latitude'], latitude);
      expect(office['longitude'], longitude);
      expect(office['isTestLocation'], isTrue);

      final today = CompanyClock.dateAt(DateTime.now(), 'Asia/Kolkata');
      final event = <String, Object?>{
        'eventId': 'b4f9d3d0-59ec-48c2-a0cd-4bbd51b56501',
        'employeeId': 'EMP-1001',
        'type': 'check_in',
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'localDate': today,
        'latitude': latitude,
        'longitude': longitude,
      };
      expect(
        (await dio.post<Object?>('/attendance/events', data: event)).statusCode,
        201,
      );

      final away = Map<String, Object?>.from(event)
        ..['eventId'] = 'b4f9d3d0-59ec-48c2-a0cd-4bbd51b56502'
        ..['type'] = 'check_out'
        ..['latitude'] = latitude + 1;
      final rejection = await _captureDioError(
        dio.post<Object?>('/attendance/events', data: away),
      );
      expect(rejection.response?.statusCode, 422);

      final checkOut = Map<String, Object?>.from(event)
        ..['eventId'] = 'b4f9d3d0-59ec-48c2-a0cd-4bbd51b56503'
        ..['type'] = 'check_out'
        ..['timestamp'] = DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 5))
            .toIso8601String();
      expect(
        (await dio.post<Object?>(
          '/attendance/events',
          data: checkOut,
        )).statusCode,
        201,
      );
      final duplicateCheckOut = Map<String, Object?>.from(checkOut)
        ..['eventId'] = 'b4f9d3d0-59ec-48c2-a0cd-4bbd51b56504';
      final duplicateResponse = await _captureDioError(
        dio.post<Object?>('/attendance/events', data: duplicateCheckOut),
      );
      expect(duplicateResponse.response?.statusCode, 409);

      await server.close();
      server = await EmbeddedMockApiServer.start(
        localDataSource: local,
        port: 0,
      );
      dio.close(force: true);
      dio = Dio(BaseOptions(baseUrl: server.baseUrl));
      final afterRestart = (await dio.get<Object?>('/employee/me')).data as Map;
      expect(
        (((afterRestart['data'] as Map)['office'] as Map)['isTestLocation']),
        isTrue,
      );

      await local.resetTestOfficeLocation();
      final reset = (await dio.get<Object?>('/employee/me')).data as Map;
      final resetOffice = ((reset['data'] as Map)['office'] as Map);
      expect(resetOffice['latitude'], originalOffice['latitude']);
      expect(resetOffice['longitude'], originalOffice['longitude']);
      expect(resetOffice['isTestLocation'], isFalse);
    },
  );

  test('leave submission updates request history and persists', () async {
    final today = DateTime.parse(
      '${CompanyClock.dateAt(DateTime.now(), 'Asia/Kolkata')}T00:00:00',
    );
    final start = today.add(const Duration(days: 30));
    final end = start.add(const Duration(days: 1));
    String dateOnly(DateTime date) => date.toIso8601String().substring(0, 10);
    final response = await dio.post<Object?>(
      '/leave/requests',
      data: {
        'type': 'casual',
        'startDate': dateOnly(start),
        'endDate': dateOnly(end),
        'reason': 'Family event and travel',
      },
    );
    expect(response.statusCode, 201);
    expect(
      ((await dio.get<Object?>('/leave/requests')).data as Map)['data'],
      isA<Map>(),
    );
    await server.close();
    server = await EmbeddedMockApiServer.start(localDataSource: local, port: 0);
    dio.close(force: true);
    dio = Dio(BaseOptions(baseUrl: server.baseUrl));
    final requests = (await dio.get<Object?>('/leave/requests')).data as Map;
    expect(((requests['data'] as Map)['requests'] as List).length, 3);
  });

  test(
    'Dio scenario header triggers 409, 422, 500, slow and timeout responses',
    () async {
      final duplicate = await _captureDioError(
        dio.post<Object?>(
          '/attendance/events',
          data: const {},
          options: Options(headers: {'x-mock-scenario': 'duplicate_conflict'}),
        ),
      );
      expect(duplicate.response?.statusCode, 409);

      final rejected = await _captureDioError(
        dio.post<Object?>(
          '/leave/requests',
          data: const {},
          options: Options(
            headers: {'x-mock-scenario': 'leave_validation_rejection'},
          ),
        ),
      );
      expect(rejected.response?.statusCode, 422);

      final failed = await _captureDioError(
        dio.get<Object?>(
          '/employee/me',
          options: Options(headers: {'x-mock-scenario': 'server_error'}),
        ),
      );
      expect(failed.response?.statusCode, 500);

      final slow = await dio.get<Object?>(
        '/health',
        options: Options(
          headers: {'x-mock-scenario': 'slow'},
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      expect((slow.data as Map)['success'], isTrue);

      await server.close();
      server = await EmbeddedMockApiServer.start(
        localDataSource: local,
        port: 0,
        timeoutDelay: const Duration(milliseconds: 500),
      );
      dio.close(force: true);
      dio = Dio(BaseOptions(baseUrl: server.baseUrl));
      final timedOut = await _captureDioError(
        dio.get<Object?>(
          '/health',
          options: Options(
            headers: {'x-mock-scenario': 'timeout'},
            receiveTimeout: const Duration(milliseconds: 100),
          ),
        ),
      );
      expect(timedOut.type, DioExceptionType.receiveTimeout);
    },
  );

  test(
    'offline toggle returns an API failure without deleting saved state',
    () async {
      server.setApiAvailable(false);
      final error = await _captureDioError(dio.get<Object?>('/employee/me'));
      expect(error.response?.statusCode, 503);
      server.setApiAvailable(true);
      expect((await dio.get<Object?>('/employee/me')).statusCode, 200);
    },
  );
}

Future<DioException> _captureDioError(Future<Object?> request) async {
  try {
    await request;
  } on DioException catch (error) {
    return error;
  }
  fail('Expected the Dio request to fail.');
}
