import 'package:equatable/equatable.dart';
import '../../../domain/entities/leave_request.dart';

sealed class LeaveEvent extends Equatable {
  const LeaveEvent();
  @override
  List<Object?> get props => [];
}

class LeaveLoadRequested extends LeaveEvent {
  const LeaveLoadRequested({this.forceRefresh = false});
  final bool forceRefresh;
  @override
  List<Object?> get props => [forceRefresh];
}

class LeaveSubmitRequested extends LeaveEvent {
  const LeaveSubmitRequested({
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.reason,
  });
  final LeaveType type;
  final DateTime startDate;
  final DateTime endDate;
  final String reason;
  @override
  List<Object?> get props => [type, startDate, endDate, reason];
}
