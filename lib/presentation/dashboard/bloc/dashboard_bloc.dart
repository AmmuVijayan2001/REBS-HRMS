import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/usecases/get_dashboard_data.dart';
import 'dashboard_event.dart';
import 'dashboard_state.dart';

class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  DashboardBloc(this._getDashboardData) : super(const DashboardInitial()) {
    on<DashboardLoadRequested>(_onLoadRequested);
  }

  final GetDashboardData _getDashboardData;

  Future<void> _onLoadRequested(
    DashboardLoadRequested event,
    Emitter<DashboardState> emit,
  ) async {
    if (state is DashboardLoading) return;
    emit(const DashboardLoading());
    try {
      final result = await _getDashboardData(forceRefresh: event.forceRefresh);
      emit(DashboardLoaded(data: result.data, isFromCache: result.isFromCache));
    } on DioException catch (error) {
      final response = error.response?.data;
      final apiMessage = response is Map && response['error'] is Map
          ? (response['error'] as Map)['message']
          : null;
      emit(
        DashboardFailure(
          apiMessage is String
              ? apiMessage
              : 'Unable to load your dashboard. Check your connection and try again.',
        ),
      );
    } catch (_) {
      emit(
        const DashboardFailure(
          'We could not read your dashboard data. Please try again.',
        ),
      );
    }
  }
}
