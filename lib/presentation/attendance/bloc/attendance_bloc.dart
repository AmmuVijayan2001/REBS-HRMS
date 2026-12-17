import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/location/location_service.dart';
import '../../../core/location/device_location.dart';
import '../../../domain/entities/attendance_page_data.dart';
import '../../../domain/usecases/check_attendance_location.dart';
import '../../../domain/usecases/configure_test_office_location.dart';
import '../../../domain/usecases/load_attendance_data.dart';
import '../../../domain/usecases/record_attendance_action.dart';
import 'attendance_event.dart';
import 'attendance_state.dart';

class AttendanceBloc extends Bloc<AttendanceUiEvent, AttendanceState> {
  AttendanceBloc({
    required this.loadAttendanceData,
    required this.recordAttendanceAction,
    required this.locationService,
    required this.checkAttendanceLocation,
    required this.configureTestOfficeLocation,
  }) : super(const AttendanceInitial()) {
    on<AttendanceLoadRequested>(_onLoad);
    on<AttendanceActionRequested>(_onAction);
    on<AttendanceLocationSettingsRequested>(_onOpenSettings);
    on<AttendanceLocationCheckRequested>(_onLocationCheck);
    on<AttendanceTestOfficeLocationRequested>(_onSetTestOffice);
    on<AttendanceTestOfficeLocationResetRequested>(_onResetTestOffice);
  }

  final LoadAttendanceData loadAttendanceData;
  final RecordAttendanceAction recordAttendanceAction;
  final LocationService locationService;
  final CheckAttendanceLocation checkAttendanceLocation;
  final ConfigureTestOfficeLocation configureTestOfficeLocation;
  bool _actionInProgress = false;

  Future<void> _onLoad(
    AttendanceLoadRequested event,
    Emitter<AttendanceState> emit,
  ) async {
    if (state is AttendanceLoading) return;
    emit(const AttendanceLoading());
    try {
      final data = await loadAttendanceData();
      emit(
        AttendanceReady(
          data: data,
          currentLocation: state is AttendanceReady
              ? (state as AttendanceReady).currentLocation
              : null,
          distanceFromOfficeMeters: state is AttendanceReady
              ? (state as AttendanceReady).distanceFromOfficeMeters
              : null,
        ),
      );
    } on DioException catch (error) {
      emit(AttendanceFailure(_apiErrorMessage(error)));
    } catch (_) {
      emit(
        const AttendanceFailure(
          'Attendance could not be loaded. Check your connection and try again.',
        ),
      );
    }
  }

  Future<void> _onAction(
    AttendanceActionRequested event,
    Emitter<AttendanceState> emit,
  ) async {
    if (_actionInProgress || state is! AttendanceReady) return;
    _actionInProgress = true;
    final previous = state as AttendanceReady;
    emit(
      AttendanceReady(
        data: previous.data,
        isSubmitting: true,
        currentLocation: previous.currentLocation,
        distanceFromOfficeMeters: previous.distanceFromOfficeMeters,
      ),
    );

    try {
      final result = await recordAttendanceAction(event.type);
      AttendancePageData refreshed = previous.data;
      try {
        refreshed = await loadAttendanceData();
      } catch (_) {
        // The event is already durable. Keep the current screen and show pending.
      }
      final actionName = event.type.name == 'checkIn'
          ? 'Check-in'
          : 'Check-out';
      emit(
        AttendanceReady(
          data: refreshed,
          currentLocation: DeviceLocation(
            latitude: result.event.latitude,
            longitude: result.event.longitude,
            accuracyMeters: 0,
          ),
          distanceFromOfficeMeters: result.distanceFromOfficeMeters,
          message:
              '$actionName saved on this device and pending sync. '
              '${result.distanceFromOfficeMeters.round()} m from the office.',
        ),
      );
    } on LocationServiceException catch (error) {
      emit(
        AttendanceReady(
          data: previous.data,
          message: error.message,
          isError: true,
          openAppSettings:
              error.failure == LocationFailure.permissionPermanentlyDenied,
          openLocationSettings:
              error.failure == LocationFailure.serviceDisabled,
        ),
      );
    } on AttendanceRuleException catch (error) {
      emit(
        AttendanceReady(
          data: previous.data,
          currentLocation: error.deviceLocation ?? previous.currentLocation,
          distanceFromOfficeMeters:
              error.distanceFromOfficeMeters ??
              previous.distanceFromOfficeMeters,
          message: error.message,
          isError: true,
        ),
      );
    } on DioException catch (error) {
      emit(
        AttendanceReady(
          data: previous.data,
          message: _apiErrorMessage(error),
          isError: true,
        ),
      );
    } catch (_) {
      emit(
        const AttendanceFailure(
          'Attendance could not be saved. Please try again.',
        ),
      );
    } finally {
      _actionInProgress = false;
    }
  }

