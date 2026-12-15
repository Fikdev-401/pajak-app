import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_branding.dart';
import '../../core/sync/sync_service.dart';
import '../../core/theme/app_theme.dart';
import 'katongkonan_vectors.dart';

/// Lambang resmi Pemerintah Kabupaten Tana Toraja dengan fallback perisai vektor.
class KatongkonanEmblem extends StatelessWidget {
  const KatongkonanEmblem({super.key, this.size = 44, this.circularBg = false});

  final double size;
  final bool circularBg;

  @override
  Widget build(BuildContext context) {
    final innerSize = circularBg ? size * 0.72 : size;

    final image = Image.asset(
      AppBranding.assetPemkabEmblem,
      width: innerSize,
      height: innerSize,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => _PemkabShieldFallback(size: innerSize),
    );

    if (!circularBg) {
      return SizedBox.square(
        dimension: size,
        child: Center(child: image),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppTheme.gold.withValues(alpha: 0.8),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlueDeep.withValues(alpha: 0.22),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(child: image),
    );
  }
}

class _PemkabShieldFallback extends StatelessWidget {
  const _PemkabShieldFallback({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: const _PemkabShieldPainter()),
    );
  }
}

class _PemkabShieldPainter extends CustomPainter {
  const _PemkabShieldPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final shield = Path()
      ..moveTo(w * 0.5, h * 0.06)
      ..lineTo(w * 0.88, h * 0.20)
      ..lineTo(w * 0.88, h * 0.54)
      ..quadraticBezierTo(w * 0.86, h * 0.82, w * 0.5, h * 0.95)
      ..quadraticBezierTo(w * 0.14, h * 0.82, w * 0.12, h * 0.54)
      ..lineTo(w * 0.12, h * 0.20)
      ..close();

    canvas.drawPath(
      shield,
      Paint()
        ..color = AppTheme.royalBlue
        ..style = PaintingStyle.fill,
    );

    canvas.drawPath(
      shield,
      Paint()
        ..color = AppTheme.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.06).clamp(1.2, 2.5),
    );

    // Atap Tongkonan emas bergaya minimalis di tengah perisai.
    final roof = Path()
      ..moveTo(w * 0.24, h * 0.42)
      ..quadraticBezierTo(w * 0.50, h * 0.58, w * 0.76, h * 0.42)
      ..lineTo(w * 0.68, h * 0.58)
      ..lineTo(w * 0.32, h * 0.58)
      ..close();
    canvas.drawPath(
      roof,
      Paint()
        ..color = AppTheme.gold
        ..style = PaintingStyle.fill,
    );

    // Pita marun dasar perisai.
    canvas.drawRect(
      Rect.fromLTWH(w * 0.34, h * 0.63, w * 0.32, h * 0.10),
      Paint()
        ..color = AppTheme.maroonToraja
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _PemkabShieldPainter oldDelegate) => false;
}

/// Mark logo aplikasi Smart Katongkonan dengan fallback lencana kerbau bergaya Royal Blue.
class SmartKatongkonanMark extends StatelessWidget {
  const SmartKatongkonanMark({super.key, this.size = 46});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Image.asset(
        AppBranding.assetLogoKatongkonan,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => _SmartKatongkonanFallback(size: size),
      ),
    );
  }
}

