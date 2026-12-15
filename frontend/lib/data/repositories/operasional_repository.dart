import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/connectivity_status.dart';
import '../../core/sync/sync_service.dart';
import '../local/app_database.dart';
import '../models/laporan_acara_model.dart';
import '../models/laporan_model.dart';
import '../models/laporan_rekap_model.dart';
import '../models/pembayaran_model.dart';
import '../models/pesta_model.dart';
import '../models/petua_model.dart';
import '../models/rekap_kecamatan_model.dart';
import '../models/rekap_penyetor_model.dart';
import '../models/tarif_model.dart';
import '../models/transaksi_model.dart';

/// Operasional pajak potong hewan.
///
/// Pola:
/// - baca: cache SQLite (di-refresh [SyncService] dari server)
/// - tulis: API dulu saat online, fallback ke SQLite + outbox saat offline
/// - bayar QRIS & verifikasi kode asing: tetap online
class OperasionalRepository {
  OperasionalRepository(this._api, this._db, [this._sync]);

  final ApiClient _api;
  final AppDatabase _db;
  final SyncService? _sync;

  static final _random = Random();

  static const String _transaksiSelect = '''
    SELECT t.*,
           p.nama_pesta,
           p.nama_pemilik,
           p.kecamatan,
           p.lembang,
           p.kategori AS pesta_kategori,
           p.alamat AS pesta_alamat,
           p.alamat_pesta AS pesta_alamat_pesta,
           p.ditujukan_untuk AS pesta_ditujukan_untuk,
           p.tanggal_acara AS pesta_tanggal_acara
    FROM transaksi t
    JOIN pesta p ON p.id = t.pesta_id
  ''';

  // ---------------------------------------------------------------------------
  // Pesta
  // ---------------------------------------------------------------------------

  Future<List<PestaModel>> getPesta({String? q}) async {
    await _sync?.ensureFresh();
    final db = await _db.database;
    final conditions = <String>[];
    final args = <Object?>[];

    final keyword = q?.trim() ?? '';
    if (keyword.isNotEmpty) {
      final term = '%${keyword.toLowerCase()}%';
      conditions.add(
        '(lower(p.nama_pesta) LIKE ? OR lower(p.nama_pemilik) LIKE ? '
        'OR lower(p.no_surat_izin) LIKE ? OR lower(p.lembang) LIKE ? '
        'OR lower(p.kecamatan) LIKE ? '
        "OR lower(COALESCE(p.alamat_pesta, '')) LIKE ?)",
      );
      args.addAll([term, term, term, term, term, term]);
    }

    final rows = await db.rawQuery('''
      SELECT p.*,
             (SELECT COUNT(*) FROM transaksi t WHERE t.pesta_id = p.id)
               AS jumlah_transaksi
      FROM pesta p
      ${conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}'}
      ORDER BY p.tanggal_acara DESC, p.id DESC
      ''', args);

    return rows.map(_pestaJson).map(PestaModel.fromJson).toList();
  }

  Future<PestaModel> createPesta({
    required String namaPesta,
    required DateTime tanggalAcara,
    DateTime? tanggalSelesai,
    required String namaPemilik,
    String nik = '',
    required String alamat,
    String? alamatPesta,
    required String noHp,
    required String kecamatan,
    required String lembang,
    required String noSuratIzin,
    required String kategori,
    String? ditujukanUntuk,
    String? catatan,
    String? pemilikEmail,
  }) async {
    final clientRef = AppDatabase.newClientRef();
    final alamatPestaBersih = _nullable(alamatPesta);
    final payload = <String, dynamic>{
      'clientRef': clientRef,
      'namaPesta': namaPesta.trim(),
      'tanggalAcara': AppDatabase.iso(tanggalAcara),
      if (tanggalSelesai != null)
        'tanggalSelesai': AppDatabase.iso(tanggalSelesai),
      'namaPemilik': namaPemilik.trim(),
      'nik': nik.trim(),
      'alamat': alamat.trim(),
      'alamatPesta': ?alamatPestaBersih,
      'noHp': noHp.trim(),
      'kecamatan': kecamatan.trim(),
      'lembang': lembang.trim(),
      'noSuratIzin': noSuratIzin.trim(),
      'kategori': kategori,
      if (_nullable(ditujukanUntuk) != null)
        'ditujukanUntuk': _nullable(ditujukanUntuk),
      if (_nullable(catatan) != null) 'catatan': _nullable(catatan),
      if (_nullable(pemilikEmail) != null)
        'pemilikEmail': _nullable(pemilikEmail),
    };

    if (await hasNetworkConnection()) {
      try {
        final response = await _api.postJson('/pesta', body: payload);
        final data = _dataMap(response);
        await _db.upsertPestaFromJson(data, force: true);
        final local = await _pestaByClientRef(clientRef);
        if (local != null) return local;
        final serverId = AppDatabase.asInt(data['id']);
        if (serverId != null) {
          final byServer = await _pestaByServerId(serverId);
          if (byServer != null) return byServer;
        }
        throw ApiException(
          message: 'Pesta tersimpan di server tetapi gagal dibaca lokal.',
          statusCode: 500,
        );
      } on ApiException catch (error) {
        if (error.statusCode != null) rethrow;
      }
    }

    final db = await _db.database;
    final id = await db.insert('pesta', {
      'client_ref': clientRef,
      'server_id': null,
      'nama_pesta': namaPesta.trim(),
      'tanggal_acara': AppDatabase.iso(tanggalAcara),
      'tanggal_selesai': tanggalSelesai == null
          ? null
          : AppDatabase.iso(tanggalSelesai),
      'nama_pemilik': namaPemilik.trim(),
      'nik': nik.trim(),
      'alamat': alamat.trim(),
      'alamat_pesta': alamatPestaBersih,
      'no_hp': noHp.trim(),
      'kecamatan': kecamatan.trim(),
      'lembang': lembang.trim(),
      'no_surat_izin': noSuratIzin.trim(),
      'kategori': kategori,
      'ditujukan_untuk': _nullable(ditujukanUntuk),
      'catatan': _nullable(catatan),
      'pemilik_email': _nullable(pemilikEmail),
      'created_at': AppDatabase.nowIso(),
      'dirty': 1,
    });

    await _db.enqueue(
      entity: 'pesta',
      action: 'create',
      clientRef: clientRef,
      localId: id,
      payload: payload,
    );

    final created = await _pestaByLocalId(id);
    if (created == null) {
      throw ApiException(
        message: 'Pesta lokal gagal dibaca kembali.',
        statusCode: 500,
      );
    }
    return created;
  }

  /// Menautkan pesta ke akun warga (role USER), atau melepas tautan bila
  /// [email] kosong. Perlu koneksi karena mengubah data di server.
  Future<PestaModel> tautkanPemilikPesta({
    required PestaModel pesta,
    String? email,
  }) async {
    final serverId = pesta.serverId;
    if (serverId == null) {
      throw ApiException(
        message:
            'Pesta belum tersinkron ke server. Sambungkan internet lalu coba lagi.',
      );
    }
    if (!await hasNetworkConnection()) {
      throw ApiException(
        message: 'Menautkan pemilik memerlukan koneksi internet.',
      );
    }

    final response = await _api.putJson(
      '/pesta/$serverId/pemilik',
      body: {'pemilikEmail': email?.trim() ?? ''},
    );
    await _db.upsertPestaFromJson(_dataMap(response), force: true);

    final updated =
        await _pestaByLocalId(pesta.id) ?? await _pestaByServerId(serverId);
    if (updated == null) {
      throw ApiException(
        message: 'Pemilik tersimpan tetapi data pesta gagal dibaca ulang.',
        statusCode: 500,
      );
    }
    return updated;
  }

