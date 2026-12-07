import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/laporan_model.dart';
import '../../../data/models/laporan_rekap_model.dart';
import '../../../data/models/pesta_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../auth/bloc/auth_bloc.dart';
import 'laporan_acara_detail_page.dart';
import 'rekap_acara_page.dart';
import '../services/laporan_export_service.dart';
import 'widgets.dart';

class LaporanPage extends StatelessWidget {
  const LaporanPage({super.key, this.readOnly = false});

  /// Mode pimpinan: hanya melihat, tanpa aksi operasional.
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Laporan'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Ringkasan'),
              Tab(text: 'Per Acara'),
              Tab(text: 'Rekap'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _RingkasanTab(readOnly: readOnly),
            const _PerAcaraTab(),
            const _RekapTab(),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab ringkasan (laporan lama, dihitung dari cache lokal)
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
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Tab per acara
// ---------------------------------------------------------------------------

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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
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
              ? const EmptyState(
                  message: 'Belum ada pesta yang cocok.',
                  icon: Icons.event_busy_outlined,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: _semua.length,
                    itemBuilder: (context, index) {
                      final pesta = _semua[index];
                      return Card(
                        child: ListTile(
                          title: Text(
                            pesta.namaPesta,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${pesta.namaPemilik} • '
                            '${formatTanggal(pesta.tanggalAcara)}\n'
                            '${pesta.kategoriLabel} • '
                            '${pesta.jumlahTransaksi} transaksi',
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.chevron_right),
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
                        ),
                      );
                    },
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

// ---------------------------------------------------------------------------
// Tab rekap
// ---------------------------------------------------------------------------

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

  String? _namaPengguna() {
    final user = context.read<AuthBloc>().state.user;
    if (user == null) return null;
    final nama = (user.name ?? '').trim();
    return nama.isEmpty ? user.email : nama;
  }

  Future<void> _export(bool pdf) async {
    final rekap = _rekap;
    if (rekap == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      if (pdf) {
        await LaporanExportService.shareRekapPdf(
          rekap,
          null,
          dibuatOleh: _namaPengguna(),
        );
      } else {
        await LaporanExportService.shareRekapExcel(
          rekap,
          null,
          dibuatOleh: _namaPengguna(),
        );
      }
    } catch (error) {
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              SegmentedButton<String>(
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
              const Spacer(),
              DropdownButton<int>(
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
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
                          'Total pemasukan lunas',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      PopupMenuButton<String>(
                        enabled: !_exporting,
                        onSelected: (value) => _export(value == 'pdf'),
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'pdf',
                            child: Text('Ekspor PDF'),
                          ),
                          PopupMenuItem(
                            value: 'excel',
                            child: Text('Ekspor Excel'),
                          ),
                        ],
                        icon: _exporting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.ios_share_outlined),
                      ),
                    ],
                  ),
                  Text(
                    formatRupiah(rekap.total.total),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${rekap.total.jumlahTransaksi} transaksi lunas',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      _TotalKategori(
                        label: 'Rambu Solo',
                        total: rekap.total
                            .untuk(PestaModel.kategoriRambuSolo)
                            .total,
                        color: theme.colorScheme.primary,
                      ),
                      _TotalKategori(
                        label: 'Rambu Tuka',
                        total: rekap.total
                            .untuk(PestaModel.kategoriRambuTuka)
                            .total,
                        color: theme.colorScheme.tertiary,
                      ),
                      _TotalKategori(
                        label: 'Belum ditentukan',
                        total: rekap.total.untuk('TANPA_KATEGORI').total,
                        color: theme.colorScheme.outline,
                      ),
                    ],
                  ),
                ],
              ),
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
              (periode) => _PeriodeCard(
                periode: periode,
                onTap: () => _bukaRincian(periode),
                onTapKategori: (kategori) =>
                    _bukaRincian(periode, kategori: kategori),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Angka mengikuti tanggal pembayaran dan zona waktu perangkat. '
            'Satu acara bisa muncul di beberapa periode.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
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
        theme.colorScheme.primary,
      ),
      (
        'RAMBU_TUKA',
        'Rambu Tuka',
        periode.untuk('RAMBU_TUKA').total,
        theme.colorScheme.tertiary,
      ),
      (
        'TANPA_KATEGORI',
        'Belum ditentukan',
        periode.untuk('TANPA_KATEGORI').total,
        theme.colorScheme.outline,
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
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text('${periode.jumlahTransaksi} transaksi lunas'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  formatRupiah(periode.total),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right),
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
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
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
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right,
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
  });

  final String label;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(label, style: theme.textTheme.labelSmall),
          ],
        ),
        Text(
          formatRupiah(total),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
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