class _SmartKatongkonanFallback extends StatelessWidget {
  const _SmartKatongkonanFallback({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.28;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppTheme.headerGradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: AppTheme.gold.withValues(alpha: 0.85),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.24),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: size * 0.12,
            left: size * 0.22,
            right: size * 0.22,
            child: Container(
              height: (size * 0.07).clamp(2.0, 3.5),
              decoration: BoxDecoration(
                color: AppTheme.gold,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: size * 0.08),
            child: BuffaloIcon(size: size * 0.58, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// Lencana status sinkronisasi ringkas untuk header (tampil saat offline, sync, atau ada antrean).
class KatongkonanSyncBadge extends StatelessWidget {
  const KatongkonanSyncBadge({super.key});

  @override
  Widget build(BuildContext context) {
    SyncService? sync;
    try {
      sync = context.watch<SyncService>();
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }

    final pending = sync.pendingCount;
    final show = sync.syncing || !sync.online || pending > 0;
    if (!show) return const SizedBox.shrink();

    final Color bg;
    final Color fg;
    final Color border;
    final IconData icon;
    final String label;
    final String tooltip;

    if (sync.syncing) {
      bg = Colors.white.withValues(alpha: 0.18);
      fg = Colors.white;
      border = Colors.white.withValues(alpha: 0.28);
      icon = Icons.cloud_sync_rounded;
      label = pending > 0 ? 'Sync · $pending' : 'Sync';
      tooltip = 'Menyinkronkan data...';
    } else if (!sync.online) {
      bg = AppTheme.warningSoft.withValues(alpha: 0.94);
      fg = const Color(0xFF7A4400);
      border = AppTheme.gold.withValues(alpha: 0.8);
      icon = Icons.cloud_off_rounded;
      label = pending > 0 ? 'Offline · $pending' : 'Offline';
      tooltip = pending > 0
          ? 'Offline — $pending perubahan menunggu koneksi'
          : 'Offline — memakai data lokal';
    } else {
      bg = Colors.white.withValues(alpha: 0.16);
      fg = Colors.white;
      border = AppTheme.gold.withValues(alpha: 0.55);
      icon = Icons.cloud_upload_outlined;
      label = '$pending';
      tooltip = '$pending perubahan menunggu sinkronisasi';
    }

    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (sync.syncing)
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 1.8, color: fg),
              )
            else
              Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Header halaman khas Smart Katongkonan dengan gradasi Royal Blue, Tongkonan, dan gelombang Emas.
class KatongkonanPageHeader extends StatelessWidget {
  const KatongkonanPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.customIcon,
    this.trailing,
    this.showBack = false,
    this.onBack,
    this.actions,
    this.bottomWidget,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? customIcon;
  final Widget? trailing;
  final bool showBack;
  final VoidCallback? onBack;
  final List<Widget>? actions;
  final Widget? bottomWidget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasSubtitle = subtitle != null && subtitle!.trim().isNotEmpty;
    final hasLeadingIcon = customIcon != null || icon != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: AppTheme.headerGradient),
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment.topRight,
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 180,
                      height: 148,
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (bounds) => const LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            Color(0x52FFFFFF),
                            Color(0x28FFFFFF),
                            Colors.transparent,
                          ],
                          stops: [0.0, 0.52, 1.0],
                        ).createShader(bounds),
                        child: Image.asset(
                          AppBranding.assetHeroTongkonan,
                          fit: BoxFit.cover,
                          alignment: Alignment.topRight,
                          errorBuilder: (_, _, _) =>
                              const _TongkonanSilhouetteFallback(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
                      child: Row(
                        children: [
                          if (showBack) ...[
                            _HeaderBackButton(
                              onPressed:
                                  onBack ??
                                  () => Navigator.of(context).maybePop(),
                            ),
                            const SizedBox(width: 8),
                          ],
                          const KatongkonanEmblem(size: 36, circularBg: true),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppBranding.appName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    height: 1.15,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '${AppBranding.appSubtitle} • ${AppBranding.daerahName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: const Color(0xFFD6E6FF),
                                    fontWeight: FontWeight.w500,
                                    fontSize: 10.5,
                                    height: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          const KatongkonanSyncBadge(),
                          if (actions != null && actions!.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            IconTheme.merge(
                              data: const IconThemeData(color: Colors.white),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: actions!,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Stack(
                      children: [
                        const Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: BlueGoldWaveDivider(
                            height: 36,
                            bottomColor: AppTheme.iceCanvas,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  AppTheme.royalBlueDeep,
                                  Color(0xFF0A347C),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.22),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.royalBlueDeep.withValues(
                                    alpha: 0.28,
                                  ),
                                  blurRadius: 14,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                if (hasLeadingIcon) ...[
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: AppTheme.gold.withValues(
                                          alpha: 0.45,
                                        ),
                                      ),
                                    ),
                                    child: Center(
                                      child:
                                          customIcon ??
                                          Icon(
                                            icon,
                                            size: 20,
                                            color: AppTheme.gold,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15.5,
                                              height: 1.2,
                                            ),
                                      ),
                                      if (hasSubtitle) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          subtitle!,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: const Color(0xFFD5E5FF),
                                                fontSize: 11.5,
                                                height: 1.25,
                                              ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (trailing != null) ...[
                                  const SizedBox(width: 8),
                                  Flexible(
                                    flex: 0,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 148,
                                      ),
                                      child: trailing!,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (bottomWidget != null)
          Container(
            width: double.infinity,
            color: AppTheme.iceCanvas,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: bottomWidget,
          ),
      ],
    );
  }
}

class _HeaderBackButton extends StatelessWidget {
  const _HeaderBackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(11),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _TongkonanSilhouetteFallback extends StatelessWidget {
  const _TongkonanSilhouetteFallback();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: const _TongkonanSilhouettePainter());
  }
}

class _TongkonanSilhouettePainter extends CustomPainter {
  const _TongkonanSilhouettePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;

    // Siluet atap melengkung rumah adat Tongkonan di sisi kanan atas header.
    final roof = Path()
      ..moveTo(w * 0.24, h * 0.14)
      ..quadraticBezierTo(w * 0.56, h * 0.44, w * 0.92, h * 0.16)
      ..lineTo(w * 0.80, h * 0.52)
      ..lineTo(w * 0.36, h * 0.52)
      ..close();
    canvas.drawPath(roof, paint);

    // Badan dan tiang penyangga rumah adat.
    canvas.drawRect(
      Rect.fromLTWH(w * 0.42, h * 0.54, w * 0.32, h * 0.18),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.44, h * 0.72, w * 0.05, h * 0.22),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.67, h * 0.72, w * 0.05, h * 0.22),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _TongkonanSilhouettePainter oldDelegate) =>
      false;
}

/// Banner gelombang ganda Royal Blue di bagian bawah halaman dengan semboyan daerah.
class KatongkonanWaveFooter extends StatelessWidget {
  const KatongkonanWaveFooter({
    super.key,
    this.motto = AppBranding.footerMotto,
    this.extraContent,
  });

  final String motto;
  final Widget? extraContent;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (extraContent != null) ...[extraContent!, const SizedBox(height: 8)],
        SizedBox(
          width: double.infinity,
          child: CustomPaint(
            painter: const _WaveFooterPainter(),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 14),
                child: Text(
                  motto,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.25,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WaveFooterPainter extends CustomPainter {
  const _WaveFooterPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    // Gelombang belakang lembut (aksen biru muda + emas).
    final backWave = Path()
      ..moveTo(0, h * 0.34)
      ..cubicTo(w * 0.28, h * 0.04, w * 0.66, h * 0.44, w, h * 0.14)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      backWave,
      Paint()
        ..color = AppTheme.royalBlueMid.withValues(alpha: 0.25)
        ..style = PaintingStyle.fill,
    );

    // Gelombang utama biru Royal Blue tua.
    final frontWave = Path()
      ..moveTo(0, h * 0.24)
      ..cubicTo(w * 0.32, h * 0.46, w * 0.68, h * 0.06, w, h * 0.28)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      frontWave,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppTheme.royalBlue, AppTheme.royalBlueDeep],
        ).createShader(Offset.zero & size),
    );

    // Pita tipis Emas Toraja di punggung gelombang utama.
    final goldCrest = Path()
      ..moveTo(0, h * 0.24)
      ..cubicTo(w * 0.32, h * 0.46, w * 0.68, h * 0.06, w, h * 0.28);
    canvas.drawPath(
      goldCrest,
      Paint()
        ..color = AppTheme.gold.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _WaveFooterPainter oldDelegate) => false;
}

/// Kartu menu utama berujung footer gelombang Royal Blue dan ikon panah putih.
class KatongkonanMenuCard extends StatelessWidget {
  const KatongkonanMenuCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.iconWidget,
    required this.onTap,
    this.compact = false,
  });

