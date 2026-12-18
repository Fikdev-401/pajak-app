import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/config/app_branding.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/laporan_acara_model.dart';
import '../../../data/models/laporan_rekap_model.dart';
import '../../../data/models/pesta_model.dart';
import '../../../data/models/rekap_kecamatan_model.dart';
import '../../../data/models/rekap_penyetor_model.dart';
import '../../../data/models/transaksi_model.dart';

/// Membuat dan membagikan laporan PDF/XLSX dari data server maupun lokal.
class LaporanExportService {
  const LaporanExportService._();

  static const _royalBlue = PdfColor.fromInt(0xFF0A3D91);
  static const _royalBlueDeep = PdfColor.fromInt(0xFF062863);
  static const _skyTint = PdfColor.fromInt(0xFFEAF2FF);
  static const _gold = PdfColor.fromInt(0xFFF2C230);
  static const _borderColor = PdfColor.fromInt(0xFFCBD5E1);
  static const _textMuted = PdfColor.fromInt(0xFF475569);
  static const _textDark = PdfColor.fromInt(0xFF0F172A);
  static const _zebraBg = PdfColor.fromInt(0xFFF8FAFC);

  static String _labelKategori(String kode) {
    if (kode == 'TANPA_KATEGORI') return 'Belum ditentukan';
    return PestaModel.daftarKategori[kode] ?? kode;
  }

  static String _statusLabel(String status) {
    switch (status) {
      case 'LUNAS':
        return 'Lunas';
      case 'PENDING':
        return 'Menunggu';
      case 'VOID':
        return 'Void';
      default:
        return status;
    }
  }

  static String _namaFile(String dasar, String ekstensi) {
    final now = DateTime.now();
    final tanggal =
        '${now.year}${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}';
    return '$dasar-$tanggal.$ekstensi';
  }

  static String _safeSlug(String value, {String fallback = 'dokumen'}) {
    final cleaned = value
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    return cleaned.isEmpty ? fallback : cleaned;
  }

  static String _formatPeriode(DateTime? dari, DateTime? sampai) {
    if (dari == null && sampai == null) return 'Semua Periode';
    if (dari != null && sampai != null) {
      return '${formatTanggal(dari)} s/d ${formatTanggal(sampai)}';
    }
    if (dari != null) return 'Mulai ${formatTanggal(dari)}';
    return 'Sampai ${formatTanggal(sampai)}';
  }

  static Future<pw.MemoryImage?> _loadAssetImage(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      return pw.MemoryImage(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Bukti Pembayaran (Photo 1)
  // ---------------------------------------------------------------------------

  static Future<void> shareBuktiPembayaranPdf(
    TransaksiModel trx, {
    String? namaDinas,
    String? nomorWaAduan,
    String? petugasFallback,
    String ukuranKertas = '80mm',
  }) async {
    final bytes = await pdfBuktiPembayaranBytes(
      trx,
      namaDinas: namaDinas,
      nomorWaAduan: nomorWaAduan,
      petugasFallback: petugasFallback,
      ukuranKertas: ukuranKertas,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: _namaFile(
        'bukti-pembayaran-${_safeSlug(trx.kodeStruk, fallback: 'struk')}',
        'pdf',
      ),
    );
  }

  static Future<void> printBuktiPembayaran(
    TransaksiModel trx, {
    String? namaDinas,
    String? nomorWaAduan,
    String? petugasFallback,
    String ukuranKertas = '80mm',
  }) async {
    final bytes = await pdfBuktiPembayaranBytes(
      trx,
      namaDinas: namaDinas,
      nomorWaAduan: nomorWaAduan,
      petugasFallback: petugasFallback,
      ukuranKertas: ukuranKertas,
    );
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: _namaFile(
        'bukti-pembayaran-${_safeSlug(trx.kodeStruk, fallback: 'struk')}',
        'pdf',
      ),
    );
  }

  static Future<Uint8List> pdfBuktiPembayaranBytes(
    TransaksiModel trx, {
    String? namaDinas,
    String? nomorWaAduan,
    String? petugasFallback,
    String ukuranKertas = '80mm',
  }) async {
    final paper = ukuranKertas.trim().toUpperCase();
    final is58 = paper == '58MM';
    final isA4 = paper == 'A4';
    final isRoll = !isA4;

    final pageFormat = is58
        ? PdfPageFormat.roll57
        : (isA4 ? PdfPageFormat.a4 : PdfPageFormat.roll80);
    final pageMargin = is58
        ? const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 12)
        : (isA4
              ? const pw.EdgeInsets.all(28)
              : const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 14));

    final kvLabelWidth = is58 ? 54.0 : (isA4 ? 170.0 : 74.0);
    final kvFontSize = is58 ? 6.2 : (isA4 ? 9.0 : 7.2);
    final kvValueFontSize = is58 ? 6.5 : (isA4 ? 9.5 : 7.5);
    final kvVerticalPad = is58 ? 1.5 : (isA4 ? 3.5 : 2.0);
    final qrSize = is58 ? 52.0 : (isA4 ? 78.0 : 58.0);
    final ttdWidth = is58 ? 64.0 : (isA4 ? 96.0 : 78.0);
    final ttdHeight = is58 ? 20.0 : (isA4 ? 30.0 : 24.0);

    final emblem = await _loadAssetImage(AppBranding.assetPemkabEmblem);
    final dinasLabel = (namaDinas?.trim().isNotEmpty == true)
        ? namaDinas!.trim()
        : AppBranding.defaultDinasName;
    final waAduan = (nomorWaAduan?.trim().isNotEmpty == true)
        ? nomorWaAduan!.trim()
        : AppBranding.defaultWaAduan;
    final pemungut = (trx.petugasNama?.trim().isNotEmpty == true)
        ? trx.petugasNama!.trim()
        : (petugasFallback?.trim().isNotEmpty == true
              ? petugasFallback!.trim()
              : '-');
    final keperluan = (trx.untukKeperluan?.trim().isNotEmpty == true)
        ? trx.untukKeperluan!.trim()
        : (trx.keterangan?.trim().isNotEmpty == true
              ? trx.keterangan!.trim()
              : '-');
    final qrValue = trx.kodeStruk.trim().isNotEmpty
        ? trx.kodeStruk.trim()
        : 'SMART-KATONGKONAN';

