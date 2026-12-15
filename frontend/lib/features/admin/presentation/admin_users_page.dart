import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/admin_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../bloc/admin_bloc.dart';
import '../bloc/admin_state.dart';

/// Halaman ADMIN: GET /api/admin/users dan PUT /api/admin/users/:id/role.
class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key, this.showBack = false});

  final bool showBack;

  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> {
  @override
  void initState() {
    super.initState();
    final bloc = context.read<AdminBloc>();
    if (bloc.state.status == AdminStatus.initial || bloc.state.users.isEmpty) {
      bloc.add(const AdminUsersRequested());
    }
  }

  Future<void> _editWilayah(UserModel user) async {
    final bloc = context.read<AdminBloc>();
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => _EditWilayahDialog(user: user),
    );
    if (result == null) return;
    bloc.add(AdminWilayahUpdateRequested(userId: user.id, kecamatan: result));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          KatongkonanPageHeader(
            title: 'Kelola Pengguna',
            subtitle: 'Manajemen Peran & Wilayah OPD',
            icon: Icons.manage_accounts_rounded,
            showBack: widget.showBack,
          ),
          Expanded(
            child: BlocConsumer<AdminBloc, AdminState>(
              listenWhen: (previous, current) =>
                  previous.message != current.message ||
                  previous.error != current.error,
              listener: (context, state) {
                final text = state.error ?? state.message;
                if (text != null) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(text)));
                  context.read<AdminBloc>().add(const AdminMessageConsumed());
                }
              },
              builder: (context, state) {
                if (state.status == AdminStatus.loading &&
                    state.users.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (state.status == AdminStatus.failure &&
                    state.users.isEmpty) {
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
                            state.error ?? 'Gagal memuat daftar pengguna.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: AppTheme.muted),
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: () => context.read<AdminBloc>().add(
                              const AdminUsersRequested(),
                            ),
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => context.read<AdminBloc>().add(
                    const AdminUsersRequested(),
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    itemCount: state.users.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Daftar akun terhubung',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: AppTheme.muted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                              _UserCountPill(count: state.users.length),
                            ],
                          ),
                        );
                      }

                      final user = state.users[index - 1];
                      return _UserTile(
                        user: user,
                        isUpdating: state.isUpdating(user.id),
                        onRoleSelected: (role) => context.read<AdminBloc>().add(
                          AdminRoleUpdateRequested(userId: user.id, role: role),
                        ),
                        onWilayahTap: () => _editWilayah(user),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _UserCountPill extends StatelessWidget {
  const _UserCountPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.royalBlue,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.group_rounded, size: 14, color: AppTheme.gold),
          const SizedBox(width: 5),
          Text(
            '$count pengguna terdaftar',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog wilayah memiliki controller sendiri agar tidak di-dispose ketika
/// TextField masih dipakai pada animasi penutupan dialog.
class _EditWilayahDialog extends StatefulWidget {
  const _EditWilayahDialog({required this.user});

  final UserModel user;

  @override
  State<_EditWilayahDialog> createState() => _EditWilayahDialogState();
}

class _EditWilayahDialogState extends State<_EditWilayahDialog> {
  late final TextEditingController _kecamatan = TextEditingController(
    text: widget.user.wilayah.join(', '),
  );

  @override
  void dispose() {
    _kecamatan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Wilayah ${widget.user.displayName}'),
      content: TextField(
        controller: _kecamatan,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Kecamatan',
          helperText: 'Pisahkan beberapa kecamatan dengan koma.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            _kecamatan.text
                .split(',')
                .map((item) => item.trim())
                .where((item) => item.isNotEmpty)
                .toList(),
          ),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({
    required this.user,
    required this.isUpdating,
    required this.onRoleSelected,
    required this.onWilayahTap,
  });

  final UserModel user;
  final bool isUpdating;
  final ValueChanged<String> onRoleSelected;
  final VoidCallback onWilayahTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roleStyle = _roleStyle(user.role);
    final isActive = user.status.toUpperCase() == 'ACTIVE';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.canvas,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: user.isAdmin
                    ? AppTheme.gold
                    : AppTheme.royalBlue.withValues(alpha: 0.25),
                width: 1.6,
              ),
            ),
            child: UserAvatar(user: user, radius: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppTheme.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _PillBadge(
                      label: user.role,
                      background: roleStyle.background,
                      foreground: roleStyle.foreground,
                      borderColor: roleStyle.borderColor,
                    ),
                    _PillBadge(
                      label: user.status,
                      background: isActive
                          ? AppTheme.successSoft
                          : AppTheme.dangerSoft,
                      foreground: isActive ? AppTheme.success : AppTheme.danger,
                    ),
                    if (user.isOpd)
                      for (final kecamatan in user.wilayah)
                        _PillBadge(
                          icon: Icons.place_outlined,
                          label: kecamatan,
                          background: AppTheme.skyTint,
                          foreground: AppTheme.royalBlueDeep,
                          borderColor: AppTheme.line,
                        ),
                    if (user.isOpd && user.wilayah.isEmpty)
                      const _PillBadge(
                        icon: Icons.map_outlined,
                        label: 'Belum ada wilayah',
                        background: AppTheme.warningSoft,
                        foreground: AppTheme.warning,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (isUpdating)
            const Padding(
              padding: EdgeInsets.all(8),
              child: SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            )
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (user.isOpd)
                  IconButton(
                    tooltip: 'Atur wilayah',
                    onPressed: onWilayahTap,
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.skyTint,
                      foregroundColor: AppTheme.royalBlue,
                    ),
                    icon: const Icon(Icons.map_outlined, size: 19),
                  ),
                PopupMenuButton<String>(
                  tooltip: 'Ubah peran',
                  initialValue: user.role,
                  onSelected: onRoleSelected,
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: AppTheme.royalBlue,
                  ),
                  itemBuilder: (context) => AdminRepository.roles
                      .map(
                        (role) => PopupMenuItem<String>(
                          value: role,
                          child: Row(
                            children: [
                              if (role == user.role)
                                const Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: AppTheme.royalBlue,
                                )
                              else
                                const SizedBox(width: 18),
                              const SizedBox(width: 8),
                              Text(role),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

({Color background, Color foreground, Color? borderColor}) _roleStyle(
  String role,
) {
  switch (role.toUpperCase()) {
    case 'SUPER_ADMIN':
    case 'ADMIN':
      return (
        background: AppTheme.royalBlue,
        foreground: Colors.white,
        borderColor: AppTheme.gold.withValues(alpha: 0.7),
      );
    case 'PEMUNGUT':
      return (
        background: AppTheme.skyTint,
        foreground: AppTheme.royalBlueDeep,
        borderColor: AppTheme.royalBlue.withValues(alpha: 0.25),
      );
    case 'OPD':
      return (
        background: AppTheme.warningSoft,
        foreground: AppTheme.warning,
        borderColor: AppTheme.gold.withValues(alpha: 0.6),
      );
    case 'PIMPINAN':
      return (
        background: AppTheme.gold.withValues(alpha: 0.22),
        foreground: const Color(0xFF6B4C00),
        borderColor: AppTheme.goldDeep.withValues(alpha: 0.35),
      );
    default:
      return (
        background: AppTheme.iceCanvas,
        foreground: AppTheme.muted,
        borderColor: AppTheme.line,
      );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
    this.borderColor,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: borderColor == null ? null : Border.all(color: borderColor!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}
