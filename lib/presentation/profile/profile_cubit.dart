import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/data_result.dart';
import '../../domain/entities/employee.dart';
import '../../domain/repositories/employee_repository.dart';

class ProfileState {
  const ProfileState({
    this.loading = true,
    this.employee,
    this.fromCache = false,
    this.error,
  });
  final bool loading;
  final Employee? employee;
  final bool fromCache;
  final String? error;
}

class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit(this._repository) : super(const ProfileState()) {
    load();
  }
  final EmployeeRepository _repository;

  Future<void> load({bool refresh = false}) async {
    emit(
      ProfileState(
        loading: true,
        employee: state.employee,
        fromCache: state.fromCache,
      ),
    );
    try {
      final DataResult<Employee> result = await _repository.getEmployee(
        forceRefresh: refresh,
      );
      emit(ProfileState(employee: result.data, fromCache: result.isFromCache));
    } catch (_) {
      emit(
        ProfileState(
          employee: state.employee,
          fromCache: state.fromCache,
          error:
              'Unable to load employee details. Check your connection and retry.',
        ),
      );
    }
  }
}
