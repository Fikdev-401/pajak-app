import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Strip ornamen geometris Pa'ssura' Toraja berulang (belah ketupat, silang, & chevron).
class PassuraBorderStrip extends StatelessWidget {
  const PassuraBorderStrip({super.key, this.height = 18, this.subtle = false});

  final double height;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(painter: _PassuraBorderStripPainter(subtle: subtle)),
    );
  }
}

class _PassuraBorderStripPainter extends CustomPainter {
  const _PassuraBorderStripPainter({required this.subtle});

  final bool subtle;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    final bgColor = subtle
        ? Colors.white.withValues(alpha: 0.08)
        : AppTheme.maroonToraja;
    final charcoal = subtle
        ? AppTheme.skyTint.withValues(alpha: 0.14)
        : const Color(0xFF1E1E1E);
    final gold = subtle ? AppTheme.gold.withValues(alpha: 0.28) : AppTheme.gold;
    final white = subtle ? Colors.white.withValues(alpha: 0.22) : Colors.white;

    final paint = Paint()..style = PaintingStyle.fill;

    // Latar utama strip Pa'ssura'.
    paint.color = bgColor;
    canvas.drawRect(Offset.zero & size, paint);

    final h = size.height;
    final trimH = (h * 0.11).clamp(1.2, 2.6);

    // Garis tepi emas atas dan bawah.
    paint.color = gold;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, trimH), paint);
    canvas.drawRect(Rect.fromLTWH(0, h - trimH, size.width, trimH), paint);

    final top = trimH;
    final bottom = h - trimH;
    final bandH = bottom - top;
    if (bandH <= 0) {
      canvas.restore();
      return;
    }

    final midY = h / 2;
    final tileW = math.max(bandH * 1.45, 16.0);
    final count = (size.width / tileW).ceil() + 1;

    final strokeGold = Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = (bandH * 0.11).clamp(1.0, 2.0)
      ..strokeJoin = StrokeJoin.miter;

    final strokeWhite = Paint()
      ..color = white
      ..style = PaintingStyle.stroke
      ..strokeWidth = (bandH * 0.08).clamp(0.8, 1.4);

    for (var i = 0; i < count; i++) {
      final x0 = i * tileW;
      final cx = x0 + tileW / 2;
      final x1 = x0 + tileW;

      // Segitiga sudut gelap membentuk ritme chevron Toraja.
      paint.color = charcoal;
      final triTopLeft = Path()
        ..moveTo(x0, top)
        ..lineTo(x0 + tileW * 0.24, top)
        ..lineTo(x0, midY)
        ..close();
      final triBottomLeft = Path()
        ..moveTo(x0, bottom)
        ..lineTo(x0 + tileW * 0.24, bottom)
        ..lineTo(x0, midY)
        ..close();
      final triTopRight = Path()
        ..moveTo(x1, top)
        ..lineTo(x1 - tileW * 0.24, top)
        ..lineTo(x1, midY)
        ..close();
      final triBottomRight = Path()
        ..moveTo(x1, bottom)
        ..lineTo(x1 - tileW * 0.24, bottom)
        ..lineTo(x1, midY)
        ..close();
      canvas.drawPath(triTopLeft, paint);
      canvas.drawPath(triBottomLeft, paint);
      canvas.drawPath(triTopRight, paint);
      canvas.drawPath(triBottomRight, paint);

      // Chevron emas pembatas antar modul.
      final leftChevron = Path()
        ..moveTo(x0 + tileW * 0.20, top)
        ..lineTo(x0 + tileW * 0.03, midY)
        ..lineTo(x0 + tileW * 0.20, bottom);
      final rightChevron = Path()
        ..moveTo(x1 - tileW * 0.20, top)
        ..lineTo(x1 - tileW * 0.03, midY)
        ..lineTo(x1 - tileW * 0.20, bottom);
      canvas.drawPath(leftChevron, strokeGold);
      canvas.drawPath(rightChevron, strokeGold);

      // Belah ketupat luar putih.
      final outerRx = tileW * 0.31;
      final outerRy = bandH * 0.43;
      paint.color = white;
      canvas.drawPath(_diamondPath(cx, midY, outerRx, outerRy), paint);

      // Belah ketupat dalam gelap.
      final innerRx = tileW * 0.20;
      final innerRy = bandH * 0.28;
      paint.color = charcoal;
      canvas.drawPath(_diamondPath(cx, midY, innerRx, innerRy), paint);

      // Inti silang emas + belah ketupat kecil di tengah.
      final crossRx = tileW * 0.11;
      final crossRy = bandH * 0.16;
      paint.color = gold;
      canvas.drawPath(_diamondPath(cx, midY, crossRx, crossRy), paint);

      canvas.drawLine(
        Offset(cx - outerRx * 0.45, midY),
        Offset(cx + outerRx * 0.45, midY),
        strokeWhite,
      );
      canvas.drawLine(
        Offset(cx, midY - outerRy * 0.45),
        Offset(cx, midY + outerRy * 0.45),
        strokeWhite,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PassuraBorderStripPainter oldDelegate) {
    return oldDelegate.subtle != subtle;
  }
}