  final String title;
  final String subtitle;
  final Widget iconWidget;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.canvas,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: AppTheme.skyTint,
          highlightColor: AppTheme.skyTint.withValues(alpha: 0.6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                fit: FlexFit.loose,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 12 : 16,
                    compact ? 14 : 18,
                    compact ? 12 : 16,
                    compact ? 10 : 12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: EdgeInsets.all(compact ? 10 : 12),
                        decoration: BoxDecoration(
                          color: AppTheme.skyTint,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppTheme.royalBlue.withValues(alpha: 0.08),
                          ),
                        ),
                        child: iconWidget,
                      ),
                      SizedBox(height: compact ? 8 : 12),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppTheme.ink,
                          fontWeight: FontWeight.w800,
                          fontSize: compact ? 13 : 14,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.muted,
                            fontSize: compact ? 11 : 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              CardWaveFooter(height: compact ? 24 : 30),
            ],
          ),
        ),
      ),
    );
  }
}

/// Item konfigurasi navigasi untuk [KatongkonanBottomNav].
class KatongkonanNavItem {
  const KatongkonanNavItem({
    required this.label,
    required this.icon,
    this.activeIcon,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData? activeIcon;
  final int badgeCount;
}

/// Navigasi bawah bergradasi Royal Blue dengan sekat vertikal tipis & strip Pa'ssura' halus.
class KatongkonanBottomNav extends StatelessWidget {
  const KatongkonanBottomNav({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
  });

  final int currentIndex;
  final List<KatongkonanNavItem> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final safeIndex = currentIndex.clamp(0, items.length - 1);

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppTheme.royalBlue, AppTheme.royalBlueDeep],
        ),
        border: Border(
          top: BorderSide(
            color: AppTheme.gold.withValues(alpha: 0.45),
            width: 1.2,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlueDeep.withValues(alpha: 0.24),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0)
                        Center(
                          child: Container(
                            width: 1,
                            height: 30,
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                      Expanded(
                        child: _BottomNavButton(
                          item: items[i],
                          selected: i == safeIndex,
                          onTap: () => onTap(i),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const PassuraBorderStrip(height: 10, subtle: true),
          ],
        ),
      ),
    );
  }
}

class _BottomNavButton extends StatelessWidget {
  const _BottomNavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final KatongkonanNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fgColor = selected
        ? Colors.white
        : Colors.white.withValues(alpha: 0.68);
    final iconData = selected ? (item.activeIcon ?? item.icon) : item.icon;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.white.withValues(alpha: 0.14),
        highlightColor: Colors.white.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(iconData, size: 22, color: fgColor),
                  if (item.badgeCount > 0)
                    Positioned(
                      right: -6,
                      top: -3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.gold,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          item.badgeCount > 99 ? '99+' : '${item.badgeCount}',
                          style: const TextStyle(
                            color: AppTheme.ink,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: fgColor,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                width: selected ? 26 : 0,
                height: 2.5,
                decoration: BoxDecoration(
                  color: selected ? AppTheme.gold : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
