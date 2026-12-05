import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/user_model.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_state.dart';
import 'change_email_page.dart';
import 'change_password_page.dart';
import 'edit_profile_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProfileBloc, ProfileState>(
      listenWhen: (previous, current) =>
          previous.user != current.user || previous.message != current.message,
      listener: (context, state) {
        final user = state.user;
        if (user != null) {
          // Sinkronkan data terbaru ke AuthBloc (dipakai AppBar & navigasi admin).
          context.read<AuthBloc>().add(AuthUserUpdated(user));
        }

        final message = state.message;
        if (message != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
          context.read<ProfileBloc>().add(const ProfileMessageConsumed());
        }
      },
      child: BlocBuilder<ProfileBloc, ProfileState>(
        builder: (context, state) {
          final user =
              state.user ??
              context.select<AuthBloc, UserModel?>((bloc) => bloc.state.user);

          if (user == null) {
            if (state.status == ProfileStatus.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            return _ErrorView(
              message: state.error ?? 'Data profil belum tersedia.',
              onRetry: () =>
                  context.read<ProfileBloc>().add(const ProfileRequested()),
            );
          }

          final isSaving = state.isSaving;

          return RefreshIndicator(
            onRefresh: () async =>
                context.read<ProfileBloc>().add(const ProfileRequested()),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _ProfileHeader(user: user),
                const SizedBox(height: 16),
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
                    _InfoRow(
                      icon: Icons.verified_user_outlined,
                      label: 'Status',
                      value: user.status,
                    ),
                    _InfoRow(
                      icon: Icons.mark_email_read_outlined,
                      label: 'Verifikasi email',
                      value: user.isVerified ? 'Terverifikasi' : 'Belum',
                    ),
                    _InfoRow(
                      icon: Icons.calendar_today_outlined,
                      label: 'Terdaftar',
                      value: _formatDate(user.createdAt),
                    ),
                    if (user.totalSpent != null)
                      _InfoRow(
                        icon: Icons.payments_outlined,
                        label: 'Total pengeluaran',
                        value: _formatCurrency(user.totalSpent!),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _SectionCard(
                  title: 'Notifikasi',
                  children: [
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      secondary: const Icon(Icons.campaign_outlined),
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
                    Divider(height: 1, color: Theme.of(context).dividerColor),
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      secondary: const Icon(Icons.receipt_long_outlined),
                      title: const Text('Status pesanan'),
                      subtitle: const Text('Kirim notifikasi terkait pesanan.'),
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
                const SizedBox(height: 20),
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
                            builder: (_) =>
                                ChangeEmailPage(currentEmail: user.email),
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
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF3E9), Color(0xFFFFFAF6)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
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
                  border: Border.all(color: scheme.primary, width: 2),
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
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Badge(
                label: user.role,
                background: scheme.primary,
                foreground: Colors.white,
              ),
              _Badge(
                label: user.isVerified ? 'Terverifikasi' : 'Belum verifikasi',
                background: user.isVerified
                    ? scheme.primaryContainer
                    : scheme.errorContainer,
                foreground: user.isVerified
                    ? scheme.onPrimaryContainer
                    : scheme.onErrorContainer,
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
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
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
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
          fontWeight: FontWeight.w600,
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
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime? date) {
  if (date == null) return '-';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final local = date.toLocal();
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}

String _formatCurrency(double value) {
  final digits = value.round().abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return 'Rp ${buffer.toString()}';
}
