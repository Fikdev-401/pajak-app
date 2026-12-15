import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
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
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          const KatongkonanPageHeader(
            title: 'Tarif Pajak',
            subtitle: 'Pengaturan Tarif Potong Hewan',
            icon: Icons.payments_rounded,
            showBack: true,
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? ErrorRetry(message: _error!, onRetry: _load)
                : CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                        sliver: SliverList.list(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: AppTheme.skyTint,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppTheme.line),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.info_outline_rounded,
                                    size: 18,
                                    color: AppTheme.royalBlue,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Tarif berlaku untuk transaksi baru. Struk lama tidak berubah.',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: AppTheme.royalBlueDeep,
                                            fontWeight: FontWeight.w500,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            _TarifCard(
                              controller: _kerbau,
                              enabled: !_saving,
                              title: 'Tarif Potong Kerbau',
                              subtitle: 'Nominal pajak resmi per ekor kerbau',
                              label: 'Kerbau',
                              iconWidget: const BuffaloIcon(
                                size: 28,
                                color: AppTheme.royalBlue,
                              ),
                            ),
                            const SizedBox(height: 14),
                            _TarifCard(
                              controller: _babi,
                              enabled: !_saving,
                              title: 'Tarif Potong Babi',
                              subtitle: 'Nominal pajak resmi per ekor babi',
                              label: 'Babi',
                              iconWidget: const PigIcon(
                                size: 28,
                                color: AppTheme.royalBlue,
                              ),
                            ),
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: _saving ? null : _save,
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
                              label: const Text('Simpan Tarif'),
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
        ],
      ),
    );
  }
}

class _TarifCard extends StatelessWidget {
  const _TarifCard({
    required this.controller,
    required this.enabled,
    required this.title,
    required this.subtitle,
    required this.label,
    required this.iconWidget,
  });

  final TextEditingController controller;
  final bool enabled;
  final String title;
  final String subtitle;
  final String label;
  final Widget iconWidget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppTheme.skyTint,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.royalBlue.withValues(alpha: 0.16),
                  ),
                ),
                child: Center(child: iconWidget),
              ),
              const SizedBox(width: 12),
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
          TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Tarif $label (Rp)',
              prefixText: 'Rp ',
              prefixIcon: const Icon(
                Icons.payments_outlined,
                color: AppTheme.royalBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
