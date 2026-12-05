import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app.dart';
import 'core/network/api_client.dart';
import 'core/storage/token_storage.dart';
import 'data/repositories/admin_repository.dart';
import 'data/repositories/operasional_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/user_repository.dart';
import 'features/admin/bloc/admin_bloc.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/bloc/auth_state.dart';
import 'features/auth/services/google_auth_service.dart';
import 'features/profile/bloc/profile_bloc.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStorage = TokenStorage();
  await tokenStorage.init();

  final apiClient = ApiClient(tokenStorage);
  final authRepository = AuthRepository(apiClient);
  final userRepository = UserRepository(apiClient);
  final adminRepository = AdminRepository(apiClient);
  final operasionalRepository = OperasionalRepository(apiClient);

  final authBloc = AuthBloc(
    authRepository: authRepository,
    userRepository: userRepository,
    tokenStorage: tokenStorage,
    googleAuthService: GoogleAuthService(),
  )..add(const AuthStarted());

  apiClient.onUnauthorized = () => authBloc.add(const AuthSessionExpired());

  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>.value(value: authRepository),
        RepositoryProvider<UserRepository>.value(value: userRepository),
        RepositoryProvider<AdminRepository>.value(value: adminRepository),
        RepositoryProvider<OperasionalRepository>.value(
          value: operasionalRepository,
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: authBloc),
          BlocProvider<ProfileBloc>(
            create: (_) => ProfileBloc(userRepository: userRepository),
          ),
          BlocProvider<AdminBloc>(
            create: (_) => AdminBloc(adminRepository: adminRepository),
          ),
        ],
        child: const PajakTorajaApp(),
      ),
    ),
  );
}
