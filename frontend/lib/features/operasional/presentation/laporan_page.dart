import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/storage/app_settings_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/laporan_model.dart';
import '../../../data/models/laporan_rekap_model.dart';
import '../../../data/models/pesta_model.dart';
import '../../../data/models/rekap_kecamatan_model.dart';
import '../../../data/models/rekap_penyetor_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../services/laporan_export_service.dart';
import 'laporan_acara_detail_page.dart';
import 'rekap_acara_page.dart';
import 'struk_page.dart';
import 'widgets.dart';

const _namaBulanLengkap = <String>[
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

const _namaBulanSingkat = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String? _safeNamaPengguna(BuildContext context) {
  try {
    final user = context.read<AuthBloc>().state.user;
    if (user == null) return null;
    final nama = (user.name ?? '').trim();
    return nama.isEmpty ? user.email : nama;
  } on ProviderNotFoundException {
    return null;
  }
}

String? _safeNamaDinas(BuildContext context) {
  try {
    return context.read<AppSettingsStorage>().namaDinas;
  } on ProviderNotFoundException {
    return null;
  }
}

String _formatDdMmYyyy(DateTime date) {
  final local = date.toLocal();
  final d = local.day.toString().padLeft(2, '0');
  final m = local.month.toString().padLeft(2, '0');
  return '$d/$m/${local.year}';
}

class LaporanPage extends StatefulWidget {
  const LaporanPage({super.key, this.readOnly = false, this.initialTab = 0});

  /// Mode pimpinan: hanya melihat, tanpa aksi operasional.
  final bool readOnly;

  /// Tab awal: 0 Per Kecamatan, 1 Per Penyetor, 2 Ringkasan, 3 Bulanan & Acara.
  final int initialTab;

  @override
  State<LaporanPage> createState() => _LaporanPageState();
}

class _LaporanPageState extends State<LaporanPage> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      initialIndex: widget.initialTab.clamp(0, 3),
      child: Scaffold(
        body: Column(
          children: [
            KatongkonanPageHeader(
              title: 'Rekap Penerimaan',
              subtitle: 'Pajak Potong Hewan',
              icon: Icons.bar_chart_rounded,
              showBack: true,
              bottomWidget: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.line),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.royalBlue.withValues(alpha: 0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final scrollable = constraints.maxWidth < 540;
                    return TabBar(
                      isScrollable: scrollable,
                      tabAlignment: scrollable
                          ? TabAlignment.start
                          : TabAlignment.fill,
                      dividerColor: Colors.transparent,
                      indicatorSize: TabBarIndicatorSize.tab,
                      splashBorderRadius: BorderRadius.circular(12),
                      indicator: BoxDecoration(
                        gradient: AppTheme.primaryButtonGradient,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.royalBlue.withValues(alpha: 0.22),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      labelColor: Colors.white,
                      unselectedLabelColor: AppTheme.muted,
                      labelStyle: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                      unselectedLabelStyle: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 14),
                      tabs: const [
                        Tab(height: 38, text: 'Per Kecamatan'),
                        Tab(height: 38, text: 'Per Penyetor'),
                        Tab(height: 38, text: 'Ringkasan'),
                        Tab(height: 38, text: 'Bulanan & Acara'),
                      ],
                    );
                  },
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  const _RekapKecamatanTab(),
                  const _RekapPenyetorTab(),
                  _RingkasanTab(readOnly: widget.readOnly),
                  const _BulananDanAcaraTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab 0: Rekap Per Kecamatan (Photo 2)
// ---------------------------------------------------------------------------

class _RekapKecamatanTab extends StatefulWidget {
  const _RekapKecamatanTab();

  @override
  State<_RekapKecamatanTab> createState() => _RekapKecamatanTabState();
}

class _RekapKecamatanTabState extends State<_RekapKecamatanTab>
    with AutomaticKeepAliveClientMixin {
  bool _semuaPeriode = false;
  late int _bulan;
  late int _tahun;
  String? _selectedKecamatan;
  bool _viewTabel = true;
  bool _loading = true;
  bool _exporting = false;
  String? _error;
  RekapKecamatanModel? _data;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _bulan = now.month;
    _tahun = now.year;
    _load();
  }

  String get _periodeLabel {
    if (_semuaPeriode) return 'Semua Periode';
    return '${_namaBulanLengkap[_bulan - 1]} $_tahun';
  }

  ({DateTime? dari, DateTime? sampai}) get _periodeRange {
    if (_semuaPeriode) return (dari: null, sampai: null);
    return (
      dari: DateTime(_tahun, _bulan, 1),
      sampai: DateTime(_tahun, _bulan + 1, 0),
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final range = _periodeRange;
      final data = await context
          .read<OperasionalRepository>()
          .getRekapKecamatan(
            kecamatan: _selectedKecamatan,
            dari: range.dari,
            sampai: range.sampai,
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
            : 'Gagal memuat rekap kecamatan.';
        _loading = false;
      });
    }
  }

  Future<void> _pickPeriode() async {
    final now = DateTime.now();
    var tempTahun = _tahun;

    final result =
        await showModalBottomSheet<({bool semua, int bulan, int tahun})>(
          context: context,
          isScrollControlled: true,
          builder: (sheetContext) {
            return StatefulBuilder(
              builder: (context, setModalState) {
                final theme = Theme.of(context);
                final years = [for (var y = now.year + 1; y >= 2020; y--) y];
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Pilih Periode Rekap',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => Navigator.of(sheetContext).pop((
                                semua: false,
                                bulan: now.month,
                                tahun: now.year,
                              )),
                              icon: const Icon(Icons.today_rounded, size: 17),
                              label: const Text('Bulan Ini'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.of(
                            sheetContext,
                          ).pop((semua: true, bulan: _bulan, tahun: _tahun)),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: _semuaPeriode
                                  ? AppTheme.royalBlue
                                  : AppTheme.skyTint,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _semuaPeriode
                                    ? AppTheme.royalBlue
                                    : AppTheme.line,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.all_inclusive_rounded,
                                  size: 18,
                                  color: _semuaPeriode
                                      ? Colors.white
                                      : AppTheme.royalBlue,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Semua Periode (Keseluruhan Data)',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: _semuaPeriode
                                          ? Colors.white
                                          : AppTheme.royalBlueDeep,
                                    ),
                                  ),
                                ),
                                if (_semuaPeriode)
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    size: 18,
                                    color: AppTheme.gold,
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Tahun',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: AppTheme.muted,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final y in years) ...[
                                ChoiceChip(
                                  label: Text('$y'),
                                  selected: tempTahun == y,
                                  onSelected: (_) =>
                                      setModalState(() => tempTahun = y),
                                ),
                                const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Bulan ($tempTahun)',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: AppTheme.muted,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final itemW = (constraints.maxWidth - 24) / 3;
                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (var m = 1; m <= 12; m++)
                                  SizedBox(
                                    width: itemW,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () =>
                                          Navigator.of(sheetContext).pop((
                                            semua: false,
                                            bulan: m,
                                            tahun: tempTahun,
                                          )),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                          horizontal: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              (!_semuaPeriode &&
                                                  _bulan == m &&
                                                  _tahun == tempTahun)
                                              ? AppTheme.royalBlue
                                              : AppTheme.iceCanvas,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color:
                                                (!_semuaPeriode &&
                                                    _bulan == m &&
                                                    _tahun == tempTahun)
                                                ? AppTheme.royalBlue
                                                : AppTheme.line,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          _namaBulanSingkat[m - 1],
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                                color:
                                                    (!_semuaPeriode &&
                                                        _bulan == m &&
                                                        _tahun == tempTahun)
                                                    ? Colors.white
                                                    : AppTheme.ink,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );

    if (result == null) return;
    setState(() {
      _semuaPeriode = result.semua;
      _bulan = result.bulan;
      _tahun = result.tahun;
    });
    _load();
  }

  Future<void> _export({required bool printMode}) async {
    final data = _data;
    if (data == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final dibuatOleh = _safeNamaPengguna(context);
      final namaDinas = _safeNamaDinas(context);
      if (printMode) {
        await LaporanExportService.printRekapKecamatan(
          data,
          periodeLabel: _periodeLabel,
          dibuatOleh: dibuatOleh,
          namaDinas: namaDinas,
        );
      } else {
        await LaporanExportService.shareRekapKecamatanPdf(
          data,
          periodeLabel: _periodeLabel,
          dibuatOleh: dibuatOleh,
          namaDinas: namaDinas,
        );
      }
    } catch (_) {
      if (mounted) showMessage(context, 'Gagal membuat laporan kecamatan.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _openDetail(ItemRekapKecamatanModel item) {
    if (item.pestaId <= 0) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LaporanAcaraDetailPage(
          pestaId: item.pestaId,
          judul: item.namaPesta,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final kecOptions = <String>{
      ...(_data?.kecamatanList ?? const <String>[]),
      ?_selectedKecamatan,
    }.toList()..sort();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 560;
              final periodeControl = Row(
                children: [
                  Expanded(
                    child: _FilterPillButton(
                      icon: Icons.calendar_month_rounded,
                      label: _periodeLabel,
                      onTap: _pickPeriode,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _QuickFilterToggle(
                    label: 'Semua',
                    selected: _semuaPeriode,
                    onTap: () {
                      setState(() => _semuaPeriode = !_semuaPeriode);
                      _load();
                    },
                  ),
                ],
              );

              final kecamatanDropdown = _KecamatanDropdownPill(
                value: _selectedKecamatan,
                options: kecOptions,
                onChanged: (value) {
                  setState(() => _selectedKecamatan = value);
                  _load();
                },
              );

              if (wide) {
                return Row(
                  children: [
                    Expanded(flex: 6, child: periodeControl),
                    const SizedBox(width: 10),
                    Expanded(flex: 5, child: kecamatanDropdown),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  periodeControl,
                  const SizedBox(height: 8),
                  kecamatanDropdown,
                ],
              );
            },
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : _buildBody(context, _data!),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context, RekapKecamatanModel data) {
    final theme = Theme.of(context);
    final r = data.ringkasan;
    final kecLabel = (_selectedKecamatan?.trim().isNotEmpty == true)
        ? _selectedKecamatan!.trim()
        : (data.selectedKecamatan?.trim().isNotEmpty == true)
        ? data.selectedKecamatan!.trim()
        : 'Semua Kecamatan';

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            sliver: SliverList.list(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 600;
                    final cards = [
                      _KpiMetricCard(
                        title: "Rambu Solo' (Kerbau)",
                        metric: '${r.rambuSoloPesta} Pesta',
                        subMetric: formatRupiah(r.rambuSoloNominal),
                        iconWidget: const BuffaloIcon(
                          size: 32,
                          color: AppTheme.royalBlue,
                        ),
                      ),
                      _KpiMetricCard(
                        title: 'Rambu Tuka (Babi)',
                        metric: '${r.rambuTukaPesta} Pesta',
                        subMetric: formatRupiah(r.rambuTukaNominal),
                        iconWidget: const PigIcon(
                          size: 32,
                          color: AppTheme.royalBlue,
                        ),
                      ),
                      _KpiMetricCard(
                        title: 'Total Pesta',
                        metric: '${r.totalPesta} Pesta',
                        subMetric: '${r.kerbauCount + r.babiCount} Ekor Hewan',
                        iconWidget: const Icon(
                          Icons.groups_rounded,
                          size: 30,
                          color: AppTheme.royalBlue,
                        ),
                      ),
                      _TotalPenerimaanHeroCard(
                        title: 'Total Penerimaan',
                        amount: formatRupiah(r.totalPenerimaan),
                        subtitle: kecLabel,
                      ),
                    ];

                    if (wide) {
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < cards.length; i++) ...[
                              if (i > 0) const SizedBox(width: 10),
                              Expanded(child: cards[i]),
                            ],
                          ],
                        ),
                      );
                    }

                    return Column(
                      children: [
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: cards[0]),
                              const SizedBox(width: 10),
                              Expanded(child: cards[1]),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: cards[2]),
                              const SizedBox(width: 10),
                              Expanded(child: cards[3]),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Row(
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
                          Flexible(
                            child: Text(
                              'Data Penerimaan',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppTheme.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          CountPill(label: '${data.items.length}'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ViewModeToggle(
                      isTable: _viewTabel,
                      onChanged: (val) => setState(() => _viewTabel = val),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (data.items.isEmpty)
                  _EmptyPeriodBox(
                    message:
                        'Belum ada data penerimaan pajak pada $_periodeLabel'
                        '${_selectedKecamatan == null ? '' : ' di $_selectedKecamatan'}.',
                    showAllButton: !_semuaPeriode,
                    onShowAll: () {
                      setState(() => _semuaPeriode = true);
                      _load();
                    },
                  )
                else if (_viewTabel)
                  _buildKecamatanTable(theme, data.items)
                else
                  Column(
                    children: [
                      for (final item in data.items)
                        _KecamatanItemCard(
                          item: item,
                          onTap: () => _openDetail(item),
                        ),
                    ],
                  ),
                const SizedBox(height: 14),
                _buildKecamatanSummaryFooter(theme, kecLabel, r),
                const SizedBox(height: 14),
                _ReportActionBar(
                  exporting: _exporting,
                  onPrint: () => _export(printMode: true),
                  onExportPdf: () => _export(printMode: false),
                  onBack: () => Navigator.of(context).maybePop(),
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

  Widget _buildKecamatanTable(
    ThemeData theme,
    List<ItemRekapKecamatanModel> items,
  ) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const baseWidth = 750.0;
          final extra = constraints.maxWidth > baseWidth
              ? constraints.maxWidth - baseWidth
              : 0.0;
          final wNo = 44.0;
          final wTanggal = 104.0;
          final wNama = 180.0 + extra * 0.52;
          final wJenis = 148.0;
          final wNilai = 122.0;
          final wKet = 152.0 + extra * 0.48;

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  color: AppTheme.royalBlue,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(
                    children: [
                      _TableHeaderCell(
                        'No',
                        width: wNo,
                        align: TextAlign.center,
                      ),
                      _TableHeaderCell('Tanggal', width: wTanggal),
                      _TableHeaderCell('Nama Pesta', width: wNama),
                      _TableHeaderCell("Jenis Tangkean Sura'", width: wJenis),
                      _TableHeaderCell(
                        'Nilai Pajak',
                        width: wNilai,
                        align: TextAlign.right,
                      ),
                      _TableHeaderCell('Keterangan', width: wKet),
                    ],
                  ),
                ),
                for (var i = 0; i < items.length; i++)
                  _KecamatanTableRow(
                    item: items[i],
                    no: items[i].no > 0 ? items[i].no : i + 1,
                    even: i.isOdd,
                    wNo: wNo,
                    wTanggal: wTanggal,
                    wNama: wNama,
                    wJenis: wJenis,
                    wNilai: wNilai,
                    wKet: wKet,
                    onTap: () => _openDetail(items[i]),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildKecamatanSummaryFooter(
    ThemeData theme,
    String kecLabel,
    RingkasanKecamatanModel r,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppTheme.headerGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlueDeep.withValues(alpha: 0.2),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 600;
          final leftBlock = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.gold.withValues(alpha: 0.5),
                  ),
                ),
                child: const Icon(
                  Icons.calculate_rounded,
                  color: AppTheme.gold,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ringkasan',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: const Color(0xFFD6E6FF),
                      ),
                    ),
                    Text(
                      kecLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          final middleBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BuffaloIcon(size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${r.kerbauPesta} Pesta Kerbau • '
                      '${formatRupiah(r.kerbauNominal)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PigIcon(size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${r.babiPesta} Pesta Babi • '
                      '${formatRupiah(r.babiNominal)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );

          final rightBlock = Column(
            crossAxisAlignment: wide
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Text(
                'Total Penerimaan',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: const Color(0xFFD6E6FF),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: wide ? Alignment.centerRight : Alignment.centerLeft,
                child: Text(
                  formatRupiah(r.totalPenerimaan),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppTheme.gold,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          );

          if (wide) {
            return Row(
              children: [
                Expanded(flex: 3, child: leftBlock),
                Container(
                  width: 1,
                  height: 44,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: Colors.white.withValues(alpha: 0.2),
                ),
                Expanded(flex: 4, child: middleBlock),
                Container(
                  width: 1,
                  height: 44,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: Colors.white.withValues(alpha: 0.2),
                ),
                Expanded(flex: 3, child: rightBlock),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leftBlock,
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.2),
                ),
              ),
              middleBlock,
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.2),
                ),
              ),
              rightBlock,
            ],
          );
        },
      ),
    );
  }
}

class _KecamatanTableRow extends StatelessWidget {
  const _KecamatanTableRow({
    required this.item,
    required this.no,
    required this.even,
    required this.wNo,
    required this.wTanggal,
    required this.wNama,
    required this.wJenis,
    required this.wNilai,
    required this.wKet,
    required this.onTap,
  });

  final ItemRekapKecamatanModel item;
  final int no;
  final bool even;
  final double wNo;
  final double wTanggal;
  final double wNama;
  final double wJenis;
  final double wNilai;
  final double wKet;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgColor = even ? const Color(0xFFF2F7FF) : Colors.white;

    return Material(
      color: bgColor,
      child: InkWell(
        onTap: item.pestaId > 0 ? onTap : null,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppTheme.line, width: 0.8),
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: wNo,
                child: Text(
                  '$no',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(
                width: wTanggal,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    formatTanggal(item.tanggal),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.ink,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: wNama,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.namaPesta.isEmpty ? '-' : item.namaPesta,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                          fontSize: 13,
                        ),
                      ),
                      if (item.kecamatan.isNotEmpty)
                        Text(
                          '${item.kategoriLabel} • ${item.kecamatan}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppTheme.muted,
                            fontSize: 10.5,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: wJenis,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _TangkeanCell(text: item.jenisTangkeanSura),
                ),
              ),
              SizedBox(
                width: wNilai,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    formatRupiah(item.nilaiPajak),
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.royalBlueDeep,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: wKet,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    item.keterangan.trim().isEmpty
                        ? '-'
                        : item.keterangan.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KecamatanItemCard extends StatelessWidget {
  const _KecamatanItemCard({required this.item, required this.onTap});

  final ItemRekapKecamatanModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: item.pestaId > 0 ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.skyTint,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '${item.no}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppTheme.royalBlueDeep,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.namaPesta.isEmpty ? '-' : item.namaPesta,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatTanggal(item.tanggal)}'
                          '${item.kecamatan.isEmpty ? '' : ' • ${item.kecamatan}'}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatRupiah(item.nilaiPajak),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: AppTheme.royalBlue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  CountPill(label: item.kategoriLabel),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.iceCanvas,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppTheme.line),
                    ),
                    child: _TangkeanCell(text: item.jenisTangkeanSura),
                  ),
                ],
              ),
              if (item.keterangan.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  item.keterangan.trim(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab 1: Rekap Per Penyetor (Photo 3)
// ---------------------------------------------------------------------------

class _RekapPenyetorTab extends StatefulWidget {
  const _RekapPenyetorTab();

  @override
  State<_RekapPenyetorTab> createState() => _RekapPenyetorTabState();
}

class _RekapPenyetorTabState extends State<_RekapPenyetorTab>
    with AutomaticKeepAliveClientMixin {
  DateTime? _dari;
  DateTime? _sampai;
  String? _selectedKecamatan;
  List<String> _kecamatanOptions = const [];
  bool _viewTabel = true;
  bool _loading = true;
  bool _exporting = false;
  bool _openingStruk = false;
  String? _error;
  RekapPenyetorModel? _data;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _dari = DateTime(now.year, now.month, 1);
    _sampai = DateTime(now.year, now.month + 1, 0);
    _load();
    _loadKecamatanOptions();
  }

  bool get _isSemuaPeriode => _dari == null && _sampai == null;

  bool get _isBulanIni {
    if (_dari == null || _sampai == null) return false;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 0);
    return _dari!.year == start.year &&
        _dari!.month == start.month &&
        _dari!.day == start.day &&
        _sampai!.year == end.year &&
        _sampai!.month == end.month &&
        _sampai!.day == end.day;
  }

  String get _periodeDisplay {
    if (_dari == null && _sampai == null) return 'Periode: Semua Periode';
    if (_dari != null && _sampai != null) {
      return 'Periode: ${_formatDdMmYyyy(_dari!)} – ${_formatDdMmYyyy(_sampai!)}';
    }
    if (_dari != null) return 'Periode: Mulai ${_formatDdMmYyyy(_dari!)}';
    return 'Periode: Sampai ${_formatDdMmYyyy(_sampai!)}';
  }

  String get _periodeExportLabel {
    if (_dari == null && _sampai == null) return 'Semua Periode';
    if (_dari != null && _sampai != null) {
      return '${_formatDdMmYyyy(_dari!)} s/d ${_formatDdMmYyyy(_sampai!)}';
    }
    if (_dari != null) return 'Mulai ${_formatDdMmYyyy(_dari!)}';
    return 'Sampai ${_formatDdMmYyyy(_sampai!)}';
  }

  Future<void> _loadKecamatanOptions() async {
    try {
      final res = await context
          .read<OperasionalRepository>()
          .getRekapKecamatan();
      if (!mounted) return;
      _mergeKecamatanOptions(res.kecamatanList);
    } catch (_) {
      // Abaikan jika gagal memuat daftar kecamatan latar belakang.
    }
  }

  void _mergeKecamatanOptions(Iterable<String> additions) {
    final merged = <String>{
      ..._kecamatanOptions,
      ...additions.map((e) => e.trim()).where((e) => e.isNotEmpty),
      ?_selectedKecamatan,
    }.toList()..sort();
    if (mounted) {
      setState(() => _kecamatanOptions = merged);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<OperasionalRepository>().getRekapPenyetor(
        dari: _dari,
        sampai: _sampai,
        kecamatan: _selectedKecamatan,
      );
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
      _mergeKecamatanOptions(data.items.map((item) => item.kecamatan));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException
            ? error.message
            : 'Gagal memuat rekap penyetor.';
        _loading = false;
      });
    }
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final initialRange = DateTimeRange(
      start: _dari ?? DateTime(now.year, now.month, 1),
      end: _sampai ?? now,
    );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: initialRange,
      helpText: 'Pilih Rentang Tanggal',
      saveText: 'Terapkan',
    );
    if (picked == null) return;
    setState(() {
      _dari = picked.start;
      _sampai = picked.end;
    });
    _load();
  }

  void _setBulanIni() {
    final now = DateTime.now();
    setState(() {
      _dari = DateTime(now.year, now.month, 1);
      _sampai = DateTime(now.year, now.month + 1, 0);
    });
    _load();
  }

  void _setSemuaPeriode() {
    setState(() {
      _dari = null;
      _sampai = null;
    });
    _load();
  }

  Future<void> _openTransaksiStruk(ItemRekapPenyetorModel item) async {
    if (_openingStruk) return;
    final kode = item.kodeStruk.trim();
    if (kode.isEmpty) {
      showMessage(context, 'Kode struk transaksi belum tersedia.');
      return;
    }

    setState(() => _openingStruk = true);
    try {
      final trx = await context
          .read<OperasionalRepository>()
          .getTransaksiByKode(kode);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => StrukPage(transaksi: trx)),
      );
    } catch (error) {
      if (!mounted) return;
      showMessage(
        context,
        error is ApiException
            ? error.message
            : 'Gagal membuka struk transaksi $kode.',
      );
    } finally {
      if (mounted) setState(() => _openingStruk = false);
    }
  }

  Future<void> _export({required bool printMode}) async {
    final data = _data;
    if (data == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final dibuatOleh = _safeNamaPengguna(context);
      final namaDinas = _safeNamaDinas(context);
      if (printMode) {
        await LaporanExportService.printRekapPenyetor(
          data,
          periodeLabel: _periodeExportLabel,
          dibuatOleh: dibuatOleh,
          namaDinas: namaDinas,
        );
      } else {
        await LaporanExportService.shareRekapPenyetorPdf(
          data,
          periodeLabel: _periodeExportLabel,
          dibuatOleh: dibuatOleh,
          namaDinas: namaDinas,
        );
      }
    } catch (_) {
      if (mounted) showMessage(context, 'Gagal membuat laporan penyetor.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FilterPillButton(
                icon: Icons.date_range_rounded,
                label: _periodeDisplay,
                onTap: _pickRange,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _QuickFilterToggle(
                    label: 'Bulan Ini',
                    selected: _isBulanIni,
                    onTap: _setBulanIni,
                  ),
                  _QuickFilterToggle(
                    label: 'Semua',
                    selected: _isSemuaPeriode,
                    onTap: _setSemuaPeriode,
                  ),
                  SizedBox(
                    width: 205,
                    child: _KecamatanDropdownPill(
                      value: _selectedKecamatan,
                      options: _kecamatanOptions,
                      compact: true,
                      onChanged: (value) {
                        setState(() => _selectedKecamatan = value);
                        _load();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_openingStruk) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : _buildBody(context, _data!),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context, RekapPenyetorModel data) {
    final theme = Theme.of(context);
    final r = data.ringkasan;

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            sliver: SliverList.list(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 560;
                    final kerbauCard = _PenyetorKpiCard(
                      title: 'Kerbau',
                      countText: '${r.kerbauCount} Orang',
                      totalText: 'Total : ${formatRupiah(r.kerbauTotal)}',
                      iconWidget: const BuffaloIcon(
                        size: 32,
                        color: AppTheme.royalBlue,
                      ),
                    );
                    final babiCard = _PenyetorKpiCard(
                      title: 'Babi',
                      countText: '${r.babiCount} Orang',
                      totalText: 'Total : ${formatRupiah(r.babiTotal)}',
                      iconWidget: const PigIcon(
                        size: 32,
                        color: AppTheme.royalBlue,
                      ),
                    );
                    final totalCard = _TotalPenerimaanHeroCard(
                      title: 'Total Penerimaan',
                      amount: formatRupiah(r.totalPenerimaan),
                      subtitle: '${r.totalTransaksi} Transaksi Lunas',
                    );

                    if (wide) {
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: kerbauCard),
                            const SizedBox(width: 10),
                            Expanded(child: babiCard),
                            const SizedBox(width: 10),
                            Expanded(child: totalCard),
                          ],
                        ),
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: kerbauCard),
                              const SizedBox(width: 10),
                              Expanded(child: babiCard),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        totalCard,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Row(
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
                          Flexible(
                            child: Text(
                              'Daftar Penyetor',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppTheme.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          CountPill(label: '${data.items.length}'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ViewModeToggle(
                      isTable: _viewTabel,
                      onChanged: (val) => setState(() => _viewTabel = val),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (data.items.isEmpty)
                  _EmptyPeriodBox(
                    message:
                        'Belum ada transaksi penyetor pada rentang yang dipilih.',
                    showAllButton: !_isSemuaPeriode,
                    onShowAll: _setSemuaPeriode,
                  )
                else if (_viewTabel)
                  _buildPenyetorTable(theme, data.items)
                else
                  Column(
                    children: [
                      for (final item in data.items)
                        _PenyetorItemCard(
                          item: item,
                          onTap: () => _openTransaksiStruk(item),
                        ),
                    ],
                  ),
                const SizedBox(height: 14),
                _buildRingkasanRekapCard(theme, r),
                const SizedBox(height: 14),
                _ReportActionBar(
                  exporting: _exporting,
                  onPrint: () => _export(printMode: true),
                  onExportPdf: () => _export(printMode: false),
                  onBack: () => Navigator.of(context).maybePop(),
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

  Widget _buildPenyetorTable(
    ThemeData theme,
    List<ItemRekapPenyetorModel> items,
  ) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const baseWidth = 850.0;
          final extra = constraints.maxWidth > baseWidth
              ? constraints.maxWidth - baseWidth
              : 0.0;
          final wNo = 44.0;
          final wTanggal = 102.0;
          final wPenyetor = 168.0 + extra * 0.5;
          final wJenis = 148.0;
          final wTarif = 116.0;
          final wNilai = 116.0;
          final wKet = 156.0 + extra * 0.5;

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  color: AppTheme.royalBlue,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(
                    children: [
                      _TableHeaderCell(
                        'No',
                        width: wNo,
                        align: TextAlign.center,
                      ),
                      _TableHeaderCell('Tanggal', width: wTanggal),
                      _TableHeaderCell('Nama Penyetor', width: wPenyetor),
                      _TableHeaderCell("Jenis Tangkean Sura'", width: wJenis),
                      _TableHeaderCell(
                        'Tarif Pajak',
                        width: wTarif,
                        align: TextAlign.right,
                      ),
                      _TableHeaderCell(
                        'Nilai Pajak',
                        width: wNilai,
                        align: TextAlign.right,
                      ),
                      _TableHeaderCell('Keterangan', width: wKet),
                    ],
                  ),
                ),
                for (var i = 0; i < items.length; i++)
                  _PenyetorTableRow(
                    item: items[i],
                    no: items[i].no > 0 ? items[i].no : i + 1,
                    even: i.isOdd,
                    wNo: wNo,
                    wTanggal: wTanggal,
                    wPenyetor: wPenyetor,
                    wJenis: wJenis,
                    wTarif: wTarif,
                    wNilai: wNilai,
                    wKet: wKet,
                    onTap: () => _openTransaksiStruk(items[i]),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRingkasanRekapCard(ThemeData theme, RingkasanPenyetorModel r) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.skyTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.royalBlue.withValues(alpha: 0.22)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 540;
          final leftTitle = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: AppTheme.line),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: AppTheme.royalBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Ringkasan Rekap',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppTheme.royalBlueDeep,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          );

          final breakdown = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const BuffaloIcon(size: 18, color: AppTheme.royalBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Kerbau : ${r.kerbauCount} Orang x '
                      '${formatRupiah(r.kerbauTarif)} = '
                      '${formatRupiah(r.kerbauTotal)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const PigIcon(size: 18, color: AppTheme.royalBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Babi : ${r.babiCount} Orang x '
                      '${formatRupiah(r.babiTarif)} = '
                      '${formatRupiah(r.babiTotal)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(
                    'Total Penerimaan',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: AppTheme.royalBlueDeep,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.royalBlueDeep,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      formatRupiah(r.totalPenerimaan),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );

          if (wide) {
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 170, child: Center(child: leftTitle)),
                  Container(
                    width: 2.5,
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppTheme.royalBlue,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Expanded(child: breakdown),
                ],
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leftTitle,
              Container(
                height: 2,
                width: double.infinity,
                margin: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.royalBlue.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              breakdown,
            ],
          );
        },
      ),
    );
  }
}

class _PenyetorTableRow extends StatelessWidget {
  const _PenyetorTableRow({
    required this.item,
    required this.no,
    required this.even,
    required this.wNo,
    required this.wTanggal,
    required this.wPenyetor,
    required this.wJenis,
    required this.wTarif,
    required this.wNilai,
    required this.wKet,
    required this.onTap,
  });

  final ItemRekapPenyetorModel item;
  final int no;
  final bool even;
  final double wNo;
  final double wTanggal;
  final double wPenyetor;
  final double wJenis;
  final double wTarif;
  final double wNilai;
  final double wKet;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgColor = even ? const Color(0xFFF2F7FF) : Colors.white;

    return Material(
      color: bgColor,
      child: InkWell(
        onTap: item.kodeStruk.trim().isNotEmpty ? onTap : null,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppTheme.line, width: 0.8),
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: wNo,
                child: Text(
                  '$no',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(
                width: wTanggal,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    formatTanggal(item.tanggal),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.ink,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: wPenyetor,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.namaPenyetor.isEmpty ? '-' : item.namaPenyetor,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                          fontSize: 13,
                        ),
                      ),
                      if (item.kodeStruk.trim().isNotEmpty)
                        Text(
                          item.kodeStruk.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppTheme.royalBlueMid,
                            fontSize: 10.5,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: wJenis,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _TangkeanCell(text: item.jenisTangkeanSura),
                ),
              ),
              SizedBox(
                width: wTarif,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    formatRupiah(item.tarifPajak),
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: wNilai,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    formatRupiah(item.nilaiPajak),
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.royalBlueDeep,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: wKet,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    item.keterangan.trim().isEmpty
                        ? (item.namaPesta.trim().isEmpty
                              ? '-'
                              : item.namaPesta.trim())
                        : item.keterangan.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PenyetorItemCard extends StatelessWidget {
  const _PenyetorItemCard({required this.item, required this.onTap});

  final ItemRekapPenyetorModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: item.kodeStruk.trim().isNotEmpty ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.skyTint,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '${item.no}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppTheme.royalBlueDeep,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.namaPenyetor.isEmpty ? '-' : item.namaPenyetor,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatTanggal(item.tanggal)}'
                          '${item.kodeStruk.isEmpty ? '' : ' • ${item.kodeStruk}'}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatRupiah(item.nilaiPajak),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: AppTheme.royalBlue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.skyTint,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: _TangkeanCell(text: item.jenisTangkeanSura),
                  ),
                  CountPill(label: 'Tarif: ${formatRupiah(item.tarifPajak)}'),
                  if (item.kecamatan.trim().isNotEmpty)
                    CountPill(label: item.kecamatan.trim()),
                ],
              ),
              if (item.keterangan.trim().isNotEmpty ||
                  item.namaPesta.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  item.keterangan.trim().isNotEmpty
                      ? item.keterangan.trim()
                      : item.namaPesta.trim(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab 2: Ringkasan & Rekonsiliasi QRISGate
// ---------------------------------------------------------------------------

class _RingkasanTab extends StatefulWidget {
  const _RingkasanTab({required this.readOnly});

  final bool readOnly;

  @override
  State<_RingkasanTab> createState() => _RingkasanTabState();
}

class _RingkasanTabState extends State<_RingkasanTab>
    with AutomaticKeepAliveClientMixin {
  late DateTime _dari;
  late DateTime _sampai;
  bool _loading = true;
  String? _error;
  LaporanModel? _laporan;

  @override
  bool get wantKeepAlive => true;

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
    super.build(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: _FilterPillButton(
                  icon: Icons.event_outlined,
                  label: formatTanggal(_dari),
                  onTap: () => _pick(isDari: true),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  's/d',
                  style: TextStyle(
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: _FilterPillButton(
                  icon: Icons.event_available_outlined,
                  label: formatTanggal(_sampai),
                  onTap: () => _pick(isDari: false),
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
    );
  }

  Widget _buildBody(BuildContext context, LaporanModel laporan) {
    final theme = Theme.of(context);
    final rekonsiliasi = laporan.rekonsiliasi;

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            sliver: SliverList.list(
              children: [
                if (widget.readOnly)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.warningSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.gold.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.visibility_outlined,
                          color: AppTheme.warning,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Mode baca: laporan hanya dapat dilihat.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF5E4200),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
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
                          formatRupiah(laporan.totalNominal),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _Count(
                              label: 'Lunas',
                              value: laporan.jumlahLunas,
                              color: AppTheme.gold,
                            ),
                          ),
                          Expanded(
                            child: _Count(
                              label: 'Menunggu',
                              value: laporan.jumlahPending,
                              color: Colors.white,
                            ),
                          ),
                          Expanded(
                            child: _Count(
                              label: 'Void',
                              value: laporan.jumlahVoid,
                              color: const Color(0xFFFFB4B4),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Per jenis hewan',
                  children: laporan.perJenis.isEmpty
                      ? const [Text('Belum ada transaksi lunas.')]
                      : laporan.perJenis.entries.map((entry) {
                          final lower = entry.key.toLowerCase();
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                if (lower.contains('kerbau')) ...[
                                  const BuffaloIcon(
                                    size: 18,
                                    color: AppTheme.royalBlue,
                                  ),
                                  const SizedBox(width: 8),
                                ] else if (lower.contains('babi')) ...[
                                  const PigIcon(
                                    size: 18,
                                    color: AppTheme.royalBlue,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Text(
                                    entry.key,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ),
                                Text(
                                  formatRupiah(entry.value),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: AppTheme.ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Per metode bayar',
                  children: laporan.perMetode.isEmpty
                      ? const [Text('Belum ada transaksi lunas.')]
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
                      value:
                          '${rekonsiliasi.jumlahPembayaranGateway} transaksi',
                    ),
                    InfoRow(
                      label: 'Lunas tanpa gateway',
                      value:
                          '${rekonsiliasi.jumlahLunasTanpaGateway} transaksi',
                    ),
                    if (rekonsiliasi.kelebihanBayar > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Ada ${formatRupiah(rekonsiliasi.kelebihanBayar)} dana di '
                          'luar pajak + kode unik. Periksa rekening sebelum menandai '
                          'kelebihan bayar.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.danger,
                          ),
                        ),
                      ),
                    if (rekonsiliasi.jumlahPembayaranGateway == 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Belum ada pembayaran QRISGate pada rentang ini.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.muted,
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Kode unik Rp 1–20 adalah bagian dari total transfer, bukan '
                        'pajak resmi dan bukan kelebihan bayar.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.muted,
                        ),
                      ),
                    ),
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
}

// ---------------------------------------------------------------------------
// Tab 3: Bulanan & Acara (Per Acara + Rekap Bulanan/Tahunan)
// ---------------------------------------------------------------------------

class _BulananDanAcaraTab extends StatefulWidget {
  const _BulananDanAcaraTab();

  @override
  State<_BulananDanAcaraTab> createState() => _BulananDanAcaraTabState();
}

class _BulananDanAcaraTabState extends State<_BulananDanAcaraTab>
    with AutomaticKeepAliveClientMixin {
  String _subTab = 'rekap';

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'rekap',
                  icon: Icon(Icons.calendar_view_month_rounded, size: 17),
                  label: Text('Rekap Bulanan'),
                ),
                ButtonSegment(
                  value: 'acara',
                  icon: Icon(Icons.celebration_rounded, size: 17),
                  label: Text('Per Acara'),
                ),
              ],
              selected: {_subTab},
              onSelectionChanged: (value) {
                setState(() => _subTab = value.first);
              },
            ),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _subTab == 'rekap' ? 0 : 1,
            children: const [_RekapTab(), _PerAcaraTab()],
          ),
        ),
      ],
    );
  }
}

class _PerAcaraTab extends StatefulWidget {
  const _PerAcaraTab();

  @override
  State<_PerAcaraTab> createState() => _PerAcaraTabState();
}

class _PerAcaraTabState extends State<_PerAcaraTab>
    with AutomaticKeepAliveClientMixin {
  final _search = TextEditingController();
  Timer? _debounce;
  bool _loading = true;
  String? _error;
  List<PestaModel> _semua = const [];
  String _filter = 'SEMUA';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await context
          .read<OperasionalRepository>()
          .getLaporanDaftarPesta(
            q: _search.text.trim().isEmpty ? null : _search.text.trim(),
            kategori: _filter == 'SEMUA' ? null : _filter,
          );
      if (!mounted) return;
      setState(() {
        _semua = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException ? error.message : 'Gagal memuat pesta.';
        _loading = false;
      });
    }
  }

  void _onSearch(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _load);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onChanged: _onSearch,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              hintText: 'Cari nama pesta, pemilik, atau surat izin',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _search.clear();
                        _load();
                      },
                      icon: const Icon(Icons.clear),
                    ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              _filterChip('SEMUA', 'Semua'),
              const SizedBox(width: 8),
              _filterChip(PestaModel.kategoriRambuSolo, 'Rambu Solo'),
              const SizedBox(width: 8),
              _filterChip(PestaModel.kategoriRambuTuka, 'Rambu Tuka'),
              const SizedBox(width: 8),
              _filterChip('TANPA_KATEGORI', 'Belum ditentukan'),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : _semua.isEmpty
              ? RefreshIndicator(
                  onRefresh: _load,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: const [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            SizedBox.shrink(),
                            EmptyState(
                              message: 'Belum ada pesta yang cocok.',
                              icon: Icons.event_busy_outlined,
                            ),
                            KatongkonanWaveFooter(),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        sliver: SliverList.builder(
                          itemCount: _semua.length,
                          itemBuilder: (context, index) {
                            final pesta = _semua[index];
                            final isSolo =
                                pesta.kategori == PestaModel.kategoriRambuSolo;
                            final isTuka =
                                pesta.kategori == PestaModel.kategoriRambuTuka;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => LaporanAcaraDetailPage(
                                        pestaId: pesta.serverId ?? pesta.id,
                                        judul: pesta.namaPesta,
                                      ),
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: AppTheme.skyTint,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: AppTheme.royalBlue
                                                .withValues(alpha: 0.14),
                                          ),
                                        ),
                                        child: Center(
                                          child: isSolo
                                              ? const BuffaloIcon(
                                                  size: 24,
                                                  color: AppTheme.royalBlue,
                                                )
                                              : isTuka
                                              ? const PigIcon(
                                                  size: 24,
                                                  color: AppTheme.royalBlue,
                                                )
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
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              pesta.namaPesta,
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                    color: AppTheme.ink,
                                                  ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${pesta.namaPemilik} • '
                                              '${formatTanggal(pesta.tanggalAcara)}',
                                              style: theme.textTheme.bodySmall,
                                            ),
                                            const SizedBox(height: 6),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 6,
                                              children: [
                                                CountPill(
                                                  label: pesta.kategoriLabel,
                                                ),
                                                CountPill(
                                                  label:
                                                      '${pesta.jumlahTransaksi} transaksi',
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: AppTheme.muted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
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
                ),
        ),
      ],
    );
  }

  Widget _filterChip(String value, String label) {
    return FilterChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) {
        setState(() => _filter = value);
        _load();
      },
    );
  }
}

