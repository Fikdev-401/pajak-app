import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_state.dart';

/// Halaman untuk PUT /api/users/password.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    context.read<ProfileBloc>().add(const ProfileMessageConsumed());
  }

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<ProfileBloc>().add(
      ProfilePasswordChangeRequested(
        currentPassword: _currentController.text,
        newPassword: _newController.text,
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
            title: 'Ubah Password',
            subtitle: 'Keamanan Kata Sandi Akun',
            icon: Icons.lock_reset_rounded,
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
                Navigator.of(context).pop();
              },
              builder: (context, state) {
                final isSaving = state.isSaving;

                return Form(
                  key: _formKey,
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                        sliver: SliverList.list(
                          children: [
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
                                  Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: AppTheme.skyTint,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: AppTheme.royalBlue
                                                .withValues(alpha: 0.14),
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.shield_outlined,
                                          size: 20,
                                          color: AppTheme.royalBlue,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Pembaruan Password',
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                    color: AppTheme.ink,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                            Text(
                                              'Gunakan minimal 6 karakter yang kuat',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color: AppTheme.muted,
                                                    fontSize: 11.5,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  const Divider(
                                    height: 1,
                                    color: AppTheme.line,
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _currentController,
                                    obscureText: _obscure,
                                    enabled: !isSaving,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Password saat ini',
                                      helperText:
                                          'Kosongkan jika akun dibuat lewat Google.',
                                      prefixIcon: Icon(
                                        Icons.lock_outline_rounded,
                                        color: AppTheme.royalBlue,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _newController,
                                    obscureText: _obscure,
                                    enabled: !isSaving,
                                    textInputAction: TextInputAction.next,
                                    decoration: InputDecoration(
                                      labelText: 'Password baru',
                                      helperText: 'Minimal 6 karakter',
                                      prefixIcon: const Icon(
                                        Icons.lock_reset_outlined,
                                        color: AppTheme.royalBlue,
                                      ),
                                      suffixIcon: IconButton(
                                        onPressed: () => setState(
                                          () => _obscure = !_obscure,
                                        ),
                                        icon: Icon(
                                          _obscure
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                        ),
                                      ),
                                    ),
                                    validator: Validators.password,
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _confirmController,
                                    obscureText: _obscure,
                                    enabled: !isSaving,
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) => _submit(),
                                    decoration: const InputDecoration(
                                      labelText: 'Ulangi password baru',
                                      prefixIcon: Icon(
                                        Icons.lock_outline_rounded,
                                        color: AppTheme.royalBlue,
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value != _newController.text) {
                                        return 'Konfirmasi password tidak sama.';
                                      }
                                      return Validators.password(value);
                                    },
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
                              label: const Text('Simpan Password'),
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