  // ---------------------------------------------------------------------------
  // Laporan admin
  // ---------------------------------------------------------------------------

  /// Daftar acara langsung dari server untuk tab laporan Per Acara (online-only).
  Future<List<PestaModel>> getLaporanDaftarPesta({
    String? q,
    String? kategori,
  }) async {
    await _pastikanOnline('Laporan acara memerlukan koneksi internet.');
    final response = await _api.getJson(
      '/pesta',
      query: {
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (kategori != null && kategori.isNotEmpty && kategori != 'SEMUA')
          'kategori': kategori,
      },
    );
    final raw = response['data'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((item) => PestaModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Detail pemasukan satu acara. Laporan dihitung di server, jadi online-only.
  Future<LaporanAcaraModel> getLaporanAcara(int pestaId) async {
    await _pastikanOnline('Laporan acara memerlukan koneksi internet.');
    final response = await _api.getJson('/laporan/acara/$pestaId');
    return LaporanAcaraModel.fromJson(_dataMap(response));
  }

  /// Rekap LUNAS per bulan/tahun, dipecah per kategori pesta.
  Future<LaporanRekapModel> getLaporanRekap({
    required String mode,
    required DateTime dari,
    required DateTime sampai,
  }) async {
    await _pastikanOnline('Rekap laporan memerlukan koneksi internet.');
    final response = await _api.getJson(
      '/laporan/rekap',
      query: {
        'mode': mode,
        'dari': _tanggalIso(dari),
        'sampai': _tanggalIso(sampai),
        'tz': DateTime.now().timeZoneOffset.inMinutes,
      },
    );
    return LaporanRekapModel.fromJson(_dataMap(response));
  }

  /// Daftar acara pada satu periode rekap (drill-down).
  Future<RekapAcaraModel> getRekapAcara({
    required String mode,
    required String periode,
    String? kategori,
  }) async {
    await _pastikanOnline('Rincian rekap memerlukan koneksi internet.');
    final response = await _api.getJson(
      '/laporan/rekap/acara',
      query: {
        'mode': mode,
        'periode': periode,
        if (kategori != null && kategori.isNotEmpty) 'kategori': kategori,
        'tz': DateTime.now().timeZoneOffset.inMinutes,
      },
    );
    return RekapAcaraModel.fromJson(_dataMap(response));
  }

  /// Rekap penerimaan pajak per kecamatan (dengan fallback SQLite lokal saat offline).
  Future<RekapKecamatanModel> getRekapKecamatan({
    String? kecamatan,
    DateTime? dari,
    DateTime? sampai,
  }) async {
    final kec = _nullable(kecamatan);
    final kecFilter = (kec != null && kec.toUpperCase() != 'SEMUA')
        ? kec
        : null;

    if (await hasNetworkConnection()) {
      try {
        final response = await _api.getJson(
          '/laporan/rekap/kecamatan',
          query: {
            'kecamatan': ?kecFilter,
            if (dari != null) 'dari': _tanggalIso(dari),
            if (sampai != null) 'sampai': _tanggalIso(sampai),
            'tz': DateTime.now().timeZoneOffset.inMinutes,
          },
        );
        return RekapKecamatanModel.fromJson(_dataMap(response));
      } on ApiException catch (error) {
        if (error.statusCode == 401 ||
            error.statusCode == 403 ||
            error.statusCode == 400) {
          rethrow;
        }
      }
    }

    return _rekapKecamatanLokal(
      kecamatan: kecFilter,
      dari: dari,
      sampai: sampai,
    );
  }

  /// Rekap penerimaan pajak per penyetor (dengan fallback SQLite lokal saat offline).
  Future<RekapPenyetorModel> getRekapPenyetor({
    DateTime? dari,
    DateTime? sampai,
    String? kecamatan,
  }) async {
    final kec = _nullable(kecamatan);
    final kecFilter = (kec != null && kec.toUpperCase() != 'SEMUA')
        ? kec
        : null;

    if (await hasNetworkConnection()) {
      try {
        final response = await _api.getJson(
          '/laporan/rekap/penyetor',
          query: {
            if (dari != null) 'dari': _tanggalIso(dari),
            if (sampai != null) 'sampai': _tanggalIso(sampai),
            'kecamatan': ?kecFilter,
            'tz': DateTime.now().timeZoneOffset.inMinutes,
          },
        );
        return RekapPenyetorModel.fromJson(_dataMap(response));
      } on ApiException catch (error) {
        if (error.statusCode == 401 ||
            error.statusCode == 403 ||
            error.statusCode == 400) {
          rethrow;
        }
      }
    }

    return _rekapPenyetorLokal(
      dari: dari,
      sampai: sampai,
      kecamatan: kecFilter,
    );
  }

  /// Mengubah kategori pesta. Perlu koneksi karena dicatat di server.
  Future<PestaModel> ubahKategoriPesta({
    required PestaModel pesta,
    required String kategori,
  }) async {
    final serverId = pesta.serverId;
    if (serverId == null) {
      throw ApiException(
        message:
            'Pesta belum tersinkron ke server. Sambungkan internet lalu coba lagi.',
      );
    }
    if (!await hasNetworkConnection()) {
      throw ApiException(
        message: 'Mengubah kategori memerlukan koneksi internet.',
      );
    }

    final response = await _api.putJson(
      '/pesta/$serverId/kategori',
      body: {'kategori': kategori},
    );
    await _db.upsertPestaFromJson(_dataMap(response), force: true);

    final updated =
        await _pestaByLocalId(pesta.id) ?? await _pestaByServerId(serverId);
    if (updated == null) {
      throw ApiException(
        message: 'Kategori tersimpan tetapi data pesta gagal dibaca ulang.',
        statusCode: 500,
      );
    }
    return updated;
  }

  Future<void> _pastikanOnline(String pesan) async {
    if (!await hasNetworkConnection()) {
      throw ApiException(message: pesan);
    }
  }

  static String _tanggalIso(DateTime value) {
    final bulan = value.month.toString().padLeft(2, '0');
    final tanggal = value.day.toString().padLeft(2, '0');
    return '${value.year}-$bulan-$tanggal';
  }

  // ---------------------------------------------------------------------------
  // Transaksi
  // ---------------------------------------------------------------------------

  Future<List<TransaksiModel>> getTransaksi({
    String? status,
    DateTime? dari,
    DateTime? sampai,
  }) async {
    await _sync?.ensureFresh();
    final db = await _db.database;
    final conditions = <String>[];
    final args = <Object?>[];

    if (status != null && status.isNotEmpty) {
      conditions.add('t.status = ?');
      args.add(status);
    }
    if (dari != null) {
      conditions.add('t.created_at >= ?');
      args.add(AppDatabase.iso(dari));
    }
    if (sampai != null) {
      conditions.add('t.created_at <= ?');
      args.add(AppDatabase.iso(sampai));
    }

    final rows = await db.rawQuery('''
      $_transaksiSelect
      ${conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}'}
      ORDER BY t.created_at DESC, t.id DESC
      ''', args);

    final result = <TransaksiModel>[];
    for (final row in rows) {
      result.add(TransaksiModel.fromJson(await _transaksiJson(db, row)));
    }
    return result;
  }

  Future<TransaksiModel> createTransaksi({
    required int pestaId,
    required String jenisHewan,
    required String metode,
    String? wajibPajakNama,
    String? wajibPajakAlamat,
    String? wajibPajakHp,
    String? yangDituju,
    String? untukKeperluan,
    String? keterangan,
    int biayaAdmin = 0,
  }) async {
    final db = await _db.database;
    var pesta = await _pestaRowById(pestaId);
    if (pesta == null) {
      throw ApiException(message: 'Pesta tidak ditemukan.', statusCode: 404);
    }

    final jenis = jenisHewan.toUpperCase();
    final metodeValue = metode.toUpperCase();
    final adminFee = biayaAdmin < 0 ? 0 : biayaAdmin;

    final tarif = await db.query(
      'tarif_pajak',
      where: 'jenis_hewan = ?',
      whereArgs: [jenis],
      limit: 1,
    );
    if (tarif.isEmpty) {
      throw ApiException(
        message: 'Tarif ${jenis.toLowerCase()} belum diatur admin.',
        statusCode: 400,
      );
    }
    final nominal = (tarif.first['nominal'] as num).toInt();
    final totalBayar = nominal + adminFee;

    final clientRef = AppDatabase.newClientRef();
    var pestaServerId = AppDatabase.asInt(pesta['server_id']);

    // Pesta yang dibuat offline harus tersinkron dulu agar transaksi punya induk.
    if (pestaServerId == null && await hasNetworkConnection()) {
      await _sync?.sync();
      pesta = await _pestaRowById(pestaId);
      if (pesta == null) {
        throw ApiException(
          message: 'Pesta tidak ditemukan setelah sinkronisasi.',
          statusCode: 404,
        );
      }
      pestaServerId = AppDatabase.asInt(pesta['server_id']);
    }

    final pestaClientRef = pesta['client_ref']?.toString();
    final wpNama = _nullable(wajibPajakNama);
    final wpAlamat = _nullable(wajibPajakAlamat);
    final wpHp = _nullable(wajibPajakHp);
    final dituju = _nullable(yangDituju);
    final keperluan = _nullable(untukKeperluan);
    final ket = _nullable(keterangan);

    final bodyPayload = <String, dynamic>{
      'clientRef': clientRef,
      'pestaId': pestaServerId,
      'pestaClientRef': pestaClientRef,
      'jenisHewan': jenis,
      'metode': metodeValue,
      'wajibPajakNama': ?wpNama,
      'wajibPajakAlamat': ?wpAlamat,
      'wajibPajakHp': ?wpHp,
      'yangDituju': ?dituju,
      'untukKeperluan': ?keperluan,
      'keterangan': ?ket,
      'biayaAdmin': adminFee,
    };

    if (await hasNetworkConnection() && pestaServerId != null) {
      try {
        final response = await _api.postJson('/transaksi', body: bodyPayload);
        final data = _dataMap(response);
        await _db.upsertTransaksiFromJson(data, force: true);
        final local = await _transaksiByClientRef(clientRef);
        if (local != null) return local;
        throw ApiException(
          message: 'Transaksi tersimpan di server tetapi gagal dibaca lokal.',
          statusCode: 500,
        );
      } on ApiException catch (error) {
        if (error.statusCode != null) rethrow;
      }
    }

    final now = DateTime.now();
    final lunas = metodeValue == 'TUNAI';
    final kodeStruk = 'TRX-LOCAL-${_randomSuffix(8)}';
    final currentUser = await _db.currentUser();
    final petugasNama =
        _nullable(currentUser?.name) ?? _nullable(currentUser?.email);

    final id = await db.insert('transaksi', {
      'client_ref': clientRef,
      'server_id': null,
      'pesta_id': pestaId,
      'pesta_client_ref': pestaClientRef,
      'kode_struk': kodeStruk,
      'jenis_hewan': jenis,
      'nominal': nominal,
      'metode': metodeValue,
      'status': lunas ? 'LUNAS' : 'PENDING',
      'paid_at': lunas ? AppDatabase.iso(now) : null,
      'void_reason': null,
      'wajib_pajak_nama': wpNama,
      'wajib_pajak_alamat': wpAlamat,
      'wajib_pajak_hp': wpHp,
      'yang_dituju': dituju,
      'untuk_keperluan': keperluan,
      'keterangan': ket,
      'biaya_admin': adminFee,
      'total_bayar': totalBayar,
      'petugas_nama': petugasNama,
      'created_at': AppDatabase.iso(now),
      'dirty': 1,
    });

    await _db.enqueue(
      entity: 'transaksi',
      action: 'create',
      clientRef: clientRef,
      localId: id,
      payload: bodyPayload,
    );

    return _transaksiByLocalId(id);
  }

  Future<TransaksiModel> getTransaksiByKode(String kode) async {
    await _sync?.ensureFresh();
    final db = await _db.database;
    var rows = await db.rawQuery(
      '''
      $_transaksiSelect
      WHERE upper(t.kode_struk) = ?
      LIMIT 1
      ''',
      [kode.trim().toUpperCase()],
    );

    if (rows.isEmpty && await hasNetworkConnection()) {
      try {
        final response = await _api.getJson(
          '/transaksi/${Uri.encodeComponent(kode.trim())}',
        );
        final data = _dataMap(response);
        await _db.upsertTransaksiFromJson(data, force: true);
        rows = await db.rawQuery(
          '''
          $_transaksiSelect
          WHERE upper(t.kode_struk) = ?
          LIMIT 1
          ''',
          [kode.trim().toUpperCase()],
        );
      } on ApiException catch (error) {
        if (error.statusCode == 401) rethrow;
        // 404: biarkan pesan standar di bawah.
      }
    }

    if (rows.isEmpty) {
      throw ApiException(
        message: 'Transaksi dengan kode $kode tidak ditemukan.',
        statusCode: 404,
      );
    }
    return TransaksiModel.fromJson(await _transaksiJson(db, rows.first));
  }

  Future<void> voidTransaksi(int id, String reason) async {
    final trimmed = reason.trim();
    if (trimmed.length < 5) {
      throw ApiException(
        message: 'Alasan pembatalan wajib diisi minimal 5 karakter.',
        statusCode: 400,
      );
    }

    final db = await _db.database;
    final rows = await db.query(
      'transaksi',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw ApiException(
        message: 'Transaksi tidak ditemukan.',
        statusCode: 404,
      );
    }
    if (rows.first['status'] == 'VOID') {
      throw ApiException(
        message: 'Transaksi sudah dibatalkan.',
        statusCode: 400,
      );
    }

    final serverId = AppDatabase.asInt(rows.first['server_id']);

    if (await hasNetworkConnection() && serverId != null) {
      try {
        final response = await _api.postJson(
          '/transaksi/$serverId/void',
          body: {'reason': trimmed},
        );
        final data = _dataMap(response);
        await _db.upsertTransaksiFromJson(data, force: true);
        await db.update(
          'transaksi',
          {'status': 'VOID', 'void_reason': trimmed, 'dirty': 0},
          where: 'id = ?',
          whereArgs: [id],
        );
        return;
      } on ApiException catch (error) {
        if (error.statusCode != null) rethrow;
      }
    }

    await db.update(
      'transaksi',
      {'status': 'VOID', 'void_reason': trimmed, 'dirty': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
    await _db.enqueue(
      entity: 'transaksi',
      action: 'void',
      clientRef: rows.first['client_ref']?.toString(),
      localId: id,
      serverId: serverId,
      payload: {'reason': trimmed},
    );
  }

  // ---------------------------------------------------------------------------
  // Pembayaran QRIS (online-only)
  // ---------------------------------------------------------------------------

  Future<PembayaranModel> createPembayaranTransaksi(
    int transaksiId, {
    String paymentMethod = 'QRIS',
  }) async {
    if (!await hasNetworkConnection()) {
      throw ApiException(
        message:
            'Pembayaran QRIS membutuhkan koneksi internet. '
            'Transaksi tetap tersimpan dan bisa dibayar setelah online.',
        statusCode: 503,
      );
    }

    final db = await _db.database;
    var rows = await db.query(
      'transaksi',
      where: 'id = ?',
      whereArgs: [transaksiId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw ApiException(
        message: 'Transaksi tidak ditemukan.',
        statusCode: 404,
      );
    }

    if (rows.first['status'] == 'LUNAS') {
      throw ApiException(
        message: 'Transaksi ini sudah lunas.',
        statusCode: 400,
      );
    }
    if (rows.first['status'] == 'VOID') {
      throw ApiException(
        message: 'Transaksi sudah dibatalkan.',
        statusCode: 400,
      );
    }

    var serverId = AppDatabase.asInt(rows.first['server_id']);
    if (serverId == null) {
      // Coba kirim dulu transaksi offline ini ke server.
      await _sync?.sync();
      rows = await db.query(
        'transaksi',
        where: 'id = ?',
        whereArgs: [transaksiId],
        limit: 1,
      );
      serverId = rows.isEmpty
          ? null
          : AppDatabase.asInt(rows.first['server_id']);
    }

    if (serverId == null) {
      throw ApiException(
        message:
            'Transaksi belum tersinkron ke server. '
            'Sambungkan internet dan tunggu sinkronisasi selesai.',
        statusCode: 409,
      );
    }

    final response = await _api.postJson(
      '/payments/qrisgate/transaksi',
      body: {'transaksiId': serverId, 'paymentMethod': paymentMethod},
    );
    final data = _dataMap(response);
    await _db.upsertPembayaranFromJson(data, transaksiServerId: serverId);
    return PembayaranModel.fromJson(data);
  }

  Future<PembayaranModel> getPembayaran(String externalOrderId) async {
    if (!await hasNetworkConnection()) {
      throw ApiException(
        message: 'Status pembayaran membutuhkan koneksi internet.',
        statusCode: 503,
      );
    }

    final response = await _api.getJson(
      '/payments/qrisgate/${Uri.encodeComponent(externalOrderId)}',
    );
    final data = _dataMap(response);
    await _db.upsertPembayaranFromJson(data);

    final transaksiStatus = data['transaksiStatus']?.toString();
    if (transaksiStatus != null && transaksiStatus.isNotEmpty) {
      final db = await _db.database;
      final transaksiId = AppDatabase.asInt(data['transaksiId']);
      if (transaksiId != null) {
        await db.update(
          'transaksi',
          {
            'status': transaksiStatus,
            if (transaksiStatus == 'LUNAS')
              'paid_at': data['paidAt']?.toString() ?? AppDatabase.nowIso(),
          },
          where: 'server_id = ?',
          whereArgs: [transaksiId],
        );
      }
    }

    return PembayaranModel.fromJson(data);
  }

  // ---------------------------------------------------------------------------
  // Tarif
  // ---------------------------------------------------------------------------

  Future<List<TarifModel>> getTarif() async {
    await _sync?.ensureFresh();
    final db = await _db.database;
    final rows = await db.query('tarif_pajak', orderBy: 'jenis_hewan ASC');
    return rows.map(_tarifJson).map(TarifModel.fromJson).toList();
  }

  Future<void> saveTarif(String jenisHewan, int nominal) async {
    final jenis = jenisHewan.toUpperCase();

    if (await hasNetworkConnection()) {
      try {
        final response = await _api.putJson(
          '/tarif/$jenis',
          body: {'nominal': nominal},
        );
        await _db.upsertTarifFromJson(_dataMap(response));
        return;
      } on ApiException catch (error) {
        if (error.statusCode != null) rethrow;
      }
    }

    final db = await _db.database;
    await db.insert('tarif_pajak', {
      'jenis_hewan': jenis,
      'nominal': nominal,
      'updated_at': AppDatabase.nowIso(),
      'dirty': 1,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await _db.enqueue(
      entity: 'tarif',
      action: 'update',
      payload: {'jenisHewan': jenis, 'nominal': nominal},
    );
  }

  // ---------------------------------------------------------------------------
  // Petua
  // ---------------------------------------------------------------------------

  Future<List<PetuaModel>> getPetua() async {
    await _sync?.ensureFresh();
    final db = await _db.database;
    final rows = await db.query(
      'petua',
      orderBy: 'tanggal_acara DESC, id DESC',
    );
    return rows.map(_petuaJson).map(PetuaModel.fromJson).toList();
  }

  Future<PetuaModel> createPetua({
    required String namaPesta,
    required DateTime tanggalAcara,
    required String jenis,
    required String namaPemberi,
    required String ditujukanKepada,
    int? nominal,
    String? jenisHewan,
    int? jumlahHewan,
    String? catatan,
  }) async {
    final clientRef = AppDatabase.newClientRef();
    final payload = <String, dynamic>{
      'clientRef': clientRef,
      'namaPesta': namaPesta.trim(),
      'tanggalAcara': AppDatabase.iso(tanggalAcara),
      'jenis': jenis.toUpperCase(),
      'namaPemberi': namaPemberi.trim(),
      'ditujukanKepada': ditujukanKepada.trim(),
      'nominal': ?nominal,
      if (jenisHewan != null && jenisHewan.isNotEmpty)
        'jenisHewan': jenisHewan.toUpperCase(),
      'jumlahHewan': ?jumlahHewan,
      'catatan': ?_nullable(catatan),
    };

    if (await hasNetworkConnection()) {
      try {
        final response = await _api.postJson('/petua', body: payload);
        final data = _dataMap(response);
        await _db.upsertPetuaFromJson(data, force: true);
        final local = await _petuaByClientRef(clientRef);
        if (local != null) return local;
      } on ApiException catch (error) {
        if (error.statusCode != null) rethrow;
      }
    }

    final db = await _db.database;
    final id = await db.insert('petua', {
      'client_ref': clientRef,
      'server_id': null,
      'nama_pesta': namaPesta.trim(),
      'tanggal_acara': AppDatabase.iso(tanggalAcara),
      'jenis': jenis.toUpperCase(),
      'nominal': nominal,
      'jenis_hewan': jenisHewan?.toUpperCase(),
      'jumlah_hewan': jumlahHewan,
      'nama_pemberi': namaPemberi.trim(),
      'ditujukan_kepada': ditujukanKepada.trim(),
      'catatan': _nullable(catatan),
      'created_at': AppDatabase.nowIso(),
      'dirty': 1,
    });
    await _db.enqueue(
      entity: 'petua',
      action: 'create',
      clientRef: clientRef,
      localId: id,
      payload: payload,
    );

    final rows = await db.query(
      'petua',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return PetuaModel.fromJson(_petuaJson(rows.first));
  }

  // ---------------------------------------------------------------------------
  // Laporan & verifikasi
  // ---------------------------------------------------------------------------

  Future<LaporanModel> getLaporan({DateTime? dari, DateTime? sampai}) async {
    await _sync?.ensureFresh();
    final db = await _db.database;

    // Dashboard mengirim DateTime.now() untuk keduanya; perlakukan sebagai
    // rentang satu hari penuh agar ringkasan hari ini tetap terisi.
    final from = dari == null
        ? null
        : DateTime(dari.year, dari.month, dari.day);
    final to = sampai == null
        ? null
        : DateTime(sampai.year, sampai.month, sampai.day, 23, 59, 59, 999);

    final conditions = <String>[];
    final args = <Object?>[];
    if (from != null) {
      conditions.add('created_at >= ?');
      args.add(AppDatabase.iso(from));
    }
    if (to != null) {
      conditions.add('created_at <= ?');
      args.add(AppDatabase.iso(to));
    }

    final rows = await db.query(
      'transaksi',
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: args,
    );

    var totalNominal = 0;
    var jumlahLunas = 0;
    var jumlahPending = 0;
    var jumlahVoid = 0;
    final perJenis = <String, int>{};
    final perMetode = <String, int>{};
    final lunasIds = <int>{};

    for (final row in rows) {
      final nominal = (row['nominal'] as num?)?.toInt() ?? 0;
      final status = row['status']?.toString() ?? 'PENDING';
      switch (status) {
        case 'LUNAS':
          jumlahLunas++;
          totalNominal += nominal;
          final jenis = row['jenis_hewan']?.toString() ?? '-';
          final metode = row['metode']?.toString() ?? '-';
          perJenis[jenis] = (perJenis[jenis] ?? 0) + nominal;
          perMetode[metode] = (perMetode[metode] ?? 0) + nominal;
          lunasIds.add((row['id'] as num).toInt());
        case 'VOID':
          jumlahVoid++;
        default:
          jumlahPending++;
      }
    }

    final pembayaran = await db.query('pembayaran');
    var totalPajakGateway = 0;
    var totalKodeUnik = 0;
    var totalDiterimaGateway = 0;
    var jumlahPembayaranGateway = 0;
    final lunasViaGateway = <int>{};

    for (final row in pembayaran) {
      if (row['status'] != 'PAID') continue;
      final paidAt = DateTime.tryParse(
        row['paid_at']?.toString() ?? row['created_at']?.toString() ?? '',
      );
      if (paidAt != null) {
        if (from != null && paidAt.isBefore(from.toUtc())) continue;
        if (to != null && paidAt.isAfter(to.toUtc())) continue;
      }

      jumlahPembayaranGateway++;
      totalPajakGateway += (row['base_amount'] as num?)?.toInt() ?? 0;
      totalKodeUnik += (row['unique_code'] as num?)?.toInt() ?? 0;
      totalDiterimaGateway +=
          (row['total_amount'] as num?)?.toInt() ??
          ((row['base_amount'] as num?)?.toInt() ?? 0) +
              ((row['unique_code'] as num?)?.toInt() ?? 0);
      final lokal = (row['transaksi_id'] as num?)?.toInt();
      if (lokal != null) lunasViaGateway.add(lokal);
    }

    final selisih = totalDiterimaGateway - (totalPajakGateway + totalKodeUnik);
    final lunasTanpaGateway = lunasIds
        .where((id) => !lunasViaGateway.contains(id))
        .length;

    return LaporanModel.fromJson({
      'totalNominal': totalNominal,
      'jumlahLunas': jumlahLunas,
      'jumlahPending': jumlahPending,
      'jumlahVoid': jumlahVoid,
      'perJenis': perJenis,
      'perMetode': perMetode,
      'rekonsiliasi': {
        'totalPajakGateway': totalPajakGateway,
        'totalKodeUnik': totalKodeUnik,
        'totalDiterimaGateway': totalDiterimaGateway,
        'selisih': selisih,
        'kelebihanBayar': selisih > 0 ? selisih : 0,
        'jumlahPembayaranGateway': jumlahPembayaranGateway,
        'jumlahLunasTanpaGateway': lunasTanpaGateway,
      },
    });
  }

  Future<Map<String, dynamic>> verifikasi(String kode) async {
    await _sync?.ensureFresh();
    final kodeBersih = kode.trim().toUpperCase();
    final db = await _db.database;
    final rows = await db.rawQuery(
      '''
      SELECT t.kode_struk, t.status, t.jenis_hewan, t.nominal, t.metode,
             t.created_at, p.nama_pesta, p.nama_pemilik, p.kecamatan,
             p.lembang, p.tanggal_acara
      FROM transaksi t
      JOIN pesta p ON p.id = t.pesta_id
      WHERE upper(t.kode_struk) = ?
      LIMIT 1
      ''',
      [kodeBersih],
    );

    if (rows.isNotEmpty) {
      final row = rows.first;
      return {
        'kodeStruk': row['kode_struk'],
        'status': row['status'],
        'namaPesta': row['nama_pesta'],
        'namaPemilik': row['nama_pemilik'],
        'jenisHewan': row['jenis_hewan'],
        'nominal': row['nominal'],
        'metode': row['metode'],
        'lembang': row['lembang'],
        'kecamatan': row['kecamatan'],
        'tanggalAcara': row['tanggal_acara'],
        'diterbitkanPada': row['created_at'],
      };
    }

    // Struk milik petugas lain bisa diverifikasi lewat endpoint publik.
    if (await hasNetworkConnection()) {
      final response = await _api.getJson(
        '/public/verifikasi/${Uri.encodeComponent(kodeBersih)}',
      );
      final data = response['data'];
      if (data is Map) return Map<String, dynamic>.from(data);
    }

    throw ApiException(
      message: 'Struk dengan kode ${kode.trim()} tidak ditemukan.',
      statusCode: 404,
    );
  }

  Future<RekapKecamatanModel> _rekapKecamatanLokal({
    String? kecamatan,
    DateTime? dari,
    DateTime? sampai,
  }) async {
    final db = await _db.database;
    final currentUser = await _db.currentUser();
    final isOpd = currentUser?.isOpd ?? false;
    final allowedWilayah = isOpd ? currentUser!.wilayah : const <String>[];

    if (isOpd && allowedWilayah.isEmpty) {
      return RekapKecamatanModel(
        selectedKecamatan: kecamatan,
        dari: dari,
        sampai: sampai,
      );
    }

    final allPestaRows = await db.query(
      'pesta',
      columns: ['kecamatan'],
      orderBy: 'kecamatan ASC',
    );
    final kecSet = <String>{};
    for (final row in allPestaRows) {
      final kec = _nullable(row['kecamatan']?.toString());
      if (kec == null) continue;
      if (isOpd &&
          !allowedWilayah.any(
            (w) => w.trim().toLowerCase() == kec.toLowerCase(),
          )) {
        continue;
      }
      kecSet.add(kec);
    }
    final kecamatanList = kecSet.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final conditions = <String>["t.status = 'LUNAS'"];
    final args = <Object?>[];
    if (kecamatan != null) {
      conditions.add('lower(trim(p.kecamatan)) = ?');
      args.add(kecamatan.trim().toLowerCase());
    }
    if (isOpd) {
      final placeholders = List.filled(allowedWilayah.length, '?').join(', ');
      conditions.add('lower(trim(p.kecamatan)) IN ($placeholders)');
      args.addAll(allowedWilayah.map((w) => w.trim().toLowerCase()));
    }

    final rows = await db.rawQuery('''
      SELECT t.*,
             p.id AS pesta_local_id,
             p.server_id AS pesta_server_id,
             p.nama_pesta,
             p.tanggal_acara,
             p.kategori AS pesta_kategori,
             p.kecamatan AS pesta_kecamatan,
             p.catatan AS pesta_catatan
      FROM transaksi t
      JOIN pesta p ON p.id = t.pesta_id
      WHERE ${conditions.join(' AND ')}
      ORDER BY p.tanggal_acara DESC, p.id DESC, t.id DESC
      ''', args);

    final bounds = _utcBounds(dari, sampai);

    final groups = <int, _LocalKecamatanPestaGroup>{};
    for (final row in rows) {
      final tgl = DateTime.tryParse(
        row['paid_at']?.toString() ?? row['created_at']?.toString() ?? '',
      );
      if (!_inDateRange(tgl, bounds.fromUtc, bounds.toUtc)) continue;

      final pestaLocalId = AppDatabase.asInt(row['pesta_local_id']) ?? 0;
      final group = groups.putIfAbsent(
        pestaLocalId,
        () => _LocalKecamatanPestaGroup(
          pestaId: AppDatabase.asInt(row['pesta_server_id']) ?? pestaLocalId,
          tanggal: DateTime.tryParse(row['tanggal_acara']?.toString() ?? ''),
          namaPesta: row['nama_pesta']?.toString() ?? '',
          kategori: _nullable(row['pesta_kategori']?.toString()),
          kecamatan: row['pesta_kecamatan']?.toString() ?? '',
          catatan: _nullable(row['pesta_catatan']?.toString()),
        ),
      );

      final jenis = row['jenis_hewan']?.toString().toUpperCase() ?? '';
      final nominal = AppDatabase.asInt(row['nominal']) ?? 0;
      final ket = _nullable(row['keterangan']?.toString());
      group.addTransaksi(jenis: jenis, nominal: nominal, keterangan: ket);
    }

    final sortedGroups = groups.values.toList()
      ..sort((a, b) {
        final aDate = a.tanggal;
        final bDate = b.tanggal;
        if (aDate != null && bDate != null) {
          final cmp = bDate.compareTo(aDate);
          if (cmp != 0) return cmp;
        } else if (bDate != null) {
          return 1;
        } else if (aDate != null) {
          return -1;
        }
        return b.pestaId.compareTo(a.pestaId);
      });

    var rambuSoloPesta = 0;
    var rambuSoloNominal = 0;
    var rambuTukaPesta = 0;
    var rambuTukaNominal = 0;
    var kerbauPesta = 0;
    var kerbauCount = 0;
    var kerbauNominal = 0;
    var babiPesta = 0;
    var babiCount = 0;
    var babiNominal = 0;
    var totalPenerimaan = 0;

    final items = <ItemRekapKecamatanModel>[];
    for (var i = 0; i < sortedGroups.length; i++) {
      final g = sortedGroups[i];
      totalPenerimaan += g.totalNominal;
      if (g.kategori == PestaModel.kategoriRambuSolo) {
        rambuSoloPesta++;
        rambuSoloNominal += g.totalNominal;
      } else if (g.kategori == PestaModel.kategoriRambuTuka) {
        rambuTukaPesta++;
        rambuTukaNominal += g.totalNominal;
      }
      if (g.kerbauCount > 0) {
        kerbauPesta++;
        kerbauCount += g.kerbauCount;
        kerbauNominal += g.kerbauNominal;
      }
      if (g.babiCount > 0) {
        babiPesta++;
        babiCount += g.babiCount;
        babiNominal += g.babiNominal;
      }

      items.add(
        ItemRekapKecamatanModel(
          no: i + 1,
          pestaId: g.pestaId,
          tanggal: g.tanggal,
          namaPesta: g.namaPesta,
          kategori: g.kategori,
          kategoriLabel:
              PestaModel.daftarKategori[g.kategori] ?? 'Belum ditentukan',
          kecamatan: g.kecamatan,
          jenisTangkeanSura: g.jenisSummary,
          nilaiPajak: g.totalNominal,
          jumlahTransaksi: g.jumlahTransaksi,
          keterangan: g.keteranganSummary,
        ),
      );
    }

    return RekapKecamatanModel(
      kecamatanList: kecamatanList,
      selectedKecamatan: kecamatan,
      dari: dari,
      sampai: sampai,
      ringkasan: RingkasanKecamatanModel(
        rambuSoloPesta: rambuSoloPesta,
        rambuSoloNominal: rambuSoloNominal,
        rambuTukaPesta: rambuTukaPesta,
        rambuTukaNominal: rambuTukaNominal,
        kerbauPesta: kerbauPesta,
        kerbauCount: kerbauCount,
        kerbauNominal: kerbauNominal,
        babiPesta: babiPesta,
        babiCount: babiCount,
        babiNominal: babiNominal,
        totalPesta: items.length,
        totalPenerimaan: totalPenerimaan,
      ),
      items: items,
    );
  }

  Future<RekapPenyetorModel> _rekapPenyetorLokal({
    DateTime? dari,
    DateTime? sampai,
    String? kecamatan,
  }) async {
    final db = await _db.database;
    final currentUser = await _db.currentUser();
    final isOpd = currentUser?.isOpd ?? false;
    final allowedWilayah = isOpd ? currentUser!.wilayah : const <String>[];

    if (isOpd && allowedWilayah.isEmpty) {
      return RekapPenyetorModel(
        dari: dari,
        sampai: sampai,
        selectedKecamatan: kecamatan,
      );
    }

    final tarifRows = await db.query('tarif_pajak');
    var kerbauTarif = 0;
    var babiTarif = 0;
    for (final row in tarifRows) {
      final jenis = row['jenis_hewan']?.toString().toUpperCase() ?? '';
      final nominal = AppDatabase.asInt(row['nominal']) ?? 0;
      if (jenis == 'KERBAU') kerbauTarif = nominal;
      if (jenis == 'BABI') babiTarif = nominal;
    }

    final conditions = <String>["t.status = 'LUNAS'"];
    final args = <Object?>[];
    if (kecamatan != null) {
      conditions.add('lower(trim(p.kecamatan)) = ?');
      args.add(kecamatan.trim().toLowerCase());
    }
    if (isOpd) {
      final placeholders = List.filled(allowedWilayah.length, '?').join(', ');
      conditions.add('lower(trim(p.kecamatan)) IN ($placeholders)');
      args.addAll(allowedWilayah.map((w) => w.trim().toLowerCase()));
    }

    final rows = await db.rawQuery('''
      SELECT t.*,
             p.nama_pesta,
             p.nama_pemilik,
             p.kecamatan
      FROM transaksi t
      JOIN pesta p ON p.id = t.pesta_id
      WHERE ${conditions.join(' AND ')}
      ORDER BY COALESCE(t.paid_at, t.created_at) DESC, t.id DESC
      ''', args);

    final bounds = _utcBounds(dari, sampai);

    var kerbauCount = 0;
    var kerbauTotal = 0;
    var babiCount = 0;
    var babiTotal = 0;
    var totalPenerimaan = 0;
    var totalBiayaAdmin = 0;
    var totalBayarSemua = 0;
    final items = <ItemRekapPenyetorModel>[];

    for (final row in rows) {
      final tanggal = DateTime.tryParse(
        row['paid_at']?.toString() ?? row['created_at']?.toString() ?? '',
      );
      if (!_inDateRange(tanggal, bounds.fromUtc, bounds.toUtc)) continue;

      final jenisRaw = row['jenis_hewan']?.toString().toUpperCase() ?? '';
      final nilaiPajak = AppDatabase.asInt(row['nominal']) ?? 0;
      final biayaAdmin = AppDatabase.asInt(row['biaya_admin']) ?? 0;
      final totalBayar =
          AppDatabase.asInt(row['total_bayar']) ?? (nilaiPajak + biayaAdmin);

      if (jenisRaw == 'KERBAU') {
        kerbauCount++;
        kerbauTotal += nilaiPajak;
        if (kerbauTarif == 0) kerbauTarif = nilaiPajak;
      } else if (jenisRaw == 'BABI') {
        babiCount++;
        babiTotal += nilaiPajak;
        if (babiTarif == 0) babiTarif = nilaiPajak;
      }

      totalPenerimaan += nilaiPajak;
      totalBiayaAdmin += biayaAdmin;
      totalBayarSemua += totalBayar;

      final jenisLabel = jenisRaw == 'KERBAU'
          ? 'Kerbau'
          : (jenisRaw == 'BABI' ? 'Babi' : jenisRaw);
      final tarifRow = jenisRaw == 'KERBAU'
          ? (kerbauTarif > 0 ? kerbauTarif : nilaiPajak)
          : (jenisRaw == 'BABI'
                ? (babiTarif > 0 ? babiTarif : nilaiPajak)
                : nilaiPajak);

      items.add(
        ItemRekapPenyetorModel(
          no: items.length + 1,
          transaksiId:
              AppDatabase.asInt(row['server_id']) ??
              AppDatabase.asInt(row['id']) ??
              0,
          kodeStruk: row['kode_struk']?.toString() ?? '',
          tanggal: tanggal,
          namaPenyetor:
              _nullable(row['wajib_pajak_nama']?.toString()) ??
              _nullable(row['nama_pemilik']?.toString()) ??
              '-',
          jenisTangkeanSura: jenisLabel,
          tarifPajak: tarifRow,
          nilaiPajak: nilaiPajak,
          biayaAdmin: biayaAdmin,
          totalBayar: totalBayar,
          keterangan: row['keterangan']?.toString() ?? '',
          namaPesta: row['nama_pesta']?.toString() ?? '',
          kecamatan: row['kecamatan']?.toString() ?? '',
        ),
      );
    }

    return RekapPenyetorModel(
      dari: dari,
      sampai: sampai,
      selectedKecamatan: kecamatan,
      ringkasan: RingkasanPenyetorModel(
        kerbauCount: kerbauCount,
        kerbauTarif: kerbauTarif,
        kerbauTotal: kerbauTotal,
        babiCount: babiCount,
        babiTarif: babiTarif,
        babiTotal: babiTotal,
        totalTransaksi: items.length,
        totalPenerimaan: totalPenerimaan,
        totalBiayaAdmin: totalBiayaAdmin,
        totalBayarSemua: totalBayarSemua,
      ),
      items: items,
    );
  }

  // ---------------------------------------------------------------------------
  // Helper lokal
  // ---------------------------------------------------------------------------

  Future<Map<String, Object?>?> _pestaRowById(int id) async {
    final db = await _db.database;
    final rows = await db.query(
      'pesta',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<PestaModel?> _pestaByLocalId(int id) async {
    final row = await _pestaRowById(id);
    if (row == null) return null;
    return PestaModel.fromJson(await _pestaJsonById(id));
  }

  Future<PestaModel?> _pestaByClientRef(String clientRef) async {
    final db = await _db.database;
    final rows = await db.query(
      'pesta',
      where: 'client_ref = ?',
      whereArgs: [clientRef],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PestaModel.fromJson(
      await _pestaJsonById((rows.first['id'] as num).toInt()),
    );
  }

  Future<PestaModel?> _pestaByServerId(int serverId) async {
    final db = await _db.database;
    final rows = await db.query(
      'pesta',
      where: 'server_id = ?',
      whereArgs: [serverId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PestaModel.fromJson(
      await _pestaJsonById((rows.first['id'] as num).toInt()),
    );
  }

  Future<TransaksiModel?> _transaksiByClientRef(String clientRef) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      '''
      $_transaksiSelect
      WHERE t.client_ref = ?
      LIMIT 1
      ''',
      [clientRef],
    );
    if (rows.isEmpty) return null;
    return TransaksiModel.fromJson(await _transaksiJson(db, rows.first));
  }

  Future<TransaksiModel> _transaksiByLocalId(int id) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      '''
      $_transaksiSelect
      WHERE t.id = ?
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) {
      throw ApiException(
        message: 'Transaksi tidak ditemukan.',
        statusCode: 404,
      );
    }
    return TransaksiModel.fromJson(await _transaksiJson(db, rows.first));
  }

  Future<PetuaModel?> _petuaByClientRef(String clientRef) async {
    final db = await _db.database;
    final rows = await db.query(
      'petua',
      where: 'client_ref = ?',
      whereArgs: [clientRef],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PetuaModel.fromJson(_petuaJson(rows.first));
  }

  Map<String, dynamic> _petuaJson(Map<String, Object?> row) {
    return {
      'id': row['id'],
      'namaPesta': row['nama_pesta'],
      'tanggalAcara': row['tanggal_acara'],
      'jenis': row['jenis'],
      'nominal': row['nominal'],
      'jenisHewan': row['jenis_hewan'],
      'jumlahHewan': row['jumlah_hewan'],
      'namaPemberi': row['nama_pemberi'],
      'ditujukanKepada': row['ditujukan_kepada'],
      'catatan': row['catatan'],
    };
  }

  Map<String, dynamic> _tarifJson(Map<String, Object?> row) {
    return {'jenisHewan': row['jenis_hewan'], 'nominal': row['nominal']};
  }

  Map<String, dynamic> _pestaJson(Map<String, Object?> row) {
    return {
      'id': row['id'],
      'serverId': row['server_id'],
      'pemilikUserId': row['pemilik_user_id'],
      'pemilikEmail': row['pemilik_email'],
      'pemilikNama': row['pemilik_nama'],
      'kategori': row['kategori'],
      'namaPesta': row['nama_pesta'],
      'tanggalAcara': row['tanggal_acara'],
      'tanggalSelesai': row['tanggal_selesai'],
      'namaPemilik': row['nama_pemilik'],
      'nik': row['nik'],
      'alamat': row['alamat'],
      'alamatPesta': row['alamat_pesta'],
      'noHp': row['no_hp'],
      'kecamatan': row['kecamatan'],
      'lembang': row['lembang'],
      'noSuratIzin': row['no_surat_izin'],
      'ditujukanUntuk': row['ditujukan_untuk'],
      'catatan': row['catatan'],
      '_count': {'transaksi': (row['jumlah_transaksi'] as num?)?.toInt() ?? 0},
    };
  }

  Future<Map<String, dynamic>> _pestaJsonById(int id) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      '''
      SELECT p.*,
             (SELECT COUNT(*) FROM transaksi t WHERE t.pesta_id = p.id)
               AS jumlah_transaksi
      FROM pesta p
      WHERE p.id = ?
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) {
      throw ApiException(message: 'Pesta tidak ditemukan.', statusCode: 404);
    }
    return _pestaJson(rows.first);
  }

  Future<Map<String, dynamic>> _transaksiJson(
    Database db,
    Map<String, Object?> row,
  ) async {
    final payments = await db.query(
      'pembayaran',
      where: 'transaksi_id = ?',
      whereArgs: [row['id']],
      orderBy: 'created_at DESC',
      limit: 1,
    );

    return {
      'id': row['id'],
      'kodeStruk': row['kode_struk'],
      'pestaId': row['pesta_id'],
      'jenisHewan': row['jenis_hewan'],
      'nominal': row['nominal'],
      'metode': row['metode'],
      'status': row['status'],
      'paidAt': row['paid_at'],
      'createdAt': row['created_at'],
      'voidReason': row['void_reason'],
      'wajibPajakNama': row['wajib_pajak_nama'],
      'wajibPajakAlamat': row['wajib_pajak_alamat'],
      'wajibPajakHp': row['wajib_pajak_hp'],
      'yangDituju': row['yang_dituju'],
      'untukKeperluan': row['untuk_keperluan'],
      'keterangan': row['keterangan'],
      'biayaAdmin': row['biaya_admin'] ?? 0,
      'totalBayar': row['total_bayar'],
      'petugasNama': row['petugas_nama'],
      'pesta': {
        'namaPesta': row['nama_pesta'],
        'namaPemilik': row['nama_pemilik'],
        'kecamatan': row['kecamatan'],
        'lembang': row['lembang'],
        'kategori': row['pesta_kategori'],
        'alamat': row['pesta_alamat'],
        'alamatPesta': row['pesta_alamat_pesta'],
        'ditujukanUntuk': row['pesta_ditujukan_untuk'],
        'tanggalAcara': row['pesta_tanggal_acara'],
      },
      'pembayaran': payments.isEmpty ? null : _pembayaranJson(payments.first),
    };
  }

  Map<String, dynamic> _pembayaranJson(Map<String, Object?> row) {
    return {
      'externalOrderId': row['external_order_id'],
      'status': row['status'],
      'baseAmount': row['base_amount'],
      'transactionId': row['external_order_id'],
      'paymentMethod': row['payment_method'],
      'uniqueCode': row['unique_code'],
      'totalAmount': row['total_amount'],
      'qrString': row['qr_string'],
      'checkoutUrl': row['checkout_url'],
      'expiresAt': row['expires_at'],
      'paidAt': row['paid_at'],
      'transaksiId': row['transaksi_id'],
    };
  }

  Map<String, dynamic> _dataMap(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is Map) return Map<String, dynamic>.from(data);
    throw ApiException(
      message: 'Respons server tidak menyertakan data.',
      statusCode: 500,
    );
  }

  String _randomSuffix(int length) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    return List.generate(
      length,
      (_) => chars[_random.nextInt(chars.length)],
    ).join();
  }

  String? _nullable(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  ({DateTime? fromUtc, DateTime? toUtc}) _utcBounds(
    DateTime? dari,
    DateTime? sampai,
  ) {
    return (
      fromUtc: dari == null
          ? null
          : DateTime(dari.year, dari.month, dari.day).toUtc(),
      toUtc: sampai == null
          ? null
          : DateTime(
              sampai.year,
              sampai.month,
              sampai.day,
              23,
              59,
              59,
              999,
            ).toUtc(),
    );
  }

  bool _inDateRange(DateTime? tgl, DateTime? fromUtc, DateTime? toUtc) {
    if (tgl == null) return fromUtc == null && toUtc == null;
    final utc = tgl.toUtc();
    if (fromUtc != null && utc.isBefore(fromUtc)) return false;
    if (toUtc != null && utc.isAfter(toUtc)) return false;
    return true;
  }
}

class _LocalKecamatanPestaGroup {
  _LocalKecamatanPestaGroup({
    required this.pestaId,
    required this.tanggal,
    required this.namaPesta,
    required this.kategori,
    required this.kecamatan,
    required this.catatan,
  });

  final int pestaId;
  final DateTime? tanggal;
  final String namaPesta;
  final String? kategori;
  final String kecamatan;
  final String? catatan;

  int kerbauCount = 0;
  int kerbauNominal = 0;
  int babiCount = 0;
  int babiNominal = 0;
  final Map<String, int> _otherCounts = {};
  int totalNominal = 0;
  int jumlahTransaksi = 0;
  final Set<String> _keterangans = {};

  void addTransaksi({
    required String jenis,
    required int nominal,
    String? keterangan,
  }) {
    totalNominal += nominal;
    jumlahTransaksi++;
    if (jenis == 'KERBAU') {
      kerbauCount++;
      kerbauNominal += nominal;
    } else if (jenis == 'BABI') {
      babiCount++;
      babiNominal += nominal;
    } else if (jenis.isNotEmpty) {
      _otherCounts[jenis] = (_otherCounts[jenis] ?? 0) + 1;
    }
    if (keterangan != null && keterangan.isNotEmpty) {
      _keterangans.add(keterangan);
    }
  }

  String get jenisSummary {
    final parts = <String>[
      if (kerbauCount > 0)
        kerbauCount == 1 ? 'Kerbau' : 'Kerbau ($kerbauCount)',
      if (babiCount > 0) babiCount == 1 ? 'Babi' : 'Babi ($babiCount)',
      ..._otherCounts.entries.map(
        (e) => e.value == 1 ? e.key : '${e.key} (${e.value})',
      ),
    ];
    return parts.isEmpty ? '-' : parts.join(', ');
  }

  String get keteranganSummary {
    if (_keterangans.isNotEmpty) return _keterangans.join('; ');
    return catatan ?? '';
  }
}
