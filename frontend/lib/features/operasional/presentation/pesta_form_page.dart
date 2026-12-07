import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/pesta_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import 'widgets.dart';

class PestaFormPage extends StatefulWidget {
  const PestaFormPage({super.key});

  @override
  State<PestaFormPage> createState() => _PestaFormPageState();
}

class _PestaFormPageState extends State<PestaFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _namaPesta = TextEditingController();
  final _namaPemilik = TextEditingController();
  final _nik = TextEditingController();
  final _alamat = TextEditingController();
  final _noHp = TextEditingController();
  final _kecamatan = TextEditingController();
  final _lembang = TextEditingController();
  final _noSuratIzin = TextEditingController();
  final _pemilikEmail = TextEditingController();
  final _ditujukanUntuk = TextEditingController();
  final _catatan = TextEditingController();

  DateTime _tanggalAcara = DateTime.now();
  String? _kategori;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [
      _namaPesta,
      _namaPemilik,
      _nik,
      _alamat,
      _noHp,
      _kecamatan,
      _lembang,
      _noSuratIzin,
      _pemilikEmail,
      _ditujukanUntuk,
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
    if (_kategori == null) {
      showMessage(context, 'Pilih kategori Rambu Solo atau Rambu Tuka.');
      return;
    }
    setState(() => _saving = true);

    try {
      await context.read<OperasionalRepository>().createPesta(
        namaPesta: _namaPesta.text,
        tanggalAcara: _tanggalAcara,
        namaPemilik: _namaPemilik.text,
        nik: _nik.text,
        alamat: _alamat.text,
        noHp: _noHp.text,
        kecamatan: _kecamatan.text,
        lembang: _lembang.text,
        noSuratIzin: _noSuratIzin.text,
        kategori: _kategori!,
        pemilikEmail: _pemilikEmail.text.trim().isEmpty
            ? null
            : _pemilikEmail.text.trim(),
        ditujukanUntuk: _ditujukanUntuk.text.trim().isEmpty
            ? null
            : _ditujukanUntuk.text.trim(),
        catatan: _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Pesta berhasil disimpan.')),
        );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      showMessage(
        context,
        error is ApiException ? error.message : 'Gagal menyimpan pesta.',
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
      appBar: AppBar(title: const Text('Pesta Baru')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _namaPesta,
              decoration: const InputDecoration(labelText: 'Nama pesta'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _kategori,
              decoration: const InputDecoration(
                labelText: 'Kategori adat',
                helperText: 'Wajib dipilih untuk pesta baru.',
              ),
              items: PestaModel.daftarKategori.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(),
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _kategori = value),
              validator: (value) =>
                  value == null ? 'Pilih kategori pesta' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _namaPemilik,
              decoration: const InputDecoration(labelText: 'Nama pemilik'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nik,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'NIK (opsional)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noHp,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'HP / WhatsApp'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _alamat,
              decoration: const InputDecoration(labelText: 'Alamat pemilik'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _lembang,
                    decoration: const InputDecoration(
                      labelText: 'Lembang / Kelurahan',
                    ),
                    validator: _required,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _kecamatan,
                    decoration: const InputDecoration(labelText: 'Kecamatan'),
                    validator: _required,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noSuratIzin,
              decoration: const InputDecoration(labelText: 'No. surat izin'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pemilikEmail,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email akun pemilik (opsional)',
                helperText:
                    'Tautkan pesta ke akun warga (role USER). '
                    'Pemilik akan melihat pesta ini di aplikasinya.',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _ditujukanUntuk,
              decoration: const InputDecoration(
                labelText: 'Ditujukan untuk (opsional)',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _catatan,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
              ),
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
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  : const Text('Simpan Pesta'),
            ),
          ],
        ),
      ),
    );
  }
}
