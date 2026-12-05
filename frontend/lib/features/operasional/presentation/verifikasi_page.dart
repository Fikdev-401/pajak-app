import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/operasional_repository.dart';
import 'widgets.dart';

class VerifikasiPage extends StatefulWidget {
  const VerifikasiPage({super.key, this.initialKode});

  final String? initialKode;

  @override
  State<VerifikasiPage> createState() => _VerifikasiPageState();
}

class _VerifikasiPageState extends State<VerifikasiPage> {
  late final TextEditingController _kode;
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    _kode = TextEditingController(text: widget.initialKode ?? '');
    if ((widget.initialKode ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _cari();
      });
    }
  }

  @override
  void dispose() {
    _kode.dispose();
    super.dispose();
  }

  Future<void> _cari() async {
    final kode = _kode.text.trim();
    if (kode.isEmpty) {
      showMessage(context, 'Masukkan kode struk.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _data = null;
    });
    try {
      final data = await context.read<OperasionalRepository>().verifikasi(kode);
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
            : 'Gagal memverifikasi struk.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;

    return Scaffold(
      appBar: AppBar(title: const Text('Verifikasi Struk')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _kode,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Kode struk',
              hintText: 'TRX-20261204-AB12',
              prefixIcon: Icon(Icons.qr_code_scanner),
            ),
            onSubmitted: (_) => _cari(),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loading ? null : _cari,
            icon: _loading
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search),
            label: const Text('Verifikasi'),
          ),
          const SizedBox(height: 20),
          if (_error != null)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_error!)),
                  ],
                ),
              ),
            ),
          if (data != null) ...[
            Row(
              children: [
                const Icon(Icons.verified, color: Colors.green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Struk ditemukan',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                StatusChip(status: (data['status'] ?? '').toString()),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    InfoRow(
                      label: 'Kode struk',
                      value: (data['kodeStruk'] ?? '-').toString(),
                    ),
                    InfoRow(
                      label: 'Nama pesta',
                      value: (data['namaPesta'] ?? '-').toString(),
                    ),
                    InfoRow(
                      label: 'Pemilik',
                      value: (data['namaPemilik'] ?? '-').toString(),
                    ),
                    InfoRow(
                      label: 'Jenis hewan',
                      value: (data['jenisHewan'] ?? '-').toString(),
                    ),
                    InfoRow(
                      label: 'Nominal',
                      value: formatRupiah(
                        int.tryParse('${data['nominal'] ?? 0}') ?? 0,
                      ),
                    ),
                    InfoRow(
                      label: 'Metode',
                      value: (data['metode'] ?? '-').toString(),
                    ),
                    InfoRow(
                      label: 'Wilayah',
                      value: '${data['lembang'] ?? '-'}, '
                          '${data['kecamatan'] ?? '-'}',
                    ),
                    InfoRow(
                      label: 'Tanggal acara',
                      value: formatTanggal(
                        DateTime.tryParse('${data['tanggalAcara'] ?? ''}'),
                      ),
                    ),
                    InfoRow(
                      label: 'Diterbitkan',
                      value: formatTanggalJam(
                        DateTime.tryParse('${data['diterbitkanPada'] ?? ''}'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Halaman ini tidak menampilkan NIK, nomor HP, atau alamat pemilik.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}
