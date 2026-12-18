import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/config/app_branding.dart';
import '../../../core/storage/app_settings_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/transaksi_model.dart';
import '../../../data/models/user_model.dart';
import '../../../shared/widgets/katongkonan_chrome.dart';
import '../../../shared/widgets/katongkonan_vectors.dart';
import '../../../shared/widgets/qr_code_view.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../services/laporan_export_service.dart';
import 'pembayaran_qris_page.dart';
import 'verifikasi_page.dart';
import 'widgets.dart';

class StrukPage extends StatefulWidget {
  const StrukPage({super.key, required this.transaksi});

  final TransaksiModel transaksi;

  @override
  State<StrukPage> createState() => _StrukPageState();
}

class _StrukPageState extends State<StrukPage> {
  String? _busyAction;

  TransaksiModel get transaksi => widget.transaksi;

  String _keperluanLabel() {
    if (transaksi.untukKeperluan?.trim().isNotEmpty == true) {
      return transaksi.untukKeperluan!.trim();
    }
    if (transaksi.keterangan?.trim().isNotEmpty == true) {
      return transaksi.keterangan!.trim();
    }
    return '-';
  }

  String _pemungutLabel(UserModel? user) {
    if (transaksi.petugasNama?.trim().isNotEmpty == true) {
      return transaksi.petugasNama!.trim();
    }
    if (user != null && user.displayName.trim().isNotEmpty) {
      return user.displayName.trim();
    }
    return 'Petugas Pajak';
  }

  String _teksStruk(AppSettingsStorage settings, String pemungut) {
    final buffer = StringBuffer()
      ..writeln('BUKTI PEMBAYARAN PAJAK POTONG HEWAN')
      ..writeln(AppBranding.pemkabCaps)
      ..writeln(settings.namaDinas)
      ..writeln(AppBranding.appName)
      ..writeln('--------------------------------')
      ..writeln(
        'Nomor Transaksi: ${transaksi.kodeStruk.isEmpty ? '-' : transaksi.kodeStruk}',
      )
      ..writeln('Status: ${transaksi.status}')
      ..writeln(
        'Tanggal Pembayaran: ${formatTanggalJam(transaksi.paidAt ?? transaksi.createdAt)}',
      )
      ..writeln('Acara / Pesta: ${transaksi.namaPesta ?? '-'}')
      ..writeln('Lokasi Pesta: ${transaksi.lokasiLengkap}')
      ..writeln('Wajib Pajak: ${transaksi.namaWajibPajakTampil}')
      ..writeln('Yang Dituju: ${transaksi.yangDitujuTampil}')
      ..writeln('Jenis Tangkean Sura\': ${transaksi.jenisTangkeanLabel}')
      ..writeln('Untuk Keperluan: ${_keperluanLabel()}')
      ..writeln('Metode: ${transaksi.metode}')
      ..writeln('Pemungut Pajak: $pemungut')
      ..writeln('--------------------------------')
      ..writeln('Nilai Pajak: ${formatRupiahLengkap(transaksi.nominal)}');
    if (transaksi.biayaAdmin > 0 || settings.tampilkanBiayaAdmin) {
      buffer.writeln(
        'Biaya Admin & Layanan: ${formatRupiahLengkap(transaksi.biayaAdmin)}',
      );
    }
    buffer
      ..writeln(
        'TOTAL PEMBAYARAN: ${formatRupiahLengkap(transaksi.totalBayarEffective)}',
      )
      ..writeln('--------------------------------')
      ..writeln('Verifikasi: ${transaksi.kodeStruk}')
      ..writeln('Layanan Aduan WA: ${settings.nomorWaAduan}');
    return buffer.toString();
  }

