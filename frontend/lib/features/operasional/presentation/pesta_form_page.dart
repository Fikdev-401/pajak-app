import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/pesta_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import 'widgets.dart';

class PestaFormPage extends StatefulWidget {
  const PestaFormPage({super.key});

  @override
  State<PestaFormPage> createState() => _PestaFormPageState();
}

class _PestaFormPageState extends State<PestaFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _namaPesta = TextEditingController();
  final _alamatPesta = TextEditingController();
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

  late DateTime _tanggalAcara = _dateOnly(DateTime.now());
  late DateTime _tanggalSelesai = _dateOnly(DateTime.now());
  String? _kategori;
  bool _saving = false;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void dispose() {
    for (final controller in [
      _namaPesta,
      _alamatPesta,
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

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggalAcara,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Pilih Tanggal Mulai Pesta',
    );
    if (picked == null) return;
    final clean = _dateOnly(picked);
    setState(() {
      _tanggalAcara = clean;
      if (_tanggalSelesai.isBefore(clean)) {
        _tanggalSelesai = clean;
      }
    });
  }

  Future<void> _pickEndDate() async {
    final initial = _tanggalSelesai.isBefore(_tanggalAcara)
        ? _tanggalAcara
        : _tanggalSelesai;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: _tanggalAcara,
      lastDate: DateTime(2100),
      helpText: 'Pilih Tanggal Selesai Pesta',
    );
    if (picked == null) return;
    setState(() => _tanggalSelesai = _dateOnly(picked));
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      showMessage(context, 'Lengkapi semua field wajib yang bertanda merah.');
      return;
    }
    if (_kategori == null) {
      showMessage(context, 'Pilih kategori Rambu Solo atau Rambu Tuka.');
      return;
    }
    if (_tanggalSelesai.isBefore(_tanggalAcara)) {
      showMessage(
        context,
        'Tanggal selesai tidak boleh sebelum tanggal mulai.',
      );
      return;
    }
    setState(() => _saving = true);

    try {
      await context.read<OperasionalRepository>().createPesta(
        namaPesta: _namaPesta.text,
        tanggalAcara: _tanggalAcara,
        tanggalSelesai: _tanggalSelesai,
        alamatPesta: _alamatPesta.text,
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
    } catch (error, stack) {
      debugPrint('Gagal menyimpan pesta: $error\n$stack');
      if (!mounted) return;
      showMessage(
        context,
        error is ApiException ? error.message : 'Gagal menyimpan pesta: $error',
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
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          const KatongkonanPageHeader(
            title: 'Input Data Pesta',
            subtitle: 'Pendaftaran Acara Adat & Pemilik',
            icon: Icons.festival_rounded,
            showBack: true,
          ),
          Expanded(
            child: Form(
              key: _formKey,
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                    sliver: SliverList.list(
                      children: [
                        _FormSectionCard(
                          icon: Icons.festival_rounded,
                          title: 'Identitas Acara Adat',
                          subtitle: 'Lengkapi kategori, izin, dan jadwal pesta',
                          children: [
                            TextFormField(
                              controller: _namaPesta,
                              enabled: !_saving,
                              decoration: const InputDecoration(
                                labelText: 'Nama pesta',
                                prefixIcon: Icon(Icons.festival_outlined),
                              ),
                              validator: _required,
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _kategori,
                              decoration: const InputDecoration(
                                labelText: 'Kategori adat',
                                helperText: 'Wajib dipilih untuk pesta baru.',
                                prefixIcon: Icon(Icons.category_outlined),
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
                                  : (value) =>
                                        setState(() => _kategori = value),
                              validator: (value) =>
                                  value == null ? 'Pilih kategori pesta' : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _noSuratIzin,
                              enabled: !_saving,
                              decoration: const InputDecoration(
                                labelText: 'No. surat izin',
                                prefixIcon: Icon(Icons.description_outlined),
                              ),
                              validator: _required,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _alamatPesta,
                              enabled: !_saving,
                              minLines: 2,
                              maxLines: 3,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                labelText: 'Alamat pesta',
                                hintText:
                                    'Contoh: Tongkonan Bamba, RT 02 / RW 01',
                                prefixIcon: Icon(Icons.location_on_outlined),
                              ),
                              validator: _required,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: _saving ? null : _pickStartDate,
                                    borderRadius: BorderRadius.circular(14),
                                    child: InputDecorator(
                                      decoration: const InputDecoration(
                                        labelText: 'Tanggal mulai',
                                        prefixIcon: Icon(
                                          Icons.event_rounded,
                                          size: 20,
                                        ),
                                      ),
                                      child: Text(
                                        formatTanggal(_tanggalAcara),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: InkWell(
                                    onTap: _saving ? null : _pickEndDate,
                                    borderRadius: BorderRadius.circular(14),
                                    child: InputDecorator(
                                      decoration: const InputDecoration(
                                        labelText: 'Tanggal selesai',
                                        prefixIcon: Icon(
                                          Icons.event_available_rounded,
                                          size: 20,
                                        ),
                                      ),
                                      child: Text(
                                        formatTanggal(_tanggalSelesai),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.skyTint,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppTheme.royalBlue.withValues(
                                    alpha: 0.16,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.date_range_rounded,
                                    size: 16,
                                    color: AppTheme.royalBlue,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Durasi acara: ${hitungHariRentang(_tanggalAcara, _tanggalSelesai)} hari • ${formatRentangTanggal(_tanggalAcara, _tanggalSelesai)}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: AppTheme.royalBlueDeep,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _FormSectionCard(
                          icon: Icons.person_pin_circle_rounded,
                          title: 'Data Pemilik & Wilayah',
                          subtitle: 'Identitas penanggung jawab acara adat',
                          children: [
                            TextFormField(
                              controller: _namaPemilik,
                              enabled: !_saving,
                              decoration: const InputDecoration(
                                labelText: 'Nama pemilik',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                              validator: _required,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _nik,
                              enabled: !_saving,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                labelText: 'NIK (opsional)',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _noHp,
                              enabled: !_saving,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'HP / WhatsApp',
                                prefixIcon: Icon(Icons.phone_outlined),
                              ),
                              validator: _required,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _alamat,
                              enabled: !_saving,
                              decoration: const InputDecoration(
                                labelText: 'Alamat pemilik',
                                hintText:
                                    'Domisili pemilik (bila berbeda dari alamat pesta)',
                                prefixIcon: Icon(Icons.home_outlined),
                              ),
                              validator: _required,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _lembang,
                                    enabled: !_saving,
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
                                    enabled: !_saving,
                                    decoration: const InputDecoration(
                                      labelText: 'Kecamatan',
                                    ),
                                    validator: _required,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _pemilikEmail,
                              enabled: !_saving,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email akun pemilik (opsional)',
                                prefixIcon: Icon(Icons.alternate_email_rounded),
                                helperText:
                                    'Tautkan pesta ke akun warga (role USER). '
                                    'Pemilik akan melihat pesta ini di aplikasinya.',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _ditujukanUntuk,
                              enabled: !_saving,
                              decoration: const InputDecoration(
                                labelText: 'Ditujukan untuk (opsional)',
                                prefixIcon: Icon(Icons.groups_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _catatan,
                              enabled: !_saving,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Catatan (opsional)',
                                prefixIcon: Icon(Icons.notes_rounded),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: _saving ? null : _submit,
                          icon: _saving
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save_rounded),
                          label: const Text('Simpan Pesta'),
                        ),
                      ],
                    ),
                  ),
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: KatongkonanWaveFooter(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormSectionCard extends StatelessWidget {
  const _FormSectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.canvas,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.skyTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.royalBlue.withValues(alpha: 0.14),
                  ),
                ),
                child: Icon(icon, size: 20, color: AppTheme.royalBlue),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppTheme.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.muted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppTheme.line),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}
