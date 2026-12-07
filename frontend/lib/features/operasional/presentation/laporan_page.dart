import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/laporan_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import 'widgets.dart';

class LaporanPage extends StatefulWidget {
  const LaporanPage({super.key, this.readOnly = false});

  /// Mode pimpinan: hanya melihat, tanpa aksi operasional.
  final bool readOnly;

  @override
  State<LaporanPage> createState() => _LaporanPageState();
}

class _LaporanPageState extends State<LaporanPage> {
  late DateTime _dari;
  late DateTime _sampai;
  bool _loading = true;
  String? _error;
  LaporanModel? _laporan;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _dari = DateTime(now.year, now.month, now.day);
    _sampai = now;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final laporan = await context.read<OperasionalRepository>().getLaporan(
        dari: _dari,
        sampai: _sampai,
      );
      if (!mounted) return;
      setState(() {
        _laporan = laporan;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException
            ? error.message
            : 'Gagal memuat laporan.';
        _loading = false;
      });
    }
  }

  Future<void> _pick({required bool isDari}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isDari ? _dari : _sampai,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isDari) {
        _dari = picked;
      } else {
        _sampai = picked;
      }
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pick(isDari: true),
                    icon: const Icon(Icons.event_outlined, size: 18),
                    label: Text(formatTanggal(_dari)),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text('s/d'),
                ),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pick(isDari: false),
                    icon: const Icon(Icons.event_available_outlined, size: 18),
                    label: Text(formatTanggal(_sampai)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? ErrorRetry(message: _error!, onRetry: _load)
                : _buildBody(context, _laporan!),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, LaporanModel laporan) {
    final theme = Theme.of(context);
    final rekonsiliasi = laporan.rekonsiliasi;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (widget.readOnly)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.visibility_outlined,
                  color: theme.colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mode baca: laporan hanya dapat dilihat.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Total pajak lunas', style: theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                Text(
                  formatRupiah(laporan.totalNominal),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _Count(
                        label: 'Lunas',
                        value: laporan.jumlahLunas,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    Expanded(
                      child: _Count(
                        label: 'Menunggu',
                        value: laporan.jumlahPending,
                        color: theme.colorScheme.tertiary,
                      ),
                    ),
                    Expanded(
                      child: _Count(
                        label: 'Void',
                        value: laporan.jumlahVoid,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Per jenis hewan',
          children: laporan.perJenis.isEmpty
              ? [const Text('Belum ada transaksi lunas.')]
              : laporan.perJenis.entries
                    .map(
                      (entry) => InfoRow(
                        label: entry.key,
                        value: formatRupiah(entry.value),
                      ),
                    )
                    .toList(),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Per metode bayar',
          children: laporan.perMetode.isEmpty
              ? [const Text('Belum ada transaksi lunas.')]
              : laporan.perMetode.entries
                    .map(
                      (entry) => InfoRow(
                        label: entry.key,
                        value: formatRupiah(entry.value),
                      ),
                    )
                    .toList(),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Rekonsiliasi QRISGate',
          children: [
            InfoRow(
              label: 'Pajak via gateway',
              value: formatRupiah(rekonsiliasi.totalPajakGateway),
            ),
            InfoRow(
              label: 'Kode unik (bukan pajak)',
              value: formatRupiah(rekonsiliasi.totalKodeUnik),
            ),
            InfoRow(
              label: 'Total dana diterima',
              value: formatRupiah(rekonsiliasi.totalDiterimaGateway),
            ),
            InfoRow(
              label: 'Selisih (harus Rp 0)',
              value: formatRupiah(rekonsiliasi.selisih),
              icon: rekonsiliasi.selisih == 0
                  ? Icons.check_circle_outline
                  : Icons.warning_amber_outlined,
            ),
            InfoRow(
              label: 'Pembayaran gateway',
              value: '${rekonsiliasi.jumlahPembayaranGateway} transaksi',
            ),
            InfoRow(
              label: 'Lunas tanpa gateway',
              value: '${rekonsiliasi.jumlahLunasTanpaGateway} transaksi',
            ),
            if (rekonsiliasi.kelebihanBayar > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Ada ${formatRupiah(rekonsiliasi.kelebihanBayar)} dana di '
                  'luar pajak + kode unik. Periksa rekening sebelum menandai '
                  'kelebihan bayar.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            if (rekonsiliasi.jumlahPembayaranGateway == 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Belum ada pembayaran QRISGate pada rentang ini.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Kode unik Rp 1–20 adalah bagian dari total transfer, bukan '
                'pajak resmi dan bukan kelebihan bayar.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Export Excel/PDF dan rekonsiliasi setoran bank belum tersedia.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$value',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
