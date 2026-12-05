import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

/// QR asli yang bisa dipindai, dirender langsung dengan CustomPainter.
///
/// [data] pendek (mis. kode struk) sehingga level koreksi M sudah cukup.
class QrCodeView extends StatelessWidget {
  const QrCodeView({
    super.key,
    required this.data,
    this.size = 200,
    this.foreground = Colors.black,
  });

  final String data;
  final double size;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _QrPainter(data: data, color: foreground),
        isComplex: true,
        willChange: false,
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter({required this.data, required this.color});

  final String data;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final image = QrImage(
      QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
    );
    final count = image.moduleCount;
    if (count == 0) return;

    final cell = size.width / count;
    final paint = Paint()..color = color;

    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        if (!image.isDark(row, col)) continue;
        canvas.drawRect(
          Rect.fromLTWH(col * cell, row * cell, cell + 0.5, cell + 0.5),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) =>
      oldDelegate.data != data || oldDelegate.color != color;
}
