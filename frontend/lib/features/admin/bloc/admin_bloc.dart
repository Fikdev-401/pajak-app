import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../data/repositories/admin_repository.dart';
import 'admin_state.dart';

class AdminBloc extends Bloc<AdminEvent, AdminState> {
  AdminBloc({required AdminRepository adminRepository})
    : _adminRepository = adminRepository,
      super(const AdminState()) {
    on<AdminUsersRequested>(_onUsersRequested);
    on<AdminRoleUpdateRequested>(_onRoleUpdateRequested);
    on<AdminWilayahUpdateRequested>(_onWilayahUpdateRequested);
    on<AdminMessageConsumed>(_onMessageConsumed);
  }

  final AdminRepository _adminRepository;

  Future<void> _onUsersRequested(
    AdminUsersRequested event,
    Emitter<AdminState> emit,
  ) async {
    emit(state.copyWith(status: AdminStatus.loading, clearError: true));
    try {
      final users = await _adminRepository.getUsers();
      emit(AdminState(status: AdminStatus.ready, users: users));
    } on ApiException catch (error) {
      emit(state.copyWith(status: AdminStatus.failure, error: error.message));
    }
  }

  Future<void> _onRoleUpdateRequested(
    AdminRoleUpdateRequested event,
    Emitter<AdminState> emit,
  ) async {
    emit(
      state.copyWith(
        updatingUserId: event.userId,
        clearError: true,
        clearMessage: true,
      ),
    );

    try {
      final updated = await _adminRepository.updateRole(
        userId: event.userId,
        newRole: event.role,
      );
      final users = state.users
          .map((user) => user.id == updated.id ? updated : user)
          .toList();

      emit(
        AdminState(
          status: AdminStatus.ready,
          users: users,
          message:
              'Peran ${updated.displayName} diubah menjadi ${updated.role}.',
        ),
      );
    } on ApiException catch (error) {
      emit(state.copyWith(clearUpdatingUser: true, error: error.message));
    }
  }

  Future<void> _onWilayahUpdateRequested(
    AdminWilayahUpdateRequested event,
    Emitter<AdminState> emit,
  ) async {
    emit(
      state.copyWith(
        updatingUserId: event.userId,
        clearError: true,
        clearMessage: true,
      ),
    );

    try {
      final updated = await _adminRepository.updateWilayah(
        userId: event.userId,
        kecamatan: event.kecamatan,
      );
      final users = state.users
          .map((user) => user.id == updated.id ? updated : user)
          .toList();

      emit(
        AdminState(
          status: AdminStatus.ready,
          users: users,
          message: 'Wilayah ${updated.displayName} disimpan.',
        ),
      );
    } on ApiException catch (error) {
      emit(state.copyWith(clearUpdatingUser: true, error: error.message));
    }
  }

  void _onMessageConsumed(
    AdminMessageConsumed event,
    Emitter<AdminState> emit,
  ) {
    emit(state.copyWith(clearMessage: true, clearError: true));
  }
}
