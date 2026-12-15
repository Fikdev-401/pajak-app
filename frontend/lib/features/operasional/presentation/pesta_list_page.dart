import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/pesta_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
import '../../auth/bloc/auth_bloc.dart';
import 'pesta_form_page.dart';
import 'transaksi_form_page.dart';
import 'widgets.dart';

class PestaListPage extends StatefulWidget {
  const PestaListPage({super.key, this.showBack = false});

  final bool showBack;

  @override
  State<PestaListPage> createState() => _PestaListPageState();
}

class _PestaListPageState extends State<PestaListPage> {
  static const _kategoriFilters = <String, String>{
    'SEMUA': 'Semua',
    PestaModel.kategoriRambuSolo: "Rambu Solo'",
    PestaModel.kategoriRambuTuka: 'Rambu Tuka',
  };

  final _search = TextEditingController();
  bool _loaded = false;
  bool _loading = true;
  String? _error;
  String _kategoriFilter = 'SEMUA';
  List<PestaModel> _items = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({String? q}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await context.read<OperasionalRepository>().getPesta(
        q: q ?? _search.text,
      );
      if (!mounted) return;
      setState(() {
        _items = items;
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

  Future<void> _openForm() async {
    final created = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const PestaFormPage()));
    if (created == true && mounted) _load();
  }

  List<PestaModel> get _filteredItems {
    if (_kategoriFilter == 'SEMUA') return _items;
    return _items.where((item) => item.kategori == _kategoriFilter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = context.select<AuthBloc, bool>(
      (bloc) => bloc.state.user?.isStaff ?? false,
    );
    final filteredItems = _filteredItems;

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: _openForm,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Pesta'),
            )
          : null,
      body: Column(
        children: [
          KatongkonanPageHeader(
            title: 'Data Pesta Adat',
            subtitle: "Rambu Solo' & Rambu Tuka",
            icon: Icons.festival_rounded,
            showBack: widget.showBack,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: (value) => _load(q: value),
              decoration: InputDecoration(
                hintText: 'Cari pesta, pemilik, atau surat izin',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTheme.royalBlue,
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_search.text.isNotEmpty)
                      IconButton(
                        tooltip: 'Bersihkan',
                        onPressed: () {
                          _search.clear();
                          _load(q: '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                    IconButton(
                      tooltip: 'Cari',
                      onPressed: () => _load(q: _search.text),
                      icon: const Icon(
                        Icons.arrow_forward_rounded,
                        color: AppTheme.royalBlue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: [
                for (final entry in _kategoriFilters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: _kategoriFilter == entry.key,
                      onSelected: (_) =>
                          setState(() => _kategoriFilter = entry.key),
                    ),
                  ),
                if (!_loading && _error == null)
                  Center(
                    child: CountPill(
                      icon: Icons.festival_rounded,
                      label: '${filteredItems.length} pesta',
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
                : filteredItems.isEmpty
                ? EmptyState(
                    icon: Icons.festival_rounded,
                    message: _items.isEmpty
                        ? 'Belum ada pesta tercatat.'
                        : 'Tidak ada pesta pada kategori ini.',
                    action: canCreate && _items.isEmpty
                        ? FilledButton(
                            onPressed: _openForm,
                            child: const Text('Tambah pesta'),
                          )
                        : null,
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        10,
                        16,
                        canCreate ? 96 : 24,
                      ),
                      itemCount: filteredItems.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final pesta = filteredItems[index];
                        return _PestaCard(
                          pesta: pesta,
                          onTap: () => _openDetail(pesta, canCreate: canCreate),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _showLinkOwnerDialog(
    PestaModel pesta,
    BuildContext sheetContext,
  ) async {
    if (pesta.serverId == null) {
      showMessage(
        context,
        'Pesta belum tersinkron ke server. Sambungkan internet lalu coba lagi.',
      );
      return;
    }

    final repository = context.read<OperasionalRepository>();
    final controller = TextEditingController(text: pesta.pemilikEmail ?? '');
    var saving = false;
    String? error;

    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Tautkan pemilik pesta'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Masukkan email akun warga (role USER). '
                'Warga akan melihat pesta ini di aplikasinya.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                enabled: !saving,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email akun warga',
                  hintText: 'nama@email.com',
                  helperText: 'Kosongkan untuk melepas tautan.',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: const TextStyle(color: AppTheme.danger)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving
                  ? null
                  : () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final email = controller.text.trim();
                      setDialogState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await repository.tautkanPemilikPesta(
                          pesta: pesta,
                          email: email.isEmpty ? null : email,
                        );
                        if (!dialogContext.mounted) return;
                        Navigator.of(dialogContext).pop(true);
                      } on ApiException catch (exception) {
                        if (!dialogContext.mounted) return;
                        setDialogState(() {
                          saving = false;
                          error = exception.message;
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    controller.dispose();
    if (changed == true && mounted) {
      if (sheetContext.mounted) Navigator.of(sheetContext).pop();
      showMessage(context, 'Pemilik pesta diperbarui.');
      _load();
    }
  }

  Future<void> _showKategoriDialog(
    PestaModel pesta,
    BuildContext sheetContext,
  ) async {
    if (pesta.serverId == null) {
      showMessage(
        context,
        'Pesta belum tersinkron ke server. Sambungkan internet lalu coba lagi.',
      );
      return;
    }

    final repository = context.read<OperasionalRepository>();
    var kategori = pesta.kategori;
    var saving = false;
    String? error;

    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Kategori pesta'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kategori dipakai untuk memisahkan laporan Rambu Solo dan '
                'Rambu Tuka. Perubahan dicatat.',
              ),
              const SizedBox(height: 8),
              for (final entry in PestaModel.daftarKategori.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(entry.value),
                  trailing: Icon(
                    kategori == entry.key
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                    color: kategori == entry.key
                        ? AppTheme.royalBlue
                        : AppTheme.muted,
                  ),
                  onTap: saving
                      ? null
                      : () => setDialogState(() => kategori = entry.key),
                ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: const TextStyle(color: AppTheme.danger)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving
                  ? null
                  : () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: saving || kategori == null
                  ? null
                  : () async {
                      setDialogState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await repository.ubahKategoriPesta(
                          pesta: pesta,
                          kategori: kategori!,
                        );
                        if (!dialogContext.mounted) return;
                        Navigator.of(dialogContext).pop(true);
                      } on ApiException catch (exception) {
                        if (!dialogContext.mounted) return;
                        setDialogState(() {
                          saving = false;
                          error = exception.message;
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (changed == true && mounted) {
      if (sheetContext.mounted) Navigator.of(sheetContext).pop();
      showMessage(context, 'Kategori pesta diperbarui.');
      _load();
    }
  }

  void _openDetail(PestaModel pesta, {required bool canCreate}) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.skyTint,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: AppTheme.royalBlue.withValues(alpha: 0.16),
                    ),
                  ),
                  child: const Icon(
                    Icons.festival_rounded,
                    color: AppTheme.royalBlue,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pesta.namaPesta,
                        style: Theme.of(sheetContext).textTheme.titleLarge
                            ?.copyWith(
                              color: AppTheme.ink,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pesta.kategoriLabel,
                        style: Theme.of(sheetContext).textTheme.labelSmall
                            ?.copyWith(
                              color: AppTheme.royalBlue,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const PassuraDivider(height: 18),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.iceCanvas,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.line),
              ),
              child: Column(
                children: [
                  InfoRow(label: 'Pemilik', value: pesta.namaPemilik),
                  if (pesta.nik.trim().isNotEmpty)
                    InfoRow(label: 'NIK', value: pesta.nik),
                  InfoRow(label: 'Alamat pemilik', value: pesta.alamat),
                  if ((pesta.alamatPesta ?? '').trim().isNotEmpty)
                    InfoRow(
                      label: 'Alamat pesta',
                      value: pesta.alamatPesta!.trim(),
                    ),
                  InfoRow(label: 'HP/WA', value: pesta.noHp),
                  InfoRow(
                    label: 'Wilayah',
                    value: '${pesta.lembang}, ${pesta.kecamatan}',
                  ),
                  InfoRow(label: 'Surat izin', value: pesta.noSuratIzin),
                  InfoRow(label: 'Kategori', value: pesta.kategoriLabel),
                  if (canCreate)
                    InfoRow(
                      label: 'Akun pemilik',
                      value: (pesta.pemilikEmail ?? '').trim().isEmpty
                          ? 'Belum ditautkan'
                          : [
                              if ((pesta.pemilikNama ?? '').trim().isNotEmpty)
                                pesta.pemilikNama!.trim(),
                              pesta.pemilikEmail!.trim(),
                            ].join(' • '),
                    ),
                  InfoRow(
                    label: 'Tanggal acara',
                    value: () {
                      final rentang = formatRentangTanggal(
                        pesta.tanggalAcara,
                        pesta.tanggalSelesai,
                      );
                      if (pesta.tanggalAcara != null &&
                          pesta.tanggalSelesai != null) {
                        final hari = hitungHariRentang(
                          pesta.tanggalAcara!,
                          pesta.tanggalSelesai!,
                        );
                        if (hari > 1) return '$rentang ($hari hari)';
                      }
                      return rentang;
                    }(),
                  ),
                  if ((pesta.ditujukanUntuk ?? '').isNotEmpty)
                    InfoRow(
                      label: 'Ditujukan untuk',
                      value: pesta.ditujukanUntuk!,
                    ),
                  if ((pesta.catatan ?? '').isNotEmpty)
                    InfoRow(label: 'Catatan', value: pesta.catatan!),
                ],
              ),
            ),
            if (canCreate) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => _showKategoriDialog(pesta, sheetContext),
                icon: const Icon(Icons.category_outlined),
                label: const Text('Ubah kategori pesta'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _showLinkOwnerDialog(pesta, sheetContext),
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: Text(
                  (pesta.pemilikEmail ?? '').trim().isEmpty
                      ? 'Tautkan pemilik pesta'
                      : 'Ubah pemilik pesta',
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () {
                  final navigator = Navigator.of(context);
                  Navigator.of(sheetContext).pop();
                  navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) => TransaksiFormPage(initialPesta: pesta),
                    ),
                  );
                },
                icon: const Icon(Icons.add_card_outlined),
                label: const Text('Buat transaksi untuk pesta ini'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

const _namaBulan = [
  'JAN',
  'FEB',
  'MAR',
  'APR',
  'MEI',
  'JUN',
  'JUL',
  'AGU',
  'SEP',
  'OKT',
  'NOV',
  'DES',
];

class _PestaCard extends StatelessWidget {
  const _PestaCard({required this.pesta, required this.onTap});

  final PestaModel pesta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tanggal = pesta.tanggalAcara?.toLocal();

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.canvas,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: AppTheme.skyTint,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 56,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppTheme.skyTint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.royalBlue.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        color: AppTheme.royalBlue,
                        child: Text(
                          tanggal == null ? '-' : _namaBulan[tanggal.month - 1],
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Column(
                          children: [
                            Text(
                              tanggal == null ? '--' : '${tanggal.day}',
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: AppTheme.royalBlueDeep,
                                fontWeight: FontWeight.w800,
                                height: 1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tanggal == null ? '' : '${tanggal.year}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppTheme.muted,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pesta.namaPesta,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: AppTheme.ink,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _IconText(
                        icon: Icons.person_outline_rounded,
                        text: pesta.namaPemilik,
                      ),
                      const SizedBox(height: 3),
                      _IconText(
                        icon: Icons.place_outlined,
                        text: (pesta.alamatPesta ?? '').trim().isNotEmpty
                            ? '${pesta.alamatPesta!.trim()} • ${pesta.lembang}, ${pesta.kecamatan}'
                            : '${pesta.lembang}, ${pesta.kecamatan}',
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                CountPill(
                                  icon: Icons.category_outlined,
                                  label: pesta.kategoriLabel,
                                ),
                                if (pesta.tanggalAcara != null &&
                                    pesta.tanggalSelesai != null &&
                                    hitungHariRentang(
                                          pesta.tanggalAcara!,
                                          pesta.tanggalSelesai!,
                                        ) >
                                        1)
                                  CountPill(
                                    icon: Icons.date_range_rounded,
                                    label: formatRentangTanggal(
                                      pesta.tanggalAcara,
                                      pesta.tanggalSelesai,
                                    ),
                                  ),
                                CountPill(
                                  icon: Icons.receipt_long_rounded,
                                  label: '${pesta.jumlahTransaksi} transaksi',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 13,
                            color: AppTheme.royalBlue,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IconText extends StatelessWidget {
  const _IconText({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Icon(icon, size: 14, color: AppTheme.muted),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted),
          ),
        ),
      ],
    );
  }
}
