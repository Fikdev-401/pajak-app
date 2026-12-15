import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/transaksi_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
import '../../auth/bloc/auth_bloc.dart';
import 'struk_page.dart';
import 'transaksi_form_page.dart';
import 'widgets.dart';

class TransaksiListPage extends StatefulWidget {
  const TransaksiListPage({super.key, this.showBack = false});

  final bool showBack;

  @override
  State<TransaksiListPage> createState() => _TransaksiListPageState();
}

class _TransaksiListPageState extends State<TransaksiListPage> {
  static const _filters = <String, String>{
    'SEMUA': 'Semua',
    'LUNAS': 'Lunas',
    'PENDING': 'Menunggu',
    'VOID': 'Dibatalkan',
  };

  static const _periodeFilters = <String, String>{
    'SEMUA': 'Semua',
    'HARI_INI': 'Hari ini',
    '7_HARI': '7 hari',
    '30_HARI': '30 hari',
  };

  final _searchController = TextEditingController();
  bool _loaded = false;
  bool _loading = true;
  String? _error;
  String _filter = 'SEMUA';
  String _periode = 'SEMUA';
  String _query = '';
  DateTimeRange? _rentang;
  int _requestTerakhir = 0;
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
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_requestTerakhir;
    setState(() {
      _loading = true;
      _error = null;
    });

    final now = DateTime.now();
    final hariIni = DateTime(now.year, now.month, now.day);
    DateTime? dari;
    DateTime? sampai;
    switch (_periode) {
      case 'HARI_INI':
        dari = hariIni;
        sampai = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
      case '7_HARI':
        dari = hariIni.subtract(const Duration(days: 6));
        sampai = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
      case '30_HARI':
        dari = hariIni.subtract(const Duration(days: 29));
        sampai = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
      case 'KUSTOM':
        final rentang = _rentang;
        if (rentang != null) {
          dari = rentang.start;
          sampai = DateTime(
            rentang.end.year,
            rentang.end.month,
            rentang.end.day,
            23,
            59,
            59,
            999,
          );
        }
      default:
        sampai = null;
    }

    try {
      final items = await context.read<OperasionalRepository>().getTransaksi(
        status: _filter == 'SEMUA' ? null : _filter,
        dari: dari,
        sampai: sampai,
      );
      if (!mounted || request != _requestTerakhir) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _requestTerakhir) return;
      setState(() {
        _error = error is ApiException
            ? error.message
            : 'Gagal memuat transaksi.';
        _loading = false;
      });
    }
  }

  Future<void> _void(TransaksiModel transaksi) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _VoidDialog(kodeStruk: transaksi.kodeStruk),
    );

    if (reason == null || !mounted) return;
    if (reason.length < 5) {
      showMessage(context, 'Alasan minimal 5 karakter.');
      return;
    }

    try {
      await context.read<OperasionalRepository>().voidTransaksi(
        transaksi.id,
        reason,
      );
      if (!mounted) return;
      showMessage(context, 'Transaksi dibatalkan.');
      _load();
    } catch (error) {
      if (!mounted) return;
      showMessage(
        context,
        error is ApiException ? error.message : 'Gagal membatalkan transaksi.',
      );
    }
  }

  Future<void> _pilihRentang() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _rentang,
      helpText: 'Pilih rentang tanggal transaksi',
      saveText: 'Terapkan',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _rentang = picked;
      _periode = 'KUSTOM';
    });
    _load();
  }

  void _pilihPeriode(String periode) {
    setState(() {
      _periode = periode;
      if (periode != 'KUSTOM') _rentang = null;
    });
    _load();
  }

  String _tanggalPendek(DateTime date) => '${date.day}/${date.month}';

  List<TransaksiModel> get _filteredItems {
    final q = _query;
    if (q.isEmpty) return _items;
    return _items.where((item) {
      return item.kodeStruk.toLowerCase().contains(q) ||
          item.namaWajibPajakTampil.toLowerCase().contains(q) ||
          (item.namaPesta ?? '').toLowerCase().contains(q) ||
          (item.kecamatan ?? '').toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select<AuthBloc, UserModel?>(
      (bloc) => bloc.state.user,
    );
    final isAdmin = user?.isAdmin ?? false;
    final isStaff = user?.isStaff ?? false;

    final filteredItems = _filteredItems;
    final totalNominal = filteredItems.fold<int>(
      0,
      (total, item) => total + item.totalBayarEffective,
    );

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      floatingActionButton: isStaff
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const TransaksiFormPage()),
                );
                if (created == true && mounted) _load();
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Transaksi'),
            )
          : null,
      body: Column(
        children: [
          KatongkonanPageHeader(
            title: 'Riwayat Transaksi',
            subtitle: 'Daftar & Status Pajak Potong Hewan',
            icon: Icons.history_rounded,
            showBack: widget.showBack,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Cari kode struk, wajib pajak, pesta, kecamatan',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTheme.royalBlue,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Bersihkan pencarian',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
          ),
          if (!_loading && _error == null && filteredItems.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              child: _SummaryCard(
                totalNominal: totalNominal,
                count: filteredItems.length,
              ),
            ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              children: [
                for (final entry in _filters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: _filter == entry.key,
                      onSelected: (_) {
                        setState(() => _filter = entry.key);
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
              children: [
                if (_periode == 'KUSTOM' && _rentang != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InputChip(
                      avatar: const Icon(
                        Icons.event_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                      backgroundColor: AppTheme.royalBlue,
                      deleteIconColor: Colors.white,
                      labelStyle: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                      label: Text(
                        '${_tanggalPendek(_rentang!.start)} – '
                        '${_tanggalPendek(_rentang!.end)}',
                      ),
                      onPressed: _pilihRentang,
                      onDeleted: () => _pilihPeriode('SEMUA'),
                    ),
                  ),
                for (final entry in _periodeFilters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: _periode == entry.key,
                      onSelected: (_) => _pilihPeriode(entry.key),
                    ),
                  ),
                Tooltip(
                  message: 'Pilih rentang tanggal',
                  child: IconButton(
                    onPressed: _pilihRentang,
                    constraints: const BoxConstraints.tightFor(
                      width: 38,
                      height: 38,
                    ),
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.skyTint,
                      foregroundColor: AppTheme.royalBlue,
                      side: const BorderSide(color: AppTheme.line),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.calendar_month_rounded, size: 19),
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
                : _items.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_rounded,
                    message: 'Belum ada transaksi pada filter ini.',
                  )
                : filteredItems.isEmpty
                ? const EmptyState(
                    icon: Icons.search_off_rounded,
                    message:
                        'Tidak ada transaksi yang cocok dengan kata kunci pencarian.',
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        10,
                        16,
                        isStaff ? 96 : 24,
                      ),
                      itemCount: filteredItems.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = filteredItems[index];
                        return _TransaksiCard(
                          transaksi: item,
                          isAdmin: isAdmin,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => StrukPage(transaksi: item),
                            ),
                          ),
                          onVoid: () => _void(item),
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

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.totalNominal, required this.count});

  final int totalNominal;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.skyTint, AppTheme.canvas],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.07),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: AppTheme.primaryButtonGradient,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: AppTheme.gold.withValues(alpha: 0.7),
                width: 1.2,
              ),
            ),
            child: const Icon(
              Icons.payments_rounded,
              size: 21,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total nominal tampil',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  formatRupiah(totalNominal),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppTheme.royalBlueDeep,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          CountPill(
            icon: Icons.receipt_long_rounded,
            label: '$count transaksi',
          ),
        ],
      ),
    );
  }
}

