import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/laporan_rekap_model.dart';
import '../../../data/models/pesta_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../services/laporan_export_service.dart';
import 'laporan_acara_detail_page.dart';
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
    } catch (_) {
      if (mounted) showMessage(context, 'Gagal membuat berkas laporan.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kategoriLabel = widget.kategori == null
        ? 'Semua Kategori'
        : _labelKategori(widget.kategori!);

    return Scaffold(
      body: Column(
        children: [
          KatongkonanPageHeader(
            title: widget.label,
            subtitle: 'Rincian Acara • $kategoriLabel',
            icon: Icons.event_note_rounded,
            showBack: true,
            actions: [
              if (_data != null)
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
                : _buildBody(context, kategoriLabel),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, String kategoriLabel) {
    final theme = Theme.of(context);
    final data = _data!;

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
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: AppTheme.headerGradient,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.gold.withValues(alpha: 0.4),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.royalBlueDeep.withValues(alpha: 0.2),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppTheme.gold.withValues(alpha: 0.45),
                              ),
                            ),
                            child: const Icon(
                              Icons.monetization_on_rounded,
                              color: AppTheme.gold,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  kategoriLabel,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppTheme.gold,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Total Penerimaan Periode',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: const Color(0xFFD6E6FF),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatRupiah(data.total),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${data.acara.length} acara pada periode ini',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SectionCard(
                  title: 'Daftar Acara',
                  trailing: CountPill(
                    label: '${data.acara.length} Acara',
                    icon: Icons.celebration_rounded,
                  ),
                  children: data.acara.isEmpty
                      ? const [
                          Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Tidak ada pemasukan pada periode ini.',
                            ),
                          ),
                        ]
                      : [
                          for (var i = 0; i < data.acara.length; i++) ...[
                            if (i > 0)
                              const Divider(height: 14, color: AppTheme.line),
                            _AcaraRowCard(
                              acara: data.acara[i],
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => LaporanAcaraDetailPage(
                                      pestaId: data.acara[i].pestaId,
                                      judul: data.acara[i].namaPesta,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                ),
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

  static String _labelKategori(String kode) {
    if (kode == 'TANPA_KATEGORI') return 'Belum ditentukan';
    return const {
          'RAMBU_SOLO': 'Rambu Solo',
          'RAMBU_TUKA': 'Rambu Tuka',
        }[kode] ??
        kode;
  }
}

class _AcaraRowCard extends StatelessWidget {
  const _AcaraRowCard({required this.acara, required this.onTap});

  final AcaraRekapModel acara;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSolo = acara.kategori == PestaModel.kategoriRambuSolo;
    final isTuka = acara.kategori == PestaModel.kategoriRambuTuka;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.skyTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.royalBlue.withValues(alpha: 0.14),
                  ),
                ),
                child: Center(
                  child: isSolo
                      ? const BuffaloIcon(size: 24, color: AppTheme.royalBlue)
                      : isTuka
                      ? const PigIcon(size: 24, color: AppTheme.royalBlue)
                      : const Icon(
                          Icons.celebration_rounded,
                          size: 20,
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
                      acara.namaPesta,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppTheme.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${acara.kategoriLabel} • ${formatTanggal(acara.tanggalAcara)}'
                      '${acara.kecamatan == null ? '' : ' • ${acara.kecamatan}'}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        CountPill(
                          label: '${acara.jumlahTransaksi} transaksi lunas',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatRupiah(acara.total),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: AppTheme.royalBlue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppTheme.muted,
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
