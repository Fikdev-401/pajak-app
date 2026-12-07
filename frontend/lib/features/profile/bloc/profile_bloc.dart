import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../data/repositories/user_repository.dart';
import 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc({required UserRepository userRepository})
    : _userRepository = userRepository,
      super(const ProfileState()) {
    on<ProfileRequested>(_onRequested);
    on<ProfileUpdateRequested>(_onUpdateRequested);
    on<ProfileEmailChangeRequested>(_onEmailChangeRequested);
    on<ProfilePasswordChangeRequested>(_onPasswordChangeRequested);
    on<ProfileMessageConsumed>(_onMessageConsumed);
  }

  final UserRepository _userRepository;

  Future<void> _onRequested(
    ProfileRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.loading, clearError: true));
    try {
      final user = await _userRepository.getProfile();
      emit(ProfileState(status: ProfileStatus.ready, user: user));
    } on ApiException catch (error) {
      emit(
        state.copyWith(
          status: state.user == null
              ? ProfileStatus.failure
              : ProfileStatus.ready,
          error: error.message,
        ),
      );
    }
  }

  Future<void> _onUpdateRequested(
    ProfileUpdateRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(isSaving: true, clearMessage: true, clearError: true));
    try {
      final user = await _userRepository.updateProfile(
        name: event.name,
        phone: event.phone,
        notificationUpdates: event.notificationUpdates,
        notificationOrders: event.notificationOrders,
        avatarPath: event.avatarPath,
      );
      emit(
        ProfileState(
          status: ProfileStatus.ready,
          user: user,
          message: 'Profil berhasil diperbarui.',
        ),
      );
    } on ApiException catch (error) {
      emit(state.copyWith(isSaving: false, error: error.message));
    }
  }

  Future<void> _onEmailChangeRequested(
    ProfileEmailChangeRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(isSaving: true, clearMessage: true, clearError: true));
    try {
      final user = await _userRepository.changeEmail(
        newEmail: event.newEmail,
        currentPassword: event.currentPassword,
      );
      emit(
        ProfileState(
          status: ProfileStatus.ready,
          user: user,
          message: 'Email berhasil diperbarui.',
        ),
      );
    } on ApiException catch (error) {
      emit(state.copyWith(isSaving: false, error: error.message));
    }
  }

  Future<void> _onPasswordChangeRequested(
    ProfilePasswordChangeRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(isSaving: true, clearMessage: true, clearError: true));
    try {
      final message = await _userRepository.updatePassword(
        currentPassword: event.currentPassword,
        newPassword: event.newPassword,
      );
      emit(state.copyWith(isSaving: false, message: message));
    } on ApiException catch (error) {
      emit(state.copyWith(isSaving: false, error: error.message));
    }
  }

  void _onMessageConsumed(
    ProfileMessageConsumed event,
    Emitter<ProfileState> emit,
  ) {
    emit(state.copyWith(clearMessage: true, clearError: true));
  }
}
