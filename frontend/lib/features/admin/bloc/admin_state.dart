import 'package:equatable/equatable.dart';

import '../../../data/models/user_model.dart';

enum AdminStatus { initial, loading, ready, failure }

class AdminState extends Equatable {
  const AdminState({
    this.status = AdminStatus.initial,
    this.users = const [],
    this.error,
    this.message,
    this.updatingUserId,
  });

  final AdminStatus status;
  final List<UserModel> users;
  final String? error;
  final String? message;
  final int? updatingUserId;

  bool isUpdating(int userId) => updatingUserId == userId;

  AdminState copyWith({
    AdminStatus? status,
    List<UserModel>? users,
    String? error,
    String? message,
    int? updatingUserId,
    bool clearError = false,
    bool clearMessage = false,
    bool clearUpdatingUser = false,
  }) {
    return AdminState(
      status: status ?? this.status,
      users: users ?? this.users,
      error: clearError ? null : (error ?? this.error),
      message: clearMessage ? null : (message ?? this.message),
      updatingUserId: clearUpdatingUser
          ? null
          : (updatingUserId ?? this.updatingUserId),
    );
  }

  @override
  List<Object?> get props => [status, users, error, message, updatingUserId];
}

abstract class AdminEvent extends Equatable {
  const AdminEvent();

  @override
  List<Object?> get props => [];
}

class AdminUsersRequested extends AdminEvent {
  const AdminUsersRequested();
}

class AdminWilayahUpdateRequested extends AdminEvent {
  const AdminWilayahUpdateRequested({
    required this.userId,
    required this.kecamatan,
  });

  final int userId;
  final List<String> kecamatan;

  @override
  List<Object?> get props => [userId, kecamatan];
}

class AdminRoleUpdateRequested extends AdminEvent {
  const AdminRoleUpdateRequested({required this.userId, required this.role});

  final int userId;
  final String role;

  @override
  List<Object?> get props => [userId, role];
}

class AdminMessageConsumed extends AdminEvent {
  const AdminMessageConsumed();
}