  Future<void> _onLocationCheck(
    AttendanceLocationCheckRequested event,
    Emitter<AttendanceState> emit,
  ) async {
    final previous = state;
    if (previous is! AttendanceReady) return;
    emit(
      AttendanceReady(
        data: previous.data,
        isCheckingLocation: true,
        currentLocation: previous.currentLocation,
        distanceFromOfficeMeters: previous.distanceFromOfficeMeters,
      ),
    );
    try {
      final result = await checkAttendanceLocation();
      emit(
        AttendanceReady(
          data: previous.data,
          currentLocation: result.deviceLocation,
          distanceFromOfficeMeters: result.distanceFromOfficeMeters,
          message:
              result.isWithinOffice(
                previous.data.employee.office.allowedRadiusMeters,
              )
              ? 'Inside office geofence.'
              : 'Away from office geofence.',
          isError: !result.isWithinOffice(
            previous.data.employee.office.allowedRadiusMeters,
          ),
        ),
      );
    } on LocationServiceException catch (error) {
      emit(
        AttendanceReady(
          data: previous.data,
          message: error.message,
          isError: true,
          openAppSettings:
              error.failure == LocationFailure.permissionPermanentlyDenied,
          openLocationSettings:
              error.failure == LocationFailure.serviceDisabled,
        ),
      );
    } catch (_) {
      emit(
        AttendanceReady(
          data: previous.data,
          message: 'Could not check your location. Try again.',
          isError: true,
        ),
      );
    }
  }

  Future<void> _onSetTestOffice(
    AttendanceTestOfficeLocationRequested event,
    Emitter<AttendanceState> emit,
  ) async {
    final previous = state;
    if (previous is! AttendanceReady) return;
    emit(AttendanceReady(data: previous.data, isConfiguringTestOffice: true));
    try {
      await configureTestOfficeLocation.setCurrentLocation();
      final refreshed = await loadAttendanceData();
      final check = await checkAttendanceLocation();
      emit(
        AttendanceReady(
          data: refreshed,
          currentLocation: check.deviceLocation,
          distanceFromOfficeMeters: check.distanceFromOfficeMeters,
          message: 'Test office location set to your current GPS location.',
        ),
      );
    } on LocationServiceException catch (error) {
      emit(
        AttendanceReady(
          data: previous.data,
          message: error.message,
          isError: true,
          openAppSettings:
              error.failure == LocationFailure.permissionPermanentlyDenied,
          openLocationSettings:
              error.failure == LocationFailure.serviceDisabled,
        ),
      );
    } catch (_) {
      emit(
        AttendanceReady(
          data: previous.data,
          message: 'Could not set the test office location.',
          isError: true,
        ),
      );
    }
  }

  Future<void> _onResetTestOffice(
    AttendanceTestOfficeLocationResetRequested event,
    Emitter<AttendanceState> emit,
  ) async {
    final previous = state;
    if (previous is! AttendanceReady) return;
    emit(AttendanceReady(data: previous.data, isConfiguringTestOffice: true));
    try {
      await configureTestOfficeLocation.reset();
      final refreshed = await loadAttendanceData();
      emit(
        AttendanceReady(
          data: refreshed,
          message: 'Restored the original company office location.',
        ),
      );
    } catch (_) {
      emit(
        AttendanceReady(
          data: previous.data,
          message: 'Could not reset the office location.',
          isError: true,
        ),
      );
    }
  }

  Future<void> _onOpenSettings(
    AttendanceLocationSettingsRequested event,
    Emitter<AttendanceState> emit,
  ) async {
    if (event.openAppSettings) {
      await locationService.openAppSettings();
    } else {
      await locationService.openLocationSettings();
    }
  }

  String _apiErrorMessage(DioException error) {
    final body = error.response?.data;
    if (body is Map && body['error'] is Map) {
      final message = (body['error'] as Map)['message'];
      if (message is String) return message;
    }
    return 'Attendance data is unavailable. Check your connection and try again.';
  }
}
