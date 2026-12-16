import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/location/location_service.dart';
import '../../../domain/entities/attendance_page_data.dart';
import '../../../domain/usecases/load_attendance_data.dart';
import '../../../domain/usecases/record_attendance_action.dart';
import 'attendance_event.dart';
import 'attendance_state.dart';

class AttendanceBloc extends Bloc<AttendanceUiEvent, AttendanceState> {
  AttendanceBloc({
    required this.loadAttendanceData,
    required this.recordAttendanceAction,
    required this.locationService,
  }) : super(const AttendanceInitial()) {
    on<AttendanceLoadRequested>(_onLoad);
    on<AttendanceActionRequested>(_onAction);
    on<AttendanceLocationSettingsRequested>(_onOpenSettings);
  }

  final LoadAttendanceData loadAttendanceData;
  final RecordAttendanceAction recordAttendanceAction;
  final LocationService locationService;
  bool _actionInProgress = false;

  Future<void> _onLoad(
    AttendanceLoadRequested event,
    Emitter<AttendanceState> emit,
  ) async {
    if (state is AttendanceLoading) return;
    emit(const AttendanceLoading());
    try {
      emit(AttendanceReady(data: await loadAttendanceData()));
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
    emit(AttendanceReady(data: previous.data, isSubmitting: true));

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
