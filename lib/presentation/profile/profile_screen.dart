import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import '../../core/network/embedded_mock_api_server.dart';
import '../../domain/entities/employee.dart';
import '../../domain/repositories/employee_repository.dart';
import 'profile_cubit.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => ProfileCubit(context.read<EmployeeRepository>()),
    child: const _ProfileView(),
  );
}

class _ProfileView extends StatelessWidget {
  const _ProfileView();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My profile'),
      actions: [
        IconButton(
          tooltip: 'Refresh profile',
          onPressed: () => context.read<ProfileCubit>().load(refresh: true),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) {
        if (state.loading && state.employee == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.employee == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.person_off_outlined, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    state.error ?? 'No profile information is available.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () =>
                        context.read<ProfileCubit>().load(refresh: true),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }
        final employee = state.employee!;
        return RefreshIndicator(
          onRefresh: () => context.read<ProfileCubit>().load(refresh: true),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (state.fromCache) const _CachedBanner(),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 38,
                        backgroundColor: AppColors.navy,
                        child: Text(
                          _initials(employee),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        employee.fullName,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        employee.jobTitle,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 10),
                      Chip(
                        label: Text(employee.employeeCode),
                        avatar: const Icon(Icons.badge_outlined, size: 18),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _Section(
                title: 'Contact',
                children: [
                  _DetailRow(
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: employee.email,
                  ),
                  _DetailRow(
                    icon: Icons.phone_outlined,
                    label: 'Phone',
                    value: employee.phone,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _Section(
                title: 'Work information',
                children: [
                  _DetailRow(
                    icon: Icons.apartment_outlined,
                    label: 'Department',
                    value: employee.department,
                  ),
                  _DetailRow(
                    icon: Icons.supervisor_account_outlined,
                    label: 'Manager',
                    value: employee.manager,
                  ),
                  _DetailRow(
                    icon: Icons.location_on_outlined,
                    label: 'Office',
                    value: employee.office.name,
                  ),
                  _DetailRow(
                    icon: Icons.place_outlined,
                    label: 'Address',
                    value: employee.office.address,
                  ),
                  _DetailRow(
                    icon: Icons.my_location_outlined,
                    label: 'GPS test',
                    value:
                        '${employee.office.latitude.toStringAsFixed(5)}, '
                        '${employee.office.longitude.toStringAsFixed(5)} '
                        '(within ${employee.office.allowedRadiusMeters.round()} m)',
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _EmbeddedApiCard(server: context.read<EmbeddedMockApiServer>()),
              if (state.error != null) ...[
                const SizedBox(height: 12),
                Text(
                  state.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        );
      },
    ),
  );

  String _initials(Employee employee) =>
      '${employee.firstName.characters.first}${employee.lastName.characters.first}'
          .toUpperCase();
}

class _EmbeddedApiCard extends StatefulWidget {
  const _EmbeddedApiCard({required this.server});

  final EmbeddedMockApiServer server;

  @override
  State<_EmbeddedApiCard> createState() => _EmbeddedApiCardState();
}

class _EmbeddedApiCardState extends State<_EmbeddedApiCard> {
  @override
  Widget build(BuildContext context) => Card(
    child: SwitchListTile(
      secondary: const Icon(Icons.cloud_sync_outlined),
      title: const Text('Embedded demo API'),
      subtitle: Text(
        widget.server.isApiAvailable
            ? 'Online · turn off to demonstrate pending offline attendance.'
            : 'Offline · API requests fail; attendance stays saved on this device.',
      ),
      value: widget.server.isApiAvailable,
      onChanged: (available) {
        setState(() => widget.server.setApiAvailable(available));
      },
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.teal),
        const SizedBox(width: 12),
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ),
      ],
    ),
  );
}

class _CachedBanner extends StatelessWidget {
  const _CachedBanner();
  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.warning.withValues(alpha: .15),
    child: const Padding(
      padding: EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(Icons.cloud_off),
          SizedBox(width: 8),
          Expanded(child: Text('Offline: showing saved profile information.')),
        ],
      ),
    ),
  );
}
