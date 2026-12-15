import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/network/api_client.dart';
import 'core/storage/app_settings_storage.dart';
import 'core/storage/token_storage.dart';
import 'core/sync/sync_service.dart';
import 'data/local/app_database.dart';
import 'data/repositories/admin_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/operasional_repository.dart';
import 'data/repositories/user_repository.dart';
import 'features/admin/bloc/admin_bloc.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/bloc/auth_state.dart';
import 'features/auth/services/google_auth_service.dart';
import 'features/profile/bloc/profile_bloc.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Muat konfigurasi dari frontend/.env (base URL, Google client ID, dll).
  // Jika file belum ada, AppConfig memakai default per platform.
  try {
    await dotenv.load(isOptional: true);
  } catch (_) {
    // Abaikan: .env opsional.
  }

  final db = AppDatabase.instance;
  await db.init();

  final tokenStorage = TokenStorage();
  await tokenStorage.init();

  final settingsStorage = AppSettingsStorage();
  await settingsStorage.init();

  // Pulihkan pengguna terakhir agar profil & data cache langsung tersedia.
  final cachedUser = tokenStorage.cachedUser;
  if (cachedUser != null) {
    db.currentUserId = cachedUser.id;
    await db.upsertUserFromJson(cachedUser.toJson());
  }

  final apiClient = ApiClient(tokenStorage);
  final syncService = SyncService(
    api: apiClient,
    db: db,
    tokenStorage: tokenStorage,
  );

  final authRepository = AuthRepository(apiClient, db);
  final userRepository = UserRepository(apiClient, db);
  final adminRepository = AdminRepository(apiClient, db);
  final operasionalRepository = OperasionalRepository(
    apiClient,
    db,
    syncService,
  );

  final authBloc = AuthBloc(
    authRepository: authRepository,
    userRepository: userRepository,
    tokenStorage: tokenStorage,
    googleAuthService: GoogleAuthService(),
  );

  apiClient.onUnauthorized = () => authBloc.add(const AuthSessionExpired());
  syncService.onUnauthorized = () => authBloc.add(const AuthSessionExpired());

  // Setelah login berhasil, langsung dorong outbox & tarik data server.
  authBloc.stream.listen((state) {
    if (state.status != AuthStatus.authenticated) return;
    final user = state.user;
    if (user != null) db.currentUserId = user.id;
    unawaited(syncService.sync());
  });

  await syncService.start();
  authBloc.add(const AuthStarted());

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SyncService>.value(value: syncService),
        ChangeNotifierProvider<AppSettingsStorage>.value(
          value: settingsStorage,
        ),
      ],
      child: MultiRepositoryProvider(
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
    ),
  );
}
