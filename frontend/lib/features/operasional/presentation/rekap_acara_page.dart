import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/laporan_rekap_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../auth/bloc/auth_bloc.dart';
import 'laporan_acara_detail_page.dart';
import '../services/laporan_export_service.dart';
import 'widgets.dart';

/// Drill-down acara pada satu periode rekap.
class RekapAcaraPage extends StatefulWidget {
  const RekapAcaraPage({
    super.key,
    required this.rekap,
    required this.mode,
    required this.periode,
    required this.label,
    this.kategori,
  });

  final LaporanRekapModel rekap;
  final String mode;
  final String periode;
  final String label;
  final String? kategori;

  @override
  State<RekapAcaraPage> createState() => _RekapAcaraPageState();
}

class _RekapAcaraPageState extends State<RekapAcaraPage> {
  bool _loading = true;
  String? _error;
  RekapAcaraModel? _data;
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
      final data = await context.read<OperasionalRepository>().getRekapAcara(
        mode: widget.mode,
        periode: widget.periode,
        kategori: widget.kategori,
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
            : 'Gagal memuat rincian acara.';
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
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      if (pdf) {
        await LaporanExportService.shareRekapPdf(
          widget.rekap,
          _data,
          dibuatOleh: _namaPengguna(),
        );
      } else {
        await LaporanExportService.shareRekapExcel(
          widget.rekap,
          _data,
          dibuatOleh: _namaPengguna(),
        );
      }
    } catch (error) {
      if (mounted) showMessage(context, 'Gagal membuat berkas laporan.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.label),
        actions: [
          PopupMenuButton<String>(
            enabled: !_exporting && _data != null,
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
          : _buildBody(context, theme),
    );
  }

  Widget _buildBody(BuildContext context, ThemeData theme) {
    final data = _data!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.kategori == null
                      ? 'Semua kategori'
                      : _labelKategori(widget.kategori!),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  formatRupiah(data.total),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${data.acara.length} acara pada periode ini',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (data.acara.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Tidak ada pemasukan pada periode ini.'),
            ),
          )
        else
          ...data.acara.map(
            (acara) => Card(
              child: ListTile(
                title: Text(
                  acara.namaPesta,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${acara.kategoriLabel} • ${formatTanggal(acara.tanggalAcara)}'
                  '${acara.kecamatan == null ? '' : ' • ${acara.kecamatan}'}'
                  '\n${acara.jumlahTransaksi} transaksi lunas',
                ),
                isThreeLine: true,
                trailing: Text(
                  formatRupiah(acara.total),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LaporanAcaraDetailPage(
                        pestaId: acara.pestaId,
                        judul: acara.namaPesta,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  static String _labelKategori(String kode) {
    if (kode == 'TANPA_KATEGORI') return 'Belum ditentukan';
    return const {
          'RAMBU_SOLO': 'Rambu Solo',
          'RAMBU_TUKA': 'Rambu Tuka',
        }[kode] ??
        kode;
  }
}
