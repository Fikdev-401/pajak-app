import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../data/repositories/operasional_repository.dart';
import 'widgets.dart';

class TarifPage extends StatefulWidget {
  const TarifPage({super.key});

  @override
  State<TarifPage> createState() => _TarifPageState();
}

class _TarifPageState extends State<TarifPage> {
  final _kerbau = TextEditingController();
  final _babi = TextEditingController();
  bool _loaded = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  @override
  void dispose() {
    _kerbau.dispose();
    _babi.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tarif = await context.read<OperasionalRepository>().getTarif();
      if (!mounted) return;
      for (final item in tarif) {
        if (item.jenisHewan == 'KERBAU') _kerbau.text = '${item.nominal}';
        if (item.jenisHewan == 'BABI') _babi.text = '${item.nominal}';
      }
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException ? error.message : 'Gagal memuat tarif.';
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    final kerbau = int.tryParse(_kerbau.text);
    final babi = int.tryParse(_babi.text);
    if (kerbau == null || kerbau < 1 || babi == null || babi < 1) {
      showMessage(context, 'Isi nominal kerbau dan babi dengan angka valid.');
      return;
    }

    setState(() => _saving = true);
    try {
      final repository = context.read<OperasionalRepository>();
      await repository.saveTarif('KERBAU', kerbau);
      await repository.saveTarif('BABI', babi);
      if (!mounted) return;
      showMessage(context, 'Tarif disimpan.');
      setState(() => _saving = false);
      await _load();
    } catch (error) {
      if (!mounted) return;
      showMessage(
        context,
        error is ApiException ? error.message : 'Gagal menyimpan tarif.',
      );
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tarif Pajak')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Tarif berlaku untuk transaksi baru. Struk lama tidak berubah.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 16),
                    _TarifField(
                      controller: _kerbau,
                      label: 'Kerbau',
                      icon: Icons.pets,
                    ),
                    const SizedBox(height: 12),
                    _TarifField(
                      controller: _babi,
                      label: 'Babi',
                      icon: Icons.set_meal_outlined,
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2.2),
                            )
                          : const Text('Simpan Tarif'),
                    ),
                  ],
                ),
    );
  }
}

class _TarifField extends StatelessWidget {
  const _TarifField({
    required this.controller,
    required this.label,
    required this.icon,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: 'Tarif $label (Rp)',
        prefixIcon: Icon(icon),
      ),
    );
  }
}

