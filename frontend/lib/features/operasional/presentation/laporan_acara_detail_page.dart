import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/laporan_acara_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../services/laporan_export_service.dart';
import 'widgets.dart';

/// Detail pemasukan satu acara: ringkasan, petugas penerima, dan transaksi.
class LaporanAcaraDetailPage extends StatefulWidget {
  const LaporanAcaraDetailPage({super.key, required this.pestaId, this.judul});

  final int pestaId;
  final String? judul;

  @override
  State<LaporanAcaraDetailPage> createState() => _LaporanAcaraDetailPageState();
}

class _LaporanAcaraDetailPageState extends State<LaporanAcaraDetailPage> {
  bool _loading = true;
  String? _error;
  LaporanAcaraModel? _data;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<OperasionalRepository>().getLaporanAcara(
        widget.pestaId,
      );
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException
            ? error.message
            : 'Gagal memuat detail acara.';
        _loading = false;
      });
    }
  }

  String? _namaPengguna() {
    final user = context.read<AuthBloc>().state.user;
    if (user == null) return null;
    final nama = (user.name ?? '').trim();
    return nama.isEmpty ? user.email : nama;
  }

  Future<void> _export(bool pdf) async {
    final data = _data;
    if (data == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      if (pdf) {
        await LaporanExportService.shareAcaraPdf(
          data,
          dibuatOleh: _namaPengguna(),
        );
      } else {
        await LaporanExportService.shareAcaraExcel(
          data,
          dibuatOleh: _namaPengguna(),
        );
      }
    } catch (error) {
      if (mounted) {
        showMessage(context, 'Gagal membuat berkas laporan.');
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.judul ?? data?.pesta.namaPesta ?? 'Detail Acara'),
        actions: [
          if (data != null)
            PopupMenuButton<String>(
              enabled: !_exporting,
              onSelected: (value) => _export(value == 'pdf'),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'pdf', child: Text('Ekspor PDF')),
                PopupMenuItem(value: 'excel', child: Text('Ekspor Excel')),
              ],
              icon: _exporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.ios_share_outlined),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? ErrorRetry(message: _error!, onRetry: _load)
          : _buildBody(context, data!),
    );
  }

  Widget _buildBody(BuildContext context, LaporanAcaraModel data) {
    final theme = Theme.of(context);
    final pesta = data.pesta;
    final ringkasan = data.ringkasan;
    final lunas = data.transaksi.where((t) => t.lunas).toList();
    final nonLunas = data.transaksi.where((t) => !t.lunas).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        pesta.namaPesta,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    _KategoriBadge(label: pesta.kategoriLabel),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${formatTanggal(pesta.tanggalAcara)} • '
                  '${pesta.lembang}, ${pesta.kecamatan}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  'Pemilik: ${pesta.namaPemilik}',
                  style: theme.textTheme.bodySmall,
                ),
                const Divider(height: 24),
                Text('Total pajak lunas', style: theme.textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  formatRupiah(ringkasan.totalNominal),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _Angka(
                        label: 'Lunas',
                        value: ringkasan.jumlahLunas,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    Expanded(
                      child: _Angka(
                        label: 'Menunggu',
                        value: ringkasan.jumlahPending,
                        color: theme.colorScheme.tertiary,
                      ),
                    ),
                    Expanded(
                      child: _Angka(
                        label: 'Void',
                        value: ringkasan.jumlahVoid,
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
          title: 'Penerima petugas pajak',
          children: ringkasan.perPetugas.isEmpty
              ? [const Text('Belum ada transaksi lunas.')]
              : ringkasan.perPetugas
                    .map(
                      (item) => InfoRow(
                        label:
                            '${item.nama}'
                            '${item.email == null ? '' : ' • ${item.email}'}',
                        value:
                            '${formatRupiah(item.total)} '
                            '(${item.jumlah} trx)',
                      ),
                    )
                    .toList(),
        ),
        if (ringkasan.perJenis.isNotEmpty) ...[
          const SizedBox(height: 12),
          _kelompokSection('Per jenis hewan (lunas)', ringkasan.perJenis),
        ],
        if (ringkasan.perMetode.isNotEmpty) ...[
          const SizedBox(height: 12),
          _kelompokSection('Per metode bayar (lunas)', ringkasan.perMetode),
        ],
        const SizedBox(height: 12),
        Text(
          'Transaksi lunas (${lunas.length})',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        if (lunas.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Belum ada transaksi lunas pada acara ini.'),
            ),
          )
        else
          ...lunas.map((trx) => _buildTransaksiCard(theme, trx)),
        if (nonLunas.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Menunggu & void — tidak masuk total (${nonLunas.length})',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          ...nonLunas.map((trx) => _buildTransaksiCard(theme, trx)),
        ],
        if (data.riwayatKategori.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionCard(
            title: 'Riwayat perubahan kategori',
            children: data.riwayatKategori
                .map(
                  (log) => InfoRow(
                    label:
                        '${_kategoriLabel(log.dari)} → ${_kategoriLabel(log.ke)}',
                    value:
                        '${formatTanggalJam(log.pada)}'
                        '${log.olehNama == null ? '' : ' • ${log.olehNama}'}',
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  Widget _kelompokSection(
    String title,
    Map<String, RingkasanKelompokModel> items,
  ) {
    return SectionCard(
      title: title,
      children: items.entries
          .map(
            (entry) => InfoRow(
              label: entry.key,
              value:
                  '${formatRupiah(entry.value.total)} '
                  '(${entry.value.jumlah} trx)',
            ),
          )
          .toList(),
    );
  }

  Widget _buildTransaksiCard(ThemeData theme, TransaksiAcaraModel trx) {
    final hasVoidReason =
        trx.status == 'VOID' && (trx.voidReason ?? '').isNotEmpty;
    return Card(
      child: ListTile(
        dense: true,
        title: Text(
          '${trx.kodeStruk} • ${trx.jenisHewan}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${trx.petugasNama ?? 'Petugas'} • ${trx.metode} • '
          '${formatTanggalJam(trx.waktu)}'
          '${hasVoidReason ? '\nVoid: ${trx.voidReason}' : ''}',
        ),
        isThreeLine: hasVoidReason,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatRupiah(trx.nominal),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: trx.lunas
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              trx.status,
              style: theme.textTheme.labelSmall?.copyWith(
                color: _statusColor(theme, trx.status),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _statusColor(ThemeData theme, String status) {
    switch (status) {
      case 'LUNAS':
        return theme.colorScheme.primary;
      case 'VOID':
        return theme.colorScheme.error;
      default:
        return theme.colorScheme.tertiary;
    }
  }

  static String _kategoriLabel(String kode) {
    if (kode == 'TANPA_KATEGORI') return 'Belum ditentukan';
    return const {
          'RAMBU_SOLO': 'Rambu Solo',
          'RAMBU_TUKA': 'Rambu Tuka',
        }[kode] ??
        kode;
  }
}

class _KategoriBadge extends StatelessWidget {
  const _KategoriBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _Angka extends StatelessWidget {
  const _Angka({required this.label, required this.value, required this.color});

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