/// Pemisah horizontal dengan klaster belah ketupat Pa'ssura' di tengah.
class PassuraDivider extends StatelessWidget {
  const PassuraDivider({super.key, this.height = 22});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(painter: const _PassuraDividerPainter()),
    );
  }
}

class _PassuraDividerPainter extends CustomPainter {
  const _PassuraDividerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final h = size.height;

    final maroonPaint = Paint()
      ..color = AppTheme.maroonToraja
      ..style = PaintingStyle.fill;
    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final goldPaint = Paint()
      ..color = AppTheme.gold
      ..style = PaintingStyle.fill;
    final linePaint = Paint()
      ..color = AppTheme.maroonToraja.withValues(alpha: 0.72)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    final clusterHalfW = h * 1.38;
    if (cx - clusterHalfW > 4) {
      canvas.drawLine(Offset(0, cy), Offset(cx - clusterHalfW, cy), linePaint);
      canvas.drawLine(
        Offset(cx + clusterHalfW, cy),
        Offset(size.width, cy),
        linePaint,
      );
    }

    // Belah ketupat utama di tengah.
    final mainR = h * 0.42;
    canvas.drawPath(_diamondPath(cx, cy, mainR * 1.15, mainR), maroonPaint);
    canvas.drawPath(
      _diamondPath(cx, cy, mainR * 0.68, mainR * 0.58),
      whitePaint,
    );
    canvas.drawPath(
      _diamondPath(cx, cy, mainR * 0.36, mainR * 0.30),
      maroonPaint,
    );
    canvas.drawCircle(Offset(cx, cy), (h * 0.06).clamp(1.0, 2.0), goldPaint);

    // Dua belah ketupat pengapit kiri & kanan.
    final sideOffset = h * 0.76;
    final sideR = h * 0.24;
    for (final sign in const [-1.0, 1.0]) {
      final sx = cx + sign * sideOffset;
      canvas.drawPath(_diamondPath(sx, cy, sideR * 1.1, sideR), maroonPaint);
      canvas.drawPath(
        _diamondPath(sx, cy, sideR * 0.44, sideR * 0.40),
        goldPaint,
      );

      // Titik chevron pengunci ke garis horizontal.
      final tipX = cx + sign * (h * 1.18);
      final tri = Path()
        ..moveTo(tipX, cy - sideR * 0.45)
        ..lineTo(tipX + sign * sideR * 0.65, cy)
        ..lineTo(tipX, cy + sideR * 0.45)
        ..close();
      canvas.drawPath(tri, maroonPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PassuraDividerPainter oldDelegate) => false;
}

/// Gelombang kurva S Royal Blue + pita Emas Toraja menuju warna latar bawah.
class BlueGoldWaveDivider extends StatelessWidget {
  const BlueGoldWaveDivider({
    super.key,
    this.height = 28,
    this.bottomColor = AppTheme.iceCanvas,
  });

