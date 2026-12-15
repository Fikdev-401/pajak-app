import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/user_model.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_state.dart';
import 'change_email_page.dart';
import 'change_password_page.dart';
import 'edit_profile_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, this.showBack = false});

  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          KatongkonanPageHeader(
            title: 'Profil Akun',
            subtitle: 'Informasi Pengguna & Keamanan',
            icon: Icons.person_rounded,
            showBack: showBack,
          ),
          Expanded(
            child: BlocListener<ProfileBloc, ProfileState>(
              listenWhen: (previous, current) =>
                  previous.user != current.user ||
                  previous.message != current.message,
              listener: (context, state) {
                final user = state.user;
                if (user != null) {
                  // Sinkronkan data terbaru ke AuthBloc (dipakai header & navigasi admin).
                  context.read<AuthBloc>().add(AuthUserUpdated(user));
                }

                final message = state.message;
                if (message != null) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(message)));
                  context.read<ProfileBloc>().add(
                    const ProfileMessageConsumed(),
                  );
                }
              },
              child: BlocBuilder<ProfileBloc, ProfileState>(
                builder: (context, state) {
                  final user =
                      state.user ??
                      context.select<AuthBloc, UserModel?>(
                        (bloc) => bloc.state.user,
                      );

                  if (user == null) {
                    if (state.status == ProfileStatus.loading) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return _ErrorView(
                      message: state.error ?? 'Data profil belum tersedia.',
                      onRetry: () => context.read<ProfileBloc>().add(
                        const ProfileRequested(),
                      ),
                    );
                  }

                  final isSaving = state.isSaving;

                  return RefreshIndicator(
                    onRefresh: () async => context.read<ProfileBloc>().add(
                      const ProfileRequested(),
                    ),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      children: [
                        _ProfileHeader(user: user),
                        const SizedBox(height: 14),
                        _SectionCard(
                          title: 'Informasi Akun',
                          children: [
                            _InfoRow(
                              icon: Icons.email_outlined,
                              label: 'Email',
                              value: user.email,
                            ),
                            _InfoRow(
                              icon: Icons.phone_outlined,
                              label: 'Telepon',
                              value: (user.phone?.trim().isNotEmpty ?? false)
                                  ? user.phone!
                                  : '-',
                            ),
                            _InfoRow(
                              icon: Icons.badge_outlined,
                              label: 'Peran',
                              value: user.role,
                            ),
                            if (user.isOpd && user.wilayah.isNotEmpty)
                              _InfoRow(
                                icon: Icons.map_outlined,
                                label: 'Wilayah Tugas',
                                value: user.wilayah.join(', '),
                              ),
                            _InfoRow(
                              icon: Icons.verified_user_outlined,
                              label: 'Status',
                              value: user.status,
                            ),
                            _InfoRow(
                              icon: Icons.mark_email_read_outlined,
                              label: 'Verifikasi email',
                              value: user.isVerified
                                  ? 'Terverifikasi'
                                  : 'Belum',
                            ),
                            _InfoRow(
                              icon: Icons.calendar_today_outlined,
                              label: 'Terdaftar',
                              value: formatTanggal(user.createdAt),
                            ),
                            if (user.totalSpent != null)
                              _InfoRow(
                                icon: Icons.payments_outlined,
                                label: 'Total Kontribusi Pajak',
                                value: formatRupiah(user.totalSpent!),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _SectionCard(
                          title: 'Notifikasi',
                          children: [
                            SwitchListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              secondary: const Icon(
                                Icons.campaign_outlined,
                                color: AppTheme.royalBlue,
                              ),
                              title: const Text('Info & pembaruan'),
                              subtitle: const Text(
                                'Kirim kabar terbaru lewat notifikasi.',
                              ),
                              value: user.notificationUpdates,
                              onChanged: isSaving
                                  ? null
                                  : (value) => _toggleNotification(
                                      context,
                                      user,
                                      updates: value,
                                      orders: user.notificationOrders,
                                    ),
                            ),
                            const Divider(height: 1, color: AppTheme.line),
                            SwitchListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              secondary: const Icon(
                                Icons.receipt_long_outlined,
                                color: AppTheme.royalBlue,
                              ),
                              title: const Text('Notifikasi Transaksi Pajak'),
                              subtitle: const Text(
                                'Kirim pembaruan status pembayaran pajak.',
                              ),
                              value: user.notificationOrders,
                              onChanged: isSaving
                                  ? null
                                  : (value) => _toggleNotification(
                                      context,
                                      user,
                                      updates: user.notificationUpdates,
                                      orders: value,
                                    ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: isSaving
                              ? null
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => EditProfilePage(user: user),
                                  ),
                                ),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit Profil'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: isSaving
                              ? null
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ChangeEmailPage(
                                      currentEmail: user.email,
                                    ),
                                  ),
                                ),
                          icon: const Icon(Icons.alternate_email),
                          label: const Text('Ganti Email'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: isSaving
                              ? null
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const ChangePasswordPage(),
                                  ),
                                ),
                          icon: const Icon(Icons.lock_reset_outlined),
                          label: const Text('Ubah Password'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _toggleNotification(
    BuildContext context,
    UserModel user, {
    required bool updates,
    required bool orders,
  }) {
    context.read<ProfileBloc>().add(
      ProfileUpdateRequested(
        name: (user.name?.trim().isNotEmpty ?? false)
            ? user.name!
            : user.displayName,
        phone: user.phone,
        notificationUpdates: updates,
        notificationOrders: orders,
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppTheme.headerGradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.gold.withValues(alpha: 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlueDeep.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.14),
                  border: Border.all(color: AppTheme.gold, width: 2.2),
                ),
                child: UserAvatar(user: user, radius: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFFD6E6FF),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Badge(
                label: user.role,
                background: AppTheme.gold,
                foreground: AppTheme.ink,
              ),
              _Badge(
                label: user.isVerified ? 'Terverifikasi' : 'Belum verifikasi',
                background: user.isVerified
                    ? AppTheme.successSoft
                    : AppTheme.dangerSoft,
                foreground: user.isVerified
                    ? AppTheme.success
                    : AppTheme.danger,
              ),
              if (user.isOpd && user.wilayah.isNotEmpty)
                _Badge(
                  label: 'Wilayah: ${user.wilayah.join(', ')}',
                  background: Colors.white.withValues(alpha: 0.16),
                  foreground: Colors.white,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: AppTheme.canvas,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3.5,
                height: 16,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppTheme.royalBlue, AppTheme.gold],
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppTheme.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: AppTheme.royalBlue),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppTheme.muted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppTheme.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppTheme.dangerSoft,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppTheme.danger.withValues(alpha: 0.2),
                ),
              ),
              child: const Icon(
                Icons.cloud_off_outlined,
                size: 30,
                color: AppTheme.danger,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppTheme.muted),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}
