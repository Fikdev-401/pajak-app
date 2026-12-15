import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/laporan_acara_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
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
    } catch (_) {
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
    final headerTitle = widget.judul ?? data?.pesta.namaPesta ?? 'Detail Acara';
    final headerSubtitle = data != null
        ? '${data.pesta.kategoriLabel} • ${data.pesta.kecamatan}'
        : 'Detail Penerimaan Pajak Acara';

    return Scaffold(
      body: Column(
        children: [
          KatongkonanPageHeader(
            title: headerTitle,
            subtitle: headerSubtitle,
            icon: Icons.celebration_rounded,
            showBack: true,
            actions: [
              if (data != null)
                PopupMenuButton<String>(
                  enabled: !_exporting,
                  tooltip: 'Ekspor Laporan',
                  onSelected: (value) => _export(value == 'pdf'),
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'pdf',
                      child: Row(
                        children: [
                          Icon(
                            Icons.picture_as_pdf_rounded,
                            size: 18,
                            color: AppTheme.royalBlue,
                          ),
                          SizedBox(width: 8),
                          Text('Ekspor PDF'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'excel',
                      child: Row(
                        children: [
                          Icon(
                            Icons.table_view_rounded,
                            size: 18,
                            color: AppTheme.success,
                          ),
                          SizedBox(width: 8),
                          Text('Ekspor Excel'),
                        ],
                      ),
                    ),
                  ],
                  icon: _exporting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.ios_share_rounded,
                          color: Colors.white,
                        ),
                ),
            ],
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? ErrorRetry(message: _error!, onRetry: _load)
                : _buildBody(context, data!),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, LaporanAcaraModel data) {
    final theme = Theme.of(context);
    final pesta = data.pesta;
    final ringkasan = data.ringkasan;
    final lunas = data.transaksi.where((t) => t.lunas).toList();
    final nonLunas = data.transaksi.where((t) => !t.lunas).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            sliver: SliverList.list(
              children: [
                Container(
                  clipBehavior: Clip.antiAlias,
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    pesta.namaPesta,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.ink,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _KategoriBadge(label: pesta.kategoriLabel),
                              ],
                            ),
                            const SizedBox(height: 10),
                            InfoRow(
                              label: 'Tanggal & Lokasi',
                              value:
                                  '${formatTanggal(pesta.tanggalAcara)} • '
                                  '${pesta.lembang}, ${pesta.kecamatan}',
                              icon: Icons.place_outlined,
                            ),
                            InfoRow(
                              label: 'Pemilik',
                              value: pesta.namaPemilik,
                              icon: Icons.person_outline_rounded,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          gradient: AppTheme.headerGradient,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.monetization_on_rounded,
                                  color: AppTheme.gold,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Total pajak lunas',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: const Color(0xFFD6E6FF),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                formatRupiah(ringkasan.totalNominal),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _Angka(
                                    label: 'Lunas',
                                    value: ringkasan.jumlahLunas,
                                    color: AppTheme.gold,
                                  ),
                                ),
                                Expanded(
                                  child: _Angka(
                                    label: 'Menunggu',
                                    value: ringkasan.jumlahPending,
                                    color: Colors.white,
                                  ),
                                ),
                                Expanded(
                                  child: _Angka(
                                    label: 'Void',
                                    value: ringkasan.jumlahVoid,
                                    color: const Color(0xFFFFB4B4),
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
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Penerima petugas pajak',
                  children: ringkasan.perPetugas.isEmpty
                      ? const [Text('Belum ada transaksi lunas.')]
                      : ringkasan.perPetugas
                            .map(
                              (item) => InfoRow(
                                label:
                                    '${item.nama}'
                                    '${item.email == null ? '' : ' • ${item.email}'}',
                                value:
                                    '${formatRupiah(item.total)} '
                                    '(${item.jumlah} trx)',
                                icon: Icons.badge_outlined,
                              ),
                            )
                            .toList(),
                ),
                if (ringkasan.perJenis.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _kelompokSection(
                    'Per jenis hewan (lunas)',
                    ringkasan.perJenis,
                  ),
                ],
                if (ringkasan.perMetode.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _kelompokSection(
                    'Per metode bayar (lunas)',
                    ringkasan.perMetode,
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 3.5,
                      height: 16,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [AppTheme.royalBlue, AppTheme.gold],
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Transaksi lunas (${lunas.length})',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                  ],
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
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        width: 3.5,
                        height: 16,
                        decoration: BoxDecoration(
                          color: AppTheme.warning,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Menunggu & void — tidak masuk total (${nonLunas.length})',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                    ],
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
            ),
          ),
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: KatongkonanWaveFooter(),
            ),
          ),
        ],
      ),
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
    final lowerJenis = trx.jenisHewan.toLowerCase();
    final isKerbau = lowerJenis.contains('kerbau');
    final isBabi = lowerJenis.contains('babi');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppTheme.skyTint,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppTheme.royalBlue.withValues(alpha: 0.14),
                ),
              ),
              child: Center(
                child: isKerbau
                    ? const BuffaloIcon(size: 22, color: AppTheme.royalBlue)
                    : isBabi
                    ? const PigIcon(size: 22, color: AppTheme.royalBlue)
                    : const Icon(
                        Icons.receipt_long_rounded,
                        size: 18,
                        color: AppTheme.royalBlue,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${trx.kodeStruk} • ${trx.jenisHewan}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${trx.petugasNama ?? 'Petugas'} • ${trx.metode} • '
                    '${formatTanggalJam(trx.waktu)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (hasVoidReason) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Void: ${trx.voidReason}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppTheme.danger,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatRupiah(trx.nominal),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: trx.lunas ? AppTheme.royalBlue : AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 4),
                StatusChip(status: trx.status),
              ],
            ),
          ],
        ),
      ),
    );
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.skyTint,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.royalBlue.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppTheme.royalBlueDeep,
          fontWeight: FontWeight.w700,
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
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: const Color(0xFFD6E6FF)),
          ),
        ],
      ),
    );
  }
}
