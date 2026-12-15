import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/app_branding.dart';
import '../../../core/storage/app_settings_storage.dart';
import '../../../core/sync/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/user_model.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../admin/presentation/admin_users_page.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../operasional/presentation/tarif_page.dart';
import '../../operasional/presentation/verifikasi_page.dart';
import 'about_page.dart';

/// Halaman pengaturan aplikasi, biaya administrasi, pencetakan, dan sinkronisasi.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, this.showBack = false});

  final bool showBack;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _biayaAdminController;
  late final TextEditingController _namaDinasController;
  late final TextEditingController _waAduanController;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _biayaAdminController = TextEditingController();
    _namaDinasController = TextEditingController();
    _waAduanController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final settings = context.read<AppSettingsStorage>();
    _syncControllersFrom(settings);
  }

  void _syncControllersFrom(AppSettingsStorage settings) {
    _biayaAdminController.text = '${settings.biayaAdmin}';
    _namaDinasController.text = settings.namaDinas;
    _waAduanController.text = settings.nomorWaAduan;
  }

  @override
  void dispose() {
    _biayaAdminController.dispose();
    _namaDinasController.dispose();
    _waAduanController.dispose();
    super.dispose();
  }

  Future<void> _saveConfiguration(AppSettingsStorage settings) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();

    final parsedBiaya =
        int.tryParse(_biayaAdminController.text.trim()) ??
        AppBranding.defaultBiayaAdmin;
    await settings.setBiayaAdmin(parsedBiaya);
    await settings.setNamaDinas(_namaDinasController.text);
    await settings.setNomorWaAduan(_waAduanController.text);

    if (!mounted) return;
    _syncControllersFrom(settings);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Konfigurasi pengaturan disimpan.')),
      );
  }

  Future<void> _resetDefaults(AppSettingsStorage settings) async {
    FocusScope.of(context).unfocus();
    await settings.resetDefaults();
    if (!mounted) return;
    _syncControllersFrom(settings);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Pengaturan dikembalikan ke default.')),
      );
  }

  Future<void> _triggerSync(SyncService syncService) async {
    await syncService.sync();
    if (!mounted) return;

    final String message;
    if (!syncService.online) {
      message = 'Perangkat sedang offline. Perubahan disimpan di antrean.';
    } else if (syncService.lastError != null &&
        syncService.lastError!.trim().isNotEmpty) {
      message = syncService.lastError!;
    } else {
      message = 'Sinkronisasi data selesai.';
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsStorage>();

    SyncService? syncService;
    try {
      syncService = context.watch<SyncService>();
    } on ProviderNotFoundException {
      syncService = null;
    }

    UserModel? user;
    try {
      user = context.select<AuthBloc, UserModel?>((bloc) => bloc.state.user);
    } on ProviderNotFoundException {
      user = null;
    }

    final isLoggedIn = user != null;
    final isAdmin = user?.isAdmin ?? false;

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: Column(
        children: [
          KatongkonanPageHeader(
            title: 'Pengaturan',
            subtitle: 'Konfigurasi Aplikasi, Biaya & Sinkronisasi',
            icon: Icons.settings_rounded,
            showBack: widget.showBack,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, viewportConstraints) {
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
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
                                    _buildTaxConfigCard(context, settings),
                                    const SizedBox(height: 14),
                                    _buildSyncCard(context, syncService),
                                    const SizedBox(height: 14),
                                    _buildQuickAccessCard(
                                      context,
                                      isLoggedIn: isLoggedIn,
                                      isAdmin: isAdmin,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const Spacer(),
                          const KatongkonanWaveFooter(),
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

  Widget _buildTaxConfigCard(
    BuildContext context,
    AppSettingsStorage settings,
  ) {
    final theme = Theme.of(context);

    return _SettingsCard(
      icon: Icons.tune_rounded,
      title: 'Konfigurasi Pajak & Bukti Pembayaran',
      subtitle: 'Biaya administrasi, identitas dinas & ukuran cetak',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                color: AppTheme.skyTint.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.line),
              ),
              child: SwitchListTile.adaptive(
                value: settings.tampilkanBiayaAdmin,
                onChanged: (value) => settings.setTampilkanBiayaAdmin(value),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                title: Text(
                  'Tampilkan Biaya Administrasi',
                  style: theme.textTheme.titleSmall,
                ),
                subtitle: Text(
                  settings.tampilkanBiayaAdmin
                      ? 'Aktif: ${formatRupiah(settings.biayaAdmin)} pada bukti pembayaran'
                      : 'Disembunyikan (Rp 0) pada bukti pembayaran',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _biayaAdminController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Biaya Administrasi (Rp)',
                hintText: '9500',
                prefixIcon: Icon(Icons.payments_outlined),
                prefixText: 'Rp ',
              ),
              onChanged: (value) {
                final parsed = int.tryParse(value.trim());
                if (parsed != null) {
                  settings.setBiayaAdmin(parsed);
                }
              },
              validator: (value) {
                final raw = value?.trim() ?? '';
                if (raw.isEmpty) return 'Biaya administrasi wajib diisi.';
                final parsed = int.tryParse(raw);
                if (parsed == null || parsed < 0) {
                  return 'Masukkan nominal biaya yang valid.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _namaDinasController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama Dinas / OPD',
                hintText: AppBranding.defaultDinasName,
                prefixIcon: Icon(Icons.account_balance_outlined),
              ),
              onChanged: (value) {
                if (value.trim().isNotEmpty) {
                  settings.setNamaDinas(value);
                }
              },
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama Dinas / OPD wajib diisi.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _waAduanController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _saveConfiguration(settings),
              decoration: const InputDecoration(
                labelText: 'Nomor WhatsApp Aduan',
                hintText: AppBranding.defaultWaAduan,
                prefixIcon: Icon(Icons.support_agent_rounded),
              ),
              onChanged: (value) {
                if (value.trim().isNotEmpty) {
                  settings.setNomorWaAduan(value);
                }
              },
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nomor WhatsApp aduan wajib diisi.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            Text('Ukuran Kertas Cetak', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AppSettingsStorage.supportedPaperSizes.map((size) {
                final isSelected = settings.ukuranKertas == size;
                return ChoiceChip(
                  label: Text(size),
                  selected: isSelected,
                  showCheckmark: true,
                  checkmarkColor: Colors.white,
                  selectedColor: AppTheme.royalBlue,
                  backgroundColor: AppTheme.skyTint,
                  side: BorderSide(
                    color: isSelected ? AppTheme.royalBlue : AppTheme.line,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.white : AppTheme.ink,
                  ),
                  onSelected: (_) => settings.setUkuranKertas(size),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => _saveConfiguration(settings),
              icon: const Icon(Icons.save_outlined, size: 19),
              label: const Text('Simpan Konfigurasi'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _resetDefaults(settings),
              icon: const Icon(Icons.restart_alt_rounded, size: 19),
              label: const Text('Reset ke Default'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncCard(BuildContext context, SyncService? syncService) {
    final theme = Theme.of(context);

    if (syncService == null) {
      return _SettingsCard(
        icon: Icons.cloud_sync_rounded,
        title: 'Sinkronisasi & Offline',
        subtitle: 'Status koneksi dan antrean data lokal',
        child: Text(
          'Layanan sinkronisasi belum tersedia pada konteks ini.',
          style: theme.textTheme.bodySmall,
        ),
      );
    }

    final isOnline = syncService.online;
    final isSyncing = syncService.syncing;
    final pendingCount = syncService.pendingCount;
    final lastPull = syncService.lastPull;
    final lastError = syncService.lastError;

    final statusBg = isOnline ? AppTheme.successSoft : AppTheme.warningSoft;
    final statusFg = isOnline ? AppTheme.success : AppTheme.warning;
    final statusIcon = isOnline
        ? Icons.cloud_done_rounded
        : Icons.cloud_off_rounded;
    final statusText = isOnline ? 'Online' : 'Offline';

    return _SettingsCard(
      icon: Icons.cloud_sync_rounded,
      title: 'Sinkronisasi & Offline',
      subtitle: 'Status koneksi dan antrean data lokal',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: statusBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: statusFg.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(statusIcon, size: 14, color: statusFg),
            const SizedBox(width: 5),
            Text(
              statusText,
              style: theme.textTheme.labelSmall?.copyWith(
                color: statusFg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatusInfoRow(
            icon: Icons.upload_rounded,
            label: 'Antrean Outbox',
            value: pendingCount > 0
                ? '$pendingCount perubahan menunggu unggah'
                : 'Semua data tersinkron',
            valueColor: pendingCount > 0 ? AppTheme.warning : AppTheme.success,
          ),
          const SizedBox(height: 10),
          _StatusInfoRow(
            icon: Icons.schedule_rounded,
            label: 'Sinkronisasi Terakhir',
            value: lastPull != null
                ? formatTanggalJam(lastPull)
                : 'Belum pernah sinkron',
          ),
          if (lastError != null && lastError.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.dangerSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.danger.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 18,
                    color: AppTheme.danger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      lastError,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: isSyncing ? null : () => _triggerSync(syncService),
            icon: isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.sync_rounded, size: 19),
            label: Text(isSyncing ? 'Menyinkronkan...' : 'Sinkronkan Sekarang'),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAccessCard(
    BuildContext context, {
    required bool isLoggedIn,
    required bool isAdmin,
  }) {
    final tiles = <Widget>[
      if (isLoggedIn && isAdmin) ...[
        _QuickAccessTile(
          icon: Icons.payments_rounded,
          title: 'Atur Tarif Pajak',
          subtitle: 'Kelola nominal pajak kerbau dan babi',
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const TarifPage())),
        ),
        const Divider(height: 1),
        _QuickAccessTile(
          icon: Icons.manage_accounts_rounded,
          title: 'Kelola Pengguna & Wilayah',
          subtitle: 'Atur peran dan wilayah kecamatan OPD',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const AdminUsersPage(showBack: true),
            ),
          ),
        ),
        const Divider(height: 1),
      ],
      _QuickAccessTile(
        icon: Icons.verified_rounded,
        title: 'Verifikasi Struk',
        subtitle: 'Cek keaslian kode bukti pembayaran',
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const VerifikasiPage())),
      ),
      const Divider(height: 1),
      _QuickAccessTile(
        icon: Icons.info_outline_rounded,
        title: 'Tentang Aplikasi',
        subtitle: 'Versi, fitur & informasi kontak layanan',
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const AboutPage())),
      ),
    ];

    return _SettingsCard(
      icon: Icons.dashboard_customize_rounded,
      title: isLoggedIn
          ? 'Akses Cepat & Administrasi'
          : 'Akses Cepat & Informasi',
      subtitle: isAdmin
          ? 'Pengelolaan tarif, pengguna, dan verifikasi'
          : 'Verifikasi struk dan informasi aplikasi',
      padding: EdgeInsets.zero,
      child: Column(mainAxisSize: MainAxisSize.min, children: tiles),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 16),
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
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
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppTheme.skyTint,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: AppTheme.line),
                  ),
                  child: Icon(icon, size: 20, color: AppTheme.royalBlue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 1),
                      Text(subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: padding == EdgeInsets.zero
                ? EdgeInsets.zero
                : const EdgeInsets.only(top: 14).add(padding),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _StatusInfoRow extends StatelessWidget {
  const _StatusInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.muted),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: theme.textTheme.bodySmall?.copyWith(
              color: valueColor ?? AppTheme.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.skyTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: AppTheme.royalBlue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 1),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.muted),
            ],
          ),
        ),
      ),
    );
  }
}
