import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/app_branding.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/laporan_model.dart';
import '../../../data/models/transaksi_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
import '../../admin/presentation/admin_users_page.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../profile/presentation/profile_page.dart';
import 'laporan_page.dart';
import 'pesta_form_page.dart';
import 'pesta_list_page.dart';
import 'petua_list_page.dart';
import 'struk_page.dart';
import 'tarif_page.dart';
import 'transaksi_form_page.dart';
import 'transaksi_list_page.dart';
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

  String _roleSubtitle(UserModel? user) {
    if (user == null) return 'Petugas Pemungut Pajak';
    switch (user.role.toUpperCase()) {
      case 'PEMUNGUT':
        return 'Petugas Pemungut Pajak';
      case 'ADMIN':
      case 'SUPER_ADMIN':
        return 'Administrator Pajak';
      case 'PIMPINAN':
        return 'Pimpinan Daerah';
      case 'OPD':
        return user.wilayah.isNotEmpty
            ? 'Petugas Wilayah OPD • ${user.wilayah.join(', ')}'
            : 'Petugas Wilayah OPD';
      default:
        return user.isUser ? 'Pemilik Pesta / Warga' : user.role;
    }
  }

  Future<void> _showNotificationSheet() async {
    final pending = _transaksi
        .where((item) => item.status == 'PENDING')
        .toList();
    final recentNonPending = _recent
        .where((item) => item.status != 'PENDING')
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.72;

        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppTheme.skyTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.notifications_active_rounded,
                        color: AppTheme.royalBlue,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Aktivitas & Notifikasi',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: AppTheme.ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            pending.isNotEmpty
                                ? '${pending.length} transaksi menunggu pembayaran'
                                : 'Ringkasan aktivitas transaksi terbaru',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              if (pending.isEmpty && _recent.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: EmptyState(
                    icon: Icons.notifications_none_rounded,
                    message:
                        'Belum ada transaksi menunggu atau aktivitas baru.',
                  ),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      if (pending.isNotEmpty) ...[
                        _SheetSectionLabel(
                          label: 'Menunggu Pembayaran (${pending.length})',
                          color: AppTheme.warning,
                        ),
                        const SizedBox(height: 8),
                        ...pending
                            .take(10)
                            .map(
                              (item) => _NotificationTxTile(
                                item: item,
                                onTap: () {
                                  Navigator.of(sheetContext).pop();
                                  _open(StrukPage(transaksi: item));
                                },
                              ),
                            ),
                        if (recentNonPending.isNotEmpty)
                          const SizedBox(height: 10),
                      ],
                      if (recentNonPending.isNotEmpty) ...[
                        const _SheetSectionLabel(
                          label: 'Aktivitas Terbaru',
                          color: AppTheme.royalBlue,
                        ),
                        const SizedBox(height: 8),
                        ...recentNonPending.map(
                          (item) => _NotificationTxTile(
                            item: item,
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              _open(StrukPage(transaksi: item));
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select<AuthBloc, UserModel?>(
      (bloc) => bloc.state.user,
    );

    if (_loading && _transaksi.isEmpty && _laporan == null) {
      return Scaffold(
        backgroundColor: AppTheme.iceCanvas,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _ScenicHeroBanner(
              user: user,
              roleSubtitle: _roleSubtitle(user),
              badgeCount: 0,
              hasPending: false,
              onNotificationTap: _showNotificationSheet,
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 72),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
        ),
      );
    }

    if (_error != null && _transaksi.isEmpty && _laporan == null) {
      return Scaffold(
        backgroundColor: AppTheme.iceCanvas,
        body: SafeArea(
          child: ErrorRetry(message: _error!, onRetry: _load),
        ),
      );
    }

    final laporan =
        _laporan ?? ((user?.isUser ?? false) ? _laporanPribadi() : null);
    final pendingCount = _transaksi
        .where((item) => item.status == 'PENDING')
        .length;
    final badgeCount = pendingCount > 0 ? pendingCount : _recent.length;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isNarrow = screenWidth < 390;
    final horizontalPad = isNarrow ? 12.0 : 16.0;
    final cardGap = isNarrow ? 8.0 : 10.0;
    final isStaff = user?.isStaff ?? false;
    final canViewLaporan = user?.canViewLaporan ?? false;
    final isReadOnly = user?.isReadOnlyRole ?? false;
    final isAdmin = user?.isAdmin ?? false;

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _ScenicHeroBanner(
              user: user,
              roleSubtitle: _roleSubtitle(user),
              badgeCount: badgeCount,
              hasPending: pendingCount > 0,
              onNotificationTap: _showNotificationSheet,
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                10,
                horizontalPad,
                22,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SectionHeaderRow(
                    title: 'Layanan Utama',
                    trailing: Text(
                      formatTanggal(DateTime.now()),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppTheme.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Baris 1: 3 kartu sejajar (Profil, Transaksi, Input Data Pesta)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: KatongkonanMenuCard(
                            compact: true,
                            title: 'Profil',
                            subtitle: 'Lihat dan kelola profil Anda',
                            iconWidget: Container(
                              width: 34,
                              height: 34,
                              decoration: const BoxDecoration(
                                gradient: AppTheme.primaryButtonGradient,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.account_circle_rounded,
                                color: Colors.white,
                                size: 21,
                              ),
                            ),
                            onTap: () =>
                                _open(const ProfilePage(showBack: true)),
                          ),
                        ),
                        SizedBox(width: cardGap),
                        Expanded(
                          child: KatongkonanMenuCard(
                            compact: true,
                            title: 'Transaksi',
                            subtitle: 'Kelola transaksi pajak potong hewan',
                            iconWidget: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.all(2),
                                  child: Icon(
                                    Icons.receipt_long_rounded,
                                    color: AppTheme.royalBlue,
                                    size: 27,
                                  ),
                                ),
                                Positioned(
                                  right: -6,
                                  bottom: -4,
                                  child: Container(
                                    padding: const EdgeInsets.all(2.5),
                                    decoration: BoxDecoration(
                                      color: AppTheme.gold,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.2,
                                      ),
                                    ),
                                    child: const BuffaloIcon(
                                      size: 11,
                                      color: AppTheme.royalBlueDeep,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            onTap: () => _open(
                              isStaff
                                  ? const TransaksiFormPage()
                                  : const TransaksiListPage(showBack: true),
                            ),
                          ),
                        ),
                        SizedBox(width: cardGap),
                        Expanded(
                          child: KatongkonanMenuCard(
                            compact: true,
                            title: 'Input Data Pesta',
                            subtitle: 'Input data kegiatan pesta adat',
                            iconWidget: const Icon(
                              Icons.festival_rounded,
                              color: AppTheme.royalBlue,
                              size: 28,
                            ),
                            onTap: () => _open(
                              isStaff
                                  ? const PestaFormPage()
                                  : const PestaListPage(showBack: true),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: cardGap),
                  // Baris 2: 2 kartu sejajar (Lihat Pendapatan, Report)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: KatongkonanMenuCard(
                            compact: isNarrow,
                            title: 'Lihat Pendapatan',
                            subtitle: 'Pantau pendapatan pajak potong hewan',
                            iconWidget: const Icon(
                              Icons.trending_up_rounded,
                              color: AppTheme.royalBlue,
                              size: 28,
                            ),
                            onTap: () => _open(
                              canViewLaporan
                                  ? LaporanPage(
                                      readOnly: isReadOnly,
                                      initialTab: 0,
                                    )
                                  : const TransaksiListPage(showBack: true),
                            ),
                          ),
                        ),
                        SizedBox(width: cardGap),
                        Expanded(
                          child: KatongkonanMenuCard(
                            compact: isNarrow,
                            title: 'Report',
                            subtitle: 'Lihat dan cetak laporan',
                            iconWidget: const Icon(
                              Icons.pie_chart_rounded,
                              color: AppTheme.royalBlue,
                              size: 28,
                            ),
                            onTap: () => _open(
                              canViewLaporan
                                  ? LaporanPage(
                                      readOnly: isReadOnly,
                                      initialTab: 1,
                                    )
                                  : const VerifikasiPage(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _SectionHeaderRow(title: 'Akses Cepat Lainnya'),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _QuickPill(
                          icon: Icons.celebration_rounded,
                          label: 'Daftar Pesta',
                          onTap: () =>
                              _open(const PestaListPage(showBack: true)),
                        ),
                        if (isStaff) ...[
                          const SizedBox(width: 8),
                          _QuickPill(
                            icon: Icons.receipt_rounded,
                            label: 'Daftar Transaksi',
                            onTap: () =>
                                _open(const TransaksiListPage(showBack: true)),
                          ),
                        ],
                        const SizedBox(width: 8),
                        _QuickPill(
                          icon: Icons.favorite_rounded,
                          label: 'Petua\'',
                          onTap: () =>
                              _open(const PetuaListPage(showBack: true)),
                        ),
                        const SizedBox(width: 8),
                        _QuickPill(
                          icon: Icons.qr_code_scanner_rounded,
                          label: 'Verifikasi QR',
                          highlighted: true,
                          onTap: () => _open(const VerifikasiPage()),
                        ),
                        if (isAdmin) ...[
                          const SizedBox(width: 8),
                          _QuickPill(
                            icon: Icons.price_change_rounded,
                            label: 'Tarif Pajak',
                            onTap: () => _open(const TarifPage()),
                          ),
                          const SizedBox(width: 8),
                          _QuickPill(
                            icon: Icons.manage_accounts_rounded,
                            label: 'Pengguna',
                            onTap: () =>
                                _open(const AdminUsersPage(showBack: true)),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _SectionHeaderRow(
                    title: 'Ringkasan Hari Ini',
                    trailing: laporan != null
                        ? CountPill(
                            label:
                                '${laporan.jumlahLunas + laporan.jumlahPending} transaksi',
                            icon: Icons.analytics_outlined,
                          )
                        : null,
                  ),
                  const SizedBox(height: 10),
                  _TodayKpiStrip(laporan: laporan),
                  const SizedBox(height: 18),
                  _SectionHeaderRow(
                    title: 'Transaksi Terbaru',
                    trailing: TextButton(
                      onPressed: () => _open(
                        canViewLaporan
                            ? LaporanPage(readOnly: isReadOnly, initialTab: 0)
                            : const TransaksiListPage(showBack: true),
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                      ),
                      child: Text(
                        canViewLaporan ? 'Lihat laporan' : 'Lihat semua',
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (_recent.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: EmptyState(
                          icon: Icons.receipt_long_outlined,
                          message: 'Belum ada transaksi.',
                          action: isStaff
                              ? FilledButton.icon(
                                  onPressed: () =>
                                      _open(const TransaksiFormPage()),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Buat Transaksi'),
                                )
                              : null,
                        ),
                      ),
                    )
                  else
                    ..._recent.map(
                      (item) => _RecentTransaksiCard(
                        item: item,
                        onTap: () => _open(StrukPage(transaksi: item)),
                      ),
                    ),
                  const SizedBox(height: 16),
                  const _InformasiAplikasiCard(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScenicHeroBanner extends StatelessWidget {
  const _ScenicHeroBanner({
    required this.user,
    required this.roleSubtitle,
    required this.badgeCount,
    required this.hasPending,
    required this.onNotificationTap,
  });

  final UserModel? user;
  final String roleSubtitle;
  final int badgeCount;
  final bool hasPending;
  final VoidCallback onNotificationTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPad = width < 390 ? 12.0 : 16.0;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFF3F8FF), AppTheme.skyTint],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.bottomRight,
              child: IgnorePointer(
                child: SizedBox(
                  width: width * 0.62,
                  height: 190,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => const LinearGradient(
                      begin: Alignment.centerRight,
                      end: Alignment.centerLeft,
                      colors: [
                        Color(0xD8FFFFFF),
                        Color(0x88FFFFFF),
                        Colors.transparent,
                      ],
                      stops: [0.0, 0.54, 1.0],
                    ).createShader(bounds),
                    child: Image.asset(
                      AppBranding.assetHeroTongkonan,
                      fit: BoxFit.cover,
                      alignment: Alignment.bottomRight,
                      errorBuilder: (_, _, _) => const _HeroTongkonanFallback(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.94),
                      const Color(0xFFF4F8FF).withValues(alpha: 0.78),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.56, 1.0],
                  ),
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    10,
                    horizontalPad,
                    14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Baris atas: Pemkab (kiri) | Smart Katongkonan (tengah) | Sync + Bel (kanan)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const KatongkonanEmblem(size: 38),
                                const SizedBox(width: 6),
                                Container(
                                  width: 1.3,
                                  height: 28,
                                  color: AppTheme.royalBlue.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Pemerintah\nKabupaten\nTana Toraja',
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: AppTheme.ink,
                                      fontSize: 9.2,
                                      fontWeight: FontWeight.w700,
                                      height: 1.12,
                                      letterSpacing: 0.05,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SmartKatongkonanMark(size: 40),
                                const SizedBox(height: 2),
                                Text(
                                  'Smart\nKatongkonan',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppTheme.royalBlueDeep,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.08,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Wrap(
                                alignment: WrapAlignment.end,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  const DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: AppTheme.royalBlue,
                                      borderRadius: BorderRadius.all(
                                        Radius.circular(999),
                                      ),
                                    ),
                                    child: KatongkonanSyncBadge(),
                                  ),
                                  _NotificationBellButton(
                                    count: badgeCount,
                                    highlightAmber: hasPending,
                                    onTap: onNotificationTap,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Blok Sambutan
                      FractionallySizedBox(
                        widthFactor: 0.78,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Selamat Datang,',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppTheme.royalBlue,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user?.displayName ?? 'Petugas',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: AppTheme.ink,
                                fontSize: width < 390 ? 21 : 23,
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              roleSubtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.muted,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 38,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: AppTheme.royalBlue,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Container(
                                  width: 16,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: AppTheme.gold,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const BlueGoldWaveDivider(
                height: 20,
                bottomColor: AppTheme.iceCanvas,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroTongkonanFallback extends StatelessWidget {
  const _HeroTongkonanFallback();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: const _HeroTongkonanFallbackPainter());
  }
}

class _HeroTongkonanFallbackPainter extends CustomPainter {
  const _HeroTongkonanFallbackPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final paint = Paint()
      ..color = AppTheme.royalBlue.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;

    final roof = Path()
      ..moveTo(w * 0.25, h * 0.26)
      ..quadraticBezierTo(w * 0.58, h * 0.52, w * 0.95, h * 0.22)
      ..lineTo(w * 0.84, h * 0.58)
      ..lineTo(w * 0.36, h * 0.58)
      ..close();
    canvas.drawPath(roof, paint);

    canvas.drawRect(
      Rect.fromLTWH(w * 0.44, h * 0.60, w * 0.34, h * 0.16),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.46, h * 0.76, w * 0.05, h * 0.20),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.71, h * 0.76, w * 0.05, h * 0.20),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _HeroTongkonanFallbackPainter oldDelegate) =>
      false;
}

class _NotificationBellButton extends StatelessWidget {
  const _NotificationBellButton({
    required this.count,
    required this.highlightAmber,
    required this.onTap,
  });

  final int count;
  final bool highlightAmber;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      elevation: 1,
      shadowColor: AppTheme.royalBlue.withValues(alpha: 0.16),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.line),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              const Icon(
                Icons.notifications_none_rounded,
                color: AppTheme.royalBlue,
                size: 21,
              ),
              if (count > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: highlightAmber
                          ? AppTheme.gold
                          : AppTheme.royalBlue,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white, width: 1.2),
                    ),
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: TextStyle(
                        color: highlightAmber ? AppTheme.ink : Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeaderRow extends StatelessWidget {
  const _SectionHeaderRow({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3.5,
          height: 15,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppTheme.royalBlue, AppTheme.gold],
            ),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AppTheme.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _QuickPill extends StatelessWidget {
  const _QuickPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: highlighted ? AppTheme.royalBlue : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: highlighted ? AppTheme.royalBlue : AppTheme.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: highlighted ? AppTheme.gold : AppTheme.royalBlue,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: highlighted ? Colors.white : AppTheme.royalBlueDeep,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayKpiStrip extends StatelessWidget {
  const _TodayKpiStrip({required this.laporan});

  final LaporanModel? laporan;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: _KpiPill(
              label: 'Lunas Hari Ini',
              value: laporan == null
                  ? '-'
                  : formatRupiah(laporan!.totalNominal),
              icon: Icons.payments_rounded,
              background: AppTheme.royalBlue,
              foreground: Colors.white,
              accent: AppTheme.gold,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: _KpiPill(
              label: 'Lunas',
              value: laporan == null ? '-' : '${laporan!.jumlahLunas}',
              icon: Icons.check_circle_rounded,
              background: AppTheme.successSoft,
              foreground: AppTheme.success,
              borderColor: AppTheme.success.withValues(alpha: 0.22),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: _KpiPill(
              label: 'Menunggu',
              value: laporan == null ? '-' : '${laporan!.jumlahPending}',
              icon: Icons.hourglass_bottom_rounded,
              background: AppTheme.warningSoft,
              foreground: AppTheme.warning,
              borderColor: AppTheme.warning.withValues(alpha: 0.22),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiPill extends StatelessWidget {
  const _KpiPill({
    required this.label,
    required this.value,
    required this.icon,
    required this.background,
    required this.foreground,
    this.accent,
    this.borderColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color background;
  final Color foreground;
  final Color? accent;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelColor = accent != null
        ? Colors.white.withValues(alpha: 0.86)
        : AppTheme.muted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor ?? background),
        boxShadow: accent != null
            ? [
                BoxShadow(
                  color: AppTheme.royalBlue.withValues(alpha: 0.16),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: accent ?? foreground),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: labelColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: theme.textTheme.titleMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentTransaksiCard extends StatelessWidget {
  const _RecentTransaksiCard({required this.item, required this.onTap});

  final TransaksiModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isKerbau = item.jenisHewan.toUpperCase() == 'KERBAU';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.skyTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.royalBlue.withValues(alpha: 0.1),
                  ),
                ),
                child: Center(
                  child: isKerbau
                      ? const BuffaloIcon(size: 22, color: AppTheme.royalBlue)
                      : const PigIcon(size: 22, color: AppTheme.royalBlue),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.kodeStruk,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppTheme.ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.namaPesta ?? '-'} • ${formatTanggal(item.createdAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                      ),
                    ),
                    if (item.pembayaran != null) ...[
                      const SizedBox(height: 2),
                      PembayaranStatusLine(pembayaran: item.pembayaran!),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatRupiah(item.totalBayarEffective),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: AppTheme.royalBlueDeep,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  StatusChip(status: item.status),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationTxTile extends StatelessWidget {
  const _NotificationTxTile({required this.item, required this.onTap});

  final TransaksiModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        dense: true,
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppTheme.skyTint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: item.jenisHewan.toUpperCase() == 'KERBAU'
                ? const BuffaloIcon(size: 20, color: AppTheme.royalBlue)
                : const PigIcon(size: 20, color: AppTheme.royalBlue),
          ),
        ),
        title: Text(
          item.kodeStruk,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(fontSize: 13),
        ),
        subtitle: Text(
          '${item.namaWajibPajakTampil} • ${formatRupiah(item.totalBayarEffective)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall,
        ),
        trailing: StatusChip(status: item.status),
      ),
    );
  }
}

class _SheetSectionLabel extends StatelessWidget {
  const _SheetSectionLabel({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: color,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _InformasiAplikasiCard extends StatelessWidget {
  const _InformasiAplikasiCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.skyTint, Color(0xFFDCE9FF)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.royalBlue.withValues(alpha: 0.16)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -12,
            top: -8,
            bottom: -8,
            width: 88,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.45,
                child: Transform.rotate(
                  angle: -0.25,
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      PassuraBorderStrip(height: 18, subtle: true),
                      PassuraBorderStrip(height: 18, subtle: true),
                      PassuraBorderStrip(height: 18, subtle: true),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: AppTheme.royalBlue,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Text(
                      'i',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 1.5,
                  height: 50,
                  decoration: BoxDecoration(
                    color: AppTheme.royalBlue.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Informasi Aplikasi',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppTheme.royalBlueDeep,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            AppBranding.appVersionLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppTheme.royalBlue,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        AppBranding.infoAplikasiDesc,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.ink.withValues(alpha: 0.85),
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                    ],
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