    final doc = pw.Document();
    List<pw.Widget> buildContent(pw.Context context) => [
          _kopHeader(
            emblem: emblem,
            namaDinas: dinasLabel,
            status: trx.status,
            compact: isRoll,
            ultraCompact: is58,
          ),
          pw.SizedBox(height: isRoll ? 6 : 10),
          pw.Container(
            width: double.infinity,
            padding: pw.EdgeInsets.symmetric(
              horizontal: is58 ? 8 : (isRoll ? 10 : 14),
              vertical: is58 ? 6 : (isRoll ? 7 : 10),
            ),
            decoration: pw.BoxDecoration(
              color: _royalBlue,
              borderRadius: pw.BorderRadius.circular(isRoll ? 4 : 6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  'BUKTI PEMBAYARAN',
                  style: pw.TextStyle(
                    fontSize: is58 ? 9 : (isRoll ? 10.5 : 13),
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                    letterSpacing: isRoll ? 0.6 : 1.0,
                  ),
                ),
                pw.SizedBox(height: isRoll ? 1 : 2),
                pw.Text(
                  'PAJAK POTONG HEWAN',
                  style: pw.TextStyle(
                    fontSize: is58 ? 6.8 : (isRoll ? 7.8 : 9.5),
                    fontWeight: pw.FontWeight.bold,
                    color: _gold,
                    letterSpacing: isRoll ? 0.5 : 0.8,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: isRoll ? 7 : 12),
          pw.Container(
            padding: pw.EdgeInsets.all(is58 ? 6 : (isRoll ? 8 : 14)),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: pw.BorderRadius.circular(isRoll ? 4 : 6),
              border: pw.Border.all(color: _borderColor, width: 0.8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                _buktiKvRow(
                  'Nomor Transaksi',
                  trx.kodeStruk.isEmpty ? '-' : trx.kodeStruk,
                  boldValue: true,
                  valueColor: _royalBlueDeep,
                  labelWidth: kvLabelWidth,
                  fontSize: kvFontSize,
                  valueFontSize: kvValueFontSize,
                  verticalPadding: kvVerticalPad,
                ),
                _buktiKvRow(
                  'Tanggal Pembayaran',
                  formatTanggalJam(trx.paidAt ?? trx.createdAt),
                  labelWidth: kvLabelWidth,
                  fontSize: kvFontSize,
                  valueFontSize: kvValueFontSize,
                  verticalPadding: kvVerticalPad,
                ),
                _buktiKvRow(
                  'Acara / Pesta',
                  trx.namaPesta?.trim().isNotEmpty == true
                      ? trx.namaPesta!.trim()
                      : '-',
                  labelWidth: kvLabelWidth,
                  fontSize: kvFontSize,
                  valueFontSize: kvValueFontSize,
                  verticalPadding: kvVerticalPad,
                ),
                _buktiKvRow(
                  'Lokasi Pesta',
                  trx.lokasiLengkap,
                  labelWidth: kvLabelWidth,
                  fontSize: kvFontSize,
                  valueFontSize: kvValueFontSize,
                  verticalPadding: kvVerticalPad,
                ),
                _dashedDivider(compact: isRoll),
                _buktiKvRow(
                  'Wajib Pajak',
                  trx.namaWajibPajakTampil,
                  labelWidth: kvLabelWidth,
                  fontSize: kvFontSize,
                  valueFontSize: kvValueFontSize,
                  verticalPadding: kvVerticalPad,
                ),
                if (trx.wajibPajakAlamat?.trim().isNotEmpty == true)
                  _buktiKvRow(
                    'Alamat Wajib Pajak',
                    trx.wajibPajakAlamat!.trim(),
                    labelWidth: kvLabelWidth,
                    fontSize: kvFontSize,
                    valueFontSize: kvValueFontSize,
                    verticalPadding: kvVerticalPad,
                  ),
                if (trx.wajibPajakHp?.trim().isNotEmpty == true)
                  _buktiKvRow(
                    'No. HP / WA',
                    trx.wajibPajakHp!.trim(),
                    labelWidth: kvLabelWidth,
                    fontSize: kvFontSize,
                    valueFontSize: kvValueFontSize,
                    verticalPadding: kvVerticalPad,
                  ),
                _buktiKvRow(
                  'Yang Dituju',
                  trx.yangDitujuTampil,
                  labelWidth: kvLabelWidth,
                  fontSize: kvFontSize,
                  valueFontSize: kvValueFontSize,
                  verticalPadding: kvVerticalPad,
                ),
                _buktiKvRow(
                  'Jenis Tangkean Sura\'',
                  trx.jenisTangkeanLabel,
                  labelWidth: kvLabelWidth,
                  fontSize: kvFontSize,
                  valueFontSize: kvValueFontSize,
                  verticalPadding: kvVerticalPad,
                ),
                _buktiKvRow(
                  'Untuk Keperluan',
                  keperluan,
                  labelWidth: kvLabelWidth,
                  fontSize: kvFontSize,
                  valueFontSize: kvValueFontSize,
                  verticalPadding: kvVerticalPad,
                ),
                if (trx.untukKeperluan?.trim().isNotEmpty == true &&
                    trx.keterangan?.trim().isNotEmpty == true)
                  _buktiKvRow(
                    'Keterangan',
                    trx.keterangan!.trim(),
                    labelWidth: kvLabelWidth,
                    fontSize: kvFontSize,
                    valueFontSize: kvValueFontSize,
                    verticalPadding: kvVerticalPad,
                  ),
                _buktiKvRow(
                  'Pemungut Pajak',
                  pemungut,
                  labelWidth: kvLabelWidth,
                  fontSize: kvFontSize,
                  valueFontSize: kvValueFontSize,
                  verticalPadding: kvVerticalPad,
                ),
                _dashedDivider(compact: isRoll),
                _buktiKvRow(
                  'Nilai Pajak',
                  formatRupiahLengkap(trx.nominal),
                  boldValue: true,
                  labelWidth: kvLabelWidth,
                  fontSize: kvFontSize,
                  valueFontSize: kvValueFontSize,
                  verticalPadding: kvVerticalPad,
                ),
                if (trx.biayaAdmin > 0)
                  _buktiKvRow(
                    'Biaya Admin & Layanan',
                    formatRupiahLengkap(trx.biayaAdmin),
                    labelWidth: kvLabelWidth,
                    fontSize: kvFontSize,
                    valueFontSize: kvValueFontSize,
                    verticalPadding: kvVerticalPad,
                  ),
                pw.SizedBox(height: isRoll ? 4 : 6),
                pw.Container(
                  padding: pw.EdgeInsets.symmetric(
                    horizontal: is58 ? 6 : (isRoll ? 8 : 12),
                    vertical: is58 ? 5 : (isRoll ? 6 : 9),
                  ),
                  decoration: pw.BoxDecoration(
                    color: _royalBlueDeep,
                    borderRadius: pw.BorderRadius.circular(isRoll ? 4 : 5),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'TOTAL PEMBAYARAN',
                        style: pw.TextStyle(
                          fontSize: is58 ? 6.8 : (isRoll ? 8 : 10),
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                      pw.Text(
                        formatRupiahLengkap(trx.totalBayarEffective),
                        style: pw.TextStyle(
                          fontSize: is58 ? 7.8 : (isRoll ? 9.5 : 12),
                          fontWeight: pw.FontWeight.bold,
                          color: _gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: isRoll ? 8 : 14),
          // TTD Petugas Pemungut Pajak di kanan atas (langsung di bawah kotak total pembayaran)
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    'Petugas Pemungut Pajak,',
                    style: pw.TextStyle(
                      fontSize: is58 ? 6.5 : (isRoll ? 7.5 : 8.5),
                      color: _textMuted,
                    ),
                  ),
                  pw.SizedBox(height: isRoll ? 3 : 4),
                  if (pemungut != '-')
                    _ttdPetugasGraphic(width: ttdWidth, height: ttdHeight)
                  else
                    pw.SizedBox(height: ttdHeight),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    pemungut == '-' ? '(...........................)' : pemungut,
                    style: pw.TextStyle(
                      fontSize: is58 ? 7.2 : (isRoll ? 8.2 : 9.5),
                      fontWeight: pw.FontWeight.bold,
                      color: _textDark,
                      decoration: pemungut == '-'
                          ? pw.TextDecoration.none
                          : pw.TextDecoration.underline,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: isRoll ? 10 : 16),
          // QR Code verifikasi di pojok kiri bawah, sejajar dengan info aduan & penutup
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Container(
                padding: pw.EdgeInsets.all(is58 ? 4 : (isRoll ? 5 : 8)),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(isRoll ? 4 : 6),
                  border: pw.Border.all(color: _borderColor, width: 0.8),
                ),
                child: pw.Column(
                  children: [
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: qrValue,
                      width: qrSize,
                      height: qrSize,
                    ),
                    pw.SizedBox(height: isRoll ? 2 : 4),
                    pw.Text(
                      trx.kodeStruk.isEmpty ? '-' : trx.kodeStruk,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: is58 ? 4.8 : (isRoll ? 5.5 : 6.5),
                        fontWeight: pw.FontWeight.bold,
                        color: _royalBlueDeep,
                      ),
                    ),
                    pw.Text(
                      'Pindai untuk verifikasi',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: is58 ? 4.8 : (isRoll ? 5.5 : 6.5),
                        color: _textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: is58 ? 6 : (isRoll ? 8 : 14)),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Container(
                      padding: pw.EdgeInsets.symmetric(
                        horizontal: is58 ? 6 : (isRoll ? 8 : 14),
                        vertical: is58 ? 4 : (isRoll ? 5 : 6),
                      ),
                      decoration: pw.BoxDecoration(
                        color: _skyTint,
                        borderRadius: pw.BorderRadius.circular(isRoll ? 6 : 10),
                        border: pw.Border.all(color: _royalBlue, width: 0.8),
                      ),
                      child: pw.Text(
                        'Layanan Pengaduan / WhatsApp: $waAduan',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: is58 ? 5.5 : (isRoll ? 6.5 : 8.5),
                          fontWeight: pw.FontWeight.bold,
                          color: _royalBlueDeep,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: isRoll ? 5 : 8),
                    pw.Text(
                      AppBranding.thankYouMessage,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: is58 ? 5.5 : (isRoll ? 6.5 : 8.5),
                        fontWeight: pw.FontWeight.bold,
                        color: _royalBlueDeep,
                      ),
                    ),
                    pw.SizedBox(height: isRoll ? 2 : 3),
                    pw.Text(
                      AppBranding.footerMotto,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: is58 ? 5.0 : (isRoll ? 6.0 : 7.5),
                        fontStyle: pw.FontStyle.italic,
                        color: _textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ];

    if (isRoll) {
      doc.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pageMargin,
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              ...buildContent(context),
              pw.SizedBox(height: 8),
              _compactFooter(context),
            ],
          ),
        ),
      );
    } else {
      doc.addPage(
        pw.MultiPage(
          pageFormat: pageFormat,
          margin: pageMargin,
          footer: _footer,
          build: buildContent,
        ),
      );
    }
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // Rekap Penerimaan Per Kecamatan (Photo 2)
  // ---------------------------------------------------------------------------

  static Future<void> shareRekapKecamatanPdf(
    RekapKecamatanModel data, {
    String? periodeLabel,
    String? dibuatOleh,
    String? namaDinas,
  }) async {
    final bytes = await pdfRekapKecamatanBytes(
      data,
      periodeLabel: periodeLabel,
      dibuatOleh: dibuatOleh,
      namaDinas: namaDinas,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: _namaFile('rekap-kecamatan', 'pdf'),
    );
  }

  static Future<void> printRekapKecamatan(
    RekapKecamatanModel data, {
    String? periodeLabel,
    String? dibuatOleh,
    String? namaDinas,
  }) async {
    final bytes = await pdfRekapKecamatanBytes(
      data,
      periodeLabel: periodeLabel,
      dibuatOleh: dibuatOleh,
      namaDinas: namaDinas,
    );
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: _namaFile('rekap-kecamatan', 'pdf'),
    );
  }

  static Future<Uint8List> pdfRekapKecamatanBytes(
    RekapKecamatanModel data, {
    String? periodeLabel,
    String? dibuatOleh,
    String? namaDinas,
  }) async {
    final emblem = await _loadAssetImage(AppBranding.assetPemkabEmblem);
    final periode = (periodeLabel?.trim().isNotEmpty == true)
        ? periodeLabel!.trim()
        : _formatPeriode(data.dari, data.sampai);
    final kecamatanTampil = (data.selectedKecamatan?.trim().isNotEmpty == true)
        ? data.selectedKecamatan!.trim()
        : 'Semua Kecamatan';
    final r = data.ringkasan;
    final totalTrx = data.items.fold<int>(
      0,
      (sum, item) => sum + item.jumlahTransaksi,
    );

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        footer: _footer,
        build: (context) => [
          _kop(
            'REKAPITULASI PENERIMAAN PAJAK POTONG HEWAN PER KECAMATAN',
            emblem: emblem,
            namaDinas: namaDinas,
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              _metaPill('Kecamatan', kecamatanTampil),
              pw.SizedBox(width: 8),
              _metaPill('Periode', periode),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            children: [
              _summaryBox(
                'Rambu Solo\'',
                '${r.rambuSoloPesta} Pesta',
                formatRupiahLengkap(r.rambuSoloNominal),
              ),
              pw.SizedBox(width: 6),
              _summaryBox(
                'Rambu Tuka\'',
                '${r.rambuTukaPesta} Pesta',
                formatRupiahLengkap(r.rambuTukaNominal),
              ),
              pw.SizedBox(width: 6),
              _summaryBox(
                'Kerbau',
                '${r.kerbauCount} Ekor (${r.kerbauPesta} Pesta)',
                formatRupiahLengkap(r.kerbauNominal),
              ),
              pw.SizedBox(width: 6),
              _summaryBox(
                'Babi',
                '${r.babiCount} Ekor (${r.babiPesta} Pesta)',
                formatRupiahLengkap(r.babiNominal),
              ),
              pw.SizedBox(width: 6),
              _summaryBox(
                'Total Penerimaan',
                '${r.totalPesta} Pesta',
                formatRupiahLengkap(r.totalPenerimaan),
                highlight: true,
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          if (data.items.isEmpty)
            _emptyBox('Tidak ada data penerimaan pada filter yang dipilih.')
          else
            _styledTable(
              headers: const [
                'No',
                'Tanggal',
                'Nama Pesta',
                'Kategori',
                'Kecamatan',
                'Tangkean Sura\'',
                'Trx',
                'Nilai Pajak',
                'Keterangan',
              ],
              data: [
                ...data.items.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final item = entry.value;
                  final no = item.no > 0 ? item.no : idx + 1;
                  return [
                    '$no',
                    formatTanggal(item.tanggal),
                    item.namaPesta.isEmpty ? '-' : item.namaPesta,
                    item.kategoriLabel,
                    item.kecamatan.isEmpty ? '-' : item.kecamatan,
                    item.jenisTangkeanSura.isEmpty
                        ? '-'
                        : item.jenisTangkeanSura,
                    '${item.jumlahTransaksi}',
                    formatRupiahLengkap(item.nilaiPajak),
                    item.keterangan.isEmpty ? '-' : item.keterangan,
                  ];
                }),
                [
                  '',
                  '',
                  'TOTAL (${r.totalPesta} Pesta)',
                  '',
                  '',
                  '',
                  '$totalTrx',
                  formatRupiahLengkap(r.totalPenerimaan),
                  '',
                ],
              ],
              headerFontSize: 8,
              cellFontSize: 7.5,
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 4,
              ),
              highlightRowIndex: data.items.length + 1,
              cellAlignments: const {
                0: pw.Alignment.center,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.centerLeft,
                5: pw.Alignment.centerLeft,
                6: pw.Alignment.centerRight,
                7: pw.Alignment.centerRight,
                8: pw.Alignment.centerLeft,
              },
              columnWidths: const {
                0: pw.FixedColumnWidth(24),
                1: pw.FlexColumnWidth(1.1),
                2: pw.FlexColumnWidth(2.2),
                3: pw.FlexColumnWidth(1.1),
                4: pw.FlexColumnWidth(1.2),
                5: pw.FlexColumnWidth(1.3),
                6: pw.FixedColumnWidth(30),
                7: pw.FlexColumnWidth(1.3),
                8: pw.FlexColumnWidth(1.6),
              },
            ),
          pw.SizedBox(height: 18),
          _tandaTangan(dibuatOleh),
        ],
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // Rekap Penerimaan Per Penyetor (Photo 3)
  // ---------------------------------------------------------------------------

  static Future<void> shareRekapPenyetorPdf(
    RekapPenyetorModel data, {
    String? periodeLabel,
    String? dibuatOleh,
    String? namaDinas,
  }) async {
    final bytes = await pdfRekapPenyetorBytes(
      data,
      periodeLabel: periodeLabel,
      dibuatOleh: dibuatOleh,
      namaDinas: namaDinas,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: _namaFile('rekap-penyetor', 'pdf'),
    );
  }

  static Future<void> printRekapPenyetor(
    RekapPenyetorModel data, {
    String? periodeLabel,
    String? dibuatOleh,
    String? namaDinas,
  }) async {
    final bytes = await pdfRekapPenyetorBytes(
      data,
      periodeLabel: periodeLabel,
      dibuatOleh: dibuatOleh,
      namaDinas: namaDinas,
    );
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: _namaFile('rekap-penyetor', 'pdf'),
    );
  }

  static Future<Uint8List> pdfRekapPenyetorBytes(
    RekapPenyetorModel data, {
    String? periodeLabel,
    String? dibuatOleh,
    String? namaDinas,
  }) async {
    final emblem = await _loadAssetImage(AppBranding.assetPemkabEmblem);
    final periode = (periodeLabel?.trim().isNotEmpty == true)
        ? periodeLabel!.trim()
        : _formatPeriode(data.dari, data.sampai);
    final kecamatanTampil = (data.selectedKecamatan?.trim().isNotEmpty == true)
        ? data.selectedKecamatan!.trim()
        : 'Semua Kecamatan';
    final r = data.ringkasan;

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        footer: _footer,
        build: (context) => [
          _kop(
            'REKAPITULASI PENERIMAAN PAJAK POTONG HEWAN PER PENYETOR',
            emblem: emblem,
            namaDinas: namaDinas,
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              _metaPill('Periode', periode),
              pw.SizedBox(width: 8),
              _metaPill('Kecamatan', kecamatanTampil),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            children: [
              _summaryBox(
                'Kerbau',
                '${r.kerbauCount} Ekor x ${formatRupiahLengkap(r.kerbauTarif)}',
                formatRupiahLengkap(r.kerbauTotal),
              ),
              pw.SizedBox(width: 6),
              _summaryBox(
                'Babi',
                '${r.babiCount} Ekor x ${formatRupiahLengkap(r.babiTarif)}',
                formatRupiahLengkap(r.babiTotal),
              ),
              pw.SizedBox(width: 6),
              _summaryBox(
                'Penerimaan Pajak',
                '${r.totalTransaksi} Transaksi',
                formatRupiahLengkap(r.totalPenerimaan),
              ),
              pw.SizedBox(width: 6),
              _summaryBox(
                'Total Biaya Admin',
                'Layanan System',
                formatRupiahLengkap(r.totalBiayaAdmin),
              ),
              pw.SizedBox(width: 6),
              _summaryBox(
                'Total Bayar Semua',
                'Pajak + Biaya Admin',
                formatRupiahLengkap(r.totalBayarSemua),
                highlight: true,
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          if (data.items.isEmpty)
            _emptyBox('Tidak ada transaksi penyetor pada filter yang dipilih.')
          else
            _styledTable(
              headers: const [
                'No',
                'Tanggal',
                'Kode Struk',
                'Nama Penyetor',
                'Acara / Kec.',
                'Tangkean',
                'Tarif Pajak',
                'Nilai Pajak',
                'Biaya Admin',
                'Total Bayar',
                'Keterangan',
              ],
              data: [
                ...data.items.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final item = entry.value;
                  final no = item.no > 0 ? item.no : idx + 1;
                  final acaraParts = [
                    if (item.namaPesta.trim().isNotEmpty) item.namaPesta.trim(),
                    if (item.kecamatan.trim().isNotEmpty) item.kecamatan.trim(),
                  ];
                  return [
                    '$no',
                    formatTanggal(item.tanggal),
                    item.kodeStruk.isEmpty ? '-' : item.kodeStruk,
                    item.namaPenyetor.isEmpty ? '-' : item.namaPenyetor,
                    acaraParts.isEmpty ? '-' : acaraParts.join(' • '),
                    item.jenisTangkeanSura.isEmpty
                        ? '-'
                        : item.jenisTangkeanSura,
                    formatRupiahLengkap(item.tarifPajak),
                    formatRupiahLengkap(item.nilaiPajak),
                    formatRupiahLengkap(item.biayaAdmin),
                    formatRupiahLengkap(item.totalBayar),
                    item.keterangan.isEmpty ? '-' : item.keterangan,
                  ];
                }),
                [
                  '',
                  '',
                  '',
                  'TOTAL (${r.totalTransaksi} Trx)',
                  '',
                  '',
                  '',
                  formatRupiahLengkap(r.totalPenerimaan),
                  formatRupiahLengkap(r.totalBiayaAdmin),
                  formatRupiahLengkap(r.totalBayarSemua),
                  '',
                ],
              ],
              headerFontSize: 7.5,
              cellFontSize: 7.2,
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 4,
              ),
              highlightRowIndex: data.items.length + 1,
              cellAlignments: const {
                0: pw.Alignment.center,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.centerLeft,
                5: pw.Alignment.center,
                6: pw.Alignment.centerRight,
                7: pw.Alignment.centerRight,
                8: pw.Alignment.centerRight,
                9: pw.Alignment.centerRight,
                10: pw.Alignment.centerLeft,
              },
              columnWidths: const {
                0: pw.FixedColumnWidth(22),
                1: pw.FlexColumnWidth(1.0),
                2: pw.FlexColumnWidth(1.3),
                3: pw.FlexColumnWidth(1.4),
                4: pw.FlexColumnWidth(1.6),
                5: pw.FlexColumnWidth(0.8),
                6: pw.FlexColumnWidth(1.0),
                7: pw.FlexColumnWidth(1.0),
                8: pw.FlexColumnWidth(0.9),
                9: pw.FlexColumnWidth(1.1),
                10: pw.FlexColumnWidth(1.2),
              },
            ),
          pw.SizedBox(height: 18),
          _tandaTangan(dibuatOleh),
        ],
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // Detail acara
  // ---------------------------------------------------------------------------

  static Future<void> shareAcaraPdf(
    LaporanAcaraModel data, {
    String? dibuatOleh,
  }) async {
    final bytes = await pdfAcaraBytes(data, dibuatOleh: dibuatOleh);
    await Printing.sharePdf(
      bytes: bytes,
      filename: _namaFile('laporan-acara-${data.pesta.id}', 'pdf'),
    );
  }

  static Future<void> shareAcaraExcel(
    LaporanAcaraModel data, {
    String? dibuatOleh,
  }) async {
    final bytes = excelAcaraBytes(data, dibuatOleh: dibuatOleh);
    await _bagikanBytes(
      bytes,
      _namaFile('laporan-acara-${data.pesta.id}', 'xlsx'),
    );
  }

  static Future<Uint8List> pdfAcaraBytes(
    LaporanAcaraModel data, {
    String? dibuatOleh,
  }) async {
    final emblem = await _loadAssetImage(AppBranding.assetPemkabEmblem);
    final doc = pw.Document();
    final pesta = data.pesta;
    final ringkasan = data.ringkasan;
    final lunas = data.transaksi.where((t) => t.lunas).toList();
    final nonLunas = data.transaksi.where((t) => !t.lunas).toList();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: _footer,
        build: (context) => [
          _kop('LAPORAN PEMASUKAN PAJAK POTONG HEWAN', emblem: emblem),
          pw.SizedBox(height: 12),
          _infoGrid([
            ['Nama pesta', pesta.namaPesta],
            ['Kategori', pesta.kategoriLabel],
            ['Tanggal acara', formatTanggal(pesta.tanggalAcara)],
            ['Pemilik', pesta.namaPemilik],
            ['Wilayah', '${pesta.lembang}, ${pesta.kecamatan}'],
            ['Surat izin', pesta.noSuratIzin],
          ]),
          pw.SizedBox(height: 14),
          _ringkasanAcara(ringkasan),
          pw.SizedBox(height: 16),
          pw.Text(
            'Rincian transaksi lunas',
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: _royalBlueDeep,
            ),
          ),
          pw.SizedBox(height: 6),
          if (lunas.isEmpty)
            pw.Text(
              'Belum ada transaksi lunas.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            )
          else
            _tabelTransaksi(lunas),
          if (nonLunas.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text(
              'Transaksi menunggu & void (tidak dihitung dalam total)',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: _royalBlueDeep,
              ),
            ),
            pw.SizedBox(height: 6),
            _tabelTransaksi(nonLunas),
          ],
          pw.SizedBox(height: 10),
          if (ringkasan.perPetugas.isNotEmpty) ...[
            pw.Text(
              'Penerima per petugas (lunas)',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: _royalBlueDeep,
              ),
            ),
            pw.SizedBox(height: 6),
            _tabelPetugas(ringkasan.perPetugas),
            pw.SizedBox(height: 12),
          ],
          pw.Text(
            'Catatan: total pemasukan hanya menghitung transaksi berstatus '
            'LUNAS. Transaksi menunggu dan void ditampilkan terpisah.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 22),
          _tandaTangan(dibuatOleh),
        ],
      ),
    );
    return doc.save();
  }

  static List<int> excelAcaraBytes(
    LaporanAcaraModel data, {
    String? dibuatOleh,
  }) {
    final excel = Excel.createExcel();
    final namaSheet = 'Detail Acara';
    _hapusSheetDefault(excel, namaSheet);
    final sheet = excel[namaSheet];
    final pesta = data.pesta;
    final ringkasan = data.ringkasan;
    final lunas = data.transaksi.where((t) => t.lunas).toList();
    final nonLunas = data.transaksi.where((t) => !t.lunas).toList();

    var row = 0;
    _judulExcel(sheet, row++, 'LAPORAN PEMASUKAN PAJAK POTONG HEWAN', kolom: 7);
    _barisExcel(sheet, row++, 'Nama pesta', pesta.namaPesta);
    _barisExcel(sheet, row++, 'Kategori', pesta.kategoriLabel);
    _barisExcel(
      sheet,
      row++,
      'Tanggal acara',
      formatTanggal(pesta.tanggalAcara),
    );
    _barisExcel(sheet, row++, 'Pemilik', pesta.namaPemilik);
    _barisExcel(
      sheet,
      row++,
      'Wilayah',
      '${pesta.lembang}, ${pesta.kecamatan}',
    );
    _barisExcel(sheet, row++, 'Surat izin', pesta.noSuratIzin);
    row += 1;
    _barisExcel(
      sheet,
      row++,
      'Total lunas',
      formatRupiahLengkap(ringkasan.totalNominal),
    );
    _barisExcel(sheet, row++, 'Jumlah lunas', '${ringkasan.jumlahLunas}');
    _barisExcel(sheet, row++, 'Jumlah menunggu', '${ringkasan.jumlahPending}');
    _barisExcel(sheet, row++, 'Jumlah void', '${ringkasan.jumlahVoid}');
    row += 1;

    const headers = [
      'Kode struk',
      'Jenis hewan',
      'Nominal',
      'Metode',
      'Status',
      'Petugas penerima',
      'Waktu bayar',
    ];
    row = _tulisTabelTransaksiExcel(
      sheet,
      row,
      'Transaksi Lunas',
      headers,
      lunas,
      kosongPesan: 'Belum ada transaksi lunas.',
    );

    if (nonLunas.isNotEmpty) {
      row += 1;
      row = _tulisTabelTransaksiExcel(
        sheet,
        row,
        'Transaksi Menunggu & Void (Tidak Masuk Total)',
        headers,
        nonLunas,
      );
    }

    if (ringkasan.perPetugas.isNotEmpty) {
      row += 1;
      _seksiExcel(sheet, row++, 'Penerima per Petugas (Lunas)');
      _headerExcel(sheet, row++, const [
        'Petugas',
        'Email',
        'Jumlah transaksi',
        'Total',
      ]);
      for (final item in ringkasan.perPetugas) {
        _dataExcel(sheet, row++, [
          item.nama,
          item.email ?? '-',
          item.jumlah,
          item.total,
        ]);
      }
    }

    row += 1;
    _barisExcel(sheet, row++, 'Dibuat oleh', dibuatOleh ?? '-');
    _barisExcel(sheet, row++, 'Mengetahui', 'Pimpinan');

    for (var col = 0; col < headers.length; col++) {
      sheet.setColumnWidth(col, col == 0 ? 22 : 18);
    }

    return _encodeExcel(excel);
  }

  // ---------------------------------------------------------------------------
  // Rekap
  // ---------------------------------------------------------------------------

  static Future<void> shareRekapPdf(
    LaporanRekapModel data,
    RekapAcaraModel? rincian, {
    String? dibuatOleh,
  }) async {
    final bytes = await pdfRekapBytes(data, rincian, dibuatOleh: dibuatOleh);
    await Printing.sharePdf(
      bytes: bytes,
      filename: _namaFile('laporan-rekap-${data.mode}', 'pdf'),
    );
  }

  static Future<void> shareRekapExcel(
    LaporanRekapModel data,
    RekapAcaraModel? rincian, {
    String? dibuatOleh,
  }) async {
    final bytes = excelRekapBytes(data, rincian, dibuatOleh: dibuatOleh);
    await _bagikanBytes(bytes, _namaFile('laporan-rekap-${data.mode}', 'xlsx'));
  }

  static Future<Uint8List> pdfRekapBytes(
    LaporanRekapModel data,
    RekapAcaraModel? rincian, {
    String? dibuatOleh,
  }) async {
    final emblem = await _loadAssetImage(AppBranding.assetPemkabEmblem);
    final doc = pw.Document();
    final judul = data.mode == 'tahun' ? 'REKAP TAHUNAN' : 'REKAP BULANAN';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: _footer,
        build: (context) => [
          _kop('$judul PEMASUKAN PAJAK POTONG HEWAN', emblem: emblem),
          pw.SizedBox(height: 6),
          pw.Text(
            'Periode ${formatTanggal(data.dari)} s/d ${formatTanggal(data.sampai)}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            'Total pemasukan: ${formatRupiahLengkap(data.total.total)} '
            '(${data.total.jumlahTransaksi} transaksi lunas)',
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: _royalBlueDeep,
            ),
          ),
          pw.SizedBox(height: 10),
          _tabelRekap(data),
          pw.SizedBox(height: 12),
          pw.Text(
            'Catatan: rekap memakai tanggal pembayaran. Satu acara dapat '
            'muncul di beberapa periode bila pembayarannya tersebar.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
          if (rincian != null) ...[
            pw.SizedBox(height: 18),
            pw.Text(
              'Rincian acara ${rincian.label}'
              '${rincian.kategori == null ? '' : ' - ${_labelKategori(rincian.kategori!)}'}',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: _royalBlueDeep,
              ),
            ),
            pw.SizedBox(height: 6),
            _tabelRincianAcara(rincian),
          ],
          pw.SizedBox(height: 22),
          _tandaTangan(dibuatOleh),
        ],
      ),
    );
    return doc.save();
  }

  static List<int> excelRekapBytes(
    LaporanRekapModel data,
    RekapAcaraModel? rincian, {
    String? dibuatOleh,
  }) {
    final excel = Excel.createExcel();
    final namaSheet = 'Rekap';
    _hapusSheetDefault(excel, namaSheet);
    final sheet = excel[namaSheet];

    var row = 0;
    _judulExcel(
      sheet,
      row++,
      data.mode == 'tahun'
          ? 'REKAP TAHUNAN PEMASUKAN PAJAK'
          : 'REKAP BULANAN PEMASUKAN PAJAK',
      kolom: 5,
    );
    _barisExcel(
      sheet,
      row++,
      'Periode',
      '${formatTanggal(data.dari)} s/d ${formatTanggal(data.sampai)}',
    );
    _barisExcel(sheet, row++, 'Total', formatRupiahLengkap(data.total.total));
    row += 1;

    _headerExcel(sheet, row++, [
      'Periode',
      'Rambu Solo',
      'Rambu Tuka',
      'Belum ditentukan',
      'Total',
    ]);
    for (final periode in data.periode) {
      _dataExcel(sheet, row++, [
        periode.label,
        periode.untuk(PestaModel.kategoriRambuSolo).total,
        periode.untuk(PestaModel.kategoriRambuTuka).total,
        periode.untuk('TANPA_KATEGORI').total,
        periode.total,
      ]);
    }
    _dataExcel(sheet, row++, [
      'TOTAL',
      data.total.untuk(PestaModel.kategoriRambuSolo).total,
      data.total.untuk(PestaModel.kategoriRambuTuka).total,
      data.total.untuk('TANPA_KATEGORI').total,
      data.total.total,
    ]);

    row += 1;
    _barisExcel(sheet, row++, 'Dibuat oleh', dibuatOleh ?? '-');
    _barisExcel(sheet, row++, 'Mengetahui', 'Pimpinan');

    if (rincian != null) {
      final namaRincian = 'Rincian Acara';
      final sheetRincian = excel[namaRincian];
      var baris = 0;
      _judulExcel(
        sheetRincian,
        baris++,
        'RINCIAN ACARA ${rincian.label.toUpperCase()}',
        kolom: 6,
      );
      baris += 1;
      _headerExcel(sheetRincian, baris++, [
        'Nama pesta',
        'Kategori',
        'Tanggal acara',
        'Kecamatan',
        'Jumlah transaksi',
        'Total',
      ]);
      for (final acara in rincian.acara) {
        _dataExcel(sheetRincian, baris++, [
          acara.namaPesta,
          acara.kategoriLabel,
          formatTanggal(acara.tanggalAcara),
          acara.kecamatan ?? '-',
          acara.jumlahTransaksi,
          acara.total,
        ]);
      }
      _dataExcel(sheetRincian, baris++, [
        'TOTAL',
        '',
        '',
        '',
        '',
        rincian.total,
      ]);
      for (var col = 0; col < 6; col++) {
        sheetRincian.setColumnWidth(col, 20);
      }
    }

    for (var col = 0; col < 5; col++) {
      sheet.setColumnWidth(col, 22);
    }

    return _encodeExcel(excel);
  }

  // ---------------------------------------------------------------------------
  // Komponen PDF
  // ---------------------------------------------------------------------------

  static pw.Widget _footer(pw.Context context) {
    final dicetakPada = formatTanggalJam(DateTime.now());
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          AppBranding.appName,
          style: const pw.TextStyle(fontSize: 7.5, color: _textMuted),
        ),
        pw.Text(
          'Dicetak: $dicetakPada',
          style: const pw.TextStyle(fontSize: 7.5, color: _textMuted),
        ),
        pw.Text(
          'Halaman ${context.pageNumber} dari ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 7.5, color: _textMuted),
        ),
      ],
    );
  }

  static pw.Widget _compactFooter(pw.Context context) {
    final dicetakPada = formatTanggalJam(DateTime.now());
    return pw.Center(
      child: pw.Text(
        '${AppBranding.appName} | $dicetakPada',
        textAlign: pw.TextAlign.center,
        style: const pw.TextStyle(fontSize: 5.5, color: _textMuted),
      ),
    );
  }

  static pw.Widget _kopHeader({
    pw.ImageProvider? emblem,
    String? namaDinas,
    String? status,
    bool compact = false,
    bool ultraCompact = false,
  }) {
    final dinasLabel = (namaDinas?.trim().isNotEmpty == true)
        ? namaDinas!.trim()
        : AppBranding.defaultDinasName;
    final emblemSize = ultraCompact ? 26.0 : (compact ? 32.0 : 42.0);
    final gap = ultraCompact ? 6.0 : (compact ? 8.0 : 10.0);
    final pemkabFontSize = ultraCompact ? 7.8 : (compact ? 8.8 : 11.0);
    final dinasFontSize = ultraCompact ? 6.8 : (compact ? 7.8 : 9.5);
    final appFontSize = ultraCompact ? 6.2 : (compact ? 7.0 : 8.5);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (emblem != null) ...[
              pw.Image(emblem, width: emblemSize, height: emblemSize),
              pw.SizedBox(width: gap),
            ],
            pw.Flexible(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    AppBranding.pemkabCaps,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: pemkabFontSize,
                      fontWeight: pw.FontWeight.bold,
                      color: _royalBlueDeep,
                    ),
                  ),
                  pw.SizedBox(height: 1),
                  pw.Text(
                    dinasLabel.toUpperCase(),
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: dinasFontSize,
                      fontWeight: pw.FontWeight.bold,
                      color: _royalBlue,
                    ),
                  ),
                  pw.SizedBox(height: 1),
                  pw.Text(
                    AppBranding.appName,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: appFontSize,
                      fontStyle: pw.FontStyle.italic,
                      color: _textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (status != null && status.isNotEmpty) ...[
          pw.SizedBox(height: compact ? 4 : 6),
          pw.Center(child: _statusBadge(status, compact: compact)),
        ],
        pw.SizedBox(height: compact ? 4 : 6),
        pw.Container(height: compact ? 1.8 : 2.5, color: _royalBlue),
        pw.Container(height: compact ? 0.9 : 1.2, color: _gold),
      ],
    );
  }

  static pw.Widget _kop(
    String judul, {
    pw.ImageProvider? emblem,
    String? namaDinas,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _kopHeader(emblem: emblem, namaDinas: namaDinas),
        pw.SizedBox(height: 8),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: pw.BoxDecoration(
            color: _skyTint,
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Text(
            judul,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _royalBlueDeep,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _statusBadge(String status, {bool compact = false}) {
    final normalized = status.toUpperCase();
    final PdfColor bg;
    final PdfColor fg;
    if (normalized == 'LUNAS') {
      bg = const PdfColor.fromInt(0xFFDCFCE7);
      fg = const PdfColor.fromInt(0xFF166534);
    } else if (normalized == 'VOID') {
      bg = const PdfColor.fromInt(0xFFFEE2E2);
      fg = const PdfColor.fromInt(0xFF991B1B);
    } else {
      bg = const PdfColor.fromInt(0xFFFEF3C7);
      fg = const PdfColor.fromInt(0xFF92400E);
    }
    return pw.Container(
      padding: pw.EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 2.5 : 4,
      ),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(12),
        border: pw.Border.all(color: fg, width: 0.6),
      ),
      child: pw.Text(
        _statusLabel(normalized).toUpperCase(),
        style: pw.TextStyle(
          fontSize: compact ? 6.8 : 8.5,
          fontWeight: pw.FontWeight.bold,
          color: fg,
        ),
      ),
    );
  }

  static pw.Widget _buktiKvRow(
    String label,
    String value, {
    bool boldValue = false,
    PdfColor valueColor = _textDark,
    double labelWidth = 170,
    double fontSize = 9,
    double valueFontSize = 9.5,
    double verticalPadding = 3.5,
  }) {
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(vertical: verticalPadding),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: labelWidth,
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: fontSize, color: _textMuted),
            ),
          ),
          pw.Text(
            ':  ',
            style: pw.TextStyle(fontSize: fontSize, color: _textMuted),
          ),
          pw.Expanded(
            child: pw.Text(
              value.isEmpty ? '-' : value,
              style: pw.TextStyle(
                fontSize: valueFontSize,
                fontWeight: boldValue
                    ? pw.FontWeight.bold
                    : pw.FontWeight.normal,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _dashedDivider({bool compact = false}) {
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(vertical: compact ? 4 : 8),
      child: pw.LayoutBuilder(
        builder: (context, constraints) {
          final rawWidth = constraints?.maxWidth;
          final width = (rawWidth != null && rawWidth.isFinite && rawWidth > 0)
              ? rawWidth
              : 420.0;
          const dashWidth = 4.0;
          const gapWidth = 3.0;
          final count = (width / (dashWidth + gapWidth)).floor().clamp(12, 140);
          return pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: List.generate(
              count,
              (_) => pw.Container(
                width: dashWidth,
                height: 0.8,
                color: _borderColor,
              ),
            ),
          );
        },
      ),
    );
  }

  static pw.Widget _metaPill(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: pw.BoxDecoration(
        color: _skyTint,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _borderColor, width: 0.6),
      ),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: '$label: ',
              style: const pw.TextStyle(fontSize: 8.5, color: _textMuted),
            ),
            pw.TextSpan(
              text: value,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _royalBlueDeep,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _summaryBox(
    String title,
    String subtitle,
    String amount, {
    bool highlight = false,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: highlight ? _royalBlueDeep : _skyTint,
          borderRadius: pw.BorderRadius.circular(5),
          border: pw.Border.all(
            color: highlight ? _royalBlueDeep : _borderColor,
            width: 0.6,
          ),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 7.5,
                fontWeight: pw.FontWeight.bold,
                color: highlight ? _gold : _royalBlue,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              subtitle,
              style: pw.TextStyle(
                fontSize: 7.5,
                color: highlight ? PdfColors.white : _textMuted,
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              amount,
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: highlight ? PdfColors.white : _royalBlueDeep,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _emptyBox(String message) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: _zebraBg,
        borderRadius: pw.BorderRadius.circular(5),
        border: pw.Border.all(color: _borderColor, width: 0.6),
      ),
      child: pw.Text(
        message,
        textAlign: pw.TextAlign.center,
        style: const pw.TextStyle(fontSize: 9, color: _textMuted),
      ),
    );
  }

  static pw.Widget _infoGrid(List<List<String>> baris) {
    return pw.Table(
      border: pw.TableBorder.all(color: _borderColor, width: 0.5),
      columnWidths: const {
        0: pw.FixedColumnWidth(110),
        1: pw.FlexColumnWidth(),
      },
      children: baris
          .map(
            (item) => pw.TableRow(
              children: [
                pw.Container(
                  color: _skyTint,
                  padding: const pw.EdgeInsets.all(5),
                  child: pw.Text(
                    item[0],
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: _royalBlueDeep,
                    ),
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(5),
                  child: pw.Text(
                    item[1],
                    style: const pw.TextStyle(fontSize: 9, color: _textDark),
                  ),
                ),
              ],
            ),
          )
          .toList(),
    );
  }

  static pw.Widget _ringkasanAcara(RingkasanAcaraModel ringkasan) {
    final kotak = <pw.Widget>[];
    void tambah(String label, String nilai, {bool highlight = false}) {
      kotak.add(
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: highlight ? _royalBlueDeep : _skyTint,
              borderRadius: pw.BorderRadius.circular(4),
              border: pw.Border.all(
                color: highlight ? _royalBlueDeep : _borderColor,
                width: 0.5,
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  label,
                  style: pw.TextStyle(
                    fontSize: 8,
                    color: highlight ? _gold : _textMuted,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  nilai,
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: highlight ? PdfColors.white : _royalBlueDeep,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    tambah(
      'Total lunas',
      formatRupiahLengkap(ringkasan.totalNominal),
      highlight: true,
    );
    tambah('Transaksi lunas', '${ringkasan.jumlahLunas}');
    tambah('Menunggu', '${ringkasan.jumlahPending}');
    tambah('Void', '${ringkasan.jumlahVoid}');
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        kotak[0],
        pw.SizedBox(width: 6),
        kotak[1],
        pw.SizedBox(width: 6),
        kotak[2],
        pw.SizedBox(width: 6),
        kotak[3],
      ],
    );
  }

  static pw.Widget _styledTable({
    required List<String> headers,
    required List<List<String>> data,
    double headerFontSize = 8,
    double cellFontSize = 8,
    pw.EdgeInsets cellPadding = const pw.EdgeInsets.all(5),
    Map<int, pw.Alignment> cellAlignments = const {},
    Map<int, pw.TableColumnWidth>? columnWidths,
    int? highlightRowIndex,
  }) {
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: data,
      headerStyle: pw.TextStyle(
        fontSize: headerFontSize,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      cellStyle: pw.TextStyle(fontSize: cellFontSize, color: _textDark),
      headerDecoration: const pw.BoxDecoration(color: _royalBlue),
      cellDecoration: (index, rowData, rowNum) {
        if (highlightRowIndex != null && rowNum == highlightRowIndex) {
          return const pw.BoxDecoration(color: _skyTint);
        }
        return pw.BoxDecoration(
          color: rowNum.isEven ? PdfColors.white : _zebraBg,
        );
      },
      cellPadding: cellPadding,
      border: pw.TableBorder.all(color: _borderColor, width: 0.4),
      cellAlignments: cellAlignments,
      columnWidths: columnWidths,
    );
  }

  static pw.Widget _tabelTransaksi(List<TransaksiAcaraModel> transaksi) {
    return _styledTable(
      headers: const [
        'Kode struk',
        'Hewan',
        'Nominal',
        'Metode',
        'Status',
        'Petugas',
        'Waktu',
      ],
      data: transaksi
          .map(
            (trx) => [
              trx.kodeStruk,
              trx.jenisHewan,
              formatRupiahLengkap(trx.nominal),
              trx.metode,
              _statusLabel(trx.status),
              trx.petugasNama ?? '-',
              formatTanggalJam(trx.waktu),
            ],
          )
          .toList(),
      cellAlignments: const {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.center,
        4: pw.Alignment.center,
        5: pw.Alignment.centerLeft,
        6: pw.Alignment.centerLeft,
      },
      columnWidths: const {
        0: pw.FlexColumnWidth(2.2),
        1: pw.FlexColumnWidth(1),
        2: pw.FlexColumnWidth(1.2),
        3: pw.FlexColumnWidth(1),
        4: pw.FlexColumnWidth(1),
        5: pw.FlexColumnWidth(1.6),
        6: pw.FlexColumnWidth(1.6),
      },
    );
  }

  static pw.Widget _tabelPetugas(List<PetugasPenerimaModel> petugas) {
    return _styledTable(
      headers: const ['Petugas', 'Email', 'Transaksi', 'Total'],
      data: petugas
          .map(
            (item) => [
              item.nama,
              item.email ?? '-',
              '${item.jumlah}',
              formatRupiahLengkap(item.total),
            ],
          )
          .toList(),
      cellAlignments: const {
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
      },
    );
  }

  static pw.Widget _tabelRekap(LaporanRekapModel data) {
    return _styledTable(
      headers: const [
        'Periode',
        'Rambu Solo',
        'Rambu Tuka',
        'Belum ditentukan',
        'Total',
      ],
      data: [
        ...data.periode.map(
          (periode) => [
            periode.label,
            formatRupiahLengkap(
              periode.untuk(PestaModel.kategoriRambuSolo).total,
            ),
            formatRupiahLengkap(
              periode.untuk(PestaModel.kategoriRambuTuka).total,
            ),
            formatRupiahLengkap(periode.untuk('TANPA_KATEGORI').total),
            formatRupiahLengkap(periode.total),
          ],
        ),
        [
          'TOTAL',
          formatRupiahLengkap(
            data.total.untuk(PestaModel.kategoriRambuSolo).total,
          ),
          formatRupiahLengkap(
            data.total.untuk(PestaModel.kategoriRambuTuka).total,
          ),
          formatRupiahLengkap(data.total.untuk('TANPA_KATEGORI').total),
          formatRupiahLengkap(data.total.total),
        ],
      ],
      highlightRowIndex: data.periode.length + 1,
      cellAlignments: const {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerRight,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
        4: pw.Alignment.centerRight,
      },
    );
  }

  static pw.Widget _tabelRincianAcara(RekapAcaraModel rincian) {
    return _styledTable(
      headers: const [
        'Nama pesta',
        'Kategori',
        'Tanggal',
        'Kecamatan',
        'Transaksi',
        'Total',
      ],
      data: [
        ...rincian.acara.map(
          (acara) => [
            acara.namaPesta,
            acara.kategoriLabel,
            formatTanggal(acara.tanggalAcara),
            acara.kecamatan ?? '-',
            '${acara.jumlahTransaksi}',
            formatRupiahLengkap(acara.total),
          ],
        ),
        ['TOTAL', '', '', '', '', formatRupiahLengkap(rincian.total)],
      ],
      highlightRowIndex: rincian.acara.length + 1,
      cellAlignments: const {
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
      },
    );
  }

  static pw.Widget _ttdPetugasGraphic({double width = 96, double height = 30}) {
    final sx = width / 96.0;
    final sy = height / 30.0;
    return pw.CustomPaint(
      size: PdfPoint(width, height),
      painter: (canvas, size) {
        canvas
          ..setStrokeColor(_royalBlueDeep)
          ..setLineWidth(1.3 * sx)
          ..moveTo(6 * sx, 10 * sy)
          ..curveTo(18 * sx, 28 * sy, 34 * sx, 26 * sy, 26 * sx, 12 * sy)
          ..curveTo(20 * sx, 4 * sy, 38 * sx, 8 * sy, 48 * sx, 20 * sy)
          ..curveTo(56 * sx, 26 * sy, 62 * sx, 10 * sy, 74 * sx, 18 * sy)
          ..curveTo(82 * sx, 22 * sy, 88 * sx, 12 * sy, 92 * sx, 16 * sy)
          ..strokePath()
          ..setLineWidth(0.9 * sx)
          ..moveTo(14 * sx, 7 * sy)
          ..curveTo(42 * sx, 11 * sy, 68 * sx, 9 * sy, 88 * sx, 6 * sy)
          ..strokePath();
      },
    );
  }

  static pw.Widget _tandaTangan(String? dibuatOleh) {
    final hasPembuat =
        dibuatOleh != null &&
        dibuatOleh.trim().isNotEmpty &&
        dibuatOleh.trim() != '-';
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Column(
          children: [
            pw.Text('Dibuat oleh', style: const pw.TextStyle(fontSize: 9)),
            if (hasPembuat) ...[
              pw.SizedBox(height: 6),
              _ttdPetugasGraphic(),
              pw.SizedBox(height: 6),
            ] else
              pw.SizedBox(height: 42),
            pw.Text(
              hasPembuat ? dibuatOleh.trim() : '(...................)',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                decoration: hasPembuat
                    ? pw.TextDecoration.underline
                    : pw.TextDecoration.none,
              ),
            ),
            pw.Text(
              'Petugas Pajak',
              style: const pw.TextStyle(fontSize: 8, color: _textMuted),
            ),
          ],
        ),
        pw.Column(
          children: [
            pw.Text('Mengetahui', style: const pw.TextStyle(fontSize: 9)),
            pw.SizedBox(height: 42),
            pw.Text(
              '(...................)',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(
              'Pimpinan',
              style: const pw.TextStyle(fontSize: 8, color: _textMuted),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Komponen XLSX
  // ---------------------------------------------------------------------------

  static void _hapusSheetDefault(Excel excel, String namaSheet) {
    final defaultSheet = excel.tables.keys.first;
    if (defaultSheet != namaSheet) {
      excel[namaSheet];
      excel.delete(defaultSheet);
    }
  }

  static int _tulisTabelTransaksiExcel(
    Sheet sheet,
    int startRow,
    String judul,
    List<String> headers,
    List<TransaksiAcaraModel> transaksi, {
    String? kosongPesan,
  }) {
    var row = startRow;
    _seksiExcel(sheet, row++, judul);
    if (transaksi.isEmpty && kosongPesan != null) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row++),
      );
      cell.value = TextCellValue(kosongPesan);
      return row;
    }
    _headerExcel(sheet, row++, headers);
    for (final trx in transaksi) {
      _dataExcel(sheet, row++, [
        trx.kodeStruk,
        trx.jenisHewan,
        trx.nominal,
        trx.metode,
        _statusLabel(trx.status),
        trx.petugasNama ?? '-',
        formatTanggalJam(trx.waktu),
      ]);
    }
    return row;
  }

  static void _seksiExcel(Sheet sheet, int row, String judul) {
    final cell = sheet.cell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
    );
    cell.value = TextCellValue(judul);
    cell.cellStyle = CellStyle(bold: true, fontSize: 11);
  }

  static void _judulExcel(
    Sheet sheet,
    int row,
    String judul, {
    required int kolom,
  }) {
    final cell = sheet.cell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
    );
    cell.value = TextCellValue(judul);
    cell.cellStyle = CellStyle(
      bold: true,
      fontSize: 12,
      horizontalAlign: HorizontalAlign.Center,
    );
    sheet.merge(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
      CellIndex.indexByColumnRow(columnIndex: kolom - 1, rowIndex: row),
    );
  }

  static void _barisExcel(Sheet sheet, int row, String label, String nilai) {
    final kiri = sheet.cell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
    );
    kiri.value = TextCellValue(label);
    kiri.cellStyle = CellStyle(bold: true);
    final kanan = sheet.cell(
      CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row),
    );
    kanan.value = TextCellValue(nilai);
  }

  static void _headerExcel(Sheet sheet, int row, List<String> headers) {
    for (var col = 0; col < headers.length; col++) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
      );
      cell.value = TextCellValue(headers[col]);
      cell.cellStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.fromHexString('FFE0E0E0'),
        horizontalAlign: HorizontalAlign.Center,
      );
    }
  }

  static void _dataExcel(Sheet sheet, int row, List<dynamic> values) {
    for (var col = 0; col < values.length; col++) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
      );
      final value = values[col];
      if (value is int) {
        cell.value = IntCellValue(value);
        cell.cellStyle = CellStyle(horizontalAlign: HorizontalAlign.Right);
      } else {
        cell.value = TextCellValue(value?.toString() ?? '');
      }
    }
  }

  static List<int> _encodeExcel(Excel excel) {
    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('Gagal membuat file Excel.');
    }
    return bytes;
  }

  static Future<void> _bagikanBytes(List<int> bytes, String namaFile) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$namaFile');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: namaFile,
        text: 'Laporan Pajak Potong Hewan',
      ),
    );
  }
}
