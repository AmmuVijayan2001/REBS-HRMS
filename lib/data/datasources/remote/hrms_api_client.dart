import 'package:dio/dio.dart';

/// Configures Dio for the embedded device-local HTTP API.
class HrmsApiClient {
  HrmsApiClient({Dio? dio, String? baseUrl})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl ?? defaultBaseUrl,
              connectTimeout: const Duration(seconds: 5),
              sendTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 8),
              headers: {
                'Accept': 'application/json',
                if (mockScenario.isNotEmpty) 'x-mock-scenario': mockScenario,
              },
            ),
          );

  static const defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8765',
  );

  /// Optional scenario applied to every request for assessment demonstrations.
  static const mockScenario = String.fromEnvironment('MOCK_API_SCENARIO');

  final Dio dio;
}
