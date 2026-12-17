import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../core/location/location_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/company_clock.dart';
import '../../domain/entities/attendance_event.dart';
import '../../domain/entities/attendance_page_data.dart';
import '../../domain/usecases/load_attendance_data.dart';
import '../../domain/usecases/check_attendance_location.dart';
import '../../domain/usecases/configure_test_office_location.dart';
import '../../domain/usecases/record_attendance_action.dart';
import 'bloc/attendance_bloc.dart';
import 'bloc/attendance_event.dart';
import 'bloc/attendance_state.dart';
import 'sync/attendance_sync_cubit.dart';
import 'sync/attendance_sync_state.dart';

class AttendanceScreen extends StatelessWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AttendanceBloc(
        loadAttendanceData: context.read<LoadAttendanceData>(),
        recordAttendanceAction: context.read<RecordAttendanceAction>(),
        locationService: context.read<LocationService>(),
        checkAttendanceLocation: context.read<CheckAttendanceLocation>(),
        configureTestOfficeLocation: context
            .read<ConfigureTestOfficeLocation>(),
      )..add(const AttendanceLoadRequested()),
      child: const _AttendanceView(),
    );
  }
}

class _AttendanceView extends StatelessWidget {
  const _AttendanceView();

  @override
  Widget build(BuildContext context) {
    return BlocListener<AttendanceBloc, AttendanceState>(
      listenWhen: (previous, current) =>
          current is AttendanceReady &&
          current.message != null &&
          !current.isError &&
          current.message !=
              (previous is AttendanceReady ? previous.message : null),
      listener: (context, state) {
        context.read<AttendanceSyncCubit>().syncNow();
      },
      child: BlocListener<AttendanceSyncCubit, AttendanceSyncState>(
        listenWhen: (previous, current) =>
            current is AttendanceSyncComplete &&
            (current.summary.syncedCount > 0 ||
                current.summary.rejectedCount > 0),
        listener: (context, state) {
          context.read<AttendanceBloc>().add(const AttendanceLoadRequested());
        },
        child: Scaffold(
          appBar: AppBar(title: const Text('Attendance')),
          body: BlocBuilder<AttendanceBloc, AttendanceState>(
            builder: (context, state) => switch (state) {
              AttendanceInitial() ||
              AttendanceLoading() => const _LoadingView(),
              AttendanceFailure(:final message) => _ErrorView(message: message),
              AttendanceReady() => _AttendanceContent(state: state),
            },
          ),
        ),
      ),
    );
  }
}

class _AttendanceContent extends StatelessWidget {
  const _AttendanceContent({required this.state});

  final AttendanceReady state;

