import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/transaksi_model.dart';
import '../../../shared/widgets/qr_code_view.dart';
import '../../auth/bloc/auth_bloc.dart';
import 'pembayaran_qris_page.dart';
import 'verifikasi_page.dart';
import 'widgets.dart';

class StrukPage extends StatelessWidget {
  const StrukPage({super.key, required this.transaksi});

  final TransaksiModel transaksi;

  String get _teksStruk {
    final buffer = StringBuffer()
      ..writeln('STRUK PAJAK POTONG HEWAN')
      ..writeln('Lembaga LJI Toraja')
      ..writeln('--------------------------------')
      ..writeln('Kode: ${transaksi.kodeStruk}')
      ..writeln('Status: ${transaksi.status}')
      ..writeln('Pesta: ${transaksi.namaPesta ?? '-'}')
      ..writeln('Pemilik: ${transaksi.namaPemilik ?? '-'}')
      ..writeln('Jenis hewan: ${transaksi.jenisHewan}')
      ..writeln('Nominal: ${formatRupiah(transaksi.nominal)}')
      ..writeln('Metode: ${transaksi.metode}')
      ..writeln('Tanggal: ${formatTanggalJam(transaksi.createdAt)}')
      ..writeln('--------------------------------')
      ..writeln('Verifikasi: ${transaksi.kodeStruk}');
    return buffer.toString();
  }

  Future<void> _bagikan(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: _teksStruk));
    if (!context.mounted) return;
    showMessage(
      context,
      'Teks struk disalin. Tempel di WhatsApp atau aplikasi lain.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canPay = context.select<AuthBloc, bool>(
      (bloc) => bloc.state.user?.isStaff ?? false,
    );
    final perluBayar =
        canPay &&
        !transaksi.isLunas &&
        !transaksi.isVoid &&
        transaksi.metode != 'TUNAI';

    return Scaffold(
      appBar: AppBar(title: const Text('Struk')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (transaksi.isVoid)
            _Banner(
              color: theme.colorScheme.errorContainer,
              foreground: theme.colorScheme.onErrorContainer,
              icon: Icons.block_rounded,
              text: 'Transaksi dibatalkan. ${transaksi.voidReason ?? ''}',
            )
          else if (!transaksi.isLunas)
            _Banner(
              color: theme.colorScheme.tertiaryContainer,
              foreground: theme.colorScheme.onTertiaryContainer,
              icon: Icons.hourglass_bottom_rounded,
              text:
                  'Pembayaran belum lunas. Struk resmi diterbitkan setelah '
                  'pembayaran diverifikasi.',
            ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppTheme.line),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D3B2410),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  height: 6,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFF97B22), Color(0xFFEA580C)],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFFF97B22), Color(0xFFEA580C)],
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.receipt_long_rounded,
                              color: Colors.white,
                              size: 23,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'STRUK PAJAK POTONG HEWAN',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    letterSpacing: 0.8,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Lembaga LJI Toraja',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          StatusChip(status: transaksi.status),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const _DashedDivider(),
                      const SizedBox(height: 14),
                      _NotaRow(label: 'Kode struk', value: transaksi.kodeStruk),
                      _NotaRow(
                        label: 'Nama pesta',
                        value: transaksi.namaPesta ?? '-',
                      ),
                      _NotaRow(
                        label: 'Pemilik',
                        value: transaksi.namaPemilik ?? '-',
                      ),
                      _NotaRow(
                        label: 'Wilayah',
                        value: [transaksi.lembang, transaksi.kecamatan]
                            .whereType<String>()
                            .where((e) => e.isNotEmpty)
                            .join(', '),
                      ),
                      _NotaRow(
                        label: 'Jenis hewan',
                        value: transaksi.jenisHewan,
                      ),
                      _NotaRow(label: 'Metode', value: transaksi.metode),
                      _NotaRow(
                        label: 'Diterbitkan',
                        value: formatTanggalJam(transaksi.createdAt),
                      ),
                      if (transaksi.paidAt != null)
                        _NotaRow(
                          label: 'Dibayar',
                          value: formatTanggalJam(transaksi.paidAt),
                        ),
                      const SizedBox(height: 14),
                      const _DashedDivider(),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total pajak',
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  formatRupiah(transaksi.nominal),
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(
                                        color: AppTheme.orangeDeep,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.orangeSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              transaksi.jenisHewan,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppTheme.orangeDeep,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBF8F5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.line),
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppTheme.line),
                              ),
                              child: QrCodeView(
                                data: transaksi.kodeStruk,
                                size: 152,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Pindai QR untuk membaca kode verifikasi',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              transaksi.kodeStruk,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const _DashedDivider(),
                      const SizedBox(height: 12),
                      Text(
                        'Struk sah tanpa tanda tangan basah. '
                        'Cetak ulang diberi label SALINAN.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: transaksi.kodeStruk),
                          );
                          if (!context.mounted) return;
                          showMessage(context, 'Kode verifikasi disalin.');
                        },
                        icon: const Icon(Icons.copy_all_outlined, size: 16),
                        label: const Text('Salin kode verifikasi'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Cetak ke printer thermal belum tersedia pada perangkat ini. '
            'Gunakan tombol bagikan untuk mengirim teks struk.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(
              top: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (perluBayar) ...[
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => PembayaranQrisPage(transaksi: transaksi),
                    ),
                  ),
                  icon: const Icon(Icons.qr_code_2_rounded, size: 20),
                  label: const Text('Bayar dengan QRIS'),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              VerifikasiPage(initialKode: transaksi.kodeStruk),
                        ),
                      ),
                      icon: const Icon(Icons.verified_outlined, size: 19),
                      label: const Text('Verifikasi'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _bagikan(context),
                      icon: const Icon(Icons.share_outlined, size: 19),
                      label: const Text('Bagikan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotaRow extends StatelessWidget {
  const _NotaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(
        painter: _DashedLinePainter(
          Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  _DashedLinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dash = 5.0;
    const gap = 4.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + dash, 0), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.color,
    required this.foreground,
    required this.icon,
    required this.text,
  });

  final Color color;
  final Color foreground;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: foreground.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: foreground, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: foreground, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