class _TransaksiCard extends StatelessWidget {
  const _TransaksiCard({
    required this.transaksi,
    required this.isAdmin,
    required this.onTap,
    required this.onVoid,
  });

  final TransaksiModel transaksi;
  final bool isAdmin;
  final VoidCallback onTap;
  final VoidCallback onVoid;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isKerbau = transaksi.jenisHewan.toUpperCase() == 'KERBAU';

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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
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
                        child: isKerbau
                            ? const BuffaloIcon(
                                size: 24,
                                color: AppTheme.royalBlue,
                              )
                            : const PigIcon(
                                size: 24,
                                color: AppTheme.royalBlue,
                              ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            transaksi.kodeStruk,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppTheme.royalBlueDeep,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            transaksi.namaWajibPajakTampil,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppTheme.ink,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            transaksi.namaPesta ?? '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    StatusChip(status: transaksi.status),
                    if (isAdmin && !transaksi.isVoid)
                      PopupMenuButton<String>(
                        tooltip: 'Aksi transaksi',
                        padding: EdgeInsets.zero,
                        iconSize: 19,
                        onSelected: (_) => onVoid(),
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'void',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.block_rounded,
                                  size: 18,
                                  color: AppTheme.danger,
                                ),
                                SizedBox(width: 8),
                                Text('Batalkan'),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: AppTheme.line),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _MetodeTag(metode: transaksi.metode),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 13,
                      color: AppTheme.muted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        formatTanggal(transaksi.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatRupiah(transaksi.totalBayarEffective),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppTheme.royalBlueDeep,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
                if (transaksi.pembayaran != null) ...[
                  const SizedBox(height: 8),
                  PembayaranStatusLine(pembayaran: transaksi.pembayaran!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetodeTag extends StatelessWidget {
  const _MetodeTag({required this.metode});

  final String metode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.skyTint,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.line),
      ),
      child: Text(
        metode,
        style: theme.textTheme.labelSmall?.copyWith(
          color: AppTheme.royalBlueDeep,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Dialog pembatalan memiliki controller sendiri agar controller tidak
/// di-dispose saat TextField masih dipakai animasi penutupan dialog.
class _VoidDialog extends StatefulWidget {
  const _VoidDialog({required this.kodeStruk});

  final String kodeStruk;

  @override
  State<_VoidDialog> createState() => _VoidDialogState();
}

class _VoidDialogState extends State<_VoidDialog> {
  final _alasan = TextEditingController();

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Batalkan transaksi'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Struk ${widget.kodeStruk} akan dibatalkan permanen.'),
          const SizedBox(height: 12),
          TextField(
            controller: _alasan,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Alasan pembatalan',
              hintText: 'Minimal 5 karakter',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(context).pop(_alasan.text.trim()),
          child: const Text('Batalkan transaksi'),
        ),
      ],
    );
  }
}
