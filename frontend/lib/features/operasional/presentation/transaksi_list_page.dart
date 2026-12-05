import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/transaksi_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../auth/bloc/auth_bloc.dart';
import 'struk_page.dart';
import 'transaksi_form_page.dart';
import 'widgets.dart';

class TransaksiListPage extends StatefulWidget {
  const TransaksiListPage({super.key});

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

  bool _loaded = false;
  bool _loading = true;
  String? _error;
  String _filter = 'SEMUA';
  String _periode = 'SEMUA';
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

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.select<AuthBloc, bool>(
      (bloc) => bloc.state.user?.isAdmin ?? false,
    );
    final totalNominal = _items.fold<int>(
      0,
      (total, item) => total + item.nominal,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final created = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const TransaksiFormPage()),
          );
          if (created == true && mounted) _load();
        },
        icon: const Icon(Icons.add),
        label: const Text('Transaksi'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Daftar Transaksi',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Riwayat pembayaran pajak potong hewan.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                CountPill(
                  icon: Icons.receipt_long_outlined,
                  label: _loading ? 'Memuat' : '${_items.length} transaksi',
                ),
              ],
            ),
          ),
          if (!_loading && _error == null && _items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFFF4EC), Color(0xFFFFFBF7)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.payments_outlined,
                        size: 20,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total nominal tampil',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            formatRupiah(totalNominal),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${_items.length} transaksi',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              children: [
                if (_periode == 'KUSTOM' && _rentang != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InputChip(
                      avatar: const Icon(Icons.event_outlined, size: 16),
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
                      width: 40,
                      height: 40,
                    ),
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.55),
                      foregroundColor: Theme.of(
                        context,
                      ).colorScheme.onPrimaryContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.calendar_month_outlined, size: 19),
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
                    icon: Icons.receipt_long_outlined,
                    message: 'Belum ada transaksi pada filter ini.',
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = _items[index];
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
    final scheme = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      transaksi.jenisHewan == 'KERBAU'
                          ? Icons.pets_rounded
                          : Icons.set_meal_outlined,
                      size: 20,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          transaksi.kodeStruk,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          transaksi.namaPesta ?? '-',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusChip(status: transaksi.status),
                  if (isAdmin)
                    PopupMenuButton<String>(
                      tooltip: 'Aksi transaksi',
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      onSelected: (_) => onVoid(),
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'void', child: Text('Batalkan')),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _MetodeTag(metode: transaksi.metode),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.calendar_today_rounded,
                    size: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      formatTanggal(transaksi.createdAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatRupiah(transaksi.nominal),
                    style: theme.textTheme.titleMedium?.copyWith(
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
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        metode,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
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
          onPressed: () => Navigator.of(context).pop(_alasan.text.trim()),
          child: const Text('Batalkan transaksi'),
        ),
      ],
    );
  }
}
