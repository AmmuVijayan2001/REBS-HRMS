import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/connectivity_monitor.dart';
import '../../../domain/usecases/sync_pending_attendance_events.dart';
import 'attendance_sync_state.dart';

class AttendanceSyncCubit extends Cubit<AttendanceSyncState> {
  AttendanceSyncCubit({
    required this.syncPendingEvents,
    required this.connectivityMonitor,
  }) : super(const AttendanceSyncIdle()) {
    _connectivitySubscription = connectivityMonitor.changes.listen((online) {
      if (online) unawaited(syncNow());
    }, onError: (Object _) {});
    unawaited(_syncIfInitiallyOnline());
  }

  final SyncPendingAttendanceEvents syncPendingEvents;
  final ConnectivityMonitor connectivityMonitor;
  late final StreamSubscription<bool> _connectivitySubscription;

  Future<void> _syncIfInitiallyOnline() async {
    try {
      if (await connectivityMonitor.isOnline()) await syncNow();
    } catch (_) {
      // The manual action remains available if the platform connectivity
      // plugin is temporarily unavailable.
    }
  }

  Future<void> syncNow() async {
    if (isClosed || state is AttendanceSyncing) return;
    final previousCount = switch (state) {
      AttendanceSyncComplete(:final summary) => summary.pendingCount,
      AttendanceSyncFailure(:final pendingCount) => pendingCount,
      AttendanceSyncing(:final pendingCount) => pendingCount,
      AttendanceSyncIdle() => 0,
    };
    emit(AttendanceSyncing(pendingCount: previousCount));
    try {
      final summary = await syncPendingEvents();
      if (summary.errorMessage != null && summary.pendingCount > 0) {
        emit(
          AttendanceSyncFailure(
            message: summary.errorMessage!,
            pendingCount: summary.pendingCount,
          ),
        );
      } else {
        emit(AttendanceSyncComplete(summary));
      }
    } catch (_) {
      emit(
        AttendanceSyncFailure(
          message: 'Sync failed. Pending events remain saved on this device.',
          pendingCount: previousCount,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _connectivitySubscription.cancel();
    await super.close();
  }
}
