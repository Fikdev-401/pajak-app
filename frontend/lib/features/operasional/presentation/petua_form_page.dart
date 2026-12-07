import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/operasional_repository.dart';
import 'widgets.dart';

class PetuaFormPage extends StatefulWidget {
  const PetuaFormPage({super.key});

  @override
  State<PetuaFormPage> createState() => _PetuaFormPageState();
}

class _PetuaFormPageState extends State<PetuaFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _namaPesta = TextEditingController();
  final _namaPemberi = TextEditingController();
  final _ditujukanKepada = TextEditingController();
  final _nominal = TextEditingController();
  final _jumlahHewan = TextEditingController(text: '1');
  final _catatan = TextEditingController();

  DateTime _tanggalAcara = DateTime.now();
  String _jenis = 'UANG';
  String _jenisHewan = 'KERBAU';
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [
      _namaPesta,
      _namaPemberi,
      _ditujukanKepada,
      _nominal,
      _jumlahHewan,
      _catatan,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggalAcara,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _tanggalAcara = picked);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);

    try {
      await context.read<OperasionalRepository>().createPetua(
        namaPesta: _namaPesta.text,
        tanggalAcara: _tanggalAcara,
        jenis: _jenis,
        namaPemberi: _namaPemberi.text,
        ditujukanKepada: _ditujukanKepada.text,
        nominal: _jenis == 'UANG' ? int.tryParse(_nominal.text) : null,
        jenisHewan: _jenis == 'HEWAN' ? _jenisHewan : null,
        jumlahHewan: _jenis == 'HEWAN' ? int.tryParse(_jumlahHewan.text) : null,
        catatan: _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      showMessage(
        context,
        error is ApiException ? error.message : 'Gagal menyimpan petua\'.',
      );
      setState(() => _saving = false);
    }
  }

  String? _required(String? value) {
    if (value == null || value.trim().isEmpty) return 'Wajib diisi';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Catatan Petua\'')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'UANG', label: Text('Uang')),
                ButtonSegment(value: 'HEWAN', label: Text('Hewan')),
              ],
              selected: {_jenis},
              onSelectionChanged: (value) =>
                  setState(() => _jenis = value.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _namaPesta,
              decoration: const InputDecoration(labelText: 'Nama pesta'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Tanggal acara',
                  suffixIcon: Icon(Icons.calendar_today_outlined),
                ),
                child: Text(formatTanggal(_tanggalAcara)),
              ),
            ),
            const SizedBox(height: 12),
            if (_jenis == 'UANG')
              TextFormField(
                controller: _nominal,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Nominal (Rp)'),
                validator: (value) {
                  final parsed = int.tryParse(value ?? '');
                  if (parsed == null || parsed < 1) {
                    return 'Nominal tidak valid';
                  }
                  return null;
                },
              )
            else ...[
              DropdownButtonFormField<String>(
                initialValue: _jenisHewan,
                decoration: const InputDecoration(labelText: 'Jenis hewan'),
                items: const [
                  DropdownMenuItem(value: 'KERBAU', child: Text('Kerbau')),
                  DropdownMenuItem(value: 'BABI', child: Text('Babi')),
                ],
                onChanged: (value) =>
                    setState(() => _jenisHewan = value ?? 'KERBAU'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _jumlahHewan,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Jumlah hewan'),
                validator: (value) {
                  final parsed = int.tryParse(value ?? '');
                  if (parsed == null || parsed < 1) return 'Jumlah tidak valid';
                  return null;
                },
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _namaPemberi,
              decoration: const InputDecoration(labelText: 'Nama yang membawa'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _ditujukanKepada,
              decoration: const InputDecoration(
                labelText: 'Ditujukan kepada siapa',
              ),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _catatan,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Foto petua\' belum bisa diunggah dari perangkat ini.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  : const Text('Simpan Petua\''),
            ),
          ],
        ),
      ),
    );
  }
}
