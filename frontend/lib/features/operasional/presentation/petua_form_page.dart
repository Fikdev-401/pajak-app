import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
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
        error is ApiException ? error.message : "Gagal menyimpan petua'.",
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
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          const KatongkonanPageHeader(
            title: "Input Petua'",
            subtitle: 'Catat Sumbangan Adat',
            icon: Icons.volunteer_activism_rounded,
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
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.canvas,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: AppTheme.line),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.royalBlue.withValues(
                                  alpha: 0.06,
                                ),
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
                                        color: AppTheme.royalBlue.withValues(
                                          alpha: 0.14,
                                        ),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.volunteer_activism_rounded,
                                      size: 20,
                                      color: AppTheme.royalBlue,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          "Detail Sumbangan Petua'",
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                color: AppTheme.ink,
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        Text(
                                          'Pilih jenis sumbangan uang atau hewan',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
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
                              SegmentedButton<String>(
                                style: ButtonStyle(
                                  backgroundColor:
                                      WidgetStateProperty.resolveWith((states) {
                                        if (states.contains(
                                          WidgetState.selected,
                                        )) {
                                          return AppTheme.royalBlue;
                                        }
                                        return AppTheme.skyTint;
                                      }),
                                  foregroundColor:
                                      WidgetStateProperty.resolveWith((states) {
                                        if (states.contains(
                                          WidgetState.selected,
                                        )) {
                                          return Colors.white;
                                        }
                                        return AppTheme.royalBlueDeep;
                                      }),
                                  side: const WidgetStatePropertyAll(
                                    BorderSide(color: AppTheme.line),
                                  ),
                                ),
                                segments: [
                                  const ButtonSegment(
                                    value: 'UANG',
                                    icon: Icon(Icons.payments_outlined),
                                    label: Text('Uang'),
                                  ),
                                  ButtonSegment(
                                    value: 'HEWAN',
                                    icon: BuffaloIcon(
                                      size: 18,
                                      color: _jenis == 'HEWAN'
                                          ? Colors.white
                                          : AppTheme.royalBlueDeep,
                                    ),
                                    label: const Text('Hewan'),
                                  ),
                                ],
                                selected: {_jenis},
                                onSelectionChanged: _saving
                                    ? null
                                    : (value) =>
                                          setState(() => _jenis = value.first),
                              ),
                              const SizedBox(height: 16),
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
                              InkWell(
                                onTap: _saving ? null : _pickDate,
                                borderRadius: BorderRadius.circular(14),
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Tanggal acara',
                                    prefixIcon: Icon(Icons.event_rounded),
                                    suffixIcon: Icon(
                                      Icons.calendar_today_outlined,
                                    ),
                                  ),
                                  child: Text(formatTanggal(_tanggalAcara)),
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (_jenis == 'UANG')
                                TextFormField(
                                  controller: _nominal,
                                  enabled: !_saving,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Nominal (Rp)',
                                    prefixIcon: Icon(Icons.payments_outlined),
                                  ),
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
                                  decoration: const InputDecoration(
                                    labelText: 'Jenis hewan',
                                    prefixIcon: Icon(Icons.category_outlined),
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'KERBAU',
                                      child: Text('Kerbau'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'BABI',
                                      child: Text('Babi'),
                                    ),
                                  ],
                                  onChanged: _saving
                                      ? null
                                      : (value) => setState(
                                          () => _jenisHewan = value ?? 'KERBAU',
                                        ),
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _jumlahHewan,
                                  enabled: !_saving,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Jumlah hewan',
                                    prefixIcon: Icon(Icons.numbers_rounded),
                                  ),
                                  validator: (value) {
                                    final parsed = int.tryParse(value ?? '');
                                    if (parsed == null || parsed < 1) {
                                      return 'Jumlah tidak valid';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _namaPemberi,
                                enabled: !_saving,
                                decoration: const InputDecoration(
                                  labelText: 'Nama yang membawa',
                                  prefixIcon: Icon(
                                    Icons.person_outline_rounded,
                                  ),
                                ),
                                validator: _required,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _ditujukanKepada,
                                enabled: !_saving,
                                decoration: const InputDecoration(
                                  labelText: 'Ditujukan kepada siapa',
                                  prefixIcon: Icon(Icons.person_pin_outlined),
                                ),
                                validator: _required,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _catatan,
                                enabled: !_saving,
                                maxLines: 3,
                                decoration: const InputDecoration(
                                  labelText: 'Catatan (opsional)',
                                  prefixIcon: Icon(Icons.notes_rounded),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppTheme.skyTint,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppTheme.line),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.info_outline_rounded,
                                      size: 18,
                                      color: AppTheme.royalBlue,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        "Foto petua' belum bisa diunggah dari perangkat ini.",
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: AppTheme.royalBlueDeep,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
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
                          label: const Text("Simpan Petua'"),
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