  final double height;
  final Color bottomColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _BlueGoldWavePainter(bottomColor: bottomColor),
      ),
    );
  }
}

class _BlueGoldWavePainter extends CustomPainter {
  const _BlueGoldWavePainter({required this.bottomColor});

  final Color bottomColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    final ribbonH = (h * 0.22).clamp(3.2, 7.0);
    final yStart = h * 0.36;
    final yEnd = h * 0.46;
    final cp1x = w * 0.28;
    final cp1y = h * 0.94;
    final cp2x = w * 0.66;
    final cp2y = h * 0.02;

    // Lapisan bawah sesuai warna latar konten halaman.
    final bottomPath = Path()
      ..moveTo(0, yStart)
      ..cubicTo(cp1x, cp1y, cp2x, cp2y, w, yEnd)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      bottomPath,
      Paint()
        ..color = bottomColor
        ..style = PaintingStyle.fill,
    );

    // Pita aksen Emas Toraja di sepanjang batas kurva S.
    final ribbonPath = Path()
      ..moveTo(0, yStart - ribbonH * 0.85)
      ..cubicTo(
        cp1x,
        cp1y - ribbonH * 0.85,
        cp2x,
        cp2y - ribbonH * 0.85,
        w,
        yEnd - ribbonH * 0.85,
      )
      ..lineTo(w, yEnd + ribbonH * 0.2)
      ..cubicTo(
        cp2x,
        cp2y + ribbonH * 0.2,
        cp1x,
        cp1y + ribbonH * 0.2,
        0,
        yStart + ribbonH * 0.2,
      )
      ..close();

    final goldPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          AppTheme.goldDeep,
          AppTheme.gold,
          Color(0xFFFFD95E),
          AppTheme.gold,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(ribbonPath, goldPaint);

    // Garis tepi atas Royal Blue halus untuk ketegasan kontur atas pita.
    final upperRim = Path()
      ..moveTo(0, yStart - ribbonH * 0.9)
      ..cubicTo(
        cp1x,
        cp1y - ribbonH * 0.9,
        cp2x,
        cp2y - ribbonH * 0.9,
        w,
        yEnd - ribbonH * 0.9,
      );
    canvas.drawPath(
      upperRim,
      Paint()
        ..color = AppTheme.royalBlueMid.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BlueGoldWavePainter oldDelegate) {
    return oldDelegate.bottomColor != bottomColor;
  }
}