  Future<void> _cetak(
    AppSettingsStorage settings,
    String? petugasFallback,
  ) async {
    if (_busyAction != null) return;
    setState(() => _busyAction = 'print');
    try {
      await LaporanExportService.printBuktiPembayaran(
        transaksi,
        namaDinas: settings.namaDinas,
        nomorWaAduan: settings.nomorWaAduan,
        petugasFallback: petugasFallback,
        ukuranKertas: settings.ukuranKertas,
      );
    } catch (error) {
      if (!mounted) return;
      showMessage(context, 'Gagal mencetak bukti pembayaran: $error');
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _sharePdf(
    AppSettingsStorage settings,
    String? petugasFallback,
  ) async {
    if (_busyAction != null) return;
    setState(() => _busyAction = 'pdf');
    try {
      await LaporanExportService.shareBuktiPembayaranPdf(
        transaksi,
        namaDinas: settings.namaDinas,
        nomorWaAduan: settings.nomorWaAduan,
        petugasFallback: petugasFallback,
        ukuranKertas: settings.ukuranKertas,
      );
    } catch (error) {
      if (!mounted) return;
      showMessage(context, 'Gagal membuat PDF bukti pembayaran: $error');
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _bagikan(AppSettingsStorage settings, String pemungut) async {
    final text = _teksStruk(settings, pemungut);
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          subject: 'Bukti Pembayaran ${transaksi.kodeStruk}',
        ),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      showMessage(
        context,
        'Teks bukti pembayaran disalin. Tempel di WhatsApp atau aplikasi lain.',
      );
    }
  }

  Future<void> _salinTeks(String value, String pesan) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    showMessage(context, pesan);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.watch<AppSettingsStorage>();
    final user = context.select<AuthBloc, UserModel?>(
      (bloc) => bloc.state.user,
    );
    final canPay = user?.isStaff ?? false;
    final perluBayar =
        canPay &&
        !transaksi.isLunas &&
        !transaksi.isVoid &&
        transaksi.metode != 'TUNAI';
    final pemungut = _pemungutLabel(user);
    final showBiayaAdmin =
        transaksi.biayaAdmin > 0 || settings.tampilkanBiayaAdmin;
    final isKerbau = transaksi.jenisHewan.toUpperCase() == 'KERBAU';
    final qrValue = transaksi.kodeStruk.trim().isNotEmpty
        ? transaksi.kodeStruk.trim()
        : 'SMART-KATONGKONAN';
    final horizontalPad = MediaQuery.sizeOf(context).width < 390 ? 12.0 : 16.0;

    return Scaffold(
      backgroundColor: AppTheme.iceCanvas,
      appBar: AppBar(
        title: const Text('Bukti Pembayaran'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(child: StatusChip(status: transaksi.status)),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(horizontalPad, 14, horizontalPad, 24),
        children: [
          if (transaksi.isVoid)
            _Banner(
              color: AppTheme.dangerSoft,
              foreground: AppTheme.danger,
              icon: Icons.block_rounded,
              text:
                  'Transaksi dibatalkan.${transaksi.voidReason?.trim().isNotEmpty == true ? ' Alasan: ${transaksi.voidReason}' : ''}',
            )
          else if (!transaksi.isLunas)
            const _Banner(
              color: AppTheme.warningSoft,
              foreground: AppTheme.warning,
              icon: Icons.hourglass_bottom_rounded,
              text:
                  'Pembayaran belum lunas. Bukti pembayaran resmi terbit penuh setelah pembayaran diverifikasi.',
            ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.line),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.royalBlue.withValues(alpha: 0.10),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header resmi dengan watermark Tongkonan halus
                Stack(
                  children: [
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      width: 150,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: 0.12,
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (bounds) => const LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: [
                                Colors.white,
                                Color(0x88FFFFFF),
                                Colors.transparent,
                              ],
                              stops: [0.0, 0.5, 1.0],
                            ).createShader(bounds),
                            child: Image.asset(
                              AppBranding.assetHeroTongkonan,
                              fit: BoxFit.cover,
                              alignment: Alignment.topRight,
                              errorBuilder: (_, _, _) =>
                                  const _TongkonanWatermarkSilhouette(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const KatongkonanEmblem(size: 46),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppBranding.pemkabCaps,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: AppTheme.ink,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.3,
                                            height: 1.2,
                                          ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      settings.namaDinas.toUpperCase(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: AppTheme.royalBlueDeep,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            height: 1.2,
                                          ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      AppBranding.appName,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            color: AppTheme.royalBlue,
                                            fontStyle: FontStyle.italic,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const SizedBox(
                                width: 42,
                                height: 42,
                                child: _TongkonanWatermarkSilhouette(
                                  opacity: 0.24,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Dark Royal Blue Pill Banner
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              gradient: AppTheme.headerGradient,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppTheme.gold.withValues(alpha: 0.45),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.royalBlue.withValues(
                                    alpha: 0.22,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '— BUKTI PEMBAYARAN —',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppTheme.gold,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'PAJAK POTONG HEWAN',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                StatusChip(status: transaksi.status),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Detail Transaksi
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _NotaRow(
                        label: 'Nomor Transaksi',
                        value: transaksi.kodeStruk.isEmpty
                            ? '-'
                            : transaksi.kodeStruk,
                        boldValue: true,
                        valueColor: AppTheme.royalBlueDeep,
                      ),
                      _NotaRow(
                        label: 'Tanggal Pembayaran',
                        value: formatTanggalJam(
                          transaksi.paidAt ?? transaksi.createdAt,
                        ),
                      ),
                      _NotaRow(
                        label: 'Acara / Pesta',
                        value: transaksi.namaPesta ?? '-',
                      ),
                      _NotaRow(
                        label: 'Lokasi Pesta',
                        value: transaksi.lokasiLengkap,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: _DashedDivider(),
                      ),
                      _NotaRow(
                        label: 'Wajib Pajak',
                        value: transaksi.namaWajibPajakTampil,
                        boldValue: true,
                      ),
                      if (transaksi.wajibPajakAlamat?.trim().isNotEmpty == true)
                        _NotaRow(
                          label: 'Alamat Wajib Pajak',
                          value: transaksi.wajibPajakAlamat!.trim(),
                        ),
                      if (transaksi.wajibPajakHp?.trim().isNotEmpty == true)
                        _NotaRow(
                          label: 'No. HP / WA',
                          value: transaksi.wajibPajakHp!.trim(),
                        ),
                      _NotaRow(
                        label: 'Yang Dituju',
                        value: transaksi.yangDitujuTampil,
                      ),
                      _NotaRow(
                        label: 'Jenis Tangkean Sura\'',
                        value: transaksi.jenisTangkeanLabel,
                      ),
                      _NotaRow(
                        label: 'Untuk Keperluan',
                        value: _keperluanLabel(),
                      ),
                      if (transaksi.untukKeperluan?.trim().isNotEmpty == true &&
                          transaksi.keterangan?.trim().isNotEmpty == true)
                        _NotaRow(
                          label: 'Keterangan',
                          value: transaksi.keterangan!.trim(),
                        ),
                      _NotaRow(label: 'Metode', value: transaksi.metode),
                      _NotaRow(label: 'Pemungut Pajak', value: pemungut),
                      const SizedBox(height: 12),

                      // Payment Breakdown Pill Rows
                      _BreakdownPillRow(
                        iconWidget: isKerbau
                            ? const BuffaloIcon(size: 16, color: Colors.white)
                            : const PigIcon(size: 16, color: Colors.white),
                        label: 'Nilai Pajak',
                        amount: formatRupiahLengkap(transaksi.nominal),
                      ),
                      if (showBiayaAdmin) ...[
                        const SizedBox(height: 8),
                        _BreakdownPillRow(
                          iconWidget: const Icon(
                            Icons.receipt_long_rounded,
                            size: 15,
                            color: Colors.white,
                          ),
                          label: 'Biaya Administrasi dan Layanan System',
                          amount: formatRupiahLengkap(transaksi.biayaAdmin),
                        ),
                      ],
                      const SizedBox(height: 10),
                      // TOTAL PEMBAYARAN bar
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          gradient: AppTheme.headerGradient,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppTheme.gold.withValues(alpha: 0.4),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.royalBlue.withValues(alpha: 0.2),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'TOTAL PEMBAYARAN',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              formatRupiahLengkap(
                                transaksi.totalBayarEffective,
                              ),
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: AppTheme.gold,
                                fontWeight: FontWeight.w800,
                                fontSize: 16.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Signature & Appreciation Row
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FBFF),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.line),
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                flex: 5,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      'Petugas Pemungut Pajak,',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: AppTheme.muted,
                                            fontSize: 10.5,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    const DigitalSignatureStroke(
                                      width: 112,
                                      height: 38,
                                      color: AppTheme.royalBlue,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      pemungut,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: AppTheme.ink,
                                            fontWeight: FontWeight.w800,
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 1.2,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                color: AppTheme.royalBlue.withValues(
                                  alpha: 0.25,
                                ),
                              ),
                              Expanded(
                                flex: 5,
                                child: Center(
                                  child: Text(
                                    AppBranding.thankYouMessage,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppTheme.royalBlueDeep,
                                      fontStyle: FontStyle.italic,
                                      fontSize: 11,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Inline Verification QR Block
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.skyTint,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppTheme.royalBlue.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.line),
                              ),
                              child: QrCodeView(data: qrValue, size: 116),
                            ),
                            const SizedBox(height: 10),
                            SelectableText(
                              transaksi.kodeStruk.isEmpty
                                  ? '-'
                                  : transaksi.kodeStruk,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: AppTheme.royalBlueDeep,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            TextButton.icon(
                              onPressed: transaksi.kodeStruk.isEmpty
                                  ? null
                                  : () => _salinTeks(
                                      transaksi.kodeStruk,
                                      'Kode verifikasi disalin.',
                                    ),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: const Icon(
                                Icons.copy_all_rounded,
                                size: 16,
                              ),
                              label: const Text('Salin Kode'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // WhatsApp Complaint Pill
                      Material(
                        color: AppTheme.royalBlueDeep,
                        borderRadius: BorderRadius.circular(999),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _salinTeks(
                            settings.nomorWaAduan,
                            'Nomor WhatsApp pengaduan (${settings.nomorWaAduan}) disalin.',
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.support_agent_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text.rich(
                                    TextSpan(
                                      text:
                                          'Jika ada aduan seputar pajak\nHub kami di ',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            height: 1.3,
                                          ),
                                      children: [
                                        TextSpan(
                                          text: settings.nomorWaAduan,
                                          style: const TextStyle(
                                            color: AppTheme.gold,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Bottom wave + Tongkonan accent strip on the card
                const _CardBottomWaveStrip(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: EdgeInsets.fromLTRB(horizontalPad, 10, horizontalPad, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: const Border(top: BorderSide(color: AppTheme.line)),
            boxShadow: [
              BoxShadow(
                color: AppTheme.royalBlueDeep.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (perluBayar) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _busyAction != null
                        ? null
                        : () => Navigator.of(context).pushReplacement(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  PembayaranQrisPage(transaksi: transaksi),
                            ),
                          ),
                    icon: const Icon(Icons.qr_code_2_rounded, size: 20),
                    label: const Text('Bayar dengan QRIS'),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: _BottomBarActionButton(
                      icon: Icons.print_rounded,
                      label: 'Cetak',
                      loading: _busyAction == 'print',
                      onTap: _busyAction != null
                          ? null
                          : () => _cetak(settings, pemungut),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BottomBarActionButton(
                      icon: Icons.picture_as_pdf_rounded,
                      label: 'PDF',
                      loading: _busyAction == 'pdf',
                      onTap: _busyAction != null
                          ? null
                          : () => _sharePdf(settings, pemungut),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BottomBarActionButton(
                      icon: Icons.share_rounded,
                      label: 'Bagikan',
                      primary: true,
                      onTap: _busyAction != null
                          ? null
                          : () => _bagikan(settings, pemungut),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BottomBarActionButton(
                      icon: Icons.verified_rounded,
                      label: 'Verifikasi',
                      onTap: _busyAction != null
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => VerifikasiPage(
                                  initialKode: transaksi.kodeStruk,
                                ),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotaRow extends StatelessWidget {
  const _NotaRow({
    required this.label,
    required this.value,
    this.boldValue = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool boldValue;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppTheme.muted,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: Text(
              value.trim().isEmpty ? '-' : value.trim(),
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: valueColor ?? AppTheme.ink,
                fontWeight: boldValue ? FontWeight.w800 : FontWeight.w600,
                fontSize: 12.8,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownPillRow extends StatelessWidget {
  const _BreakdownPillRow({
    required this.iconWidget,
    required this.label,
    required this.amount,
  });

  final Widget iconWidget;
  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.skyTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.royalBlue.withValues(alpha: 0.16)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        color: AppTheme.royalBlue,
                        shape: BoxShape.circle,
                      ),
                      child: Center(child: iconWidget),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.royalBlueDeep,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: const BoxDecoration(
                gradient: AppTheme.primaryButtonGradient,
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(12),
                ),
              ),
              child: Center(
                child: Text(
                  amount,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardBottomWaveStrip extends StatelessWidget {
  const _CardBottomWaveStrip();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          right: -6,
          top: 0,
          bottom: 8,
          width: 120,
          child: IgnorePointer(
            child: Opacity(
              opacity: 0.08,
              child: Image.asset(
                AppBranding.assetHeroTongkonan,
                fit: BoxFit.cover,
                alignment: Alignment.bottomRight,
                errorBuilder: (_, _, _) =>
                    const _TongkonanWatermarkSilhouette(),
              ),
            ),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BlueGoldWaveDivider(
              height: 20,
              bottomColor: AppTheme.royalBlueDeep,
            ),
            Container(
              width: double.infinity,
              color: AppTheme.royalBlueDeep,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(
                children: [
                  Text(
                    AppBranding.thankYouMessage,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppTheme.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppBranding.footerMotto,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const PassuraBorderStrip(height: 8, subtle: false),
          ],
        ),
      ],
    );
  }
}

class _TongkonanWatermarkSilhouette extends StatelessWidget {
  const _TongkonanWatermarkSilhouette({this.opacity = 1.0});

  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: CustomPaint(painter: const _TongkonanSilhouettePainter()),
    );
  }
}

class _TongkonanSilhouettePainter extends CustomPainter {
  const _TongkonanSilhouettePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final paint = Paint()
      ..color = AppTheme.royalBlue
      ..style = PaintingStyle.fill;

    final roof = Path()
      ..moveTo(w * 0.10, h * 0.22)
      ..quadraticBezierTo(w * 0.50, h * 0.50, w * 0.90, h * 0.22)
      ..lineTo(w * 0.78, h * 0.56)
      ..lineTo(w * 0.22, h * 0.56)
      ..close();
    canvas.drawPath(roof, paint);

    canvas.drawRect(
      Rect.fromLTWH(w * 0.30, h * 0.58, w * 0.40, h * 0.16),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.34, h * 0.74, w * 0.07, h * 0.18),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.59, h * 0.74, w * 0.07, h * 0.18),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _TongkonanSilhouettePainter oldDelegate) =>
      false;
}

class _BottomBarActionButton extends StatelessWidget {
  const _BottomBarActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Colors.white : AppTheme.royalBlueDeep;

    return Container(
      height: 52,
      decoration: BoxDecoration(
        gradient: primary ? AppTheme.primaryButtonGradient : null,
        color: primary ? null : AppTheme.skyTint,
        borderRadius: BorderRadius.circular(14),
        border: primary
            ? null
            : Border.all(color: AppTheme.royalBlue.withValues(alpha: 0.2)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (loading)
                  SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  )
                else
                  Icon(icon, size: 18, color: fg),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(
        painter: _DashedLinePainter(AppTheme.royalBlue.withValues(alpha: 0.28)),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  _DashedLinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.1;
    const dash = 5.0;
    const gap = 4.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + dash, 0), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.color,
    required this.foreground,
    required this.icon,
    required this.text,
  });

  final Color color;
  final Color foreground;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: foreground.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: foreground.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: foreground, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
