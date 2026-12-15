import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/user_model.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_state.dart';

/// Halaman untuk PUT /api/users/profile (termasuk upload avatar).
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key, required this.user});

  final UserModel user;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late bool _notificationUpdates;
  late bool _notificationOrders;
  String? _avatarPath;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.name ?? '');
    _phoneController = TextEditingController(text: widget.user.phone ?? '');
    _notificationUpdates = widget.user.notificationUpdates;
    _notificationOrders = widget.user.notificationOrders;
    context.read<ProfileBloc>().add(const ProfileMessageConsumed());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() => _avatarPath = picked.path);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal memilih gambar: $error')));
    }
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<ProfileBloc>().add(
      ProfileUpdateRequested(
        name: _nameController.text,
        phone: _phoneController.text,
        notificationUpdates: _notificationUpdates,
        notificationOrders: _notificationOrders,
        avatarPath: _avatarPath,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          const KatongkonanPageHeader(
            title: 'Edit Profil',
            subtitle: 'Perbarui Data & Preferensi Akun',
            icon: Icons.edit_rounded,
            showBack: true,
          ),
          Expanded(
            child: BlocConsumer<ProfileBloc, ProfileState>(
              listenWhen: (previous, current) =>
                  previous.isSaving && !current.isSaving,
              listener: (context, state) {
                if (state.error != null) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(state.error!)));
                  context.read<ProfileBloc>().add(
                    const ProfileMessageConsumed(),
                  );
                  return;
                }
                // Pesan sukses ditampilkan oleh ProfilePage setelah halaman ditutup.
                Navigator.of(context).pop();
              },
              builder: (context, state) {
                final isSaving = state.isSaving;
                final avatarUser = _avatarPath == null
                    ? widget.user
                    : widget.user.copyWith(avatarUrl: null);

                return Form(
                  key: _formKey,
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                        sliver: SliverList.list(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 20,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.canvas,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: AppTheme.line),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.royalBlue.withValues(
                                      alpha: 0.06,
                                    ),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  Stack(
                                    alignment: Alignment.bottomRight,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(3),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: AppTheme.gold,
                                            width: 2.2,
                                          ),
                                        ),
                                        child: _avatarPath != null
                                            ? ClipOval(
                                                child: Image.file(
                                                  File(_avatarPath!),
                                                  width: 96,
                                                  height: 96,
                                                  fit: BoxFit.cover,
                                                ),
                                              )
                                            : UserAvatar(
                                                user: avatarUser,
                                                radius: 48,
                                              ),
                                      ),
                                      Material(
                                        color: AppTheme.royalBlue,
                                        shape: const CircleBorder(),
                                        elevation: 2,
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: isSaving ? null : _pickAvatar,
                                          child: const Padding(
                                            padding: EdgeInsets.all(9),
                                            child: Icon(
                                              Icons.camera_alt_outlined,
                                              size: 18,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Ketuk ikon kamera untuk mengganti foto (maks. 5MB).',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppTheme.canvas,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: AppTheme.line),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.royalBlue.withValues(
                                      alpha: 0.06,
                                    ),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'Identitas Pengguna',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: AppTheme.ink,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _nameController,
                                    enabled: !isSaving,
                                    textInputAction: TextInputAction.next,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    decoration: const InputDecoration(
                                      labelText: 'Nama lengkap',
                                      prefixIcon: Icon(
                                        Icons.person_outline_rounded,
                                        color: AppTheme.royalBlue,
                                      ),
                                    ),
                                    validator: (value) => Validators.required(
                                      value,
                                      label: 'Nama',
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _phoneController,
                                    enabled: !isSaving,
                                    keyboardType: TextInputType.phone,
                                    textInputAction: TextInputAction.done,
                                    decoration: const InputDecoration(
                                      labelText: 'Nomor telepon',
                                      prefixIcon: Icon(
                                        Icons.phone_outlined,
                                        color: AppTheme.royalBlue,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Container(
                              decoration: BoxDecoration(
                                color: AppTheme.canvas,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: AppTheme.line),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.royalBlue.withValues(
                                      alpha: 0.05,
                                    ),
                                    blurRadius: 14,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      14,
                                      16,
                                      4,
                                    ),
                                    child: Text(
                                      'Preferensi Notifikasi',
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            color: AppTheme.ink,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                  SwitchListTile(
                                    secondary: const Icon(
                                      Icons.campaign_outlined,
                                      color: AppTheme.royalBlue,
                                    ),
                                    title: const Text('Info & pembaruan'),
                                    subtitle: const Text(
                                      'Kirim kabar terbaru lewat notifikasi.',
                                    ),
                                    value: _notificationUpdates,
                                    onChanged: isSaving
                                        ? null
                                        : (value) => setState(
                                            () => _notificationUpdates = value,
                                          ),
                                  ),
                                  const Divider(
                                    height: 1,
                                    color: AppTheme.line,
                                  ),
                                  SwitchListTile(
                                    secondary: const Icon(
                                      Icons.receipt_long_outlined,
                                      color: AppTheme.royalBlue,
                                    ),
                                    title: const Text(
                                      'Notifikasi Transaksi Pajak',
                                    ),
                                    subtitle: const Text(
                                      'Kirim pembaruan status pembayaran pajak.',
                                    ),
                                    value: _notificationOrders,
                                    onChanged: isSaving
                                        ? null
                                        : (value) => setState(
                                            () => _notificationOrders = value,
                                          ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: isSaving ? null : _submit,
                              icon: isSaving
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save_rounded),
                              label: const Text('Simpan Perubahan'),
                            ),
                          ],
                        ),
                      ),
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: KatongkonanWaveFooter(),
                        ),
                      ),
                    ],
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