/// Bilah footer melengkung Royal Blue dengan ikon panah kanan putih di kartu menu.
class CardWaveFooter extends StatelessWidget {
  const CardWaveFooter({super.key, this.height = 30});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: const _CardWaveFooterPainter()),
          ),
          Padding(
            padding: EdgeInsets.only(top: height * 0.14),
            child: const Icon(
              Icons.chevron_right_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _CardWaveFooterPainter extends CustomPainter {
  const _CardWaveFooterPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final path = Path()
      ..moveTo(0, h * 0.28)
      ..quadraticBezierTo(w * 0.25, h * 0.02, w * 0.50, h * 0.18)
      ..quadraticBezierTo(w * 0.75, h * 0.34, w, h * 0.12)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = AppTheme.primaryButtonGradient.createShader(
        Offset.zero & size,
      );
    canvas.drawPath(path, fillPaint);

    // Garis aksen emas tipis di puncak gelombang kartu.
    final crest = Path()
      ..moveTo(0, h * 0.28)
      ..quadraticBezierTo(w * 0.25, h * 0.02, w * 0.50, h * 0.18)
      ..quadraticBezierTo(w * 0.75, h * 0.34, w, h * 0.12);

    canvas.drawPath(
      crest,
      Paint()
        ..color = AppTheme.gold.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _CardWaveFooterPainter oldDelegate) => false;
}

/// Ikon vektor siluet Kerbau Toraja bertanduk lebar.
class BuffaloIcon extends StatelessWidget {
  const BuffaloIcon({
    super.key,
    this.size = 28,
    this.color = AppTheme.royalBlue,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _BuffaloPainter(color: color)),
    );
  }
}

class _BuffaloPainter extends CustomPainter {
  const _BuffaloPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 28.0;
    if (scale <= 0) return;

    canvas.save();
    canvas.scale(scale);

    final path = Path()
      // Mulai dari punggung depan / punuk kerbau, bergerak ke kepala & tanduk.
      ..moveTo(15.2, 8.8)
      ..cubicTo(17.0, 8.2, 18.8, 8.8, 20.1, 9.6)
      // Tanduk kiri melengkung lebar ke atas.
      ..cubicTo(19.2, 8.0, 17.8, 6.2, 16.5, 4.3)
      ..cubicTo(17.9, 4.9, 19.8, 6.9, 21.1, 8.9)
      // Puncak kepala menuju tanduk kanan melengkung keluar.
      ..lineTo(22.1, 9.0)
      ..cubicTo(23.5, 7.0, 24.8, 5.2, 26.0, 4.4)
      ..cubicTo(25.4, 6.8, 24.3, 8.7, 23.0, 10.1)
      // Dahi, moncong lebar, dan rahang kerbau.
      ..cubicTo(24.3, 10.9, 25.4, 12.1, 26.0, 13.7)
      ..cubicTo(26.2, 14.5, 25.5, 15.3, 24.6, 15.4)
      ..cubicTo(23.4, 15.5, 21.9, 15.0, 20.8, 14.6)
      // Gelambir leher & kaki depan.
      ..cubicTo(20.6, 15.9, 20.4, 17.0, 20.2, 18.0)
      ..lineTo(20.6, 22.8)
      ..lineTo(18.7, 22.8)
      ..lineTo(18.1, 18.2)
      ..lineTo(17.3, 18.2)
      ..lineTo(17.1, 22.8)
      ..lineTo(15.3, 22.8)
      ..lineTo(15.4, 17.9)
      // Perut ke kaki belakang.
      ..cubicTo(13.6, 17.8, 11.8, 17.6, 10.3, 17.5)
      ..lineTo(10.0, 22.8)
      ..lineTo(8.3, 22.8)
      ..lineTo(8.2, 18.0)
      ..lineTo(7.4, 18.0)
      ..lineTo(6.9, 22.8)
      ..lineTo(5.1, 22.8)
      ..lineTo(5.2, 16.2)
      // Ekor menjuntai di belakang.
      ..cubicTo(4.7, 15.2, 4.4, 14.3, 4.1, 13.7)
      ..cubicTo(3.5, 15.1, 3.1, 16.9, 3.1, 18.6)
      ..lineTo(2.2, 18.3)
      ..cubicTo(2.2, 15.9, 2.8, 13.4, 4.1, 11.7)
      // Pinggul & punggung kembali ke punuk.
      ..cubicTo(5.1, 10.5, 6.7, 10.2, 8.6, 10.2)
      ..cubicTo(11.1, 10.2, 13.2, 9.4, 15.2, 8.8)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );

    // Telinga kecil di bawah pangkal tanduk untuk siluet yang lebih tegas.
    final earPath = Path()
      ..moveTo(19.6, 10.6)
      ..cubicTo(18.4, 10.6, 17.6, 11.3, 17.8, 12.1)
      ..cubicTo(18.7, 12.1, 19.6, 11.6, 20.1, 11.0)
      ..close();
    canvas.drawPath(
      earPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BuffaloPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// Ikon vektor siluet Babi Toraja.
class PigIcon extends StatelessWidget {
  const PigIcon({super.key, this.size = 28, this.color = AppTheme.royalBlue});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _PigPainter(color: color)),
    );
  }
}

class _PigPainter extends CustomPainter {
  const _PigPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 28.0;
    if (scale <= 0) return;

