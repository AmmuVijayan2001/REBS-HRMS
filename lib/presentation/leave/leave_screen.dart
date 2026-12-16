import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/entities/leave_balance.dart';
import '../../domain/entities/leave_request.dart';
import '../../domain/repositories/leave_repository.dart';
import 'bloc/leave_bloc.dart';
import 'bloc/leave_event.dart';
import 'bloc/leave_state.dart';

class LeaveScreen extends StatelessWidget {
  const LeaveScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) =>
        LeaveBloc(context.read<LeaveRepository>())
          ..add(const LeaveLoadRequested()),
    child: const _LeaveView(),
  );
}

class _LeaveView extends StatefulWidget {
  const _LeaveView();

  @override
  State<_LeaveView> createState() => _LeaveViewState();
}

class _LeaveViewState extends State<_LeaveView> {
  final _reason = TextEditingController();
  LeaveType _type = LeaveType.casual;
  DateTime? _start;
  DateTime? _end;
  static final _dateFormat = DateFormat('EEE, d MMM yyyy');

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _chooseDate(bool isStart) async {
    final now = DateTime.now();
    final initial = isStart ? (_start ?? now) : (_end ?? _start ?? now);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(DateTime(now.year, now.month, now.day))
          ? DateTime(now.year, now.month, now.day)
          : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_end != null && _end!.isBefore(picked)) _end = picked;
      } else {
        _end = picked;
      }
    });
  }

  void _submit() {
    if (_start == null || _end == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose both leave dates first.')),
      );
      return;
    }
    context.read<LeaveBloc>().add(
      LeaveSubmitRequested(
        type: _type,
        startDate: _start!,
        endDate: _end!,
        reason: _reason.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Leave management'),
      actions: [
        IconButton(
          tooltip: 'Refresh leave information',
          onPressed: () => context.read<LeaveBloc>().add(
            const LeaveLoadRequested(forceRefresh: true),
          ),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: BlocConsumer<LeaveBloc, LeaveState>(
      listenWhen: (before, after) =>
          before.message != after.message ||
          before.successMessage != after.successMessage,
      listener: (context, state) {
        final message = state.status == LeaveStatus.failure
            ? null
            : (state.message ?? state.successMessage);
        if (message != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
        if (state.successMessage != null) {
          _reason.clear();
          setState(() {
            _start = null;
            _end = null;
          });
        }
      },
      builder: (context, state) {
        if ((state.status == LeaveStatus.initial ||
                state.status == LeaveStatus.loading) &&
            state.balance == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == LeaveStatus.failure && state.balance == null) {
          return _LoadError(
            message: state.message ?? 'Unable to load leave details.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => context.read<LeaveBloc>().add(
            const LeaveLoadRequested(forceRefresh: true),
          ),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (state.isFromCache) const _OfflineBanner(),
              Text(
                'Your leave',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              if (state.balance != null) _BalanceCards(balance: state.balance!),
              const SizedBox(height: 22),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Apply for leave',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<LeaveType>(
                        initialValue: _type,
                        decoration: const InputDecoration(
                          labelText: 'Leave type',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: LeaveType.casual,
                            child: Text('Casual leave'),
                          ),
                          DropdownMenuItem(
                            value: LeaveType.sick,
                            child: Text('Sick leave'),
                          ),
                        ],
                        onChanged: state.status == LeaveStatus.submitting
                            ? null
                            : (value) {
                                if (value != null) {
                                  setState(() => _type = value);
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      _DateButton(
                        label: 'Start date',
                        date: _start,
                        format: _dateFormat,
                        onPressed: () => _chooseDate(true),
                      ),
                      const SizedBox(height: 10),
                      _DateButton(
                        label: 'End date',
                        date: _end,
                        format: _dateFormat,
                        onPressed: () => _chooseDate(false),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _reason,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 300,
                        decoration: const InputDecoration(
                          labelText: 'Reason',
                          hintText: 'At least 10 characters',
                          border: OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: state.status == LeaveStatus.submitting
                              ? null
                              : _submit,
                          icon: state.status == LeaveStatus.submitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.send_outlined),
                          label: Text(
                            state.status == LeaveStatus.submitting
                                ? 'Submitting…'
                                : 'Submit request',
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Submitting requires an internet connection. Your saved requests remain viewable offline.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Recent requests',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              if (state.requests.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Text('No leave requests yet.'),
                  ),
                )
              else
                ...state.requests.map(
                  (request) => _RequestTile(request: request),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _BalanceCards extends StatelessWidget {
  const _BalanceCards({required this.balance});
  final LeaveBalance balance;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _BalanceCard(
          label: 'Casual',
          value: balance.casual.available,
          total: balance.casual.total,
          color: AppColors.navy,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: _BalanceCard(
          label: 'Sick',
          value: balance.sick.available,
          total: balance.sick.total,
          color: AppColors.teal,
        ),
      ),
    ],
  );
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.label,
    required this.value,
    required this.total,
    required this.color,
  });
  final String label;
  final int value;
  final int total;
  final Color color;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label leave'),
          const SizedBox(height: 8),
          Text(
            '$value days',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            'available of $total',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    required this.label,
    required this.date,
    required this.format,
    required this.onPressed,
  });
  final String label;
  final DateTime? date;
  final DateFormat format;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: const Icon(Icons.calendar_today_outlined),
    label: Align(
      alignment: Alignment.centerLeft,
      child: Text(date == null ? label : '$label: ${format.format(date!)}'),
    ),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      alignment: Alignment.centerLeft,
    ),
  );
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.request});
  final LeaveRequest request;
  @override
  Widget build(BuildContext context) {
    final format = DateFormat('d MMM yyyy');
    final statusColor = request.status == 'approved'
        ? AppColors.success
        : request.status == 'rejected'
        ? AppColors.error
        : AppColors.warning;
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.teal.withValues(alpha: .12),
          child: Icon(Icons.event_note, color: AppColors.teal),
        ),
        title: Text(
          '${request.type.name[0].toUpperCase()}${request.type.name.substring(1)} leave · ${request.numberOfDays} ${request.numberOfDays == 1 ? 'day' : 'days'}',
        ),
        subtitle: Text(
          '${format.format(request.startDate)} – ${format.format(request.endDate)}\n${request.reason}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
        trailing: Text(
          request.status.toUpperCase(),
          style: TextStyle(
            color: statusColor,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();
  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.warning.withValues(alpha: .15),
    child: const Padding(
      padding: EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(Icons.cloud_off),
          SizedBox(width: 8),
          Expanded(
            child: Text('Offline: showing your last saved leave information.'),
          ),
        ],
      ),
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 42),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () =>
                context.read<LeaveBloc>().add(const LeaveLoadRequested()),
            child: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}
