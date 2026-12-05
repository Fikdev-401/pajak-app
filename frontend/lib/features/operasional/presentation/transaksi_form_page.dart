import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/pesta_model.dart';
import '../../../data/models/tarif_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import 'pembayaran_qris_page.dart';
import 'pesta_form_page.dart';
import 'struk_page.dart';
import 'tarif_page.dart';
import 'widgets.dart';

class TransaksiFormPage extends StatefulWidget {
  const TransaksiFormPage({super.key, this.initialPesta});

  final PestaModel? initialPesta;

  @override
  State<TransaksiFormPage> createState() => _TransaksiFormPageState();
}

class _TransaksiFormPageState extends State<TransaksiFormPage> {
  static const _metode = ['TUNAI', 'TRANSFER', 'QRIS', 'DANA', 'BRIVA'];

  bool _loaded = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  List<PestaModel> _pesta = const [];
  Map<String, int> _tarif = const {};
  int? _pestaId;
  String _jenisHewan = 'KERBAU';
  String _metodePilihan = 'TUNAI';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repository = context.read<OperasionalRepository>();
      final results = await Future.wait([
        repository.getPesta(),
        repository.getTarif(),
      ]);
      if (!mounted) return;
      final pesta = results[0] as List<PestaModel>;
      final tarif = results[1] as List<TarifModel>;
      setState(() {
        _pesta = pesta;
        _tarif = {for (final item in tarif) item.jenisHewan: item.nominal};
        _pestaId = widget.initialPesta?.id ??
            (pesta.isNotEmpty ? pesta.first.id : null);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error =
            error is ApiException ? error.message : 'Gagal memuat data transaksi.';
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    final pestaId = _pestaId;
    if (pestaId == null) {
      showMessage(context, 'Pilih pesta terlebih dahulu.');
      return;
    }
    if (!_tarif.containsKey(_jenisHewan)) {
      showMessage(
        context,
        'Tarif ${_jenisHewan.toLowerCase()} belum diatur admin.',
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final transaksi =
          await context.read<OperasionalRepository>().createTransaksi(
                pestaId: pestaId,
                jenisHewan: _jenisHewan,
                metode: _metodePilihan,
              );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => _metodePilihan == 'TUNAI'
              ? StrukPage(transaksi: transaksi)
              : PembayaranQrisPage(transaksi: transaksi),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      showMessage(
        context,
        error is ApiException ? error.message : 'Gagal membuat transaksi.',
      );
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Transaksi Baru')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_pesta.isEmpty)
                      EmptyState(
                        icon: Icons.celebration_outlined,
                        message:
                            'Belum ada pesta. Tambahkan pesta sebelum membuat transaksi.',
                        action: FilledButton(
                          onPressed: () async {
                            final created =
                                await Navigator.of(context).push<bool>(
                              MaterialPageRoute(
                                builder: (_) => const PestaFormPage(),
                              ),
                            );
                            if (created == true) _load();
                          },
                          child: const Text('Tambah pesta'),
                        ),
                      )
                    else ...[
                      DropdownButtonFormField<int>(
                        initialValue: _pestaId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Pesta'),
                        items: _pesta
                            .map(
                              (item) => DropdownMenuItem<int>(
                                value: item.id,
                                child: Text(
                                  '${item.namaPesta} • ${item.namaPemilik}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setState(() => _pestaId = value),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _jenisHewan,
                        decoration:
                            const InputDecoration(labelText: 'Jenis hewan'),
                        items: const [
                          DropdownMenuItem(value: 'KERBAU', child: Text('Kerbau')),
                          DropdownMenuItem(value: 'BABI', child: Text('Babi')),
                        ],
                        onChanged: (value) =>
                            setState(() => _jenisHewan = value ?? 'KERBAU'),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _metodePilihan,
                        decoration:
                            const InputDecoration(labelText: 'Metode bayar'),
                        items: _metode
                            .map(
                              (item) => DropdownMenuItem(
                                value: item,
                                child: Text(item),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _metodePilihan = value ?? 'TUNAI'),
                      ),
                      const SizedBox(height: 16),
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
                                      'Nominal pajak',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ),
                                  Text(
                                    _tarif.containsKey(_jenisHewan)
                                        ? formatRupiah(_tarif[_jenisHewan]!)
                                        : 'Belum diatur',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _metodePilihan == 'TUNAI'
                                    ? 'Tunai langsung berstatus LUNAS dan struk bisa dicetak.'
                                    : 'Non-tunai membuat QRIS dinamis QRISGate. Struk resmi '
                                        'diterbitkan setelah pembayaran diterima.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!_tarif.containsKey(_jenisHewan)) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const TarifPage(),
                            ),
                          ),
                          icon: const Icon(Icons.price_change_outlined),
                          label: const Text('Atur tarif pajak'),
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _saving ? null : _submit,
                        child: _saving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                ),
                              )
                            : const Text('Simpan Transaksi'),
                      ),
                    ],
                  ],
                ),
    );
  }
}