    canvas.save();
    canvas.scale(scale);

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final bodyPath = Path()
      // Punggung membulat menuju telinga runcing dan moncong datar.
      ..moveTo(6.0, 11.2)
      ..cubicTo(9.4, 9.3, 14.5, 9.2, 18.6, 10.4)
      ..lineTo(20.4, 7.4)
      ..lineTo(21.7, 10.5)
      ..cubicTo(22.9, 11.1, 24.1, 12.0, 25.4, 12.5)
      ..lineTo(25.6, 14.8)
      ..cubicTo(24.4, 15.2, 23.1, 15.5, 22.0, 15.8)
      ..cubicTo(21.3, 16.7, 20.3, 17.5, 19.6, 17.9)
      // Kaki depan 1 & 2.
      ..lineTo(19.6, 22.2)
      ..lineTo(17.9, 22.2)
      ..lineTo(17.6, 18.4)
      ..lineTo(16.7, 18.4)
      ..lineTo(16.4, 22.2)
      ..lineTo(14.8, 22.2)
      ..lineTo(14.7, 18.4)
      // Perut gemuk ke kaki belakang.
      ..cubicTo(13.2, 18.6, 11.6, 18.6, 10.4, 18.3)
      ..lineTo(10.1, 22.2)
      ..lineTo(8.5, 22.2)
      ..lineTo(8.4, 18.2)
      ..lineTo(7.5, 18.1)
      ..lineTo(7.0, 22.2)
      ..lineTo(5.4, 22.2)
      ..lineTo(5.4, 16.5)
      ..cubicTo(4.1, 14.8, 4.2, 12.2, 6.0, 11.2)
      ..close();

    canvas.drawPath(bodyPath, fillPaint);

    // Ekor melingkar khas babi di bagian belakang.
    final tailPath = Path()
      ..moveTo(4.7, 12.6)
      ..cubicTo(3.2, 12.4, 2.2, 11.2, 2.7, 10.1)
      ..cubicTo(3.1, 9.3, 4.1, 9.6, 3.9, 10.4)
      ..cubicTo(3.7, 11.0, 2.9, 11.2, 2.3, 10.9);
    canvas.drawPath(
      tailPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PigPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// Goresan tanda tangan digital kaligrafi untuk Bukti Pembayaran.
class DigitalSignatureStroke extends StatelessWidget {
  const DigitalSignatureStroke({
    super.key,
    this.width = 120,
    this.height = 42,
    this.color = AppTheme.royalBlue,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _DigitalSignaturePainter(color: color)),
    );
  }
}

class _DigitalSignaturePainter extends CustomPainter {
  const _DigitalSignaturePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 120.0;
    final sy = size.height / 42.0;
    if (sx <= 0 || sy <= 0) return;

    canvas.save();
    canvas.scale(sx, sy);

    final mainStroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final signature = Path()
      ..moveTo(14, 29)
      ..cubicTo(18, 17, 25, 5, 32, 7)
      ..cubicTo(38, 9, 25, 29, 20, 32)
      ..cubicTo(27, 28, 36, 17, 43, 17)
      ..cubicTo(48, 17, 40, 27, 46, 27)
      ..cubicTo(52, 27, 56, 15, 62, 16)
      ..cubicTo(66, 17, 60, 26, 66, 26)
      ..cubicTo(72, 26, 77, 14, 82, 16)
      ..cubicTo(86, 18, 82, 25, 88, 24)
      ..cubicTo(95, 22, 102, 14, 109, 12);
    canvas.drawPath(signature, mainStroke);

    final underlineStroke = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..strokeCap = StrokeCap.round;

    final swash = Path()
      ..moveTo(16, 35)
      ..cubicTo(42, 32, 74, 30, 101, 31);
    canvas.drawPath(swash, underlineStroke);

    canvas.drawCircle(
      const Offset(106, 28),
      1.3,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DigitalSignaturePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

Path _diamondPath(double cx, double cy, double rx, double ry) {
  return Path()
    ..moveTo(cx, cy - ry)
    ..lineTo(cx + rx, cy)
    ..lineTo(cx, cy + ry)
    ..lineTo(cx - rx, cy)
    ..close();
}
