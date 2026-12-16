import 'package:equatable/equatable.dart';

import '../../../domain/entities/dashboard_data.dart';

sealed class DashboardState extends Equatable {
  const DashboardState();

  @override
  List<Object?> get props => [];
}

class DashboardInitial extends DashboardState {
  const DashboardInitial();
}

class DashboardLoading extends DashboardState {
  const DashboardLoading();
}

class DashboardLoaded extends DashboardState {
  const DashboardLoaded({required this.data, required this.isFromCache});

  final DashboardData data;
  final bool isFromCache;

  @override
  List<Object?> get props => [data, isFromCache];
}

class DashboardFailure extends DashboardState {
  const DashboardFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
