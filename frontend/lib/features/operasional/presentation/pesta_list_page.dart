import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/pesta_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../auth/bloc/auth_bloc.dart';
import 'pesta_form_page.dart';
import 'transaksi_form_page.dart';
import 'widgets.dart';

class PestaListPage extends StatefulWidget {
  const PestaListPage({super.key});

  @override
  State<PestaListPage> createState() => _PestaListPageState();
}

class _PestaListPageState extends State<PestaListPage> {
  final _search = TextEditingController();
  bool _loaded = false;
  bool _loading = true;
  String? _error;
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

  @override
  Widget build(BuildContext context) {
    final canCreate = context.select<AuthBloc, bool>(
      (bloc) => bloc.state.user?.isStaff ?? false,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: _openForm,
              icon: const Icon(Icons.add),
              label: const Text('Pesta'),
            )
          : null,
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
                        'Daftar Pesta',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Acara yang sudah tercatat beserta pemiliknya.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                CountPill(
                  icon: Icons.celebration_outlined,
                  label: _loading ? 'Memuat' : '${_items.length} pesta',
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (value) => _load(q: value),
              decoration: InputDecoration(
                hintText: 'Cari pesta, pemilik, atau surat izin',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  onPressed: () => _load(q: _search.text),
                  icon: const Icon(Icons.arrow_forward_rounded),
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? ErrorRetry(message: _error!, onRetry: _load)
                : _items.isEmpty
                ? EmptyState(
                    icon: Icons.celebration_outlined,
                    message: 'Belum ada pesta tercatat.',
                    action: canCreate
                        ? FilledButton(
                            onPressed: _openForm,
                            child: const Text('Tambah pesta'),
                          )
                        : null,
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final pesta = _items[index];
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

  void _openDetail(PestaModel pesta, {required bool canCreate}) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              pesta.namaPesta,
              style: Theme.of(
                sheetContext,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            InfoRow(label: 'Pemilik', value: pesta.namaPemilik),
            InfoRow(label: 'NIK', value: pesta.nik),
            InfoRow(label: 'Alamat', value: pesta.alamat),
            InfoRow(label: 'HP/WA', value: pesta.noHp),
            InfoRow(
              label: 'Wilayah',
              value: '${pesta.lembang}, ${pesta.kecamatan}',
            ),
            InfoRow(label: 'Surat izin', value: pesta.noSuratIzin),
            InfoRow(
              label: 'Tanggal acara',
              value: formatTanggal(pesta.tanggalAcara),
            ),
            if ((pesta.ditujukanUntuk ?? '').isNotEmpty)
              InfoRow(label: 'Ditujukan untuk', value: pesta.ditujukanUntuk!),
            if ((pesta.catatan ?? '').isNotEmpty)
              InfoRow(label: 'Catatan', value: pesta.catatan!),
            const SizedBox(height: 16),
            if (canCreate)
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
    final scheme = theme.colorScheme;
    final tanggal = pesta.tanggalAcara?.toLocal();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Text(
                      tanggal == null ? '--' : '${tanggal.day}',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tanggal == null ? '-' : _namaBulan[tanggal.month - 1],
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      tanggal == null ? '' : '${tanggal.year}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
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
                      text: '${pesta.lembang}, ${pesta.kecamatan}',
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        CountPill(
                          icon: Icons.receipt_long_outlined,
                          label: '${pesta.jumlahTransaksi} transaksi',
                        ),
                        const Spacer(),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 13,
                          color: scheme.onSurfaceVariant,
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
        Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
