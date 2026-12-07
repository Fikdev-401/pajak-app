import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/laporan_model.dart';
import '../../../data/models/transaksi_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../auth/bloc/auth_bloc.dart';
import 'laporan_page.dart';
import 'pesta_form_page.dart';
import 'petua_form_page.dart';
import 'struk_page.dart';
import 'tarif_page.dart';
import 'transaksi_form_page.dart';
import 'verifikasi_page.dart';
import 'widgets.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _loaded = false;
  bool _loading = true;
  String? _error;
  LaporanModel? _laporan;
  List<TransaksiModel> _transaksi = const [];
  List<TransaksiModel> _recent = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  Future<void> _load() async {
    final user = context.read<AuthBloc>().state.user;
    final repository = context.read<OperasionalRepository>();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        if (user != null && user.canViewLaporan)
          repository.getLaporan(dari: DateTime.now(), sampai: DateTime.now())
        else
          Future.value(null),
        repository.getTransaksi(),
      ]);
      if (!mounted) return;
      final transaksi = results[1] as List<TransaksiModel>;
      setState(() {
        _laporan = results[0] as LaporanModel?;
        _transaksi = transaksi;
        _recent = transaksi.take(5).toList();
        _loading = false;
      });
    } catch (error, stack) {
      if (!mounted) return;
      debugPrint('Dashboard gagal dimuat: $error\n$stack');
      setState(() {
        _error = error is ApiException
            ? error.message
            : 'Gagal memuat dashboard.\n\n$error';
        _loading = false;
      });
    }
  }

  /// USER tidak punya akses ke endpoint laporan, jadi ringkasan dihitung
  /// dari transaksi pesta miliknya yang sudah ada di cache.
  LaporanModel _laporanPribadi() {
    final now = DateTime.now();
    bool hariIni(DateTime? value) {
      final local = value?.toLocal();
      return local != null &&
          local.year == now.year &&
          local.month == now.month &&
          local.day == now.day;
    }

    final items = _transaksi.where((item) => hariIni(item.createdAt)).toList();
    final lunas = items.where((item) => item.isLunas);
    return LaporanModel(
      totalNominal: lunas.fold(0, (sum, item) => sum + item.nominal),
      jumlahLunas: lunas.length,
      jumlahPending: items.where((item) => item.status == 'PENDING').length,
      jumlahVoid: items.where((item) => item.isVoid).length,
      perJenis: const {},
      perMetode: const {},
    );
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select<AuthBloc, UserModel?>(
      (bloc) => bloc.state.user,
    );

    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorRetry(message: _error!, onRetry: _load);

    final laporan =
        _laporan ?? ((user?.isUser ?? false) ? _laporanPribadi() : null);
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _WelcomeCard(user: user),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Ringkasan hari ini',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (laporan != null)
                Text(
                  '${laporan.jumlahLunas + laporan.jumlahPending} transaksi',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Lunas hari ini',
                  value: laporan == null
                      ? '-'
                      : formatRupiah(laporan.totalNominal),
                  icon: Icons.payments_outlined,
                  background: theme.colorScheme.primaryContainer,
                  foreground: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricCard(
                  label: 'Transaksi',
                  value: laporan == null ? '-' : '${laporan.jumlahLunas} lunas',
                  icon: Icons.receipt_long_outlined,
                  background: theme.colorScheme.secondaryContainer,
                  foreground: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Menunggu',
                  value: laporan == null ? '-' : '${laporan.jumlahPending}',
                  icon: Icons.hourglass_bottom,
                  background: theme.colorScheme.tertiaryContainer,
                  foreground: theme.colorScheme.onTertiaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricCard(
                  label: 'Dibatalkan',
                  value: laporan == null ? '-' : '${laporan.jumlahVoid}',
                  icon: Icons.block_outlined,
                  background: theme.colorScheme.errorContainer,
                  foreground: theme.colorScheme.onErrorContainer,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text('Aksi cepat', style: theme.textTheme.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (user?.isStaff ?? false) ...[
                _ActionChip(
                  icon: Icons.add_card_outlined,
                  label: 'Transaksi',
                  onTap: () => _open(const TransaksiFormPage()),
                ),
                _ActionChip(
                  icon: Icons.celebration_outlined,
                  label: 'Pesta',
                  onTap: () => _open(const PestaFormPage()),
                ),
              ],
              if (!(user?.isReadOnlyRole ?? false))
                _ActionChip(
                  icon: Icons.favorite_border,
                  label: 'Petua\'',
                  onTap: () => _open(const PetuaFormPage()),
                ),
              _ActionChip(
                icon: Icons.qr_code_scanner,
                label: 'Verifikasi',
                onTap: () => _open(const VerifikasiPage()),
              ),
              if (user?.isAdmin ?? false)
                _ActionChip(
                  icon: Icons.price_change_outlined,
                  label: 'Tarif',
                  onTap: () => _open(const TarifPage()),
                ),
              if (user?.canViewLaporan ?? false)
                _ActionChip(
                  icon: Icons.bar_chart_outlined,
                  label: 'Laporan',
                  onTap: () => _open(
                    LaporanPage(readOnly: user?.isReadOnlyRole ?? false),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Transaksi terbaru',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (user?.canViewLaporan ?? false)
                TextButton(
                  onPressed: () => _open(
                    LaporanPage(readOnly: user?.isReadOnlyRole ?? false),
                  ),
                  child: const Text('Lihat laporan'),
                ),
            ],
          ),
          if (_recent.isEmpty)
            const EmptyState(message: 'Belum ada transaksi.')
          else
            ..._recent.map(
              (item) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: () => _open(StrukPage(transaksi: item)),
                  title: Text(item.kodeStruk),
                  isThreeLine: item.pembayaran != null,
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${item.namaPesta ?? '-'} • '
                        '${formatTanggal(item.createdAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (item.pembayaran != null) ...[
                        const SizedBox(height: 2),
                        PembayaranStatusLine(pembayaran: item.pembayaran!),
                      ],
                    ],
                  ),
                  trailing: StatusChip(status: item.status),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: foreground, size: 18),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              color: AppTheme.ink,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.user});

  final UserModel? user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF97B22), Color(0xFFEA580C)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33EA580C),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -34,
            top: -46,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Selamat datang,',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.displayName ?? 'Petugas',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.pets_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _HeroPill(
                    icon: Icons.calendar_today_rounded,
                    label: formatTanggal(DateTime.now()),
                  ),
                  if ((user?.role ?? '').isNotEmpty)
                    _HeroPill(icon: Icons.badge_outlined, label: user!.role),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(
        icon,
        size: 18,
        color: Theme.of(context).colorScheme.primary,
      ),
      label: Text(label),
      onPressed: onTap,
    );
  }
}
