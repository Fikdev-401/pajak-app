import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/app_branding.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_state.dart';
import 'forgot_password_page.dart';
import 'register_page.dart';
import 'verify_email_page.dart';

/// Kerangka halaman autentikasi seragam dengan header Royal Blue, kartu form, dan footer gelombang.
class AuthFormScaffold extends StatelessWidget {
  const AuthFormScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
    this.belowCard,
    this.showPassuraStrip = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;
  final Widget? belowCard;
  final bool showPassuraStrip;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          KatongkonanPageHeader(
            title: title,
            subtitle: subtitle,
            icon: icon,
            showBack: true,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, viewportConstraints) {
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: viewportConstraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 440,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.fromLTRB(
                                        20,
                                        22,
                                        20,
                                        20,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.canvas,
                                        borderRadius: BorderRadius.circular(22),
                                        border: Border.all(
                                          color: AppTheme.line,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppTheme.royalBlue
                                                .withValues(alpha: 0.08),
                                            blurRadius: 22,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: child,
                                    ),
                                    if (belowCard != null) ...[
                                      const SizedBox(height: 14),
                                      belowCard!,
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (showPassuraStrip) ...[
                            MediaQuery.removePadding(
                              context: context,
                              removeBottom: true,
                              child: const KatongkonanWaveFooter(),
                            ),
                            Container(
                              color: const Color(0xFF1E1E1E),
                              padding: EdgeInsets.only(bottom: bottomInset),
                              child: const PassuraBorderStrip(height: 14),
                            ),
                          ] else
                            const KatongkonanWaveFooter(),
                        ],
                      ),
                    ),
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

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<AuthBloc>().add(
      AuthLoginRequested(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      ),
    );
  }

  void _showVerificationDialog(String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Email belum diverifikasi'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Nanti'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const VerifyEmailPage(),
                ),
              );
            },
            child: const Text('Verifikasi'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state.status == AuthStatus.authenticated) {
          Navigator.of(context).popUntil((route) => route.isFirst);
          return;
        }
        if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;

        final message = state.message;
        if (message == null) return;

        if (state.needsVerification) {
          _showVerificationDialog(message);
        } else {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
        }
        context.read<AuthBloc>().add(const AuthMessageCleared());
      },
      builder: (context, state) {
        final isSubmitting = state.isSubmitting;

        return AuthFormScaffold(
          title: 'Masuk Akun',
          subtitle: 'Petugas, OPD, Pimpinan & Pemilik Pesta',
          icon: Icons.login_rounded,
          showPassuraStrip: true,
          belowCard: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: TextButton.icon(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const VerifyEmailPage(),
                          ),
                        ),
                  icon: const Icon(Icons.mark_email_read_outlined, size: 18),
                  label: const Text('Verifikasi Email'),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${AppBranding.appName} • ${AppBranding.pemkabName}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppTheme.muted,
                ),
              ),
            ],
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Silakan Masuk',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Gunakan email dan password akun terdaftar Anda.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                const PassuraDivider(height: 18),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  enabled: !isSubmitting,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    hintText: 'nama@pajaktoraja.local',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                  validator: Validators.email,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  enabled: !isSubmitting,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: Validators.password,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: isSubmitting
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ForgotPasswordPage(),
                            ),
                          ),
                    child: const Text('Lupa password?'),
                  ),
                ),
                const SizedBox(height: 4),
                FilledButton.icon(
                  onPressed: isSubmitting ? null : _submit,
                  icon: isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.login_rounded, size: 20),
                  label: Text(isSubmitting ? 'Memproses...' : 'Masuk'),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text('atau', style: theme.textTheme.bodySmall),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: isSubmitting
                      ? null
                      : () => context.read<AuthBloc>().add(
                          const AuthGoogleRequested(),
                        ),
                  icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                  label: const Text('Masuk dengan Google'),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const RegisterPage(),
                          ),
                        ),
                  child: const Text('Belum punya akun? Daftar'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
