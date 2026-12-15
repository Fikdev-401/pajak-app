import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/app_branding.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
import '../../operasional/presentation/verifikasi_page.dart';
import '../../settings/presentation/about_page.dart';
import '../../settings/presentation/settings_page.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_state.dart';
import 'login_page.dart';

/// Halaman sambutan publik Smart Katongkonan saat pengguna belum login.
class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    AuthBloc? authBloc;
    try {
      authBloc = context.read<AuthBloc>();
    } on ProviderNotFoundException {
      authBloc = null;
    }

    final content = Scaffold(
      backgroundColor: AppTheme.canvas,
      body: LayoutBuilder(
        builder: (context, viewportConstraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: viewportConstraints.maxHeight,
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _LandingHero(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: const _LandingBody(),
                        ),
                      ),
                    ),
                    const Spacer(),
                    const _LandingMountainFooter(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (authBloc == null) return content;

    return BlocListener<AuthBloc, AuthState>(
      bloc: authBloc,
      listenWhen: (previous, current) =>
          previous.message != current.message && current.message != null,
      listener: (context, state) {
        if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
        final message = state.message;
        if (message == null) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
        context.read<AuthBloc>().add(const AuthMessageCleared());
      },
      child: content,
    );
  }
}

class _LandingHero extends StatelessWidget {
  const _LandingHero();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(gradient: AppTheme.headerGradient),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              AppBranding.assetHeroTongkonan,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (_, _, _) => const DecoratedBox(
                decoration: BoxDecoration(gradient: AppTheme.headerGradient),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppTheme.royalBlueDeep.withValues(alpha: 0.78),
                    AppTheme.royalBlue.withValues(alpha: 0.48),
                    AppTheme.royalBlueDeep.withValues(alpha: 0.66),
                  ],
                  stops: const [0.0, 0.52, 1.0],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 52),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const KatongkonanEmblem(size: 46, circularBg: true),
                          const SizedBox(width: 12),
                          Container(
                            width: 1.5,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppTheme.gold.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Pemerintah\nKabupaten\nTana Toraja',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                letterSpacing: 0.2,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.white, width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.royalBlueDeep.withValues(
                                alpha: 0.28,
                              ),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SmartKatongkonanMark(size: 76),
                            const SizedBox(width: 14),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Smart',
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            color: AppTheme.royalBlue,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 20,
                                            height: 1.05,
                                            letterSpacing: -0.3,
                                          ),
                                    ),
                                    Text(
                                      'Katongkonan',
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(
                                            color: AppTheme.maroonToraja,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 23,
                                            height: 1.12,
                                            letterSpacing: -0.5,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Color(0xFFFFD84D),
                              AppTheme.gold,
                              Color(0xFFE7B214),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.8),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.royalBlueDeep.withValues(
                                alpha: 0.25,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          AppBranding.tagline,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppTheme.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                            letterSpacing: 0.15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: BlueGoldWaveDivider(
              height: 36,
              bottomColor: AppTheme.canvas,
            ),
          ),
        ],
      ),
    );
  }
}

class _LandingBody extends StatelessWidget {
  const _LandingBody();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Aplikasi ${AppBranding.appName}',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            color: AppTheme.ink,
            fontWeight: FontWeight.w800,
            fontStyle: FontStyle.italic,
            fontSize: 21,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Solusi digital untuk membantu pemungutan Pajak Potong Hewan di Kabupaten Tana Toraja',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppTheme.muted,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        const PassuraDivider(height: 22),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.skyTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppTheme.royalBlue.withValues(alpha: 0.28),
              width: 1.2,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(
                  color: AppTheme.royalBlue,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Text(
                  'i',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontStyle: FontStyle.italic,
                    fontSize: 16,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pastikan Anda Siap!',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppTheme.royalBlueDeep,
                        fontWeight: FontWeight.w800,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Periksa koneksi internet dan pastikan data Anda sudah benar sebelum login.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.ink.withValues(alpha: 0.85),
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _GradientPillButton(
          label: 'Login',
          icon: Icons.login_rounded,
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const LoginPage())),
        ),
        const SizedBox(height: 10),
        _OutlinedPillButton(
          label: 'Pengaturan',
          icon: Icons.settings_rounded,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const SettingsPage(showBack: true),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _OutlinedPillButton(
          label: 'Tentang Aplikasi',
          icon: Icons.info_outline_rounded,
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const AboutPage())),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const VerifikasiPage()),
            ),
            icon: const Icon(Icons.verified_outlined, size: 18),
            label: const Text('Verifikasi Struk Publik'),
          ),
        ),
      ],
    );
  }
}

class _GradientPillButton extends StatelessWidget {
  const _GradientPillButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        gradient: AppTheme.primaryButtonGradient,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          splashColor: Colors.white.withValues(alpha: 0.16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OutlinedPillButton extends StatelessWidget {
  const _OutlinedPillButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppTheme.royalBlue.withValues(alpha: 0.28),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          splashColor: AppTheme.skyTint,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: AppTheme.royalBlue, size: 20),
              const SizedBox(width: 10),
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppTheme.royalBlue,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LandingMountainFooter extends StatelessWidget {
  const _LandingMountainFooter();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: double.infinity,
          child: CustomPaint(
            painter: const _MountainWaveFooterPainter(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Dikembangkan oleh :',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0xFFD6E6FF),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppBranding.pemkabName,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.15,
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
    );
  }
}

class _MountainWaveFooterPainter extends CustomPainter {
  const _MountainWaveFooterPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    // Siluet pegunungan Toraja lembut di belakang gelombang utama.
    final ridgePath = Path()
      ..moveTo(0, h * 0.34)
      ..quadraticBezierTo(w * 0.18, h * 0.04, w * 0.36, h * 0.24)
      ..quadraticBezierTo(w * 0.56, h * 0.02, w * 0.78, h * 0.22)
      ..quadraticBezierTo(w * 0.90, h * 0.10, w, h * 0.24)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      ridgePath,
      Paint()
        ..color = AppTheme.royalBlueMid.withValues(alpha: 0.26)
        ..style = PaintingStyle.fill,
    );

    final mainWave = Path()
      ..moveTo(0, h * 0.26)
      ..cubicTo(w * 0.28, h * 0.44, w * 0.66, h * 0.08, w, h * 0.28)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      mainWave,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppTheme.royalBlue, AppTheme.royalBlueDeep],
        ).createShader(Offset.zero & size),
    );

    final goldRim = Path()
      ..moveTo(0, h * 0.26)
      ..cubicTo(w * 0.28, h * 0.44, w * 0.66, h * 0.08, w, h * 0.28);
    canvas.drawPath(
      goldRim,
      Paint()
        ..color = AppTheme.gold.withValues(alpha: 0.88)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _MountainWaveFooterPainter oldDelegate) => false;
}
