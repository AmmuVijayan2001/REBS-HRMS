import 'package:equatable/equatable.dart';

class AttendanceSyncSummary extends Equatable {
  const AttendanceSyncSummary({
    required this.syncedCount,
    required this.rejectedCount,
    required this.pendingCount,
    this.errorMessage,
    this.alreadyRunning = false,
  });

  final int syncedCount;
  final int rejectedCount;
  final int pendingCount;
  final String? errorMessage;
  final bool alreadyRunning;

  @override
  List<Object?> get props => [
    syncedCount,
    rejectedCount,
    pendingCount,
    errorMessage,
    alreadyRunning,
  ];
}
