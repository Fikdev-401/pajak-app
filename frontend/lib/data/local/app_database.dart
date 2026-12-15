import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;
import 'package:uuid/uuid.dart';

import '../models/user_model.dart';

/// SQLite lokal untuk pola offline-first.
///
/// Isi database:
/// - cache data server (users, pesta, transaksi, tarif, petua, pembayaran)
/// - outbox perubahan yang belum tersinkron
/// - file (mis. avatar) sebagai BLOB agar ikut tersimpan offline
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const String _fileName = 'pajak_toraja_offline.db';
  static const int _version = 6;
  static const Uuid _uuid = Uuid();

  Database? _db;

  static bool _factoryReady = false;

  /// `sqflite` hanya menyiapkan database factory di Android/iOS.
  /// Di desktop (Linux/Windows/macOS) factory harus dipasang manual via FFI.
  static void _ensureDatabaseFactory() {
    if (_factoryReady || kIsWeb) return;

    final isDesktop =
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS;
    if (!isDesktop) return;

    ffi.sqfliteFfiInit();
    databaseFactory = ffi.databaseFactoryFfi;
    _factoryReady = true;
  }

  /// ID user server yang sedang login.
  int? currentUserId;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null) return existing;
    return _db = await _open();
  }

  Future<void> init() async {
    await database;
  }

  Future<Database> _open() async {
    _ensureDatabaseFactory();
    final path = p.join(await getDatabasesPath(), _fileName);
    return openDatabase(
      path,
      version: _version,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// v2: outbox diberi `user_id` agar antrean tidak tercampur antar akun.
  /// v3: cache pesta menyimpan akun pemilik untuk aksi tautkan/lepas.
  /// v4: cache pesta menyimpan kategori Rambu Solo/Tuka.
  /// v5: cache transaksi menyimpan data wajib pajak, keperluan, biaya admin,
  /// dan nama petugas.
  /// v6: cache pesta menyimpan tanggal selesai dan alamat pesta.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      try {
        await db.execute('ALTER TABLE outbox ADD COLUMN user_id INTEGER');
      } on DatabaseException catch (error) {
        if (!error.toString().toLowerCase().contains('duplicate column')) {
          rethrow;
        }
      }
    }
    if (oldVersion < 3) {
      for (final sql in [
        'ALTER TABLE pesta ADD COLUMN pemilik_user_id INTEGER',
        'ALTER TABLE pesta ADD COLUMN pemilik_email TEXT',
        'ALTER TABLE pesta ADD COLUMN pemilik_nama TEXT',
      ]) {
        try {
          await db.execute(sql);
        } on DatabaseException catch (error) {
          if (!error.toString().toLowerCase().contains('duplicate column')) {
            rethrow;
          }
        }
      }
    }
    if (oldVersion < 4) {
      try {
        await db.execute('ALTER TABLE pesta ADD COLUMN kategori TEXT');
      } on DatabaseException catch (error) {
        if (!error.toString().toLowerCase().contains('duplicate column')) {
          rethrow;
        }
      }
    }
    if (oldVersion < 5) {
      for (final sql in [
        'ALTER TABLE transaksi ADD COLUMN wajib_pajak_nama TEXT',
        'ALTER TABLE transaksi ADD COLUMN wajib_pajak_alamat TEXT',
        'ALTER TABLE transaksi ADD COLUMN wajib_pajak_hp TEXT',
        'ALTER TABLE transaksi ADD COLUMN yang_dituju TEXT',
        'ALTER TABLE transaksi ADD COLUMN untuk_keperluan TEXT',
        'ALTER TABLE transaksi ADD COLUMN keterangan TEXT',
        'ALTER TABLE transaksi ADD COLUMN biaya_admin INTEGER NOT NULL DEFAULT 0',
        'ALTER TABLE transaksi ADD COLUMN total_bayar INTEGER',
        'ALTER TABLE transaksi ADD COLUMN petugas_nama TEXT',
      ]) {
        try {
          await db.execute(sql);
        } on DatabaseException catch (error) {
          if (!error.toString().toLowerCase().contains('duplicate column')) {
            rethrow;
          }
        }
      }
    }
    if (oldVersion < 6) {
      for (final sql in [
        'ALTER TABLE pesta ADD COLUMN tanggal_selesai TEXT',
        'ALTER TABLE pesta ADD COLUMN alamat_pesta TEXT',
      ]) {
        try {
          await db.execute(sql);
        } on DatabaseException catch (error) {
          if (!error.toString().toLowerCase().contains('duplicate column')) {
            rethrow;
          }
        }
      }
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE meta (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY,
        email TEXT NOT NULL UNIQUE,
        name TEXT,
        phone TEXT,
        role TEXT NOT NULL DEFAULT 'USER',
        status TEXT NOT NULL DEFAULT 'ACTIVE',
        avatar_url TEXT,
        is_verified INTEGER NOT NULL DEFAULT 1,
        notification_updates INTEGER NOT NULL DEFAULT 1,
        notification_orders INTEGER NOT NULL DEFAULT 1,
        total_spent REAL,
        dirty INTEGER NOT NULL DEFAULT 0,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE user_wilayah (
        user_id INTEGER NOT NULL,
        kecamatan TEXT NOT NULL,
        UNIQUE(user_id, kecamatan)
      )
    ''');

    await db.execute('''
      CREATE TABLE pesta (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id INTEGER UNIQUE,
        client_ref TEXT NOT NULL UNIQUE,
        nama_pesta TEXT NOT NULL,
        tanggal_acara TEXT NOT NULL,
        tanggal_selesai TEXT,
        nama_pemilik TEXT NOT NULL,
        nik TEXT NOT NULL,
        alamat TEXT NOT NULL,
        alamat_pesta TEXT,
        no_hp TEXT NOT NULL,
        kecamatan TEXT NOT NULL,
        lembang TEXT NOT NULL,
        no_surat_izin TEXT NOT NULL,
        ditujukan_untuk TEXT,
        catatan TEXT,
        kategori TEXT,
        pemilik_user_id INTEGER,
        pemilik_email TEXT,
        pemilik_nama TEXT,
        created_at TEXT NOT NULL,
        dirty INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE transaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id INTEGER UNIQUE,
        client_ref TEXT NOT NULL UNIQUE,
        pesta_id INTEGER NOT NULL,
        pesta_client_ref TEXT,
        kode_struk TEXT NOT NULL,
        jenis_hewan TEXT NOT NULL,
        nominal INTEGER NOT NULL,
        metode TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'PENDING',
        paid_at TEXT,
        void_reason TEXT,
        wajib_pajak_nama TEXT,
        wajib_pajak_alamat TEXT,
        wajib_pajak_hp TEXT,
        yang_dituju TEXT,
        untuk_keperluan TEXT,
        keterangan TEXT,
        biaya_admin INTEGER NOT NULL DEFAULT 0,
        total_bayar INTEGER,
        petugas_nama TEXT,
        created_at TEXT NOT NULL,
        dirty INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE pembayaran (
        external_order_id TEXT PRIMARY KEY,
        transaksi_id INTEGER,
        transaksi_server_id INTEGER,
        status TEXT NOT NULL DEFAULT 'PENDING',
        base_amount INTEGER NOT NULL,
        payment_method TEXT,
        unique_code INTEGER,
        total_amount INTEGER,
        qr_string TEXT,
        checkout_url TEXT,
        expires_at TEXT,
        paid_at TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE tarif_pajak (
        jenis_hewan TEXT PRIMARY KEY,
        nominal INTEGER NOT NULL,
        updated_at TEXT,
        dirty INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE petua (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id INTEGER UNIQUE,
        client_ref TEXT NOT NULL UNIQUE,
        nama_pesta TEXT NOT NULL,
        tanggal_acara TEXT NOT NULL,
        jenis TEXT NOT NULL,
        nominal INTEGER,
        jenis_hewan TEXT,
        jumlah_hewan INTEGER,
        nama_pemberi TEXT NOT NULL,
        ditujukan_kepada TEXT NOT NULL,
        catatan TEXT,
        created_at TEXT NOT NULL,
        dirty INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE local_files (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        owner_type TEXT NOT NULL,
        owner_ref TEXT NOT NULL,
        file_name TEXT,
        mime_type TEXT,
        bytes BLOB NOT NULL,
        remote_url TEXT,
        uploaded INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE outbox (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity TEXT NOT NULL,
        action TEXT NOT NULL,
        client_ref TEXT,
        user_id INTEGER,
        local_id INTEGER,
        server_id INTEGER,
        payload TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        attempts INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_outbox_status ON outbox(status, id)');
  }

  // ---------------------------------------------------------------------------
  // Util
  // ---------------------------------------------------------------------------

  static String nowIso() => DateTime.now().toUtc().toIso8601String();

  static String iso(DateTime value) => value.toUtc().toIso8601String();

  static String newClientRef() => _uuid.v4();

  static int? asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static double? asDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static bool asBool(dynamic value, [bool fallback = true]) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is num) return value != 0;
    return value.toString() == '1' || value.toString() == 'true';
  }

  static String? nullableString(dynamic value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  Future<String?> getMeta(String key) async {
    final db = await database;
    final rows = await db.query(
      'meta',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value']?.toString();
  }

  Future<void> setMeta(String key, String value) async {
    final db = await database;
    await db.insert('meta', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------------------------------------------------------------------
  // Users
  // ---------------------------------------------------------------------------

  Future<UserModel?> currentUser() => userById(currentUserId);

  Future<UserModel?> userById(int? id) async {
    if (id == null) return null;
    final db = await database;
    final rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _userFromRow(rows.first, await wilayahFor(id));
  }

  Future<List<String>> wilayahFor(int userId) async {
    final db = await database;
    final rows = await db.query(
      'user_wilayah',
      columns: ['kecamatan'],
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'kecamatan ASC',
    );
    return rows
        .map((row) => row['kecamatan']?.toString() ?? '')
        .where((item) => item.isNotEmpty)
        .toList();
  }

  Future<UserModel?> userByEmail(String email) async {
    final value = email.trim().toLowerCase();
    if (value.isEmpty) return null;
    final db = await database;
    final rows = await db.query(
      'users',
      where: 'lower(email) = ?',
      whereArgs: [value],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final id = asInt(rows.first['id']);
    return _userFromRow(rows.first, await wilayahFor(id ?? 0));
  }

  Future<List<UserModel>> allUsers() async {
    final db = await database;
    final rows = await db.query('users', orderBy: 'id ASC');
    final users = <UserModel>[];
    for (final row in rows) {
      users.add(_userFromRow(row, await wilayahFor(asInt(row['id']) ?? 0)));
    }
    return users;
  }

  Future<void> updateUserFields(int userId, Map<String, Object?> values) async {
    final db = await database;
    await db.update('users', values, where: 'id = ?', whereArgs: [userId]);
  }

  Future<void> replaceWilayah(int userId, List<String> kecamatan) async {
    final db = await database;
    await db.delete('user_wilayah', where: 'user_id = ?', whereArgs: [userId]);
    for (final item in kecamatan) {
      final value = item.trim();
      if (value.isEmpty) continue;
      await db.insert('user_wilayah', {
        'user_id': userId,
        'kecamatan': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> upsertUserFromJson(
    Map<String, dynamic> json, {
    bool force = false,
  }) async {
    final id = asInt(json['id']);
    if (id == null) return;
    final db = await database;
    final existing = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    final dirty =
        existing.isNotEmpty && (existing.first['dirty'] as num? ?? 0) == 1;

    final values = <String, Object?>{
      'id': id,
      'email': (json['email']?.toString() ?? '').toLowerCase(),
      'name': nullableString(json['name']),
      'phone': nullableString(json['phone']),
      'role': UserModel.normalizeRole(json['role']?.toString()),
      'status': json['status']?.toString() ?? 'ACTIVE',
      'avatar_url': nullableString(json['avatarUrl']),
      'is_verified': asBool(json['isVerified']) ? 1 : 0,
      'notification_updates': asBool(json['notificationUpdates']) ? 1 : 0,
      'notification_orders': asBool(json['notificationOrders']) ? 1 : 0,
      'total_spent': asDouble(json['totalSpent']),
      'created_at': json['createdAt']?.toString(),
      'dirty': dirty && !force ? 1 : 0,
    };

    if (existing.isEmpty) {
      await db.insert('users', values);
    } else if (!dirty || force) {
      await db.update('users', values, where: 'id = ?', whereArgs: [id]);
    }

    final wilayahRaw = json['wilayah'];
    if (wilayahRaw is List) {
      await db.delete('user_wilayah', where: 'user_id = ?', whereArgs: [id]);
      for (final item in wilayahRaw) {
        final kecamatan = item is Map
            ? (item['kecamatan']?.toString() ?? '').trim()
            : item.toString().trim();
        if (kecamatan.isEmpty) continue;
        await db.insert('user_wilayah', {
          'user_id': id,
          'kecamatan': kecamatan,
        });
      }
    }
  }

  UserModel _userFromRow(
    Map<String, Object?> row, [
    List<String> wilayah = const [],
  ]) {
    return UserModel(
      id: asInt(row['id']) ?? 0,
      email: row['email']?.toString() ?? '',
      name: row['name']?.toString(),
      phone: row['phone']?.toString(),
      role: UserModel.normalizeRole(row['role']?.toString()),
      status: row['status']?.toString() ?? 'ACTIVE',
      avatarUrl: row['avatar_url']?.toString(),
      isVerified: asBool(row['is_verified']),
      notificationUpdates: asBool(row['notification_updates']),
      notificationOrders: asBool(row['notification_orders']),
      totalSpent: asDouble(row['total_spent']),
      createdAt: DateTime.tryParse(row['created_at']?.toString() ?? ''),
      wilayah: wilayah,
    );
  }

  // ---------------------------------------------------------------------------
  // Cache pesta
  // ---------------------------------------------------------------------------

  Future<void> upsertPestaFromJson(
    Map<String, dynamic> json, {
    bool force = false,
  }) async {
    final serverId = asInt(json['id']);
    final clientRef = nullableString(json['clientRef']);
    final pemilik = json['pemilik'];
    final pemilikMap = pemilik is Map
        ? Map<String, dynamic>.from(pemilik)
        : null;
    final db = await database;

    final existing = await _findLocal(
      db,
      'pesta',
      serverId: serverId,
      clientRef: clientRef,
    );
    final values = <String, Object?>{
      'server_id': serverId,
      'client_ref':
          clientRef ??
          existing?['client_ref']?.toString() ??
          'server-pesta-$serverId',
      'nama_pesta': json['namaPesta']?.toString() ?? '',
      'tanggal_acara': json['tanggalAcara']?.toString() ?? nowIso(),
      'tanggal_selesai': nullableString(json['tanggalSelesai']),
      'nama_pemilik': json['namaPemilik']?.toString() ?? '',
      'nik': json['nik']?.toString() ?? '',
      'alamat': json['alamat']?.toString() ?? '',
      'alamat_pesta': nullableString(json['alamatPesta']),
      'no_hp': json['noHp']?.toString() ?? '',
      'kecamatan': json['kecamatan']?.toString() ?? '',
      'lembang': json['lembang']?.toString() ?? '',
      'no_surat_izin': json['noSuratIzin']?.toString() ?? '',
      'ditujukan_untuk': nullableString(json['ditujukanUntuk']),
      'catatan': nullableString(json['catatan']),
      'kategori': nullableString(json['kategori']),
      'pemilik_user_id':
          asInt(json['pemilikUserId']) ?? asInt(pemilikMap?['id']),
      'pemilik_email':
          nullableString(pemilikMap?['email']) ??
          nullableString(json['pemilikEmail']),
      'pemilik_nama':
          nullableString(pemilikMap?['name']) ??
          nullableString(json['pemilikNama']),
      'created_at':
          json['createdAt']?.toString() ??
          existing?['created_at']?.toString() ??
          nowIso(),
      'dirty': 0,
    };

    if (existing == null) {
      await db.insert('pesta', values);
    } else if (force || (existing['dirty'] as num? ?? 0) == 0) {
      await db.update(
        'pesta',
        values,
        where: 'id = ?',
        whereArgs: [existing['id']],
      );
    }
  }

  Future<int> ensurePestaFromJson(Map<String, dynamic> json) async {
    await upsertPestaFromJson(json);
    final db = await database;
    final serverId = asInt(json['id']);
    if (serverId != null) {
      final rows = await db.query(
        'pesta',
        columns: ['id'],
        where: 'server_id = ?',
        whereArgs: [serverId],
        limit: 1,
      );
      if (rows.isNotEmpty) return asInt(rows.first['id']) ?? 0;
    }
    return 0;
  }

  Future<Map<String, Object?>?> _findLocal(
    Database db,
    String table, {
    int? serverId,
    String? clientRef,
    String? kodeStruk,
  }) async {
    if (serverId != null) {
      final rows = await db.query(
        table,
        where: 'server_id = ?',
        whereArgs: [serverId],
        limit: 1,
      );
      if (rows.isNotEmpty) return rows.first;
    }
    if (clientRef != null && clientRef.isNotEmpty) {
      final rows = await db.query(
        table,
        where: 'client_ref = ?',
        whereArgs: [clientRef],
        limit: 1,
      );
      if (rows.isNotEmpty) return rows.first;
    }
    if (kodeStruk != null && kodeStruk.isNotEmpty) {
      final rows = await db.query(
        table,
        where: 'kode_struk = ?',
        whereArgs: [kodeStruk],
        limit: 1,
      );
      if (rows.isNotEmpty) return rows.first;
    }
    return null;
  }

  Future<Map<String, Object?>?> localPestaByServerId(int serverId) async {
    final db = await database;
    final rows = await db.query(
      'pesta',
      where: 'server_id = ?',
      whereArgs: [serverId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  // ---------------------------------------------------------------------------
  // Cache transaksi & pembayaran
  // ---------------------------------------------------------------------------

  Future<void> upsertTransaksiFromJson(
    Map<String, dynamic> json, {
    bool force = false,
  }) async {
    final serverId = asInt(json['id']);
    final clientRef = nullableString(json['clientRef']);
    final kodeStruk = json['kodeStruk']?.toString();
    final db = await database;

    var pestaLocalId = 0;
    final pestaJson = json['pesta'];
    if (pestaJson is Map) {
      pestaLocalId = await ensurePestaFromJson(
        Map<String, dynamic>.from(pestaJson),
      );
    } else if (asInt(json['pestaId']) != null) {
      final pesta = await localPestaByServerId(asInt(json['pestaId'])!);
      pestaLocalId = asInt(pesta?['id']) ?? 0;
    }
    if (pestaLocalId == 0) return;

    final pestaRows = await db.query(
      'pesta',
      columns: ['client_ref'],
      where: 'id = ?',
      whereArgs: [pestaLocalId],
      limit: 1,
    );

    final existing = await _findLocal(
      db,
      'transaksi',
      serverId: serverId,
      clientRef: clientRef,
      kodeStruk: kodeStruk,
    );

    final petugas = json['petugas'];
    final petugasMap = petugas is Map
        ? Map<String, dynamic>.from(petugas)
        : null;
    final petugasNama =
        nullableString(json['petugasNama']) ??
        nullableString(petugasMap?['name']) ??
        nullableString(petugasMap?['email']) ??
        nullableString(existing?['petugas_nama']);

    final values = <String, Object?>{
      'server_id': serverId,
      'client_ref':
          clientRef ??
          existing?['client_ref']?.toString() ??
          'server-trx-$serverId',
      'pesta_id': pestaLocalId,
      'pesta_client_ref': pestaRows.isEmpty
          ? null
          : pestaRows.first['client_ref']?.toString(),
      'kode_struk': kodeStruk ?? existing?['kode_struk']?.toString() ?? '',
      'jenis_hewan': json['jenisHewan']?.toString() ?? '',
      'nominal': asInt(json['nominal']) ?? 0,
      'metode': json['metode']?.toString() ?? '',
      'status': json['status']?.toString() ?? 'PENDING',
      'paid_at': json['paidAt']?.toString(),
      'void_reason': nullableString(json['voidReason']),
      'wajib_pajak_nama': nullableString(json['wajibPajakNama']),
      'wajib_pajak_alamat': nullableString(json['wajibPajakAlamat']),
      'wajib_pajak_hp': nullableString(json['wajibPajakHp']),
      'yang_dituju': nullableString(json['yangDituju']),
      'untuk_keperluan': nullableString(json['untukKeperluan']),
      'keterangan': nullableString(json['keterangan']),
      'biaya_admin': asInt(json['biayaAdmin']) ?? 0,
      'total_bayar': asInt(json['totalBayar']),
      'petugas_nama': petugasNama,
      'created_at':
          json['createdAt']?.toString() ??
          existing?['created_at']?.toString() ??
          nowIso(),
      'dirty': 0,
    };

    if (existing == null) {
      await db.insert('transaksi', values);
    } else if (force || (existing['dirty'] as num? ?? 0) == 0) {
      await db.update(
        'transaksi',
        values,
        where: 'id = ?',
        whereArgs: [existing['id']],
      );
    }

    final pembayaran = json['pembayaran'];
    if (pembayaran is Map) {
      await upsertPembayaranFromJson(
        Map<String, dynamic>.from(pembayaran),
        transaksiServerId: serverId,
      );
    }
  }

  Future<void> upsertPembayaranFromJson(
    Map<String, dynamic> json, {
    int? transaksiServerId,
  }) async {
    final externalOrderId = nullableString(json['externalOrderId']);
    if (externalOrderId == null) return;
    final db = await database;
    final serverId = transaksiServerId ?? asInt(json['transaksiId']);

    int? localTransaksiId;
    if (serverId != null) {
      final rows = await db.query(
        'transaksi',
        columns: ['id'],
        where: 'server_id = ?',
        whereArgs: [serverId],
        limit: 1,
      );
      if (rows.isNotEmpty) localTransaksiId = asInt(rows.first['id']);
    }

    final values = <String, Object?>{
      'external_order_id': externalOrderId,
      'transaksi_id': localTransaksiId,
      'transaksi_server_id': serverId,
      'status': json['status']?.toString() ?? 'PENDING',
      'base_amount': asInt(json['baseAmount']) ?? 0,
      'payment_method': nullableString(json['paymentMethod']),
      'unique_code': asInt(json['uniqueCode']),
      'total_amount': asInt(json['totalAmount']),
      'qr_string': nullableString(json['qrString']),
      'checkout_url': nullableString(json['checkoutUrl']),
      'expires_at': json['expiresAt']?.toString(),
      'paid_at': json['paidAt']?.toString(),
      'created_at': json['createdAt']?.toString() ?? nowIso(),
    };

    await db.insert(
      'pembayaran',
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Cache petua & tarif
  // ---------------------------------------------------------------------------

  Future<void> upsertPetuaFromJson(
    Map<String, dynamic> json, {
    bool force = false,
  }) async {
    final serverId = asInt(json['id']);
    final clientRef = nullableString(json['clientRef']);
    final db = await database;
    final existing = await _findLocal(
      db,
      'petua',
      serverId: serverId,
      clientRef: clientRef,
    );

    final values = <String, Object?>{
      'server_id': serverId,
      'client_ref':
          clientRef ??
          existing?['client_ref']?.toString() ??
          'server-petua-$serverId',
      'nama_pesta': json['namaPesta']?.toString() ?? '',
      'tanggal_acara': json['tanggalAcara']?.toString() ?? nowIso(),
      'jenis': json['jenis']?.toString() ?? 'UANG',
      'nominal': asInt(json['nominal']),
      'jenis_hewan': nullableString(json['jenisHewan']),
      'jumlah_hewan': asInt(json['jumlahHewan']),
      'nama_pemberi': json['namaPemberi']?.toString() ?? '',
      'ditujukan_kepada': json['ditujukanKepada']?.toString() ?? '',
      'catatan': nullableString(json['catatan']),
      'created_at':
          json['createdAt']?.toString() ??
          existing?['created_at']?.toString() ??
          nowIso(),
      'dirty': 0,
    };

    if (existing == null) {
      await db.insert('petua', values);
    } else if (force || (existing['dirty'] as num? ?? 0) == 0) {
      await db.update(
        'petua',
        values,
        where: 'id = ?',
        whereArgs: [existing['id']],
      );
    }
  }

  Future<void> upsertTarifFromJson(Map<String, dynamic> json) async {
    final jenis = json['jenisHewan']?.toString().toUpperCase();
    if (jenis == null || jenis.isEmpty) return;
    final db = await database;
    final existing = await db.query(
      'tarif_pajak',
      where: 'jenis_hewan = ?',
      whereArgs: [jenis],
      limit: 1,
    );
    final dirty =
        existing.isNotEmpty && (existing.first['dirty'] as num? ?? 0) == 1;
    if (dirty) return;

    await db.insert('tarif_pajak', {
      'jenis_hewan': jenis,
      'nominal': asInt(json['nominal']) ?? 0,
      'updated_at': json['updatedAt']?.toString() ?? nowIso(),
      'dirty': 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------------------------------------------------------------------
  // Local files (BLOB)
  // ---------------------------------------------------------------------------

  Future<int> saveLocalFile({
    required String ownerType,
    required String ownerRef,
    required List<int> bytes,
    String? fileName,
    String? mimeType,
  }) async {
    final db = await database;
    await db.delete(
      'local_files',
      where: 'owner_type = ? AND owner_ref = ?',
      whereArgs: [ownerType, ownerRef],
    );
    return db.insert('local_files', {
      'owner_type': ownerType,
      'owner_ref': ownerRef,
      'file_name': fileName,
      'mime_type': mimeType,
      'bytes': bytes,
      'uploaded': 0,
      'created_at': nowIso(),
    });
  }

  Future<Map<String, Object?>?> localFile(
    String ownerType,
    String ownerRef,
  ) async {
    final db = await database;
    final rows = await db.query(
      'local_files',
      where: 'owner_type = ? AND owner_ref = ?',
      whereArgs: [ownerType, ownerRef],
      orderBy: 'id DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> markLocalFileUploaded(
    String ownerType,
    String ownerRef,
    String remoteUrl,
  ) async {
    final db = await database;
    await db.update(
      'local_files',
      {'uploaded': 1, 'remote_url': remoteUrl},
      where: 'owner_type = ? AND owner_ref = ?',
      whereArgs: [ownerType, ownerRef],
    );
  }

  // ---------------------------------------------------------------------------
  // Outbox
  // ---------------------------------------------------------------------------

  Future<int> enqueue({
    required String entity,
    required String action,
    String? clientRef,
    int? localId,
    int? serverId,
    required Map<String, dynamic> payload,
  }) async {
    final db = await database;
    if (clientRef != null) {
      await db.delete(
        'outbox',
        where: 'entity = ? AND action = ? AND client_ref = ?',
        whereArgs: [entity, action, clientRef],
      );
    }
    return db.insert('outbox', {
      'entity': entity,
      'action': action,
      'client_ref': clientRef,
      'user_id': currentUserId,
      'local_id': localId,
      'server_id': serverId,
      'payload': jsonEncode(payload),
      'status': 'pending',
      'attempts': 0,
      'created_at': nowIso(),
      'updated_at': nowIso(),
    });
  }

  Future<List<Map<String, Object?>>> pendingOutbox({int? userId}) async {
    final db = await database;
    return db.query(
      'outbox',
      where: userId == null
          ? "status IN ('pending', 'retry')"
          : "status IN ('pending', 'retry') AND (user_id IS NULL OR user_id = ?)",
      whereArgs: userId == null ? null : [userId],
      orderBy: 'id ASC',
    );
  }

  Future<int> pendingOutboxCount({int? userId}) async {
    final db = await database;
    final rows = await db.rawQuery(
      userId == null
          ? "SELECT COUNT(*) AS jumlah FROM outbox WHERE status IN ('pending', 'retry')"
          : "SELECT COUNT(*) AS jumlah FROM outbox "
                "WHERE status IN ('pending', 'retry') AND (user_id IS NULL OR user_id = ?)",
      userId == null ? null : [userId],
    );
    return asInt(rows.first['jumlah']) ?? 0;
  }

  Future<void> markOutboxDone(int id) async {
    final db = await database;
    await db.delete('outbox', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> markOutboxRetry(int id, String error) async {
    final db = await database;
    await db.rawUpdate(
      '''
      UPDATE outbox
      SET status = 'retry', attempts = attempts + 1, last_error = ?, updated_at = ?
      WHERE id = ?
      ''',
      [error, nowIso(), id],
    );
  }

  Future<void> markOutboxFailed(int id, String error) async {
    final db = await database;
    await db.rawUpdate(
      '''
      UPDATE outbox
      SET status = 'failed', attempts = attempts + 1, last_error = ?, updated_at = ?
      WHERE id = ?
      ''',
      [error, nowIso(), id],
    );
  }

  Future<void> deleteOutbox({
    required String entity,
    required String action,
    String? clientRef,
  }) async {
    final db = await database;
    await db.delete(
      'outbox',
      where: clientRef == null
          ? 'entity = ? AND action = ?'
          : 'entity = ? AND action = ? AND client_ref = ?',
      whereArgs: clientRef == null
          ? [entity, action]
          : [entity, action, clientRef],
    );
  }

  /// Menghapus cache agar data antar pengguna tidak tercampur.
  /// Outbox dipertahankan secara default agar perubahan offline tidak hilang.
  Future<void> clearLocalCache({bool keepOutbox = true}) async {
    final db = await database;
    final tables = [
      'users',
      'user_wilayah',
      'pesta',
      'transaksi',
      'pembayaran',
      'tarif_pajak',
      'petua',
    ];
    // local_files tidak dihapus: blob avatar yang belum terunggah masih
    // dibutuhkan outbox setelah pengguna login kembali.
    if (!keepOutbox) tables.add('outbox');
    for (final table in tables) {
      await db.delete(table);
    }
    await db.delete('meta');
  }

  Future<void> clearLocalData() async {
    final db = await database;
    for (final table in [
      'users',
      'user_wilayah',
      'pesta',
      'transaksi',
      'pembayaran',
      'tarif_pajak',
      'petua',
      'local_files',
      'outbox',
      'meta',
    ]) {
      await db.delete(table);
    }
  }

  static int randomInt(int max) => Random().nextInt(max);
}