class _RekapTab extends StatefulWidget {
  const _RekapTab();

  @override
  State<_RekapTab> createState() => _RekapTabState();
}

class _RekapTabState extends State<_RekapTab>
    with AutomaticKeepAliveClientMixin {
  String _mode = 'bulan';
  int _tahun = DateTime.now().year;
  bool _loading = true;
  String? _error;
  LaporanRekapModel? _rekap;
  bool _exporting = false;

  @override
  bool get wantKeepAlive => true;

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
      final dari = _mode == 'tahun'
          ? DateTime(_tahun - 4, 1, 1)
          : DateTime(_tahun, 1, 1);
      final sampai = DateTime(_tahun, 12, 31);
      final rekap = await context.read<OperasionalRepository>().getLaporanRekap(
        mode: _mode,
        dari: dari,
        sampai: sampai,
      );
      if (!mounted) return;
      setState(() {
        _rekap = rekap;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException ? error.message : 'Gagal memuat rekap.';
        _loading = false;
      });
    }
  }

  Future<void> _export(bool pdf) async {
    final rekap = _rekap;
    if (rekap == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final dibuatOleh = _safeNamaPengguna(context);
      if (pdf) {
        await LaporanExportService.shareRekapPdf(
          rekap,
          null,
          dibuatOleh: dibuatOleh,
        );
      } else {
        await LaporanExportService.shareRekapExcel(
          rekap,
          null,
          dibuatOleh: dibuatOleh,
        );
      }
    } catch (_) {
      if (mounted) showMessage(context, 'Gagal membuat berkas laporan.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _bukaRincian(PeriodeRekapModel periode, {String? kategori}) {
    final rekap = _rekap;
    if (rekap == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RekapAcaraPage(
          rekap: rekap,
          mode: rekap.mode,
          periode: periode.key,
          label: periode.label,
          kategori: kategori,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'bulan', label: Text('Bulanan')),
                    ButtonSegment(value: 'tahun', label: Text('Tahunan')),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (value) {
                    setState(() => _mode = value.first);
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.line),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _tahun,
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _tahun = value);
                      _load();
                    },
                    items: [
                      for (var year = DateTime.now().year; year >= 2020; year--)
                        DropdownMenuItem(value: year, child: Text('$year')),
                    ],
                  ),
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
              : _buildBody(context, theme, _rekap!),
        ),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context,
    ThemeData theme,
    LaporanRekapModel rekap,
  ) {
    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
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
                          const Icon(
                            Icons.monetization_on_rounded,
                            color: AppTheme.gold,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Total pemasukan lunas',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: const Color(0xFFD6E6FF),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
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
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatRupiah(rekap.total.total),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${rekap.total.jumlahTransaksi} transaksi lunas',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFFD6E6FF),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          _TotalKategori(
                            label: 'Rambu Solo',
                            total: rekap.total
                                .untuk(PestaModel.kategoriRambuSolo)
                                .total,
                            color: AppTheme.gold,
                            icon: const BuffaloIcon(
                              size: 15,
                              color: AppTheme.gold,
                            ),
                          ),
                          _TotalKategori(
                            label: 'Rambu Tuka',
                            total: rekap.total
                                .untuk(PestaModel.kategoriRambuTuka)
                                .total,
                            color: const Color(0xFF9EC5FF),
                            icon: const PigIcon(
                              size: 15,
                              color: Color(0xFF9EC5FF),
                            ),
                          ),
                          _TotalKategori(
                            label: 'Belum ditentukan',
                            total: rekap.total.untuk('TANPA_KATEGORI').total,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (rekap.periode.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada pemasukan pada rentang ini.'),
                    ),
                  )
                else
                  ...rekap.periode.map(
                    (periode) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _PeriodeCard(
                        periode: periode,
                        onTap: () => _bukaRincian(periode),
                        onTapKategori: (kategori) =>
                            _bukaRincian(periode, kategori: kategori),
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  'Angka mengikuti tanggal pembayaran dan zona waktu perangkat. '
                  'Satu acara bisa muncul di beberapa periode.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.muted,
                  ),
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
}

class _PeriodeCard extends StatelessWidget {
  const _PeriodeCard({
    required this.periode,
    required this.onTap,
    required this.onTapKategori,
  });

  final PeriodeRekapModel periode;
  final VoidCallback onTap;
  final ValueChanged<String> onTapKategori;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kategori = [
      (
        'RAMBU_SOLO',
        'Rambu Solo',
        periode.untuk('RAMBU_SOLO').total,
        AppTheme.royalBlue,
        const BuffaloIcon(size: 15, color: AppTheme.royalBlue) as Widget?,
      ),
      (
        'RAMBU_TUKA',
        'Rambu Tuka',
        periode.untuk('RAMBU_TUKA').total,
        AppTheme.royalBlueMid,
        const PigIcon(size: 15, color: AppTheme.royalBlueMid) as Widget?,
      ),
      (
        'TANPA_KATEGORI',
        'Belum ditentukan',
        periode.untuk('TANPA_KATEGORI').total,
        AppTheme.muted,
        null,
      ),
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            onTap: onTap,
            title: Text(
              periode.label,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            subtitle: Text('${periode.jumlahTransaksi} transaksi lunas'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  formatRupiah(periode.total),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.royalBlue,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
          const Divider(height: 1),
          for (final item in kategori)
            InkWell(
              onTap: () => onTapKategori(item.$1),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    if (item.$5 != null)
                      item.$5!
                    else
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 3.5),
                        decoration: BoxDecoration(
                          color: item.$4,
                          shape: BoxShape.circle,
                        ),
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(item.$2, style: theme.textTheme.bodySmall),
                    ),
                    Text(
                      formatRupiah(item.$3),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: theme.colorScheme.outline,
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _TotalKategori extends StatelessWidget {
  const _TotalKategori({
    required this.label,
    required this.total,
    required this.color,
    this.icon,
  });

  final String label;
  final int total;
  final Color color;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                icon!,
                const SizedBox(width: 5),
              ] else ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: const Color(0xFFD6E6FF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            formatRupiah(total),
            style: theme.textTheme.titleSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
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

// ---------------------------------------------------------------------------
// Shared polished components for Tab 0 & Tab 1
// ---------------------------------------------------------------------------

class _FilterPillButton extends StatelessWidget {
  const _FilterPillButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.line),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppTheme.royalBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                    fontSize: 13,
                  ),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: AppTheme.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickFilterToggle extends StatelessWidget {
  const _QuickFilterToggle({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.royalBlue : AppTheme.skyTint,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppTheme.royalBlue : AppTheme.line,
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppTheme.royalBlueDeep,
            ),
          ),
        ),
      ),
    );
  }
}

class _KecamatanDropdownPill extends StatelessWidget {
  const _KecamatanDropdownPill({
    required this.value,
    required this.options,
    required this.onChanged,
    this.compact = false,
  });

  final String? value;
  final List<String> options;
  final ValueChanged<String?> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final safeValue = (value != null && options.contains(value)) ? value : null;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 1 : 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.location_on_outlined,
            size: 17,
            color: AppTheme.royalBlue,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                isExpanded: true,
                isDense: compact,
                value: safeValue,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: AppTheme.muted,
                ),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                  fontSize: 13,
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text(
                      'Semua Kecamatan',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  for (final kec in options)
                    DropdownMenuItem<String?>(
                      value: kec,
                      child: Text(kec, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiMetricCard extends StatelessWidget {
  const _KpiMetricCard({
    required this.title,
    required this.metric,
    required this.subMetric,
    required this.iconWidget,
  });

  final String title;
  final String metric;
  final String subMetric;
  final Widget iconWidget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.skyTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.royalBlue.withValues(alpha: 0.12),
                  ),
                ),
                child: Center(child: iconWidget),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              metric,
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppTheme.ink,
                fontWeight: FontWeight.w800,
                fontSize: 17,
              ),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              subMetric,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppTheme.royalBlue,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PenyetorKpiCard extends StatelessWidget {
  const _PenyetorKpiCard({
    required this.title,
    required this.countText,
    required this.totalText,
    required this.iconWidget,
  });

  final String title;
  final String countText;
  final String totalText;
  final Widget iconWidget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.skyTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.royalBlue.withValues(alpha: 0.12),
                  ),
                ),
                child: Center(child: iconWidget),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppTheme.muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        countText,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppTheme.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.skyTint,
              borderRadius: BorderRadius.circular(999),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                totalText,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppTheme.royalBlueDeep,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalPenerimaanHeroCard extends StatelessWidget {
  const _TotalPenerimaanHeroCard({
    required this.title,
    required this.amount,
    this.subtitle,
  });

  final String title;
  final String amount;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: AppTheme.headerGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlueDeep.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.gold.withValues(alpha: 0.5),
                  ),
                ),
                child: const Icon(
                  Icons.monetization_on_rounded,
                  color: AppTheme.gold,
                  size: 20,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: theme.textTheme.titleLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppTheme.gold,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({required this.isTable, required this.onChanged});

  final bool isTable;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toggleButton(
            context,
            icon: Icons.table_chart_rounded,
            label: 'Tabel',
            active: isTable,
            onTap: () => onChanged(true),
          ),
          const SizedBox(width: 2),
          _toggleButton(
            context,
            icon: Icons.view_agenda_rounded,
            label: 'Kartu',
            active: !isTable,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }

  Widget _toggleButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Material(
      color: active ? AppTheme.royalBlue : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: active ? Colors.white : AppTheme.muted,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: active ? Colors.white : AppTheme.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TableHeaderCell extends StatelessWidget {
  const _TableHeaderCell(
    this.label, {
    required this.width,
    this.align = TextAlign.left,
  });

  final String label;
  final double width;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          label,
          textAlign: align,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 11.5,
          ),
        ),
      ),
    );
  }
}

