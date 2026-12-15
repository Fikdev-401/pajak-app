import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_branding.dart';
import '../../../core/storage/app_settings_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';

/// Halaman informasi aplikasi Smart Katongkonan, fitur utama, dan kontak layanan.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static const _features = <_FeatureItem>[
    _FeatureItem(
      icon: Icons.event_note_rounded,
      title: 'Pencatatan Pesta & Transaksi',
      description:
          'Pendataan acara adat rambu solo\'/tuka\' beserta transaksi potong hewan.',
    ),
    _FeatureItem(
      icon: Icons.qr_code_2_rounded,
      title: 'Pembayaran Tunai & QRISGate',
      description:
          'Dukungan pembayaran tunai maupun QRISGate yang terverifikasi.',
    ),
    _FeatureItem(
      icon: Icons.picture_as_pdf_rounded,
      title: 'Bukti Pembayaran PDF & Cetak',
      description:
          'Cetak dan bagikan struk resmi ukuran 58mm, 80mm, maupun A4.',
    ),
    _FeatureItem(
      icon: Icons.assessment_rounded,
      title: 'Rekap Per Kecamatan & Penyetor',
      description:
          'Laporan realisasi penerimaan per kecamatan, acara, dan petugas.',
    ),
    _FeatureItem(
      icon: Icons.sync_rounded,
      title: 'Sinkronisasi Offline',
      description:
          'Tetap beroperasi di lokasi minim sinyal dengan antrean sinkron otomatis.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    AppSettingsStorage? settingsStorage;
    try {
      settingsStorage = context.watch<AppSettingsStorage>();
    } on ProviderNotFoundException {
      settingsStorage = null;
    }

    final namaDinas =
        settingsStorage?.namaDinas ?? AppBranding.defaultDinasName;
    final nomorWaAduan =
        settingsStorage?.nomorWaAduan ?? AppBranding.defaultWaAduan;

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          const KatongkonanPageHeader(
            title: 'Tentang Aplikasi',
            subtitle: 'Informasi Smart Katongkonan',
            icon: Icons.info_outline_rounded,
            showBack: true,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, viewportConstraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: viewportConstraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 560,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildIdentityCard(theme),
                                    const SizedBox(height: 14),
                                    _buildFeaturesCard(theme),
                                    const SizedBox(height: 14),
                                    _buildGovernmentContactCard(
                                      context,
                                      theme,
                                      namaDinas: namaDinas,
                                      nomorWaAduan: nomorWaAduan,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const Spacer(),
                          MediaQuery.removePadding(
                            context: context,
                            removeBottom: true,
                            child: const KatongkonanWaveFooter(),
                          ),
                          Container(
                            color: const Color(0xFF1E1E1E),
                            padding: EdgeInsets.only(bottom: bottomInset),
                            child: const PassuraBorderStrip(height: 14),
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
    );
  }

  Widget _buildIdentityCard(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.canvas,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.royalBlue.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SmartKatongkonanMark(size: 68),
              const SizedBox(width: 14),
              Container(width: 1.5, height: 48, color: AppTheme.line),
              const SizedBox(width: 14),
              const KatongkonanEmblem(size: 58, circularBg: true),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            AppBranding.appName,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: AppTheme.ink,
              fontSize: 22,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.skyTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppTheme.line),
                ),
                child: Text(
                  AppBranding.appVersionLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppTheme.royalBlue,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.warningSoft,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppTheme.gold.withValues(alpha: 0.7),
                  ),
                ),
                child: Text(
                  AppBranding.appSubtitle,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppTheme.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xFFFFD84D), AppTheme.gold],
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              AppBranding.tagline,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppTheme.ink,
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const PassuraDivider(height: 20),
          const SizedBox(height: 12),
          Text(
            AppBranding.infoAplikasiDesc,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppTheme.ink,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturesCard(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(18),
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
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.skyTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppTheme.royalBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Text('Fitur Utama', style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < _features.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppTheme.skyTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.line),
                  ),
                  child: Icon(
                    _features[i].icon,
                    size: 18,
                    color: AppTheme.royalBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _features[i].title,
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _features[i].description,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGovernmentContactCard(
    BuildContext context,
    ThemeData theme, {
    required String namaDinas,
    required String nomorWaAduan,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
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
          Row(
            children: [
              const KatongkonanEmblem(size: 38, circularBg: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppBranding.pemkabName,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(namaDinas, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.skyTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.line),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.support_agent_rounded,
                  color: AppTheme.royalBlue,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'WhatsApp Layanan Aduan',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppTheme.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      SelectableText(
                        nomorWaAduan,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppTheme.royalBlueDeep,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Salin nomor WA',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: nomorWaAduan));
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            'Nomor WA $nomorWaAduan disalin ke clipboard.',
                          ),
                        ),
                      );
                  },
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: AppTheme.royalBlue,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppBranding.thankYouMessage,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppTheme.muted,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureItem {
  const _FeatureItem({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}
