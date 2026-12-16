import 'package:equatable/equatable.dart';

class LeaveTypeBalance extends Equatable {
  const LeaveTypeBalance({
    required this.total,
    required this.approved,
    required this.pending,
    required this.available,
  });

  final int total;
  final int approved;
  final int pending;
  final int available;

  @override
  List<Object?> get props => [total, approved, pending, available];
}

class LeaveBalance extends Equatable {
  const LeaveBalance({required this.casual, required this.sick});

  final LeaveTypeBalance casual;
  final LeaveTypeBalance sick;

  @override
  List<Object?> get props => [casual, sick];
}
