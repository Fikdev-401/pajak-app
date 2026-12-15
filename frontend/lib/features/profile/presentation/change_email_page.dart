import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_state.dart';

/// Halaman untuk PUT /api/users/email.
class ChangeEmailPage extends StatefulWidget {
  const ChangeEmailPage({super.key, required this.currentEmail});

  final String currentEmail;

  @override
  State<ChangeEmailPage> createState() => _ChangeEmailPageState();
}

class _ChangeEmailPageState extends State<ChangeEmailPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  final _passwordController = TextEditingController();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.currentEmail);
    context.read<ProfileBloc>().add(const ProfileMessageConsumed());
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<ProfileBloc>().add(
      ProfileEmailChangeRequested(
        newEmail: _emailController.text,
        currentPassword: _passwordController.text,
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
            title: 'Ganti Email',
            subtitle: 'Pembaruan Alamat Email Akun',
            icon: Icons.alternate_email_rounded,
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
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppTheme.skyTint,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: AppTheme.line),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.info_outline_rounded,
                                          size: 18,
                                          color: AppTheme.royalBlue,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Email dipakai untuk login dan menerima notifikasi.',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color: AppTheme.royalBlueDeep,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  TextFormField(
                                    controller: _emailController,
                                    enabled: !isSaving,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Email baru',
                                      prefixIcon: Icon(
                                        Icons.email_outlined,
                                        color: AppTheme.royalBlue,
                                      ),
                                    ),
                                    validator: (value) {
                                      final error = Validators.email(value);
                                      if (error != null) return error;
                                      if (value?.trim().toLowerCase() ==
                                          widget.currentEmail.toLowerCase()) {
                                        return 'Email baru sama dengan email saat ini.';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _passwordController,
                                    obscureText: _obscure,
                                    enabled: !isSaving,
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) => _submit(),
                                    decoration: InputDecoration(
                                      labelText: 'Password saat ini',
                                      helperText:
                                          'Kosongkan jika akun dibuat lewat Google.',
                                      prefixIcon: const Icon(
                                        Icons.lock_outline_rounded,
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
                              label: const Text('Simpan Email'),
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
