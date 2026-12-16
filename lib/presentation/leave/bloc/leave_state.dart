import 'package:equatable/equatable.dart';
import '../../../domain/entities/leave_balance.dart';
import '../../../domain/entities/leave_request.dart';

enum LeaveStatus { initial, loading, loaded, submitting, failure }

class LeaveState extends Equatable {
  const LeaveState({
    this.status = LeaveStatus.initial,
    this.balance,
    this.requests = const [],
    this.isFromCache = false,
    this.message,
    this.successMessage,
  });

  final LeaveStatus status;
  final LeaveBalance? balance;
  final List<LeaveRequest> requests;
  final bool isFromCache;
  final String? message;
  final String? successMessage;

  LeaveState copyWith({
    LeaveStatus? status,
    LeaveBalance? balance,
    List<LeaveRequest>? requests,
    bool? isFromCache,
    String? message,
    String? successMessage,
    bool clearMessage = false,
  }) => LeaveState(
    status: status ?? this.status,
    balance: balance ?? this.balance,
    requests: requests ?? this.requests,
    isFromCache: isFromCache ?? this.isFromCache,
    message: clearMessage ? null : (message ?? this.message),
    successMessage: successMessage,
  );

  @override
  List<Object?> get props => [
    status,
    balance,
    requests,
    isFromCache,
    message,
    successMessage,
  ];
}