class _TangkeanCell extends StatelessWidget {
  const _TangkeanCell({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final lower = text.toLowerCase();
    final hasKerbau = lower.contains('kerbau');
    final hasBabi = lower.contains('babi');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasKerbau) ...[
          const BuffaloIcon(size: 16, color: AppTheme.royalBlue),
          const SizedBox(width: 4),
        ],
        if (hasBabi) ...[
          const PigIcon(size: 16, color: AppTheme.royalBlue),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            text.trim().isEmpty ? '-' : text.trim(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyPeriodBox extends StatelessWidget {
  const _EmptyPeriodBox({
    required this.message,
    required this.showAllButton,
    required this.onShowAll,
  });

  final String message;
  final bool showAllButton;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppTheme.skyTint,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.line),
            ),
            child: const Icon(
              Icons.inbox_outlined,
              size: 26,
              color: AppTheme.royalBlue,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppTheme.muted),
          ),
          if (showAllButton) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onShowAll,
              icon: const Icon(Icons.all_inclusive_rounded, size: 17),
              label: const Text('Tampilkan Semua Periode'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReportActionBar extends StatelessWidget {
  const _ReportActionBar({
    required this.exporting,
    required this.onPrint,
    required this.onExportPdf,
    required this.onBack,
  });

  final bool exporting;
  final VoidCallback onPrint;
  final VoidCallback onExportPdf;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final printBtn = OutlinedButton.icon(
      onPressed: exporting ? null : onPrint,
      icon: exporting
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.print_rounded, size: 18),
      label: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('Cetak Laporan'),
      ),
    );

    final pdfBtn = OutlinedButton.icon(
      onPressed: exporting ? null : onExportPdf,
      icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
      label: const FittedBox(fit: BoxFit.scaleDown, child: Text('Export PDF')),
    );

    final backBtn = FilledButton.icon(
      onPressed: onBack,
      icon: const Icon(Icons.arrow_back_rounded, size: 18),
      label: const Text('Kembali'),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 560) {
          return Row(
            children: [
              Expanded(child: printBtn),
              const SizedBox(width: 10),
              Expanded(child: pdfBtn),
              const SizedBox(width: 10),
              Expanded(child: backBtn),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: printBtn),
                const SizedBox(width: 10),
                Expanded(child: pdfBtn),
              ],
            ),
            const SizedBox(height: 10),
            backBtn,
          ],
        );
      },
    );
  }
}
