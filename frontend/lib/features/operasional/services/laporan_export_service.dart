import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/formatters.dart';
import '../../../data/models/laporan_acara_model.dart';
import '../../../data/models/laporan_rekap_model.dart';
import '../../../data/models/pesta_model.dart';

/// Membuat dan membagikan laporan PDF/XLSX dari data server.
class LaporanExportService {
  const LaporanExportService._();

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
          _kop('LAPORAN PEMASUKAN PAJAK POTONG HEWAN'),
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
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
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
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            _tabelTransaksi(nonLunas),
          ],
          pw.SizedBox(height: 10),
          if (ringkasan.perPetugas.isNotEmpty) ...[
            pw.Text(
              'Penerima per petugas (lunas)',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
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
      formatRupiah(ringkasan.totalNominal),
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
    final doc = pw.Document();
    final judul = data.mode == 'tahun' ? 'REKAP TAHUNAN' : 'REKAP BULANAN';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: _footer,
        build: (context) => [
          _kop('$judul PEMASUKAN PAJAK POTONG HEWAN'),
          pw.SizedBox(height: 6),
          pw.Text(
            'Periode ${formatTanggal(data.dari)} s/d ${formatTanggal(data.sampai)}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            'Total pemasukan: ${formatRupiah(data.total.total)} '
            '(${data.total.jumlahTransaksi} transaksi lunas)',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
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
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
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
    _barisExcel(sheet, row++, 'Total', formatRupiah(data.total.total));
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
    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text(
        'Halaman ${context.pageNumber} dari ${context.pagesCount}',
        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
      ),
    );
  }

  static pw.Widget _kop(String judul) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Text(
          'PEMERINTAH KABUPATEN TANA TORAJA',
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(
          'DINAS PENDAPATAN DAERAH',
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 6),
        pw.Container(height: 2, color: PdfColors.black),
        pw.SizedBox(height: 8),
        pw.Text(
          judul,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
        ),
      ],
    );
  }

  static pw.Widget _infoGrid(List<List<String>> baris) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
      columnWidths: const {
        0: pw.FixedColumnWidth(110),
        1: pw.FlexColumnWidth(),
      },
      children: baris
          .map(
            (item) => pw.TableRow(
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.all(5),
                  child: pw.Text(
                    item[0],
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(5),
                  child: pw.Text(
                    item[1],
                    style: const pw.TextStyle(fontSize: 9),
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
    void tambah(String label, String nilai) {
      kotak.add(
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  label,
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  nilai,
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    tambah('Total lunas', formatRupiah(ringkasan.totalNominal));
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

  static pw.Widget _tabelTransaksi(List<TransaksiAcaraModel> transaksi) {
    final headers = [
      'Kode struk',
      'Hewan',
      'Nominal',
      'Metode',
      'Status',
      'Petugas',
      'Waktu',
    ];
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: transaksi
          .map(
            (trx) => [
              trx.kodeStruk,
              trx.jenisHewan,
              formatRupiah(trx.nominal),
              trx.metode,
              _statusLabel(trx.status),
              trx.petugasNama ?? '-',
              formatTanggalJam(trx.waktu),
            ],
          )
          .toList(),
      headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
      cellStyle: const pw.TextStyle(fontSize: 8),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      cellDecoration: (index, data, rowNum) => pw.BoxDecoration(
        color: rowNum.isEven ? PdfColors.white : PdfColors.grey50,
      ),
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.center,
        4: pw.Alignment.center,
        5: pw.Alignment.centerLeft,
        6: pw.Alignment.centerLeft,
      },
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
      columnWidths: {
        0: const pw.FlexColumnWidth(2.2),
        1: const pw.FlexColumnWidth(1),
        2: const pw.FlexColumnWidth(1.2),
        3: const pw.FlexColumnWidth(1),
        4: const pw.FlexColumnWidth(1),
        5: const pw.FlexColumnWidth(1.6),
        6: const pw.FlexColumnWidth(1.6),
      },
    );
  }

  static pw.Widget _tabelPetugas(List<PetugasPenerimaModel> petugas) {
    return pw.TableHelper.fromTextArray(
      headers: const ['Petugas', 'Email', 'Transaksi', 'Total'],
      data: petugas
          .map(
            (item) => [
              item.nama,
              item.email ?? '-',
              '${item.jumlah}',
              formatRupiah(item.total),
            ],
          )
          .toList(),
      headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
      cellStyle: const pw.TextStyle(fontSize: 8),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
      cellAlignments: {
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
      },
    );
  }

  static pw.Widget _tabelRekap(LaporanRekapModel data) {
    return pw.TableHelper.fromTextArray(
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
            formatRupiah(periode.untuk(PestaModel.kategoriRambuSolo).total),
            formatRupiah(periode.untuk(PestaModel.kategoriRambuTuka).total),
            formatRupiah(periode.untuk('TANPA_KATEGORI').total),
            formatRupiah(periode.total),
          ],
        ),
        [
          'TOTAL',
          formatRupiah(data.total.untuk(PestaModel.kategoriRambuSolo).total),
          formatRupiah(data.total.untuk(PestaModel.kategoriRambuTuka).total),
          formatRupiah(data.total.untuk('TANPA_KATEGORI').total),
          formatRupiah(data.total.total),
        ],
      ],
      headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
      cellStyle: const pw.TextStyle(fontSize: 8),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerRight,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
        4: pw.Alignment.centerRight,
      },
    );
  }

  static pw.Widget _tabelRincianAcara(RekapAcaraModel rincian) {
    return pw.TableHelper.fromTextArray(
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
            formatRupiah(acara.total),
          ],
        ),
        ['TOTAL', '', '', '', '', formatRupiah(rincian.total)],
      ],
      headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
      cellStyle: const pw.TextStyle(fontSize: 8),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
      cellAlignments: {
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
      },
    );
  }

  static pw.Widget _tandaTangan(String? dibuatOleh) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Column(
          children: [
            pw.Text('Dibuat oleh', style: const pw.TextStyle(fontSize: 9)),
            pw.SizedBox(height: 42),
            pw.Text(
              dibuatOleh ?? '(...................)',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text('Petugas Pajak', style: const pw.TextStyle(fontSize: 8)),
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
            pw.Text('Pimpinan', style: const pw.TextStyle(fontSize: 8)),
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
