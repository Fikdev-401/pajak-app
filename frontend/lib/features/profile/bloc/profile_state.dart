import 'package:equatable/equatable.dart';

import '../../../data/models/user_model.dart';

enum ProfileStatus { initial, loading, ready, failure }

class ProfileState extends Equatable {
  const ProfileState({
    this.status = ProfileStatus.initial,
    this.user,
    this.message,
    this.error,
    this.isSaving = false,
  });

  final ProfileStatus status;
  final UserModel? user;
  final String? message;
  final String? error;
  final bool isSaving;

  bool get isBusy => status == ProfileStatus.loading || isSaving;

  ProfileState copyWith({
    ProfileStatus? status,
    UserModel? user,
    String? message,
    String? error,
    bool? isSaving,
    bool clearMessage = false,
    bool clearError = false,
  }) {
    return ProfileState(
      status: status ?? this.status,
      user: user ?? this.user,
      message: clearMessage ? null : (message ?? this.message),
      error: clearError ? null : (error ?? this.error),
      isSaving: isSaving ?? this.isSaving,
    );
  }

  @override
  List<Object?> get props => [status, user, message, error, isSaving];
}

abstract class ProfileEvent extends Equatable {
  const ProfileEvent();

  @override
  List<Object?> get props => [];
}

class ProfileRequested extends ProfileEvent {
  const ProfileRequested();
}

class ProfileUpdateRequested extends ProfileEvent {
  const ProfileUpdateRequested({
    required this.name,
    this.phone,
    required this.notificationUpdates,
    required this.notificationOrders,
    this.avatarPath,
  });

  final String name;
  final String? phone;
  final bool notificationUpdates;
  final bool notificationOrders;
  final String? avatarPath;

  @override
  List<Object?> get props => [
        name,
        phone,
        notificationUpdates,
        notificationOrders,
        avatarPath,
      ];
}

class ProfileEmailChangeRequested extends ProfileEvent {
  const ProfileEmailChangeRequested({
    required this.newEmail,
    required this.currentPassword,
  });

  final String newEmail;
  final String currentPassword;

  @override
  List<Object?> get props => [newEmail, currentPassword];
}

class ProfilePasswordChangeRequested extends ProfileEvent {
  const ProfilePasswordChangeRequested({
    required this.currentPassword,
    required this.newPassword,
  });

  final String currentPassword;
  final String newPassword;

  @override
  List<Object?> get props => [currentPassword, newPassword];
}

class ProfileMessageConsumed extends ProfileEvent {
  const ProfileMessageConsumed();
}
