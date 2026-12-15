import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/config/app_branding.dart';
import 'core/theme/app_theme.dart';
import 'data/models/user_model.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/bloc/auth_state.dart';
import 'features/auth/presentation/landing_page.dart';
import 'features/operasional/presentation/dashboard_page.dart';
import 'features/operasional/presentation/transaksi_list_page.dart';
import 'features/profile/bloc/profile_bloc.dart';
import 'features/profile/bloc/profile_state.dart';
import 'features/settings/presentation/settings_page.dart';
import 'shared/widgets/katongkonan_chrome.dart';
import 'shared/widgets/katongkonan_vectors.dart';

class PajakTorajaApp extends StatelessWidget {
  const PajakTorajaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppBranding.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const AuthGate(),
    );
  }
}

/// Menentukan layar awal berdasarkan status AuthBloc.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          previous.status != current.status &&
          (current.status == AuthStatus.unauthenticated ||
              current.status == AuthStatus.authenticated),
      listener: (context, state) {
        // Tutup halaman sekunder saat status autentikasi berubah.
        Navigator.of(context).popUntil((route) => route.isFirst);
      },
      child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          switch (state.status) {
            case AuthStatus.unknown:
            case AuthStatus.loading:
              return const _SplashScreen();
            case AuthStatus.authenticated:
              final user = state.user;
              if (user == null) return const _SplashScreen();
              return HomePage(user: user);
            case AuthStatus.unauthenticated:
              return const LandingPage();
          }
        },
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.user});

  final UserModel user;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    context.read<ProfileBloc>().add(const ProfileRequested());
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar'),
        content: const Text('Yakin ingin keluar dari akun ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    context.read<AuthBloc>().add(const AuthLogoutRequested());
  }

  @override
  Widget build(BuildContext context) {
    final currentTab = _index.clamp(0, 2);

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: IndexedStack(
        index: currentTab,
        children: const [
          DashboardPage(),
          TransaksiListPage(showBack: false),
          SettingsPage(showBack: false),
        ],
      ),
      bottomNavigationBar: KatongkonanBottomNav(
        currentIndex: currentTab,
        items: const [
          KatongkonanNavItem(
            label: 'Beranda',
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
          ),
          KatongkonanNavItem(label: 'Riwayat', icon: Icons.history_rounded),
          KatongkonanNavItem(
            label: 'Pengaturan',
            icon: Icons.settings_outlined,
            activeIcon: Icons.settings_rounded,
          ),
          KatongkonanNavItem(label: 'Keluar', icon: Icons.logout_rounded),
        ],
        onTap: (value) {
          if (value == 3) {
            _confirmLogout();
            return;
          }
          if (value != _index) {
            setState(() => _index = value);
          }
        },
      ),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppTheme.headerGradient),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SmartKatongkonanMark(size: 82),
                      const SizedBox(height: 18),
                      Text(
                        AppBranding.appName,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pemkab Tana Toraja',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFFD6E6FF),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.6,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppTheme.gold,
                          ),
                          backgroundColor: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              color: const Color(0xFF1E1E1E),
              padding: EdgeInsets.only(bottom: bottomInset),
              child: const PassuraBorderStrip(height: 18),
            ),
          ],
        ),
      ),
    );
  }
}
