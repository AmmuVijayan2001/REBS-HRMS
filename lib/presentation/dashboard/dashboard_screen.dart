import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/company_clock.dart';
import '../../domain/entities/attendance_record.dart';
import '../../domain/entities/dashboard_data.dart';
import 'bloc/dashboard_bloc.dart';
import 'bloc/dashboard_event.dart';
import 'bloc/dashboard_state.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          DashboardBloc(context.read())..add(const DashboardLoadRequested()),
      child: const _DashboardView(),
    );
  }
}

class _DashboardView extends StatefulWidget {
  const _DashboardView();

  @override
  State<_DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<_DashboardView> {
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('REBS Workspace'),
        actions: [
          IconButton(
            tooltip: 'Refresh dashboard',
            onPressed: () => context.read<DashboardBloc>().add(
              const DashboardLoadRequested(forceRefresh: true),
            ),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: BlocBuilder<DashboardBloc, DashboardState>(
        builder: (context, state) => switch (state) {
          DashboardInitial() || DashboardLoading() => const _DashboardLoading(),
          DashboardFailure(:final message) => _DashboardError(message: message),
          DashboardLoaded(:final data, :final isFromCache) => _DashboardContent(
            data: data,
            isFromCache: isFromCache,
          ),
        },
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.data, required this.isFromCache});

  final DashboardData data;
  final bool isFromCache;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width < 380 ? 16.0 : 22.0;
    final today = data.todayAttendance;
    final latest = data.latestAttendance;

    return RefreshIndicator(
      onRefresh: () async {
        final bloc = context.read<DashboardBloc>();
        bloc.add(const DashboardLoadRequested(forceRefresh: true));
        await bloc.stream.firstWhere((state) => state is! DashboardLoading);
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              12,
              horizontalPadding,
              28,
            ),
            children: [
              if (isFromCache) ...[
                const _OfflineBanner(),
                const SizedBox(height: 16),
              ],
              _GreetingCard(data: data),
              const SizedBox(height: 18),
              const _SectionTitle(title: "Today's attendance"),
              const SizedBox(height: 10),
              _AttendanceCard(
                record: today,
                timeZone: data.employee.office.timeZone,
              ),
              const SizedBox(height: 20),
              const _SectionTitle(title: 'Leave balance'),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 12.0;
                  final cardWidth = (constraints.maxWidth - gap) / 2;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      SizedBox(
                        width: cardWidth,
                        child: _LeaveBalanceCard(
                          title: 'Casual leave',
                          available: data.leaveBalance.casual.available,
                          total: data.leaveBalance.casual.total,
                          icon: Icons.beach_access_outlined,
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        child: _LeaveBalanceCard(
                          title: 'Sick leave',
                          available: data.leaveBalance.sick.available,
                          total: data.leaveBalance.sick.total,
                          icon: Icons.health_and_safety_outlined,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              const _SectionTitle(title: 'Recent attendance'),
              const SizedBox(height: 10),
              if (latest.isEmpty)
                const _EmptyAttendance()
              else
                Card(
                  child: Column(
                    children: [
                      for (var index = 0; index < latest.length; index++) ...[
                        _AttendanceRow(
                          record: latest[index],
                          timeZone: data.employee.office.timeZone,
                        ),
                        if (index != latest.length - 1)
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

class _GreetingCard extends StatelessWidget {
  const _GreetingCard({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final companyNow = CompanyClock.dateTimeAt(
      DateTime.now(),
      data.employee.office.timeZone,
    );
    final hour = companyNow.hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    return Card(
      color: AppColors.navy,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$greeting, ${data.employee.firstName}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${data.employee.id}  ·  ${data.employee.department}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    DateFormat('EEEE, d MMMM yyyy').format(companyNow),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.76),
                    ),
                  ),
                ],
              ),
            ),
            CircleAvatar(
              radius: 28,
              backgroundColor: colors.secondary,
              foregroundColor: Colors.white,
              child: Text(
                _initials(data.employee.fullName),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _initials(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .map((part) => part.isEmpty ? '' : part[0])
      .join();
}

class _AttendanceCard extends StatelessWidget {
  const _AttendanceCard({required this.record, required this.timeZone});

  final AttendanceRecord record;
  final String timeZone;

  @override
  Widget build(BuildContext context) {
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
    final elapsed = checkedIn
        ? (record.checkOut ?? DateTime.now()).difference(record.checkIn!)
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
                    'Attendance status',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _TimeValue(
                    label: 'Check-in',
                    time: record.checkIn,
                    timeZone: timeZone,
                  ),
                ),
                Expanded(
                  child: _TimeValue(
                    label: 'Check-out',
                    time: record.checkOut,
                    timeZone: timeZone,
                  ),
                ),
                Expanded(
                  child: _TimeValue(
                    label: 'Working time',
                    value: checkedIn ? _duration(elapsed) : '—',
                    timeZone: timeZone,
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

class _LeaveBalanceCard extends StatelessWidget {
  const _LeaveBalanceCard({
    required this.title,
    required this.available,
    required this.total,
    required this.icon,
  });

  final String title;
  final int available;
  final int total;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.teal),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text(
              '$available days',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: AppColors.navy,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              'of $total available',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceRow extends StatelessWidget {
  const _AttendanceRow({required this.record, required this.timeZone});

  final AttendanceRecord record;
  final String timeZone;

  @override
  Widget build(BuildContext context) {
    final date = DateTime.parse(record.date);
    final status = record.checkOut != null
        ? 'Complete'
        : record.checkIn != null
        ? 'In progress'
        : 'No attendance';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          const Icon(
            Icons.event_available_outlined,
            color: AppColors.navy,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat(
                    'EEE, d MMM',
                  ).format(CompanyClock.dateTimeAt(date, timeZone)),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 3),
                Text(
                  '${record.checkIn == null ? '—' : DateFormat('h:mm a').format(CompanyClock.dateTimeAt(record.checkIn!, timeZone))}'
                  '  –  '
                  '${record.checkOut == null ? '—' : DateFormat('h:mm a').format(CompanyClock.dateTimeAt(record.checkOut!, timeZone))}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(status, style: Theme.of(context).textTheme.labelMedium),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Text(
    title,
    style: Theme.of(
      context,
    ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
  );
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    decoration: BoxDecoration(
      color: AppColors.warning.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Row(
      children: [
        Icon(Icons.cloud_off_outlined, color: AppColors.warning, size: 19),
        SizedBox(width: 9),
        Expanded(child: Text('Offline mode · showing saved information')),
      ],
    ),
  );
}

class _EmptyAttendance extends StatelessWidget {
  const _EmptyAttendance();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(
            Icons.event_busy_outlined,
            size: 32,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          const Text('No attendance records yet'),
        ],
      ),
    ),
  );
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 44),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => context.read<DashboardBloc>().add(
              const DashboardLoadRequested(forceRefresh: true),
            ),
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}

class _DashboardLoading extends StatelessWidget {
  const _DashboardLoading();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: const [
      _Skeleton(height: 132, key: ValueKey('dashboard-loading')),
      SizedBox(height: 20),
      _Skeleton(height: 170),
      SizedBox(height: 20),
      _Skeleton(height: 116),
      SizedBox(height: 20),
      _Skeleton(height: 230),
    ],
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.height, super.key});

  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
    ),
  );
}

String _duration(Duration duration) {
  final safe = duration.isNegative ? Duration.zero : duration;
  final hours = safe.inHours.toString().padLeft(2, '0');
  final minutes = (safe.inMinutes % 60).toString().padLeft(2, '0');
  return '$hours:$minutes';
}
