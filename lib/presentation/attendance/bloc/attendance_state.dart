import 'package:equatable/equatable.dart';

import '../../../domain/entities/attendance_page_data.dart';

sealed class AttendanceState extends Equatable {
  const AttendanceState();

  @override
  List<Object?> get props => [];
}

class AttendanceInitial extends AttendanceState {
  const AttendanceInitial();
}

class AttendanceLoading extends AttendanceState {
  const AttendanceLoading();
}

class AttendanceFailure extends AttendanceState {
  const AttendanceFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

class AttendanceReady extends AttendanceState {
  const AttendanceReady({
    required this.data,
    this.isSubmitting = false,
    this.message,
    this.isError = false,
    this.openAppSettings = false,
    this.openLocationSettings = false,
  });

  final AttendancePageData data;
  final bool isSubmitting;
  final String? message;
  final bool isError;
  final bool openAppSettings;
  final bool openLocationSettings;

  @override
  List<Object?> get props => [
    data,
    isSubmitting,
    message,
    isError,
    openAppSettings,
    openLocationSettings,
  ];
}