  @override
  Widget build(BuildContext context) {
    final data = state.data;
    final today = data.displayedToday;
    final checkedIn = today.checkIn != null;
    final checkedOut = today.checkOut != null;
    final canCheckIn = !checkedIn;
    final eventType = canCheckIn
        ? AttendanceEventType.checkIn
        : AttendanceEventType.checkOut;
    final width = MediaQuery.sizeOf(context).width;

    return RefreshIndicator(
      onRefresh: () async {
        final bloc = context.read<AttendanceBloc>();
        bloc.add(const AttendanceLoadRequested());
        await bloc.stream.firstWhere((next) => next is! AttendanceLoading);
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              width < 380 ? 16 : 22,
              14,
              width < 380 ? 16 : 22,
              28,
            ),
            children: [
              if (data.isFromCache ||
                  data.events.any(
                    (event) => event.syncStatus == AttendanceSyncStatus.pending,
                  )) ...[
                const _OfflineNotice(),
                const SizedBox(height: 16),
              ],
              _TodayCard(data: data),
              const SizedBox(height: 16),
              _GeofenceCard(state: state),
              const SizedBox(height: 16),
              if (state.message != null) ...[
                _ActionMessage(
                  message: state.message!,
                  isError: state.isError,
                  openAppSettings: state.openAppSettings,
                  openLocationSettings: state.openLocationSettings,
                ),
                const SizedBox(height: 12),
              ],
              FilledButton.icon(
                onPressed: state.isSubmitting || checkedOut
                    ? null
                    : () => context.read<AttendanceBloc>().add(
                        AttendanceActionRequested(eventType),
                      ),
                icon: state.isSubmitting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(canCheckIn ? Icons.login : Icons.logout),
                label: Text(
                  state.isSubmitting
                      ? 'Getting your location…'
                      : checkedOut
                      ? 'Attendance complete for today'
                      : canCheckIn
                      ? 'Check in'
                      : 'Check out',
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  backgroundColor: canCheckIn ? AppColors.navy : AppColors.teal,
                ),
              ),
              const SizedBox(height: 10),
              _SyncPanel(
                pendingCount: data.events
                    .where(
                      (event) =>
                          event.syncStatus == AttendanceSyncStatus.pending,
                    )
                    .length,
              ),
              const SizedBox(height: 10),
              Text(
                'Your location is checked against ${data.employee.office.name} '
                '(${data.employee.office.allowedRadiusMeters.round()} m radius).',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              Text(
                'Attendance events',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              if (data.recentEvents.isEmpty)
                const _EmptyEvents()
              else
                Card(
                  child: Column(
                    children: [
                      for (
                        var index = 0;
                        index < data.recentEvents.length;
                        index++
                      ) ...[
                        _EventRow(
                          event: data.recentEvents[index],
                          timeZone: data.employee.office.timeZone,
                        ),
                        if (index != data.recentEvents.length - 1)
                          const Divider(height: 1, indent: 16, endIndent: 16),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GeofenceCard extends StatelessWidget {
  const _GeofenceCard({required this.state});
  final AttendanceReady state;

  @override
  Widget build(BuildContext context) {
    final office = state.data.employee.office;
    final radius = office.allowedRadiusMeters;
    final distance = state.distanceFromOfficeMeters;
    final inside = distance != null && distance <= radius;
    final current = state.currentLocation;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.location_on_outlined, color: AppColors.navy),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    office.isTestLocation
                        ? 'Test office location'
                        : 'Office geofence',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (office.isTestLocation)
                  const _StatusPill(label: 'TEST', color: AppColors.warning),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Office: ${office.latitude.toStringAsFixed(6)}, ${office.longitude.toStringAsFixed(6)}',
            ),
            Text('Radius: ${radius.round()} m'),
            Text(
              current == null
                  ? 'Device: Not checked'
                  : 'Device: ${current.latitude.toStringAsFixed(6)}, ${current.longitude.toStringAsFixed(6)}',
            ),
            if (distance != null) ...[
              Text('Distance: ${distance.round()} m'),
              const SizedBox(height: 4),
              _StatusPill(
                label: inside ? 'Inside office' : 'Away from office',
                color: inside ? AppColors.success : AppColors.error,
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed: state.isConfiguringTestOffice
                      ? null
                      : () => context.read<AttendanceBloc>().add(
                          const AttendanceTestOfficeLocationRequested(),
                        ),
                  icon: state.isConfiguringTestOffice
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location),
                  label: const Text('Set Test Office Location'),
                ),
                TextButton.icon(
                  onPressed:
                      state.isCheckingLocation || state.isConfiguringTestOffice
                      ? null
                      : () => context.read<AttendanceBloc>().add(
                          const AttendanceLocationCheckRequested(),
                        ),
                  icon: const Icon(Icons.gps_fixed),
                  label: const Text('Check my location'),
                ),
                if (office.isTestLocation)
                  TextButton(
                    onPressed: state.isConfiguringTestOffice
                        ? null
                        : () => context.read<AttendanceBloc>().add(
                            const AttendanceTestOfficeLocationResetRequested(),
                          ),
                    child: const Text('Reset office'),
                  ),
              ],
            ),
            Text(
              'For demonstration: set the test office to your current GPS position. The normal ${radius.round()} m distance check remains enabled.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _SyncPanel extends StatelessWidget {
  const _SyncPanel({required this.pendingCount});

  final int pendingCount;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AttendanceSyncCubit, AttendanceSyncState>(
        builder: (context, state) {
          if (pendingCount == 0 && state is! AttendanceSyncFailure) {
            return const SizedBox.shrink();
          }
          final syncing = state is AttendanceSyncing;
          final failure = state is AttendanceSyncFailure ? state : null;
          final count = failure?.pendingCount ?? pendingCount;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (failure != null) ...[
                Text(
                  failure.message,
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: AppColors.error),
                ),
                const SizedBox(height: 6),
              ],
              OutlinedButton.icon(
                onPressed: syncing
                    ? null
                    : () => context.read<AttendanceSyncCubit>().syncNow(),
                icon: syncing
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync),
                label: Text(syncing ? 'Syncing…' : 'Sync now ($count pending)'),
              ),
            ],
          );
        },
      );
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.data});

  final AttendancePageData data;

  @override
  Widget build(BuildContext context) {
    final record = data.displayedToday;
    final checkedIn = record.checkIn != null;
    final checkedOut = record.checkOut != null;
    final label = !checkedIn
        ? 'Not Checked In'
        : checkedOut
        ? 'Checked Out'
        : 'Checked In';
    final color = !checkedIn
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : checkedOut
        ? AppColors.success
        : AppColors.teal;
    final companyNow = CompanyClock.dateTimeAt(
      DateTime.now(),
      data.employee.office.timeZone,
    );
    final elapsed = checkedIn
        ? (record.checkOut ?? companyNow).difference(
            CompanyClock.dateTimeAt(
              record.checkIn!,
              data.employee.office.timeZone,
            ),
          )
        : Duration.zero;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.access_time, color: AppColors.navy),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    DateFormat('EEEE, d MMMM').format(companyNow),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _StatusPill(label: label, color: color),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _TimeValue(
                    label: 'Check-in',
                    time: record.checkIn,
                    timeZone: data.employee.office.timeZone,
                  ),
                ),
                Expanded(
                  child: _TimeValue(
                    label: 'Check-out',
                    time: record.checkOut,
                    timeZone: data.employee.office.timeZone,
                  ),
                ),
                Expanded(
                  child: _TimeValue(
                    label: 'Duration',
                    value: checkedIn ? _duration(elapsed) : '—',
                    timeZone: data.employee.office.timeZone,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeValue extends StatelessWidget {
  const _TimeValue({
    required this.label,
    required this.timeZone,
    this.time,
    this.value,
  });

  final String label;
  final String timeZone;
  final DateTime? time;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final shown =
        value ??
        (time == null
            ? '—'
            : DateFormat(
                'h:mm a',
              ).format(CompanyClock.dateTimeAt(time!, timeZone)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 5),
        Text(
          shown,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.timeZone});

  final AttendanceEvent event;
  final String timeZone;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (event.syncStatus) {
      AttendanceSyncStatus.pending => AppColors.warning,
      AttendanceSyncStatus.synced => AppColors.success,
      AttendanceSyncStatus.rejected => AppColors.error,
    };
    final statusLabel = switch (event.syncStatus) {
      AttendanceSyncStatus.pending => 'Pending sync',
      AttendanceSyncStatus.synced => 'Synced',
      AttendanceSyncStatus.rejected => 'Rejected',
    };
    final eventLabel = event.type == AttendanceEventType.checkIn
        ? 'Check-in'
        : 'Check-out';
    final time = CompanyClock.dateTimeAt(event.timestamp, timeZone);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Icon(
            event.type == AttendanceEventType.checkIn
                ? Icons.login
                : Icons.logout,
            color: AppColors.navy,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$eventLabel · ${DateFormat('EEE, d MMM · h:mm a').format(time)}',
                ),
                if (event.rejectionReason != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    event.rejectionReason!,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: AppColors.error),
                  ),
                ],
              ],
            ),
          ),
          _StatusPill(label: statusLabel, color: statusColor),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: color,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _ActionMessage extends StatelessWidget {
  const _ActionMessage({
    required this.message,
    required this.isError,
    required this.openAppSettings,
    required this.openLocationSettings,
  });

  final String message;
  final bool isError;
  final bool openAppSettings;
  final bool openLocationSettings;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.error : AppColors.success;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: TextStyle(color: color)),
          if (openAppSettings || openLocationSettings)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => context.read<AttendanceBloc>().add(
                  AttendanceLocationSettingsRequested(
                    openAppSettings: openAppSettings,
                  ),
                ),
                child: Text(
                  openAppSettings
                      ? 'Open app settings'
                      : 'Open location settings',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OfflineNotice extends StatelessWidget {
  const _OfflineNotice();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    decoration: BoxDecoration(
      color: AppColors.warning.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Row(
      children: [
        Icon(Icons.cloud_upload_outlined, color: AppColors.warning, size: 19),
        SizedBox(width: 9),
        Expanded(
          child: Text(
            'Saved attendance stays on this device until sync completes.',
          ),
        ),
      ],
    ),
  );
}

class _EmptyEvents extends StatelessWidget {
  const _EmptyEvents();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Icon(
            Icons.event_note_outlined,
            size: 30,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          const Text('No local attendance events yet'),
        ],
      ),
    ),
  );
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 42),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => context.read<AttendanceBloc>().add(
              const AttendanceLoadRequested(),
            ),
            child: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}

String _duration(Duration duration) {
  final safe = duration.isNegative ? Duration.zero : duration;
  return '${safe.inHours.toString().padLeft(2, '0')}:'
      '${(safe.inMinutes % 60).toString().padLeft(2, '0')}';
}
