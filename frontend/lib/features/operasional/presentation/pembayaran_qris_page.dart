import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/pembayaran_model.dart';
import '../../../data/models/transaksi_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
import '../../../shared/widgets/qr_code_view.dart';
import 'struk_page.dart';
import 'widgets.dart';

/// Menampilkan QRIS dinamis QRISGate untuk satu transaksi pajak dan
/// memantau status pembayaran sampai lunas/kedaluwarsa.
class PembayaranQrisPage extends StatefulWidget {
  const PembayaranQrisPage({super.key, required this.transaksi});

  final TransaksiModel transaksi;

  @override
  State<PembayaranQrisPage> createState() => _PembayaranQrisPageState();
}

class _PembayaranQrisPageState extends State<PembayaranQrisPage> {
  static const _pollSetiapDetik = 5;

  bool _loaded = false;
  bool _loading = true;
  bool _creating = false;
  String? _error;
  PembayaranModel? _pembayaran;
  Timer? _timer;
  int _detik = 0;

  /// QRISGate membedakan QRIS dan transfer bank; metode lain memakai ANY.
  String get _paymentMethod =>
      widget.transaksi.metode == 'QRIS' ? 'QRIS' : 'ANY';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _buatSesi();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _buatSesi() async {
    setState(() {
      _loading = true;
      _error = null;
      _creating = true;
      _pembayaran = null;
    });
    try {
      final pembayaran = await context
          .read<OperasionalRepository>()
          .createPembayaranTransaksi(
            widget.transaksi.id,
            paymentMethod: _paymentMethod,
          );
      if (!mounted) return;
      setState(() {
        _pembayaran = pembayaran;
        _loading = false;
        _creating = false;
        _detik = 0;
      });
      _mulaiPolling();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException
            ? error.message
            : 'Gagal membuat sesi pembayaran QRIS.';
        _loading = false;
        _creating = false;
      });
    }
  }

  void _mulaiPolling() {
    _timer?.cancel();
    if (_pembayaran == null || !_pembayaran!.isPending) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _detik++);
      if (_detik % _pollSetiapDetik == 0) _segarkanStatus();
    });
  }

  Future<void> _segarkanStatus() async {
    final pembayaran = _pembayaran;
    if (pembayaran == null || !pembayaran.isPending) return;
    try {
      final terbaru = await context.read<OperasionalRepository>().getPembayaran(
        pembayaran.externalOrderId,
      );
      if (!mounted) return;
      setState(() => _pembayaran = terbaru);
      if (!terbaru.isPending) _timer?.cancel();
    } catch (_) {
      // Jaringan bermasalah: coba lagi pada polling berikutnya.
    }
  }

  Future<void> _bukaStruk() async {
    final kode = _pembayaran?.kodeStruk ?? widget.transaksi.kodeStruk;
    try {
      final transaksi = await context
          .read<OperasionalRepository>()
          .getTransaksiByKode(kode);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => StrukPage(transaksi: transaksi),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      showMessage(
        context,
        error is ApiException ? error.message : 'Gagal memuat struk.',
      );
    }
  }

  Future<void> _salin(String text, String pesan) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showMessage(context, pesan);
  }

  String get _hitungMundur {
    final expiresAt = _pembayaran?.expiresAt;
    if (expiresAt == null) return '-';
    final sisa = expiresAt.difference(DateTime.now());
    if (sisa.isNegative) return '00:00';
    final menit = sisa.inMinutes.toString().padLeft(2, '0');
    final detik = (sisa.inSeconds % 60).toString().padLeft(2, '0');
    return '$menit:$detik';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          const KatongkonanPageHeader(
            title: 'Pembayaran QRIS',
            subtitle: 'QRISGate Dinamis',
            icon: Icons.qr_code_2_rounded,
            showBack: true,
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? ErrorRetry(message: _error!, onRetry: _buatSesi)
                : _pembayaran == null
                ? const EmptyState(
                    icon: Icons.qr_code_2_rounded,
                    message: 'Sesi pembayaran tidak tersedia.',
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    children: [
                      _Ringkasan(transaksi: widget.transaksi),
                      const SizedBox(height: 12),
                      if (_pembayaran!.isPaid)
                        _KartuLunas(onLihatStruk: _bukaStruk)
                      else if (_pembayaran!.isClosed)
                        _KartuKedaluwarsa(
                          status: _pembayaran!.status,
                          onSesiBaru: _creating ? null : _buatSesi,
                        )
                      else
                        _KartuQr(
                          pembayaran: _pembayaran!,
                          countdown: _hitungMundur,
                          onCopy: _salin,
                        ),
                      const SizedBox(height: 14),
                      _CatatanNominal(pembayaran: _pembayaran!),
                      const SizedBox(height: 12),
                      Text(
                        'Status diperbarui otomatis setiap '
                        '$_pollSetiapDetik detik.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Ringkasan extends StatelessWidget {
  const _Ringkasan({required this.transaksi});

  final TransaksiModel transaksi;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isKerbau = transaksi.jenisHewan.toUpperCase() == 'KERBAU';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.skyTint, AppTheme.canvas],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.canvas,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: AppTheme.royalBlue.withValues(alpha: 0.18),
                  ),
                ),
                child: Center(
                  child: isKerbau
                      ? const BuffaloIcon(size: 24, color: AppTheme.royalBlue)
                      : const PigIcon(size: 24, color: AppTheme.royalBlue),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transaksi.namaPesta ?? 'Pajak potong hewan',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppTheme.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Struk ${transaksi.kodeStruk}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.royalBlueDeep,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppTheme.line),
          const SizedBox(height: 6),
          InfoRow(
            label: 'Tanggal & Jam',
            value: formatTanggalJam(transaksi.paidAt ?? transaksi.createdAt),
          ),
          InfoRow(
            label: 'Jenis Tangkean Sura\'',
            value: transaksi.jenisTangkeanLabel,
          ),
          InfoRow(label: 'Metode', value: transaksi.metode),
          InfoRow(
            label: 'Nilai pajak',
            value: formatRupiahLengkap(transaksi.nominal),
          ),
          if (transaksi.biayaAdmin > 0)
            InfoRow(
              label: 'Biaya admin & layanan',
              value: formatRupiahLengkap(transaksi.biayaAdmin),
            ),
          InfoRow(
            label: 'Total tagihan',
            value: formatRupiahLengkap(transaksi.totalBayarEffective),
          ),
        ],
      ),
    );
  }
}

