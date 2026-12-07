import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../services/google_auth_service.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required AuthRepository authRepository,
    required UserRepository userRepository,
    required TokenStorage tokenStorage,
    required GoogleAuthService googleAuthService,
  }) : _authRepository = authRepository,
       _userRepository = userRepository,
       _tokenStorage = tokenStorage,
       _googleAuthService = googleAuthService,
       super(const AuthState()) {
    on<AuthStarted>(_onStarted);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<AuthGoogleRequested>(_onGoogleRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthSessionExpired>(_onSessionExpired);
    on<AuthUserUpdated>(_onUserUpdated);
    on<AuthMessageCleared>(_onMessageCleared);
  }

  final AuthRepository _authRepository;
  final UserRepository _userRepository;
  final TokenStorage _tokenStorage;
  final GoogleAuthService _googleAuthService;

  /// Pulihkan sesi dari token yang tersimpan, lalu validasi ke GET /users/profile.
  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) async {
    if (_tokenStorage.token == null) {
      emit(const AuthState(status: AuthStatus.unauthenticated));
      return;
    }

    final cachedUser = _tokenStorage.cachedUser;
    emit(AuthState(status: AuthStatus.loading, user: cachedUser));

    try {
      final user = await _userRepository.getProfile();
      await _tokenStorage.saveUser(user);
      emit(AuthState(status: AuthStatus.authenticated, user: user));
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _tokenStorage.clear();
        emit(
          const AuthState(
            status: AuthStatus.unauthenticated,
            message: 'Sesi berakhir, silakan login kembali.',
          ),
        );
        return;
      }

      // Gagal jaringan tapi sesi masih tersimpan: masuk dengan data cache.
      if (cachedUser != null) {
        emit(AuthState(status: AuthStatus.authenticated, user: cachedUser));
        return;
      }

      await _tokenStorage.clear();
      emit(
        AuthState(status: AuthStatus.unauthenticated, message: error.message),
      );
    }
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearMessage: true));

    try {
      final result = await _authRepository.login(
        email: event.email,
        password: event.password,
      );
      await _tokenStorage.saveSession(token: result.token, user: result.user);
      emit(AuthState(status: AuthStatus.authenticated, user: result.user));
    } on ApiException catch (error) {
      emit(
        AuthState(
          status: AuthStatus.unauthenticated,
          message: error.message,
          needsVerification: error.needsVerification,
        ),
      );
    }
  }

  Future<void> _onRegisterRequested(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearMessage: true));

    try {
      final result = await _authRepository.register(
        name: event.name,
        email: event.email,
        password: event.password,
      );
      await _tokenStorage.saveSession(token: result.token, user: result.user);
      emit(AuthState(status: AuthStatus.authenticated, user: result.user));
    } on ApiException catch (error) {
      emit(
        AuthState(status: AuthStatus.unauthenticated, message: error.message),
      );
    }
  }

  Future<void> _onGoogleRequested(
    AuthGoogleRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearMessage: true));

    try {
      final idToken = await _googleAuthService.getIdToken();
      final result = await _authRepository.loginWithGoogle(idToken);
      await _tokenStorage.saveSession(token: result.token, user: result.user);
      emit(AuthState(status: AuthStatus.authenticated, user: result.user));
    } on ApiException catch (error) {
      emit(
        AuthState(status: AuthStatus.unauthenticated, message: error.message),
      );
    }
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true));

    try {
      await _authRepository.logout();
    } on ApiException {
      // Token lokal tetap dihapus walaupun server tidak bisa dihubungi.
    }

    await _tokenStorage.clear();
    emit(
      const AuthState(
        status: AuthStatus.unauthenticated,
        message: 'Anda telah keluar.',
      ),
    );
  }

  Future<void> _onSessionExpired(
    AuthSessionExpired event,
    Emitter<AuthState> emit,
  ) async {
    await _tokenStorage.clear();
    emit(
      const AuthState(
        status: AuthStatus.unauthenticated,
        message: 'Sesi berakhir, silakan login kembali.',
      ),
    );
  }

  Future<void> _onUserUpdated(
    AuthUserUpdated event,
    Emitter<AuthState> emit,
  ) async {
    await _tokenStorage.saveUser(event.user);
    emit(state.copyWith(user: event.user));
  }

  void _onMessageCleared(AuthMessageCleared event, Emitter<AuthState> emit) {
    emit(state.copyWith(clearMessage: true, needsVerification: false));
  }
}
