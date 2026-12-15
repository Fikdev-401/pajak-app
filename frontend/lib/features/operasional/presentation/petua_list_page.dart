import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/transaksi_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
import 'struk_page.dart';
import 'widgets.dart';

class PetuaListPage extends StatefulWidget {
  const PetuaListPage({super.key, this.showBack = false});

  final bool showBack;

  @override
  State<PetuaListPage> createState() => _PetuaListPageState();
}

class _PetuaListPageState extends State<PetuaListPage> {
  final _search = TextEditingController();
  bool _loaded = false;
  bool _loading = true;
  String? _error;
  String _jenisFilter = 'SEMUA';
  List<TransaksiModel> _items = const [];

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

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await context.read<OperasionalRepository>().getTransaksi();
      if (!mounted) return;
      setState(() {
        _items = all.where((item) => !item.isVoid).toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException
            ? error.message
            : 'Gagal memuat data petua.';
        _loading = false;
      });
    }
  }

  List<TransaksiModel> get _filteredItems {
    final q = _search.text.trim().toLowerCase();
    return _items.where((item) {
      if (_jenisFilter != 'SEMUA' &&
          item.jenisHewan.toUpperCase() != _jenisFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return (item.namaPesta ?? '').toLowerCase().contains(q) ||
          item.namaWajibPajakTampil.toLowerCase().contains(q) ||
          item.yangDitujuTampil.toLowerCase().contains(q) ||
          (item.namaPemilik ?? '').toLowerCase().contains(q) ||
          item.kodeStruk.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems;
    final kerbauCount = _items
        .where((e) => e.jenisHewan.toUpperCase() == 'KERBAU')
        .length;
    final babiCount = _items
        .where((e) => e.jenisHewan.toUpperCase() == 'BABI')
        .length;

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          KatongkonanPageHeader(
            title: "Catatan Petua'",
            subtitle: 'Data Hewan Bawaan Tamu dari Transaksi Pajak',
            icon: Icons.volunteer_activism_rounded,
            showBack: widget.showBack,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari nama pesta, pembawa, yang dituju, kode...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _search.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.clear_rounded),
                      ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
            child: Row(
              children: [
                _FilterChipItem(
                  label: 'Semua (${_items.length})',
                  selected: _jenisFilter == 'SEMUA',
                  onTap: () => setState(() => _jenisFilter = 'SEMUA'),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Kerbau ($kerbauCount)',
                  selected: _jenisFilter == 'KERBAU',
                  onTap: () => setState(() => _jenisFilter = 'KERBAU'),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Babi ($babiCount)',
                  selected: _jenisFilter == 'BABI',
                  onTap: () => setState(() => _jenisFilter = 'BABI'),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? ErrorRetry(message: _error!, onRetry: _load)
                : filtered.isEmpty
                ? EmptyState(
                    icon: Icons.volunteer_activism_rounded,
                    message: _items.isEmpty
                        ? "Belum ada data petua' dari transaksi pajak."
                        : "Tidak ada data petua' yang cocok dengan pencarian.",
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return _PetuaTransaksiCard(
                          transaksi: item,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => StrukPage(transaksi: item),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppTheme.royalBlue,
      backgroundColor: AppTheme.skyTint,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppTheme.royalBlueDeep,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      side: BorderSide(
        color: selected
            ? AppTheme.royalBlue
            : AppTheme.royalBlue.withValues(alpha: 0.16),
      ),
      onSelected: (_) => onTap(),
    );
  }
}

class _PetuaTransaksiCard extends StatelessWidget {
  const _PetuaTransaksiCard({required this.transaksi, required this.onTap});

  final TransaksiModel transaksi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isBabi = transaksi.jenisHewan.toUpperCase() == 'BABI';
    final yangDituju = transaksi.yangDitujuTampil != '-'
        ? transaksi.yangDitujuTampil
        : (transaksi.namaPemilik?.trim().isNotEmpty == true
              ? transaksi.namaPemilik!.trim()
              : '-');
    final catatanTambahan = [
      if ((transaksi.untukKeperluan ?? '').trim().isNotEmpty)
        transaksi.untukKeperluan!.trim(),
      if ((transaksi.keterangan ?? '').trim().isNotEmpty)
        transaksi.keterangan!.trim(),
    ].join(' • ');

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
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.skyTint,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: AppTheme.royalBlue.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Center(
                    child: isBabi
                        ? const PigIcon(size: 24, color: AppTheme.royalBlue)
                        : const BuffaloIcon(
                            size: 24,
                            color: AppTheme.royalBlue,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              transaksi.namaPesta ?? '-',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppTheme.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.skyTint,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppTheme.royalBlue.withValues(
                                  alpha: 0.24,
                                ),
                              ),
                            ),
                            child: Text(
                              transaksi.jenisTangkeanLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppTheme.royalBlueDeep,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.swap_horiz_rounded,
                            size: 15,
                            color: AppTheme.muted,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${transaksi.namaWajibPajakTampil} → $yangDituju',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: AppTheme.muted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              formatTanggal(
                                transaksi.paidAt ?? transaksi.createdAt,
                              ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.muted,
                              ),
                            ),
                          ),
                          StatusChip(status: transaksi.status),
                          const SizedBox(width: 8),
                          Text(
                            formatRupiah(transaksi.nominal),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: AppTheme.royalBlueDeep,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      if (catatanTambahan.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.iceCanvas,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.line),
                          ),
                          child: Text(
                            catatanTambahan,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.muted,
                            ),
                          ),
                        ),
                      ],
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
