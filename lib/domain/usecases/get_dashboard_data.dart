import '../entities/data_result.dart';
import '../entities/dashboard_data.dart';
import '../repositories/dashboard_repository.dart';

class GetDashboardData {
  const GetDashboardData(this._repository);

  final DashboardRepository _repository;

  Future<DataResult<DashboardData>> call({bool forceRefresh = false}) =>
      _repository.loadDashboard(forceRefresh: forceRefresh);
}