class _KartuQr extends StatelessWidget {
  const _KartuQr({
    required this.pembayaran,
    required this.countdown,
    required this.onCopy,
  });

  final PembayaranModel pembayaran;
  final String countdown;
  final Future<void> Function(String text, String pesan) onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final qrString = pembayaran.qrString;
    final checkoutUrl = pembayaran.checkoutUrl;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.canvas,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            formatRupiahLengkap(pembayaran.totalDibayar),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: AppTheme.royalBlueDeep,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Total yang harus dibayar',
            style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted),
          ),
          if (pembayaran.uniqueCode != null && pembayaran.uniqueCode! > 0) ...[
            const SizedBox(height: 4),
            Text(
              'Tagihan ${formatRupiahLengkap(pembayaran.baseAmount)} + kode unik '
              '${formatRupiahLengkap(pembayaran.uniqueCode!)}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppTheme.royalBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (qrString != null && qrString.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppTheme.royalBlue, AppTheme.gold],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.royalBlue.withValues(alpha: 0.14),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: QrCodeView(data: qrString, size: 216),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Pindai dengan aplikasi e-wallet / mobile banking.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted),
            ),
          ] else
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.skyTint,
                border: Border.all(
                  color: AppTheme.royalBlue.withValues(alpha: 0.25),
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.qr_code_2_rounded,
                    size: 72,
                    color: AppTheme.royalBlue,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    checkoutUrl ??
                        'Gateway tidak mengembalikan QR. Buka tautan '
                            'pembayaran dari aplikasi.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.ink,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: AppTheme.warningSoft,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppTheme.gold.withValues(alpha: 0.7)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.timer_outlined,
                  size: 17,
                  color: AppTheme.warning,
                ),
                const SizedBox(width: 6),
                Text(
                  'Berlaku $countdown',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppTheme.warning,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Instruksi QRISGate berumur ±15 menit. Bila kedaluwarsa, buat '
            'sesi pembayaran baru.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted),
          ),
          const SizedBox(height: 12),
          if (qrString != null && qrString.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => onCopy(
                  qrString,
                  'Payload QR disalin. Tempel ke aplikasi pembayaran lain.',
                ),
                icon: const Icon(Icons.copy_all_outlined),
                label: const Text('Salin payload QR'),
              ),
            ),
          if (checkoutUrl != null && checkoutUrl.isNotEmpty) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () =>
                  onCopy(checkoutUrl, 'Tautan pembayaran disalin.'),
              icon: const Icon(Icons.link_rounded),
              label: const Text('Salin tautan pembayaran'),
            ),
          ],
        ],
      ),
    );
  }
}

class _KartuLunas extends StatelessWidget {
  const _KartuLunas({required this.onLihatStruk});

  final VoidCallback onLihatStruk;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.successSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.success.withValues(alpha: 0.32)),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppTheme.success.withValues(alpha: 0.25),
              ),
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              size: 36,
              color: AppTheme.success,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Pembayaran diterima',
            style: theme.textTheme.titleMedium?.copyWith(
              color: AppTheme.success,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Transaksi sudah lunas. Struk resmi bisa dibuka.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.success),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.success,
                foregroundColor: Colors.white,
              ),
              onPressed: onLihatStruk,
              icon: const Icon(Icons.receipt_long_rounded),
              label: const Text('Lihat struk'),
            ),
          ),
        ],
      ),
    );
  }
}

class _KartuKedaluwarsa extends StatelessWidget {
  const _KartuKedaluwarsa({required this.status, required this.onSesiBaru});

  final String status;
  final VoidCallback? onSesiBaru;

  String get _label {
    switch (status) {
      case 'MISMATCH':
        return 'Nominal pembayaran tidak cocok. Hubungi admin sebelum '
            'menandai lunas.';
      case 'CANCELLED':
        return 'Pembayaran dibatalkan.';
      case 'FAILED':
        return 'Sesi pembayaran gagal dibuat.';
      default:
        return 'Instruksi pembayaran kedaluwarsa.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.warningSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.32)),
      ),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppTheme.warning.withValues(alpha: 0.25),
              ),
            ),
            child: const Icon(
              Icons.hourglass_disabled_rounded,
              size: 30,
              color: AppTheme.warning,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppTheme.warning,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onSesiBaru,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Buat sesi baru'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CatatanNominal extends StatelessWidget {
  const _CatatanNominal({required this.pembayaran});

  final PembayaranModel pembayaran;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.skyTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppTheme.royalBlue,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Nominal tagihan resmi (pajak + biaya admin) tetap '
              '${formatRupiahLengkap(pembayaran.baseAmount)}. Kode unik '
              '${formatRupiahLengkap(pembayaran.uniqueCode ?? 0)} adalah bagian dari '
              'total transfer dan bukan kelebihan bayar.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppTheme.royalBlueDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
