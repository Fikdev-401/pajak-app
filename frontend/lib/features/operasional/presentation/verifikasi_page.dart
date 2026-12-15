import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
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
    final theme = Theme.of(context);
    final data = _data;

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          const KatongkonanPageHeader(
            title: 'Verifikasi Struk',
            subtitle: 'Cek Keaslian Bukti Pembayaran',
            icon: Icons.verified_rounded,
            showBack: true,
          ),
          Expanded(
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
                          borderRadius: BorderRadius.circular(20),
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
                            Text(
                              'Masukkan Kode Struk Resmi',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppTheme.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _kode,
                              enabled: !_loading,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'Kode struk',
                                hintText: 'TRX-20261204-AB12',
                                prefixIcon: Icon(
                                  Icons.qr_code_scanner_rounded,
                                  color: AppTheme.royalBlue,
                                ),
                              ),
                              onSubmitted: (_) => _cari(),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: _loading ? null : _cari,
                              icon: _loading
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.search_rounded),
                              label: const Text('Verifikasi'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_error != null)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.dangerSoft,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppTheme.danger.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: AppTheme.danger,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: AppTheme.danger,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (data != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.successSoft,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppTheme.success.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                color: AppTheme.success,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Struk ditemukan',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: AppTheme.success,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              StatusChip(
                                status: (data['status'] ?? '').toString(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.canvas,
                            borderRadius: BorderRadius.circular(20),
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
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 4,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          AppTheme.royalBlue,
                                          AppTheme.gold,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Rincian Bukti Pembayaran',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: AppTheme.royalBlueDeep,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Divider(height: 1, color: AppTheme.line),
                              const SizedBox(height: 6),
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
                                value:
                                    '${data['lembang'] ?? '-'}, '
                                    '${data['kecamatan'] ?? '-'}',
                              ),
                              InfoRow(
                                label: 'Tanggal acara',
                                value: formatTanggal(
                                  DateTime.tryParse(
                                    '${data['tanggalAcara'] ?? ''}',
                                  ),
                                ),
                              ),
                              InfoRow(
                                label: 'Diterbitkan',
                                value: formatTanggalJam(
                                  DateTime.tryParse(
                                    '${data['diterbitkanPada'] ?? ''}',
                                  ),
                                ),
                              ),
                            ],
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
                                Icons.privacy_tip_outlined,
                                size: 17,
                                color: AppTheme.royalBlue,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Halaman ini tidak menampilkan NIK, nomor HP, atau alamat pemilik.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppTheme.royalBlueDeep,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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
        ],
      ),
    );
  }
}
