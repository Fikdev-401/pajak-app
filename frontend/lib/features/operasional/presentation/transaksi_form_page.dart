import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/storage/app_settings_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/pesta_model.dart';
import '../../../data/models/tarif_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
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
  static const _metode = ['TUNAI', 'QRIS', 'TRANSFER', 'DANA', 'BRIVA'];

  GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final _wajibPajakNama = TextEditingController();
  final _wajibPajakAlamat = TextEditingController();
  final _wajibPajakHp = TextEditingController();
  final _keterangan = TextEditingController();
  final _yangDituju = TextEditingController();
  final _untukKeperluan = TextEditingController();

  bool _loaded = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  List<PestaModel> _pesta = const [];
  Map<String, int> _tarif = const {};
  int? _pestaId;
  int _resetCount = 0;
  String _jenisHewan = 'KERBAU';
  String _metodePilihan = 'TUNAI';

  String _lastAutoNama = '';
  String _lastAutoAlamat = '';
  String _lastAutoHp = '';
  String _lastAutoDituju = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  @override
  void dispose() {
    _wajibPajakNama.dispose();
    _wajibPajakAlamat.dispose();
    _wajibPajakHp.dispose();
    _keterangan.dispose();
    _yangDituju.dispose();
    _untukKeperluan.dispose();
    super.dispose();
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
      final pesta = _sortPestaTerbaru(results[0] as List<PestaModel>);
      if (widget.initialPesta != null &&
          !pesta.any((item) => item.id == widget.initialPesta!.id)) {
        pesta.insert(0, widget.initialPesta!);
      }
      final tarif = results[1] as List<TarifModel>;
      final nextPestaId =
          _pestaId ??
          widget.initialPesta?.id ??
          (pesta.isNotEmpty ? pesta.first.id : null);

      setState(() {
        _pesta = pesta;
        _tarif = {for (final item in tarif) item.jenisHewan: item.nominal};
        _pestaId = nextPestaId;
        _loading = false;
      });
      _applyPestaAutoFill(_findPesta(nextPestaId));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException
            ? error.message
            : 'Gagal memuat data transaksi.';
        _loading = false;
      });
    }
  }

  PestaModel? _findPesta(int? id) {
    if (id == null) return null;
    for (final item in _pesta) {
      if (item.id == id) return item;
    }
    if (widget.initialPesta?.id == id) return widget.initialPesta;
    return null;
  }

  static List<PestaModel> _sortPestaTerbaru(List<PestaModel> items) {
    final sorted = List<PestaModel>.from(items);
    sorted.sort(_comparePestaTerbaru);
    return sorted;
  }

  static int _comparePestaTerbaru(PestaModel a, PestaModel b) {
    final ta = a.tanggalAcara;
    final tb = b.tanggalAcara;
    if (ta != null && tb != null) {
      final cmp = tb.compareTo(ta);
      if (cmp != 0) return cmp;
    } else if (ta != null || tb != null) {
      return tb != null ? 1 : -1;
    }
    return b.id.compareTo(a.id);
  }

  Future<void> _openPestaPicker(FormFieldState<int> field) async {
    FocusScope.of(context).unfocus();
    final picked = await showModalBottomSheet<PestaModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PestaPickerSheet(items: _pesta, selectedId: _pestaId),
    );
    if (picked == null || !mounted) return;
    field.didChange(picked.id);
    _onPestaChanged(picked.id);
  }

  String _formatAlamatPesta(PestaModel pesta) {
    final base = pesta.alamat.trim();
    final extra = <String>[
      if (pesta.lembang.trim().isNotEmpty &&
          !base.toLowerCase().contains(pesta.lembang.trim().toLowerCase()))
        pesta.lembang.trim(),
      if (pesta.kecamatan.trim().isNotEmpty &&
          !base.toLowerCase().contains(pesta.kecamatan.trim().toLowerCase()))
        pesta.kecamatan.trim(),
    ];
    return [if (base.isNotEmpty) base, ...extra].join(', ');
  }

  void _applyPestaAutoFill(PestaModel? pesta, {bool force = false}) {
    final nextNama = pesta?.namaPemilik.trim() ?? '';
    final nextAlamat = pesta == null ? '' : _formatAlamatPesta(pesta);
    final nextHp = pesta?.noHp.trim() ?? '';
    final nextDituju = pesta?.ditujukanUntuk?.trim() ?? '';

    if (force ||
        _wajibPajakNama.text.trim().isEmpty ||
        _wajibPajakNama.text.trim() == _lastAutoNama) {
      _wajibPajakNama.text = nextNama;
    }
    if (force ||
        _wajibPajakAlamat.text.trim().isEmpty ||
        _wajibPajakAlamat.text.trim() == _lastAutoAlamat) {
      _wajibPajakAlamat.text = nextAlamat;
    }
    if (force ||
        _wajibPajakHp.text.trim().isEmpty ||
        _wajibPajakHp.text.trim() == _lastAutoHp) {
      _wajibPajakHp.text = nextHp;
    }
    if (force ||
        _yangDituju.text.trim().isEmpty ||
        _yangDituju.text.trim() == _lastAutoDituju) {
      _yangDituju.text = nextDituju;
    }

    _lastAutoNama = nextNama;
    _lastAutoAlamat = nextAlamat;
    _lastAutoHp = nextHp;
    _lastAutoDituju = nextDituju;
  }

  void _onPestaChanged(int? id) {
    final selected = _findPesta(id);
    setState(() {
      _pestaId = id;
    });
    _applyPestaAutoFill(selected);
  }

  void _resetForm() {
    final targetPestaId =
        widget.initialPesta?.id ?? (_pesta.isNotEmpty ? _pesta.first.id : null);
    final targetPesta = _findPesta(targetPestaId);

    setState(() {
      _formKey = GlobalKey<FormState>();
      _resetCount++;
      _pestaId = targetPestaId;
      _jenisHewan = 'KERBAU';
      _metodePilihan = 'TUNAI';
    });

    _keterangan.clear();
    _untukKeperluan.clear();
    _applyPestaAutoFill(targetPesta, force: true);
    showMessage(context, 'Form transaksi dikembalikan ke setelan awal.');
  }

  String? _requiredField(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return '$label wajib diisi.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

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

    final settings = context.read<AppSettingsStorage>();
    setState(() => _saving = true);
    try {
      final transaksi = await context
          .read<OperasionalRepository>()
          .createTransaksi(
            pestaId: pestaId,
            jenisHewan: _jenisHewan,
            metode: _metodePilihan,
            wajibPajakNama: _wajibPajakNama.text,
            wajibPajakAlamat: _wajibPajakAlamat.text,
            wajibPajakHp: _wajibPajakHp.text,
            yangDituju: _yangDituju.text,
            untukKeperluan: _untukKeperluan.text,
            keterangan: _keterangan.text,
            biayaAdmin: settings.biayaAdminAktif,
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
    final settings = context.watch<AppSettingsStorage>();
    final biayaAdminAktif = settings.biayaAdminAktif;
    final tarifNilai = _tarif[_jenisHewan];
    final kerbauLabel = _tarif.containsKey('KERBAU')
        ? formatRupiah(_tarif['KERBAU']!)
        : 'Belum diatur';
    final babiLabel = _tarif.containsKey('BABI')
        ? formatRupiah(_tarif['BABI']!)
        : 'Belum diatur';

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          const KatongkonanPageHeader(
            title: 'Form Transaksi',
            subtitle: 'Input Data Transaksi Pajak',
            icon: Icons.edit_document,
            showBack: true,
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 32),
                          child: ErrorRetry(message: _error!, onRetry: _load),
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
                  )
                : CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                          child: _pesta.isEmpty
                              ? Card(
                                  child: EmptyState(
                                    icon: Icons.celebration_outlined,
                                    message:
                                        'Belum ada pesta. Tambahkan pesta sebelum membuat transaksi.',
                                    action: FilledButton.icon(
                                      onPressed: () async {
                                        final created =
                                            await Navigator.of(
                                              context,
                                            ).push<bool>(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    const PestaFormPage(),
                                              ),
                                            );
                                        if (created == true) _load();
                                      },
                                      icon: const Icon(Icons.add_rounded),
                                      label: const Text('Tambah Pesta'),
                                    ),
                                  ),
                                )
                              : Form(
                                  key: _formKey,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _buildFormCard(
                                        context,
                                        kerbauLabel: kerbauLabel,
                                        babiLabel: babiLabel,
                                        tarifNilai: tarifNilai,
                                        biayaAdminAktif: biayaAdminAktif,
                                      ),
                                      if (!_tarif.containsKey(_jenisHewan)) ...[
                                        const SizedBox(height: 12),
                                        _TarifMissingBanner(
                                          jenisHewan: _jenisHewan,
                                          onAturTarif: () async {
                                            await Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    const TarifPage(),
                                              ),
                                            );
                                            if (mounted) _load();
                                          },
                                        ),
                                      ],
                                      const SizedBox(height: 16),
                                      _ActionButtonsRow(
                                        saving: _saving,
                                        onReset: _resetForm,
                                        onSubmit: _submit,
                                      ),
                                    ],
                                  ),
                                ),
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
        ],
      ),
    );
  }

  Widget _buildFormCard(
    BuildContext context, {
    required String kerbauLabel,
    required String babiLabel,
    required int? tarifNilai,
    required int biayaAdminAktif,
  }) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Nama Pesta *
          Row(
            children: [
              const Expanded(
                child: _FieldLabel(
                  icon: Icons.festival_rounded,
                  label: 'Nama Pesta',
                  required: true,
                ),
              ),
              if (_pesta.length > 1)
                Text(
                  '${_pesta.length} pesta • terbaru',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppTheme.royalBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          FormField<int>(
            key: ValueKey('pesta_${_pestaId}_$_resetCount'),
            initialValue: _pestaId,
            validator: (value) =>
                value == null ? 'Nama pesta wajib dipilih.' : null,
            builder: (field) {
              final selected = _findPesta(_pestaId);
              return InkWell(
                onTap: _saving ? null : () => _openPestaPicker(field),
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  isEmpty: selected == null,
                  decoration: InputDecoration(
                    hintText: 'Pilih kegiatan pesta adat',
                    errorText: field.errorText,
                    suffixIcon: const Icon(Icons.search_rounded),
                  ),
                  child: selected == null
                      ? Text(
                          'Cari & pilih kegiatan pesta adat...',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppTheme.muted,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              selected.namaPesta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppTheme.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${selected.namaPemilik} • '
                              '${formatRentangTanggal(selected.tanggalAcara, selected.tanggalSelesai)} • '
                              '${selected.kecamatan}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.muted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),

          // 2. Nama Wajib Pajak *
          const _FieldLabel(
            icon: Icons.person_rounded,
            label: 'Nama Wajib Pajak',
            required: true,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _wajibPajakNama,
            enabled: !_saving,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Masukkan nama wajib pajak',
            ),
            validator: (value) => _requiredField(value, 'Nama wajib pajak'),
          ),
          const SizedBox(height: 16),

          // 3. Alamat *
          const _FieldLabel(
            icon: Icons.home_rounded,
            label: 'Alamat',
            required: true,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _wajibPajakAlamat,
            enabled: !_saving,
            minLines: 2,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Masukkan alamat lengkap wajib pajak',
            ),
            validator: (value) => _requiredField(value, 'Alamat'),
          ),
          const SizedBox(height: 16),

          // 4. HP *
          const _FieldLabel(
            icon: Icons.phone_rounded,
            label: 'HP',
            required: true,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _wajibPajakHp,
            enabled: !_saving,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(hintText: 'Contoh: 081234567890'),
            validator: (value) => _requiredField(value, 'Nomor HP'),
          ),
          const SizedBox(height: 16),

          // 5. Jenis Tangkean Sura' *
          const _FieldLabel(
            customIcon: BuffaloIcon(size: 16, color: Colors.white),
            label: 'Jenis Tangkean Sura\'',
            required: true,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _AnimalChoiceCard(
                  label: 'Kerbau',
                  tarifText: kerbauLabel,
                  selected: _jenisHewan == 'KERBAU',
                  iconBuilder: (color) => BuffaloIcon(size: 24, color: color),
                  onTap: _saving
                      ? null
                      : () => setState(() => _jenisHewan = 'KERBAU'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _AnimalChoiceCard(
                  label: 'Babi',
                  tarifText: babiLabel,
                  selected: _jenisHewan == 'BABI',
                  iconBuilder: (color) => PigIcon(size: 24, color: color),
                  onTap: _saving
                      ? null
                      : () => setState(() => _jenisHewan = 'BABI'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 6. Info Tarif Pajak Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.skyTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppTheme.royalBlue.withValues(alpha: 0.16),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    color: AppTheme.royalBlue,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Text(
                      'i',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontStyle: FontStyle.italic,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tarif Pajak : Kerbau : $kerbauLabel | Babi : $babiLabel',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.royalBlueDeep,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 7. Nilai Pajak
          const _FieldLabel(
            icon: Icons.calculate_rounded,
            label: 'Nilai Pajak',
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: tarifNilai != null
                  ? const LinearGradient(
                      colors: [Color(0xFFF3F8FF), AppTheme.skyTint],
                    )
                  : null,
              color: tarifNilai == null ? AppTheme.warningSoft : null,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: tarifNilai != null
                    ? AppTheme.royalBlue.withValues(alpha: 0.25)
                    : AppTheme.warning.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _jenisHewan == 'KERBAU'
                            ? 'Tarif Pokok (Kerbau)'
                            : 'Tarif Pokok (Babi)',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      tarifNilai != null
                          ? formatRupiah(tarifNilai)
                          : 'Belum diatur',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: tarifNilai != null
                            ? AppTheme.royalBlueDeep
                            : AppTheme.warning,
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
                if (tarifNilai != null && biayaAdminAktif > 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppTheme.line),
                    ),
                    child: Text(
                      'Biaya Admin: ${formatRupiah(biayaAdminAktif)} • Total: ${formatRupiah(tarifNilai + biayaAdminAktif)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppTheme.royalBlueDeep,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 8. Metode Pembayaran
          const _FieldLabel(
            icon: Icons.payments_rounded,
            label: 'Metode Pembayaran',
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _metode.map((item) {
              final selected = _metodePilihan == item;
              return ChoiceChip(
                label: Text(item),
                selected: selected,
                showCheckmark: false,
                selectedColor: AppTheme.royalBlue,
                backgroundColor: AppTheme.skyTint,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : AppTheme.royalBlueDeep,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
                side: BorderSide(
                  color: selected
                      ? AppTheme.royalBlue
                      : AppTheme.royalBlue.withValues(alpha: 0.16),
                ),
                onSelected: _saving
                    ? null
                    : (_) => setState(() => _metodePilihan = item),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Text(
            _metodePilihan == 'TUNAI'
                ? 'Tunai langsung LUNAS — bukti pembayaran dapat langsung dicetak.'
                : 'Non-tunai via QRISGate — struk resmi diterbitkan setelah pembayaran diterima.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppTheme.muted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),

          // 9. Keterangan
          const _FieldLabel(
            icon: Icons.description_rounded,
            label: 'Keterangan',
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _keterangan,
            enabled: !_saving,
            minLines: 2,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Masukkan Keterangan (Opsional)...',
            ),
          ),
          const SizedBox(height: 12),

          // 10. Detail Tambahan (Opsional)
          Theme(
            data: theme.copyWith(dividerColor: Colors.transparent),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF8FBFF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.line),
              ),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                iconColor: AppTheme.royalBlue,
                collapsedIconColor: AppTheme.royalBlue,
                title: Text(
                  'Detail Tambahan (Opsional)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppTheme.royalBlueDeep,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                children: [
                  const _FieldLabel(
                    icon: Icons.person_pin_rounded,
                    label: 'Yang Dituju',
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _yangDituju,
                    enabled: !_saving,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      hintText: 'Contoh: Keluarga Alm. ...',
                      fillColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _FieldLabel(
                    icon: Icons.assignment_rounded,
                    label: 'Untuk Keperluan',
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _untukKeperluan,
                    enabled: !_saving,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Contoh: Pajak Potong Hewan Rambu Solo\'',
                      fillColor: Colors.white,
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

enum _PestaSortMode { terbaru, terlama, nama }

class _PestaPickerSheet extends StatefulWidget {
  const _PestaPickerSheet({required this.items, required this.selectedId});

  final List<PestaModel> items;
  final int? selectedId;

  @override
  State<_PestaPickerSheet> createState() => _PestaPickerSheetState();
}

class _PestaPickerSheetState extends State<_PestaPickerSheet> {
  static const _bulanSingkat = [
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

  final _search = TextEditingController();
  String _query = '';
  _PestaSortMode _sortMode = _PestaSortMode.terbaru;
  String _kategori = 'SEMUA';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<PestaModel> get _filteredItems {
    final q = _query.trim().toLowerCase();
    final filtered = widget.items.where((item) {
      if (_kategori != 'SEMUA' && item.kategori != _kategori) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.namaPesta.toLowerCase().contains(q) ||
          item.namaPemilik.toLowerCase().contains(q) ||
          (item.alamatPesta ?? '').toLowerCase().contains(q) ||
          item.kecamatan.toLowerCase().contains(q) ||
          item.lembang.toLowerCase().contains(q) ||
          item.noSuratIzin.toLowerCase().contains(q);
    }).toList();

    filtered.sort((a, b) {
      switch (_sortMode) {
        case _PestaSortMode.terbaru:
          return _TransaksiFormPageState._comparePestaTerbaru(a, b);
        case _PestaSortMode.terlama:
          return _TransaksiFormPageState._comparePestaTerbaru(b, a);
        case _PestaSortMode.nama:
          return a.namaPesta.toLowerCase().compareTo(b.namaPesta.toLowerCase());
      }
    });

    return filtered;
  }

  void _resetFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _sortMode = _PestaSortMode.terbaru;
      _kategori = 'SEMUA';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _filteredItems;
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    final maxH = MediaQuery.sizeOf(context).height * 0.86;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.line,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.skyTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.festival_rounded,
                      size: 18,
                      color: AppTheme.royalBlue,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pilih Kegiatan Pesta',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppTheme.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  CountPill(label: '${items.length} pesta'),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Tutup',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText:
                      'Cari nama pesta, pemilik, kecamatan, surat izin...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.clear_rounded),
                        ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: [
                  _PickerChip(
                    label: 'Terbaru',
                    icon: Icons.schedule_rounded,
                    selected: _sortMode == _PestaSortMode.terbaru,
                    onTap: () =>
                        setState(() => _sortMode = _PestaSortMode.terbaru),
                  ),
                  const SizedBox(width: 6),
                  _PickerChip(
                    label: 'Terlama',
                    selected: _sortMode == _PestaSortMode.terlama,
                    onTap: () =>
                        setState(() => _sortMode = _PestaSortMode.terlama),
                  ),
                  const SizedBox(width: 6),
                  _PickerChip(
                    label: 'Nama A–Z',
                    selected: _sortMode == _PestaSortMode.nama,
                    onTap: () =>
                        setState(() => _sortMode = _PestaSortMode.nama),
                  ),
                  Container(
                    width: 1,
                    height: 22,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: AppTheme.line,
                  ),
                  _PickerChip(
                    label: 'Semua',
                    selected: _kategori == 'SEMUA',
                    isCategory: true,
                    onTap: () => setState(() => _kategori = 'SEMUA'),
                  ),
                  const SizedBox(width: 6),
                  _PickerChip(
                    label: "Rambu Solo'",
                    selected: _kategori == PestaModel.kategoriRambuSolo,
                    isCategory: true,
                    onTap: () => setState(
                      () => _kategori = PestaModel.kategoriRambuSolo,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _PickerChip(
                    label: 'Rambu Tuka',
                    selected: _kategori == PestaModel.kategoriRambuTuka,
                    isCategory: true,
                    onTap: () => setState(
                      () => _kategori = PestaModel.kategoriRambuTuka,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: items.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: EmptyState(
                        icon: Icons.search_off_rounded,
                        message:
                            'Tidak ada pesta yang cocok dengan pencarian atau filter.',
                        action: OutlinedButton.icon(
                          onPressed: _resetFilters,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Reset Filter'),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final selected = item.id == widget.selectedId;
                        final tanggal = item.tanggalAcara?.toLocal();
                        final showTerbaruBadge =
                            index == 0 &&
                            _sortMode == _PestaSortMode.terbaru &&
                            _query.trim().isEmpty &&
                            _kategori == 'SEMUA';

                        return Material(
                          color: selected ? AppTheme.skyTint : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => Navigator.of(context).pop(item),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: selected
                                      ? AppTheme.royalBlue
                                      : AppTheme.line,
                                  width: selected ? 1.6 : 1.0,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 48,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? AppTheme.royalBlue
                                          : AppTheme.skyTint,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          tanggal == null
                                              ? '--'
                                              : '${tanggal.day}',
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                                color: selected
                                                    ? Colors.white
                                                    : AppTheme.royalBlueDeep,
                                                fontWeight: FontWeight.w800,
                                                height: 1,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          tanggal == null
                                              ? '-'
                                              : _bulanSingkat[tanggal.month -
                                                    1],
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: selected
                                                    ? AppTheme.gold
                                                    : AppTheme.royalBlue,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        Text(
                                          tanggal == null
                                              ? ''
                                              : '${tanggal.year}',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: selected
                                                    ? Colors.white70
                                                    : AppTheme.muted,
                                                fontSize: 9,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.namaPesta,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      color: AppTheme.ink,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      height: 1.25,
                                                    ),
                                              ),
                                            ),
                                            if (showTerbaruBadge) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.gold
                                                      .withValues(alpha: 0.25),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        999,
                                                      ),
                                                  border: Border.all(
                                                    color: AppTheme.goldDeep
                                                        .withValues(alpha: 0.5),
                                                  ),
                                                ),
                                                child: Text(
                                                  'Terbaru',
                                                  style: theme
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: AppTheme
                                                            .royalBlueDeep,
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          item.namaPemilik,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: AppTheme.ink,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          (item.alamatPesta ?? '')
                                                  .trim()
                                                  .isNotEmpty
                                              ? '${item.alamatPesta!.trim()} • ${item.lembang}, ${item.kecamatan}'
                                              : '${item.lembang}, ${item.kecamatan}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: AppTheme.muted,
                                                fontSize: 11.5,
                                              ),
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            CountPill(
                                              label: item.kategoriLabel,
                                            ),
                                            if (item.tanggalAcara != null &&
                                                item.tanggalSelesai != null &&
                                                hitungHariRentang(
                                                      item.tanggalAcara!,
                                                      item.tanggalSelesai!,
                                                    ) >
                                                    1)
                                              CountPill(
                                                icon: Icons.date_range_rounded,
                                                label: formatRentangTanggal(
                                                  item.tanggalAcara,
                                                  item.tanggalSelesai,
                                                ),
                                              ),
                                            if (item.noSuratIzin
                                                .trim()
                                                .isNotEmpty)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.iceCanvas,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        999,
                                                      ),
                                                  border: Border.all(
                                                    color: AppTheme.line,
                                                  ),
                                                ),
                                                child: Text(
                                                  item.noSuratIzin,
                                                  style: theme
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: AppTheme.muted,
                                                        fontSize: 10.5,
                                                      ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    selected
                                        ? Icons.check_circle_rounded
                                        : Icons.chevron_right_rounded,
                                    color: selected
                                        ? AppTheme.royalBlue
                                        : AppTheme.muted,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerChip extends StatelessWidget {
  const _PickerChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.isCategory = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool isCategory;

  @override
  Widget build(BuildContext context) {
    final activeBg = isCategory ? AppTheme.royalBlueDeep : AppTheme.royalBlue;
    return ChoiceChip(
      avatar: icon == null
          ? null
          : Icon(
              icon,
              size: 14,
              color: selected ? Colors.white : AppTheme.royalBlue,
            ),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: activeBg,
      backgroundColor: AppTheme.skyTint,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppTheme.royalBlueDeep,
        fontWeight: FontWeight.w700,
        fontSize: 11.5,
      ),
      side: BorderSide(
        color: selected ? activeBg : AppTheme.royalBlue.withValues(alpha: 0.16),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      onSelected: (_) => onTap(),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({
    this.icon,
    this.customIcon,
    required this.label,
    this.required = false,
  });

  final IconData? icon;
  final Widget? customIcon;
  final String label;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: const BoxDecoration(
            color: AppTheme.royalBlue,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: customIcon ?? Icon(icon, color: Colors.white, size: 15),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: label,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: AppTheme.ink,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
              children: [
                if (required)
                  const TextSpan(
                    text: ' *',
                    style: TextStyle(
                      color: AppTheme.danger,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AnimalChoiceCard extends StatelessWidget {
  const _AnimalChoiceCard({
    required this.label,
    required this.tarifText,
    required this.selected,
    required this.iconBuilder,
    required this.onTap,
  });

  final String label;
  final String tarifText;
  final bool selected;
  final Widget Function(Color color) iconBuilder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = selected ? AppTheme.royalBlueDeep : AppTheme.ink;
    final iconColor = selected ? Colors.white : AppTheme.royalBlue;

    return Material(
      color: selected ? AppTheme.skyTint : const Color(0xFFF8FBFF),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppTheme.royalBlue : AppTheme.line,
              width: selected ? 1.8 : 1.1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: selected ? AppTheme.royalBlue : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected ? AppTheme.royalBlue : AppTheme.line,
                  ),
                ),
                child: Center(child: iconBuilder(iconColor)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      tarifText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: selected ? AppTheme.royalBlue : AppTheme.muted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 18,
                color: selected ? AppTheme.royalBlue : AppTheme.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarifMissingBanner extends StatelessWidget {
  const _TarifMissingBanner({
    required this.jenisHewan,
    required this.onAturTarif,
  });

  final String jenisHewan;
  final VoidCallback onAturTarif;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.warningSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: AppTheme.warning,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tarif ${jenisHewan.toLowerCase()} belum diatur admin.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF6B3E00),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onAturTarif,
            icon: const Icon(Icons.price_change_outlined, size: 18),
            label: const Text('Atur Tarif Pajak'),
          ),
        ],
      ),
    );
  }
}

class _ActionButtonsRow extends StatelessWidget {
  const _ActionButtonsRow({
    required this.saving,
    required this.onReset,
    required this.onSubmit,
  });

  final bool saving;
  final VoidCallback onReset;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        OutlinedButton.icon(
          onPressed: saving ? null : onReset,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.royalBlue,
            backgroundColor: Colors.white,
            minimumSize: const Size(0, 50),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            shape: const StadiumBorder(),
            side: const BorderSide(color: AppTheme.royalBlue, width: 1.4),
          ),
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Reset'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 50,
            decoration: BoxDecoration(
              gradient: saving ? null : AppTheme.primaryButtonGradient,
              color: saving ? const Color(0xFFB7CBEB) : null,
              borderRadius: BorderRadius.circular(999),
              boxShadow: saving
                  ? null
                  : [
                      BoxShadow(
                        color: AppTheme.royalBlue.withValues(alpha: 0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: saving ? null : onSubmit,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(
                                  Icons.save_rounded,
                                  color: Colors.white,
                                  size: 19,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Simpan Transaksi',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
