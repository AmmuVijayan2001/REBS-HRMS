import 'package:equatable/equatable.dart';

import '../../../domain/entities/attendance_event.dart';

sealed class AttendanceUiEvent extends Equatable {
  const AttendanceUiEvent();

  @override
  List<Object?> get props => [];
}

class AttendanceLoadRequested extends AttendanceUiEvent {
  const AttendanceLoadRequested();
}

class AttendanceActionRequested extends AttendanceUiEvent {
  const AttendanceActionRequested(this.type);

  final AttendanceEventType type;

  @override
  List<Object?> get props => [type];
}

class AttendanceLocationSettingsRequested extends AttendanceUiEvent {
  const AttendanceLocationSettingsRequested({required this.openAppSettings});

  final bool openAppSettings;

  @override
  List<Object?> get props => [openAppSettings];
}

class AttendanceLocationCheckRequested extends AttendanceUiEvent {
  const AttendanceLocationCheckRequested();
}

class AttendanceTestOfficeLocationRequested extends AttendanceUiEvent {
  const AttendanceTestOfficeLocationRequested();
}

class AttendanceTestOfficeLocationResetRequested extends AttendanceUiEvent {
  const AttendanceTestOfficeLocationResetRequested();
}
