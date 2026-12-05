import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/pembayaran_model.dart';
import '../../../data/models/transaksi_model.dart';
import '../../../data/repositories/operasional_repository.dart';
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
      appBar: AppBar(title: const Text('Pembayaran')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? ErrorRetry(message: _error!, onRetry: _buatSesi)
          : _pembayaran == null
          ? const EmptyState(message: 'Sesi pembayaran tidak tersedia.')
          : ListView(
              padding: const EdgeInsets.all(16),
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
                    onCreate: _salin,
                  ),
                const SizedBox(height: 16),
                _CatatanNominal(pembayaran: _pembayaran!),
                const SizedBox(height: 12),
                Text(
                  'Status diperbarui otomatis setiap '
                  '$_pollSetiapDetik detik.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              transaksi.namaPesta ?? 'Pajak potong hewan',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              'Struk ${transaksi.kodeStruk}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            InfoRow(label: 'Jenis hewan', value: transaksi.jenisHewan),
            InfoRow(label: 'Metode', value: transaksi.metode),
          ],
        ),
      ),
    );
  }
}

class _KartuQr extends StatelessWidget {
  const _KartuQr({
    required this.pembayaran,
    required this.countdown,
    required this.onCreate,
  });

  final PembayaranModel pembayaran;
  final String countdown;
  final Future<void> Function(String text, String pesan) onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final qrString = pembayaran.qrString;
    final checkoutUrl = pembayaran.checkoutUrl;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              formatRupiah(pembayaran.totalDibayar),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Total yang harus dibayar',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (pembayaran.uniqueCode != null &&
                pembayaran.uniqueCode! > 0) ...[
              const SizedBox(height: 4),
              Text(
                'Pajak ${formatRupiah(pembayaran.baseAmount)} + kode unik '
                '${formatRupiah(pembayaran.uniqueCode!)}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (qrString != null && qrString.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: QrCodeView(data: qrString, size: 220),
              ),
              const SizedBox(height: 8),
              Text(
                'Pindai dengan aplikasi e-wallet / mobile banking.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ] else
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.qr_code_2,
                      size: 72,
                      color: theme.colorScheme.onSurface,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      checkoutUrl ??
                          'Gateway tidak mengembalikan QR. Buka tautan '
                              'pembayaran dari aplikasi.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.timer_outlined,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  'Berlaku $countdown',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Instruksi QRISGate berumur ±15 menit. Bila kedaluwarsa, buat '
              'sesi pembayaran baru.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (qrString != null && qrString.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => onCreate(
                  qrString,
                  'Payload QR disalin. Tempel ke aplikasi pembayaran lain.',
                ),
                icon: const Icon(Icons.copy_all_outlined),
                label: const Text('Salin payload QR'),
              ),
            if (checkoutUrl != null && checkoutUrl.isNotEmpty)
              TextButton.icon(
                onPressed: () =>
                    onCreate(checkoutUrl, 'Tautan pembayaran disalin.'),
                icon: const Icon(Icons.link),
                label: const Text('Salin tautan pembayaran'),
              ),
          ],
        ),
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
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(
              Icons.check_circle_outline,
              size: 48,
              color: theme.colorScheme.onPrimaryContainer,
            ),
            const SizedBox(height: 8),
            Text(
              'Pembayaran diterima',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Transaksi sudah lunas. Struk resmi bisa dibuka.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onLihatStruk,
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Lihat struk'),
            ),
          ],
        ),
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
    return Card(
      color: theme.colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(
              Icons.hourglass_disabled_outlined,
              size: 44,
              color: theme.colorScheme.onTertiaryContainer,
            ),
            const SizedBox(height: 8),
            Text(
              _label,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onTertiaryContainer,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onSesiBaru,
              icon: const Icon(Icons.refresh),
              label: const Text('Buat sesi baru'),
            ),
          ],
        ),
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
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Nominal pajak resmi di struk tetap '
              '${formatRupiah(pembayaran.baseAmount)}. Kode unik '
              '${formatRupiah(pembayaran.uniqueCode ?? 0)} adalah bagian dari '
              'total transfer dan bukan kelebihan bayar.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
