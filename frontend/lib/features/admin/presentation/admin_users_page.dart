import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/user_model.dart';
import '../../../data/repositories/admin_repository.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../bloc/admin_bloc.dart';
import '../bloc/admin_state.dart';

/// Halaman ADMIN: GET /api/admin/users dan PUT /api/admin/users/:id/role.
class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key});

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
    bloc.add(
      AdminWilayahUpdateRequested(userId: user.id, kecamatan: result),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AdminBloc, AdminState>(
      listenWhen: (previous, current) =>
          previous.message != current.message || previous.error != current.error,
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
        if (state.status == AdminStatus.loading && state.users.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.status == AdminStatus.failure && state.users.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    state.error ?? 'Gagal memuat daftar pengguna.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => context
                        .read<AdminBloc>()
                        .add(const AdminUsersRequested()),
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async => context
              .read<AdminBloc>()
              .add(const AdminUsersRequested()),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: state.users.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '${state.users.length} pengguna terdaftar',
                    style: Theme.of(context).textTheme.titleSmall,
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
  late final TextEditingController _kecamatan =
      TextEditingController(text: widget.user.wilayah.join(', '));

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
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: UserAvatar(user: user),
        title: Text(
          user.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${user.email}\n${user.role} • ${user.status}'
          '${user.isOpd && user.wilayah.isNotEmpty ? ' • ${user.wilayah.join(', ')}' : ''}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
        trailing: isUpdating
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (user.isOpd)
                    IconButton(
                      tooltip: 'Atur wilayah',
                      onPressed: onWilayahTap,
                      icon: Icon(
                        Icons.map_outlined,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  PopupMenuButton<String>(
                    tooltip: 'Ubah peran',
                    initialValue: user.role,
                    onSelected: onRoleSelected,
                    icon: Icon(Icons.more_vert, color: scheme.onSurfaceVariant),
                    itemBuilder: (context) => AdminRepository.roles
                        .map(
                          (role) => PopupMenuItem<String>(
                            value: role,
                            child: Row(
                              children: [
                                if (role == user.role)
                                  const Icon(Icons.check, size: 18)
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
      ),
    );
  }
}
