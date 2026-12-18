import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pajak_toraja/data/models/laporan_acara_model.dart';
import 'package:pajak_toraja/data/models/laporan_rekap_model.dart';
import 'package:pajak_toraja/data/models/rekap_kecamatan_model.dart';
import 'package:pajak_toraja/data/models/rekap_penyetor_model.dart';
import 'package:pajak_toraja/data/models/transaksi_model.dart';
import 'package:pajak_toraja/features/operasional/services/laporan_export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final acara = LaporanAcaraModel.fromJson({
    'pesta': {
      'id': 7,
      'namaPesta': "Rambu Solo' Keluarga Rante",
      'tanggalAcara': '2026-12-10T02:00:00.000Z',
      'kategori': 'RAMBU_SOLO',
      'namaPemilik': 'Yohanes Rante',
      'alamat': 'Mengkendek',
      'noHp': '0812',
      'kecamatan': 'Mengkendek',
      'lembang': 'Rinding',
      'noSuratIzin': '001/LJI/XII/2026',
      'pemilik': {'id': 2, 'email': 'user@pajaktoraja.local', 'name': 'Warga'},
    },
    'ringkasan': {
      'totalNominal': 25000,
      'jumlahLunas': 1,
      'jumlahPending': 1,
      'jumlahVoid': 1,
      'perJenis': {
        'BABI': {'total': 25000, 'jumlah': 1},
      },
      'perMetode': {
        'TUNAI': {'total': 25000, 'jumlah': 1},
      },
      'perPetugas': [
        {
          'petugasId': 8,
          'nama': 'Petugas Pemungut',
          'email': 'petugas@pajaktoraja.local',
          'total': 25000,
          'jumlah': 1,
        },
      ],
    },
    'transaksi': [
      {
        'id': 1,
        'kodeStruk': 'TRX-20261210-A001',
        'jenisHewan': 'BABI',
        'nominal': 25000,
        'metode': 'TUNAI',
        'status': 'LUNAS',
        'paidAt': '2026-12-10T03:00:00.000Z',
        'createdAt': '2026-12-10T02:30:00.000Z',
        'petugasId': 8,
        'petugasNama': 'Petugas Pemungut',
        'petugasEmail': 'petugas@pajaktoraja.local',
      },
      {
        'id': 2,
        'kodeStruk': 'TRX-20261210-A002',
        'jenisHewan': 'KERBAU',
        'nominal': 50000,
        'metode': 'QRIS',
        'status': 'PENDING',
        'createdAt': '2026-12-10T04:00:00.000Z',
        'petugasId': 8,
        'petugasNama': 'Petugas Pemungut',
        'petugasEmail': 'petugas@pajaktoraja.local',
      },
      {
        'id': 3,
        'kodeStruk': 'TRX-20261210-A003',
        'jenisHewan': 'BABI',
        'nominal': 25000,
        'metode': 'TUNAI',
        'status': 'VOID',
        'voidReason': 'Salah input jenis hewan',
        'voidAt': '2026-12-10T04:15:00.000Z',
        'createdAt': '2026-12-10T04:10:00.000Z',
        'petugasId': 8,
        'petugasNama': 'Petugas Pemungut',
        'petugasEmail': 'petugas@pajaktoraja.local',
      },
    ],
    'riwayatKategori': [
      {
        'dari': 'RAMBU_TUKA',
        'ke': 'RAMBU_SOLO',
        'pada': '2026-12-07T07:43:22.526Z',
        'oleh': {'id': 8, 'nama': 'Petugas Pemungut'},
      },
    ],
  });

  final rekap = LaporanRekapModel.fromJson({
    'mode': 'bulan',
    'dari': '2026-01-01T00:00:00.000Z',
    'sampai': '2026-12-31T23:59:59.999Z',
    'tzOffsetMinutes': 480,
    'kategori': [
      {'kode': 'RAMBU_SOLO', 'label': 'Rambu Solo'},
      {'kode': 'RAMBU_TUKA', 'label': 'Rambu Tuka'},
      {'kode': 'TANPA_KATEGORI', 'label': 'Belum ditentukan'},
    ],
    'total': {
      'total': 125000,
      'jumlahTransaksi': 3,
      'perKategori': {
        'RAMBU_SOLO': {'total': 25000, 'jumlah': 1},
        'RAMBU_TUKA': {'total': 100000, 'jumlah': 2},
      },
    },
    'periode': [
      {
        'key': '2026-12',
        'label': 'Desember 2026',
        'total': 125000,
        'jumlahTransaksi': 3,
        'perKategori': {
          'RAMBU_SOLO': {'total': 25000, 'jumlah': 1},
          'RAMBU_TUKA': {'total': 100000, 'jumlah': 2},
        },
      },
    ],
  });

  final rincian = RekapAcaraModel.fromJson({
    'mode': 'bulan',
    'periode': '2026-12',
    'label': 'Desember 2026',
    'kategori': 'RAMBU_TUKA',
    'total': 100000,
    'acara': [
      {
        'pestaId': 7,
        'namaPesta': 'Pesta Syukur Lembang Buntu',
        'tanggalAcara': '2026-12-12T03:00:00.000Z',
        'kategori': 'RAMBU_TUKA',
        'kategoriLabel': 'Rambu Tuka',
        'kecamatan': 'Sesean',
        'namaPemilik': 'Maria Toding',
        'total': 100000,
        'jumlahTransaksi': 2,
      },
    ],
  });

  test('ringkasan acara membaca objek perJenis dan perMetode dari backend', () {
    expect(acara.ringkasan.perJenis['BABI']?.total, 25000);
    expect(acara.ringkasan.perJenis['BABI']?.jumlah, 1);
    expect(acara.ringkasan.perMetode['TUNAI']?.total, 25000);
    expect(acara.ringkasan.perMetode['TUNAI']?.jumlah, 1);
  });

  test('detail acara menghasilkan PDF valid', () async {
    final bytes = await LaporanExportService.pdfAcaraBytes(
      acara,
      dibuatOleh: 'Petugas Pemungut',
    );
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('detail acara menghasilkan XLSX yang bisa dibaca ulang', () {
    final bytes = LaporanExportService.excelAcaraBytes(
      acara,
      dibuatOleh: 'Petugas Pemungut',
    );
    expect(bytes.take(2), [0x50, 0x4b]);
    final excel = Excel.decodeBytes(bytes);
    expect(excel.tables.containsKey('Detail Acara'), isTrue);

    final sheet = excel.tables['Detail Acara']!;
    final texts = sheet.rows
        .expand((row) => row)
        .map((cell) {
          final val = cell?.value;
          if (val is TextCellValue) return val.value.text ?? '';
          return val?.toString() ?? '';
        })
        .where((text) => text.isNotEmpty)
        .toList();

    expect(texts, anyElement(contains('Transaksi Lunas')));
    expect(texts, anyElement(contains('Transaksi Menunggu & Void')));
    expect(texts, anyElement(contains('Penerima per Petugas')));
  });

  test('rekap menghasilkan PDF dan XLSX valid', () async {
    final pdf = await LaporanExportService.pdfRekapBytes(
      rekap,
      rincian,
      dibuatOleh: 'Petugas Pemungut',
    );
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');

    final xlsx = LaporanExportService.excelRekapBytes(
      rekap,
      rincian,
      dibuatOleh: 'Petugas Pemungut',
    );
    final excel = Excel.decodeBytes(xlsx);
    expect(excel.tables.containsKey('Rekap'), isTrue);
    expect(excel.tables.containsKey('Rincian Acara'), isTrue);
  });

  test('bukti pembayaran menghasilkan PDF valid', () async {
    final trx = TransaksiModel.fromJson({
      'id': 1,
      'kodeStruk': 'PPTH-20261207-0001',
      'pestaId': 7,
      'jenisHewan': 'BABI',
      'nominal': 250000,
      'biayaAdmin': 9500,
      'totalBayar': 259500,
      'metode': 'TUNAI',
      'status': 'LUNAS',
      'paidAt': '2026-12-07T03:00:00.000Z',
      'createdAt': '2026-12-07T03:00:00.000Z',
      'wajibPajakNama': 'Andarias Duma',
      'yangDituju': 'Ekawanto Saba',
      'untukKeperluan': "Petua' ke Tobalu",
      'petugasNama': 'Marta Saliding',
      'pesta': {
        'namaPesta': "Rambu Solo' Almarhuma Ibu Elisabeth",
        'alamat': 'Tongkonan Bamba',
        'lembang': 'Kel. Buntu Masakke',
        'kecamatan': "Kec. Sanggala'",
      },
    });

    final pdf80 = await LaporanExportService.pdfBuktiPembayaranBytes(
      trx,
      ukuranKertas: '80mm',
    );
    expect(pdf80.length, greaterThan(1000));
    expect(String.fromCharCodes(pdf80.take(4)), '%PDF');

    final pdf58 = await LaporanExportService.pdfBuktiPembayaranBytes(
      trx,
      ukuranKertas: '58mm',
    );
    expect(pdf58.length, greaterThan(1000));
    expect(String.fromCharCodes(pdf58.take(4)), '%PDF');

    final pdfA4 = await LaporanExportService.pdfBuktiPembayaranBytes(
      trx,
      ukuranKertas: 'A4',
    );
    expect(pdfA4.length, greaterThan(1000));
    expect(String.fromCharCodes(pdfA4.take(4)), '%PDF');
  });

  test('rekap kecamatan menghasilkan PDF valid', () async {
    final rekapKec = RekapKecamatanModel.fromJson({
      'kecamatanList': ['Sanggalla'],
      'selectedKecamatan': 'Sanggalla',
      'ringkasan': {
        'rambuSoloPesta': 12,
        'rambuSoloNominal': 120000000,
        'rambuTukaPesta': 10,
        'rambuTukaNominal': 60000000,
        'kerbauPesta': 12,
        'kerbauCount': 12,
        'kerbauNominal': 120000000,
        'babiPesta': 10,
        'babiCount': 10,
        'babiNominal': 60000000,
        'totalPesta': 22,
        'totalPenerimaan': 180000000,
      },
      'items': [
        {
          'no': 1,
          'pestaId': 1,
          'tanggal': '2026-11-02T00:00:00.000Z',
          'namaPesta': "Rambu Solo' Almarhum Anton",
          'kategori': 'RAMBU_SOLO',
          'kecamatan': 'Sanggalla',
          'jenisTangkeanSura': 'Kerbau',
          'nilaiPajak': 5000000,
          'keterangan': 'Adat',
        },
      ],
    });

    final pdf = await LaporanExportService.pdfRekapKecamatanBytes(
      rekapKec,
      periodeLabel: 'November 2026',
    );
    expect(pdf.length, greaterThan(1000));
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
  });

  test('rekap penyetor menghasilkan PDF valid', () async {
    final rekapPenyetor = RekapPenyetorModel.fromJson({
      'ringkasan': {
        'kerbauCount': 8,
        'kerbauTarif': 350000,
        'kerbauTotal': 2800000,
        'babiCount': 7,
        'babiTarif': 250000,
        'babiTotal': 1750000,
        'totalTransaksi': 15,
        'totalPenerimaan': 4550000,
      },
      'items': [
        {
          'no': 1,
          'transaksiId': 1,
          'kodeStruk': 'TRX-001',
          'tanggal': '2026-12-01T00:00:00.000Z',
          'namaPenyetor': 'Yohanes Tandi',
          'jenisTangkeanSura': 'Kerbau',
          'tarifPajak': 350000,
          'nilaiPajak': 350000,
          'keterangan': "Rambu Solo'",
        },
      ],
    });

    final pdf = await LaporanExportService.pdfRekapPenyetorBytes(
      rekapPenyetor,
      periodeLabel: '01/12/2026 - 31/12/2026',
    );
    expect(pdf.length, greaterThan(1000));
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
  });
}
