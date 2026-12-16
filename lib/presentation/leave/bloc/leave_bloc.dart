import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/company_clock.dart';
import '../../../domain/entities/data_result.dart';
import '../../../domain/entities/leave_balance.dart';
import '../../../domain/entities/leave_request.dart';
import '../../../domain/repositories/leave_repository.dart';
import '../../../domain/usecases/validate_leave_request.dart';
import 'leave_event.dart';
import 'leave_state.dart';

class LeaveBloc extends Bloc<LeaveEvent, LeaveState> {
  LeaveBloc(this._repository, {this._validator = const ValidateLeaveRequest()})
    : super(const LeaveState()) {
    on<LeaveLoadRequested>(_load);
    on<LeaveSubmitRequested>(_submit);
  }

  final LeaveRepository _repository;
  final ValidateLeaveRequest _validator;

  Future<void> _load(LeaveLoadRequested event, Emitter<LeaveState> emit) async {
    emit(state.copyWith(status: LeaveStatus.loading, clearMessage: true));
    try {
      final values = await Future.wait<Object>([
        _repository.getBalance(forceRefresh: event.forceRefresh),
        _repository.getRequests(forceRefresh: event.forceRefresh),
      ]);
      final balanceResult = values[0] as DataResult<LeaveBalance>;
      final requestResult = values[1] as DataResult<List<LeaveRequest>>;
      final balance = balanceResult.data;
      final requests = requestResult.data;
      final cached = balanceResult.isFromCache || requestResult.isFromCache;
      emit(
        state.copyWith(
          status: LeaveStatus.loaded,
          balance: balance,
          requests: requests,
          isFromCache: cached,
          clearMessage: true,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: LeaveStatus.failure,
          message:
              'Unable to load leave details. Check your connection and retry.',
        ),
      );
    }
  }

  Future<void> _submit(
    LeaveSubmitRequested event,
    Emitter<LeaveState> emit,
  ) async {
    final balance = state.balance;
    if (balance == null) {
      emit(state.copyWith(message: 'Load your leave balance before applying.'));
      return;
    }
    final input = LeaveRequestInput(
      type: event.type,
      startDate: event.startDate,
      endDate: event.endDate,
      reason: event.reason,
    );
    final error = _validator(
      input: input,
      balance: balance,
      existing: state.requests,
      today: CompanyClock.dateTimeAt(DateTime.now(), 'Asia/Kolkata'),
    );
    if (error != null) {
      emit(state.copyWith(status: LeaveStatus.loaded, message: error));
      return;
    }

    emit(state.copyWith(status: LeaveStatus.submitting, clearMessage: true));
    try {
      await _repository.submitRequest(
        type: event.type,
        startDate: event.startDate,
        endDate: event.endDate,
        reason: event.reason.trim(),
      );
      final refreshedBalance = await _repository.getBalance(forceRefresh: true);
      final refreshedRequests = await _repository.getRequests(
        forceRefresh: true,
      );
      emit(
        state.copyWith(
          status: LeaveStatus.loaded,
          balance: refreshedBalance.data,
          requests: refreshedRequests.data,
          isFromCache: false,
          successMessage: 'Leave request submitted successfully.',
        ),
      );
    } on DioException catch (error) {
      final body = error.response?.data;
      final detail = body is Map && body['error'] is Map
          ? (body['error'] as Map)['message'] as String?
          : null;
      emit(
        state.copyWith(
          status: LeaveStatus.loaded,
          message:
              detail ??
              'Could not submit. Connect to the internet and try again.',
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: LeaveStatus.loaded,
          message: 'Could not submit your leave request. Please try again.',
        ),
      );
    }
  }
}
