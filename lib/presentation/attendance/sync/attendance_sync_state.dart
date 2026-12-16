import 'package:equatable/equatable.dart';

import '../../../domain/entities/attendance_sync_summary.dart';

sealed class AttendanceSyncState extends Equatable {
  const AttendanceSyncState();

  @override
  List<Object?> get props => [];
}

class AttendanceSyncIdle extends AttendanceSyncState {
  const AttendanceSyncIdle();
}

class AttendanceSyncing extends AttendanceSyncState {
  const AttendanceSyncing({required this.pendingCount});

  final int pendingCount;

  @override
  List<Object?> get props => [pendingCount];
}

class AttendanceSyncComplete extends AttendanceSyncState {
  const AttendanceSyncComplete(this.summary);

  final AttendanceSyncSummary summary;

  @override
  List<Object?> get props => [summary];
}

class AttendanceSyncFailure extends AttendanceSyncState {
  const AttendanceSyncFailure({
    required this.message,
    required this.pendingCount,
  });

  final String message;
  final int pendingCount;

  @override
  List<Object?> get props => [message, pendingCount];
}
