import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/sync/sync_service.dart';
import 'core/theme/app_theme.dart';
import 'data/models/user_model.dart';
import 'features/admin/presentation/admin_users_page.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/bloc/auth_state.dart';
import 'features/auth/presentation/login_page.dart';
import 'features/operasional/presentation/dashboard_page.dart';
import 'features/operasional/presentation/pesta_list_page.dart';
import 'features/operasional/presentation/petua_list_page.dart';
import 'features/operasional/presentation/transaksi_list_page.dart';
import 'features/profile/bloc/profile_bloc.dart';
import 'features/profile/bloc/profile_state.dart';
import 'features/profile/presentation/profile_page.dart';

class PajakTorajaApp extends StatelessWidget {
  const PajakTorajaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pajak Toraja',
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
          previous.status != AuthStatus.unauthenticated &&
          current.status == AuthStatus.unauthenticated,
      listener: (context, state) {
        // Tutup halaman yang terbuka saat sesi berakhir.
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
              return const LoginPage();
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
    final user =
        context.select<AuthBloc, UserModel?>((bloc) => bloc.state.user) ??
        widget.user;
    final isAdmin = user.isAdmin;

    final pages = <Widget>[const DashboardPage()];
    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.space_dashboard_outlined),
        selectedIcon: Icon(Icons.space_dashboard),
        label: 'Beranda',
      ),
    ];

    if (user.isStaff) {
      pages.add(const TransaksiListPage());
      destinations.add(
        const NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long),
          label: 'Transaksi',
        ),
      );
    }

    pages.add(const PestaListPage());
    destinations.add(
      const NavigationDestination(
        icon: Icon(Icons.celebration_outlined),
        selectedIcon: Icon(Icons.celebration),
        label: 'Pesta',
      ),
    );

    pages.add(const PetuaListPage());
    destinations.add(
      const NavigationDestination(
        icon: Icon(Icons.favorite_border),
        selectedIcon: Icon(Icons.favorite),
        label: 'Petua\'',
      ),
    );

    pages.add(const ProfilePage());
    destinations.add(
      const NavigationDestination(
        icon: Icon(Icons.person_outline),
        selectedIcon: Icon(Icons.person),
        label: 'Profil',
      ),
    );

    if (isAdmin) {
      pages.add(const AdminUsersPage());
      destinations.add(
        const NavigationDestination(
          icon: Icon(Icons.manage_accounts_outlined),
          selectedIcon: Icon(Icons.manage_accounts),
          label: 'Pengguna',
        ),
      );
    }

    final index = _index.clamp(0, pages.length - 1);

    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFF97B22), Color(0xFFEA580C)],
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33EA580C),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pajak Toraja',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  destinations[index].label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          const _SyncIndicator(),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              onPressed: _confirmLogout,
              tooltip: 'Keluar',
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFFFFF3E9),
                foregroundColor: const Color(0xFFC24900),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.logout_rounded, size: 19),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: destinations.length > 1
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: NavigationBar(
                selectedIndex: index,
                onDestinationSelected: (value) =>
                    setState(() => _index = value),
                destinations: destinations,
              ),
            )
          : null,
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFF97B22), Color(0xFFEA580C)],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Pajak Toraja',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ],
        ),
      ),
    );
  }
}

/// Indikator kecil di AppBar: offline, sedang sync, atau ada antrean.
class _SyncIndicator extends StatelessWidget {
  const _SyncIndicator();

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncService>();
    final pending = sync.pendingCount;
    final show = sync.syncing || !sync.online || pending > 0;
    if (!show) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final IconData icon;
    final String message;
    if (sync.syncing) {
      icon = Icons.cloud_sync_outlined;
      message = 'Menyinkronkan data...';
    } else if (!sync.online) {
      icon = Icons.cloud_off_outlined;
      message = pending > 0
          ? 'Offline — $pending perubahan menunggu koneksi'
          : 'Offline — memakai data lokal';
    } else {
      icon = Icons.cloud_upload_outlined;
      message = '$pending perubahan menunggu sinkronisasi';
    }

    return Tooltip(
      message: message,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (sync.syncing)
              SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: scheme.primary,
                ),
              )
            else
              Icon(icon, size: 16, color: scheme.primary),
            if (pending > 0) ...[
              const SizedBox(width: 6),
              Text(
                '$pending',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
