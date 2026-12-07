import 'package:equatable/equatable.dart';

import '../../../data/models/user_model.dart';

enum AuthStatus { unknown, loading, authenticated, unauthenticated }

class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.message,
    this.needsVerification = false,
    this.isSubmitting = false,
  });

  final AuthStatus status;
  final UserModel? user;
  final String? message;
  final bool needsVerification;
  final bool isSubmitting;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? message,
    bool? needsVerification,
    bool? isSubmitting,
    bool clearMessage = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      message: clearMessage ? null : (message ?? this.message),
      needsVerification: needsVerification ?? this.needsVerification,
      isSubmitting: isSubmitting ?? this.isSubmitting,
    );
  }

  @override
  List<Object?> get props => [
    status,
    user,
    message,
    needsVerification,
    isSubmitting,
  ];
}

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class AuthStarted extends AuthEvent {
  const AuthStarted();
}

class AuthLoginRequested extends AuthEvent {
  const AuthLoginRequested({required this.email, required this.password});

  final String email;
  final String password;

  @override
  List<Object?> get props => [email, password];
}

class AuthRegisterRequested extends AuthEvent {
  const AuthRegisterRequested({
    required this.name,
    required this.email,
    required this.password,
  });

  final String name;
  final String email;
  final String password;

  @override
  List<Object?> get props => [name, email, password];
}

class AuthGoogleRequested extends AuthEvent {
  const AuthGoogleRequested();
}

class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

class AuthSessionExpired extends AuthEvent {
  const AuthSessionExpired();
}

class AuthUserUpdated extends AuthEvent {
  const AuthUserUpdated(this.user);

  final UserModel user;

  @override
  List<Object?> get props => [user];
}

class AuthMessageCleared extends AuthEvent {
  const AuthMessageCleared();
}
