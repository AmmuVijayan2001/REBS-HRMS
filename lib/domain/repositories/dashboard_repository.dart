import '../entities/data_result.dart';
import '../entities/dashboard_data.dart';

abstract interface class DashboardRepository {
  Future<DataResult<DashboardData>> loadDashboard({bool forceRefresh = false});
}
