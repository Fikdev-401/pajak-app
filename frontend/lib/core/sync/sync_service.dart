import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../storage/token_storage.dart';
import '../../data/local/app_database.dart';

/// Menjalankan sinkronisasi dua arah antara SQLite lokal dan backend MySQL.
///
/// Urutan:
/// 1. push outbox (perubahan offline) secara berurutan
/// 2. tarik data terbaru dari server ke cache SQLite
class SyncService extends ChangeNotifier {
  SyncService({
    required this.api,
    required this.db,
    required this.tokenStorage,
  });

  final ApiClient api;
  final AppDatabase db;
  final TokenStorage tokenStorage;

  bool _started = false;
  bool _online = true;
  bool _syncing = false;
  Future<void>? _activeSync;
  bool _activePullOnly = false;
  int _pending = 0;
  String? _lastError;
  DateTime? _lastPull;
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  /// Dipanggil ketika token ditolak server.
  void Function()? onUnauthorized;

  bool get online => _online;
  bool get syncing => _syncing;
  int get pendingCount => _pending;
  String? get lastError => _lastError;
  DateTime? get lastPull => _lastPull;

  Future<void> start() async {
    if (_started) return;
    _started = true;

    _lastPull = DateTime.tryParse(await db.getMeta('last_sync') ?? '');
    await _refreshConnectivity();
    await _refreshPending();

    _subscription = Connectivity().onConnectivityChanged.listen((results) {
      final wasOnline = _online;
      _online = _hasConnection(results);
      if (_online && !wasOnline) {
        unawaited(sync());
      } else {
        notifyListeners();
      }
    });

    if (_online && _hasToken) {
      unawaited(sync());
    }
  }

  Future<void> ensureFresh({
    bool force = false,
    Duration maxAge = const Duration(seconds: 20),
  }) async {
    await _refreshConnectivity();
    if (!_online || !_hasToken) return;
    if (!force &&
        _lastPull != null &&
        DateTime.now().difference(_lastPull!) < maxAge) {
      return;
    }
    await sync(pullOnly: true);
  }

  Future<void> sync({bool pullOnly = false}) async {
    final active = _activeSync;
    if (active != null) {
      final activeWasPullOnly = _activePullOnly;
      await active;
      // Permintaan push yang datang saat pull-only berjalan harus dijalankan
      // setelah pull selesai, bukan langsung dianggap selesai.
      if (!pullOnly && activeWasPullOnly) {
        return sync();
      }
      return;
    }

    final future = _runSync(pullOnly: pullOnly);
    _activeSync = future;
    _activePullOnly = pullOnly;
    try {
      await future;
    } finally {
      if (identical(_activeSync, future)) {
        _activeSync = null;
        _activePullOnly = false;
      }
    }
  }

  Future<void> _runSync({required bool pullOnly}) async {
    await _refreshConnectivity();
    await _refreshPending();
    if (!_online || !_hasToken) {
      notifyListeners();
      return;
    }

    _syncing = true;
    _lastError = null;
    notifyListeners();

    try {
      if (!pullOnly) {
        await _pushOutbox();
      }
      await _pullAll();
      _lastPull = DateTime.now();
      await db.setMeta('last_sync', _lastPull!.toIso8601String());
    } on ApiException catch (error) {
      _lastError = error.message;
      if (error.statusCode == 401) {
        onUnauthorized?.call();
      }
    } catch (error) {
      _lastError = 'Sinkronisasi gagal: $error';
    } finally {
      _syncing = false;
      await _refreshPending();
      notifyListeners();
    }
  }

  Future<void> _pushOutbox() async {
    final items = await db.pendingOutbox(userId: db.currentUserId);
    for (final item in items) {
      final id = AppDatabase.asInt(item['id']);
      if (id == null) continue;
      try {
        final continueSync = await _pushItem(item);
        if (!continueSync) break;
        await db.markOutboxDone(id);
      } on ApiException catch (error) {
        if (error.statusCode == null) {
          await db.markOutboxRetry(id, error.message);
          _lastError = error.message;
          break;
        }
        if (error.statusCode == 401) rethrow;
        await db.markOutboxFailed(id, error.message);
        _lastError = error.message;
      } catch (error) {
        await db.markOutboxFailed(id, 'Sync gagal: $error');
        _lastError = 'Sync gagal: $error';
      }
    }
  }

  Future<bool> _pushItem(Map<String, Object?> item) async {
    final entity = item['entity']?.toString() ?? '';
    final action = item['action']?.toString() ?? '';
    final payload = _decodePayload(item['payload']);
    final clientRef = item['client_ref']?.toString();
    if (clientRef != null && clientRef.isNotEmpty) {
      payload['clientRef'] = clientRef;
    }

    switch ('$entity/$action') {
      case 'pesta/create':
        final response = await api.postJson('/pesta', body: payload);
        await db.upsertPestaFromJson(_dataMap(response), force: true);
        return true;

      case 'transaksi/create':
        final response = await api.postJson('/transaksi', body: payload);
        await db.upsertTransaksiFromJson(_dataMap(response), force: true);
        return true;

      case 'petua/create':
        final response = await api.postJson('/petua', body: payload);
        await db.upsertPetuaFromJson(_dataMap(response), force: true);
        return true;

      case 'tarif/update':
        final jenis = payload['jenisHewan']?.toString() ?? '';
        await api.putJson(
          '/tarif/$jenis',
          body: {'nominal': AppDatabase.asInt(payload['nominal']) ?? 0},
        );
        final database = await db.database;
        await database.update(
          'tarif_pajak',
          {'dirty': 0},
          where: 'jenis_hewan = ?',
          whereArgs: [jenis.toUpperCase()],
        );
        return true;

      case 'transaksi/void':
        final localId = AppDatabase.asInt(item['local_id']);
        final trxRef =
            item['client_ref']?.toString() ?? payload['clientRef']?.toString();
        var serverId = AppDatabase.asInt(item['server_id']);
        if (serverId == null) {
          final database = await db.database;
          if (localId != null) {
            final rows = await database.query(
              'transaksi',
              columns: ['server_id'],
              where: 'id = ?',
              whereArgs: [localId],
              limit: 1,
            );
            if (rows.isNotEmpty) {
              serverId = AppDatabase.asInt(rows.first['server_id']);
            }
          }
          if (serverId == null && trxRef != null && trxRef.isNotEmpty) {
            final rows = await database.query(
              'transaksi',
              columns: ['server_id'],
              where: 'client_ref = ?',
              whereArgs: [trxRef],
              limit: 1,
            );
            if (rows.isNotEmpty) {
              serverId = AppDatabase.asInt(rows.first['server_id']);
            }
          }
        }
        if (serverId == null) {
          await db.markOutboxRetry(
            AppDatabase.asInt(item['id']) ?? 0,
            'Menunggu transaksi tersinkron.',
          );
          return false;
        }
        await api.postJson(
          '/transaksi/$serverId/void',
          body: {'reason': payload['reason']?.toString() ?? ''},
        );
        final database = await db.database;
        await database.update(
          'transaksi',
          {
            'status': 'VOID',
            'void_reason': payload['reason']?.toString() ?? '',
            'dirty': 0,
          },
          where: localId != null ? 'id = ?' : 'client_ref = ?',
          whereArgs: [if (localId != null) localId else trxRef ?? ''],
        );
        return true;

      case 'profile/update':
        final userId = AppDatabase.asInt(item['server_id']) ?? db.currentUserId;
        final fields = <String, dynamic>{
          'name': payload['name']?.toString() ?? '',
          'phone': payload['phone']?.toString() ?? '',
          'notificationUpdates': (payload['notificationUpdates'] == true)
              .toString(),
          'notificationOrders': (payload['notificationOrders'] == true)
              .toString(),
        };

        if (userId != null) {
          final file = await db.localFile('user_avatar', '$userId');
          if (file != null) {
            final bytes = file['bytes'];
            if (bytes is List<int> && bytes.isNotEmpty) {
              fields['avatar'] = MultipartFile.fromBytes(
                bytes,
                filename: file['file_name']?.toString() ?? 'avatar.jpg',
              );
            }
          }
        }

        final response = await api.putMultipart(
          '/users/profile',
          data: FormData.fromMap(fields),
        );
        final data = _dataMap(response);
        await db.upsertUserFromJson(data, force: true);

        // Pertahankan path lokal agar avatar tetap tampil saat offline.
        final localAvatar = payload['avatarPath']?.toString();
        if (userId != null && localAvatar != null && localAvatar.isNotEmpty) {
          final database = await db.database;
          await database.update(
            'users',
            {'avatar_url': localAvatar, 'dirty': 0},
            where: 'id = ?',
            whereArgs: [userId],
          );
        }
        return true;

      case 'admin_role/update':
        final userId = AppDatabase.asInt(payload['userId']);
        if (userId == null) {
          throw ApiException(message: 'ID pengguna tidak valid.');
        }
        final response = await api.putJson(
          '/admin/users/$userId/role',
          body: {'newRole': payload['newRole']?.toString() ?? ''},
        );
        await db.upsertUserFromJson(_dataMap(response), force: true);
        return true;

      case 'admin_wilayah/update':
        final userId = AppDatabase.asInt(payload['userId']);
        if (userId == null) {
          throw ApiException(message: 'ID pengguna tidak valid.');
        }
        final response = await api.putJson(
          '/admin/users/$userId/wilayah',
          body: {'kecamatan': payload['kecamatan'] ?? const <String>[]},
        );
        await db.upsertUserFromJson(_dataMap(response), force: true);
        return true;

      default:
        throw ApiException(
          message: 'Aksi sinkronisasi tidak dikenal: $entity/$action.',
        );
    }
  }

  Future<void> _pullAll() async {
    await _pull('/users/profile', (data) async {
      if (data is Map) {
        await db.upsertUserFromJson(Map<String, dynamic>.from(data));
      }
    });

    await _pull('/pesta', (data) async {
      for (final item in _asList(data)) {
        await db.upsertPestaFromJson(item);
      }
    });

    await _pull('/transaksi', (data) async {
      for (final item in _asList(data)) {
        await db.upsertTransaksiFromJson(item);
      }
    });

    await _pull('/tarif', (data) async {
      for (final item in _asList(data)) {
        await db.upsertTarifFromJson(item);
      }
    });

    await _pull('/petua', (data) async {
      for (final item in _asList(data)) {
        await db.upsertPetuaFromJson(item);
      }
    });

    final user = await db.currentUser();
    if (user != null && user.isAdmin) {
      await _pull('/admin/users', (data) async {
        for (final item in _asList(data)) {
          await db.upsertUserFromJson(item);
        }
      });
    }
  }

  Future<void> _pull(
    String path,
    Future<void> Function(dynamic data) apply,
  ) async {
    try {
      final response = await api.getJson(path);
      await apply(response['data']);
    } on ApiException catch (error) {
      if (error.statusCode == 401) rethrow;
      // Endpoint opsional bisa gagal karena scope role; cache lama tetap dipakai.
    }
  }

  Map<String, dynamic> _decodePayload(dynamic raw) {
    if (raw is! String || raw.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(raw);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    return <String, dynamic>{};
  }

  Map<String, dynamic> _dataMap(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is Map) return Map<String, dynamic>.from(data);
    throw ApiException(
      message: 'Respons server tidak menyertakan data.',
      statusCode: 500,
    );
  }

  List<Map<String, dynamic>> _asList(dynamic data) {
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  bool get _hasToken {
    final token = tokenStorage.token;
    return token != null && token.isNotEmpty;
  }

  Future<void> _refreshConnectivity() async {
    try {
      final results = await Connectivity().checkConnectivity();
      _online = _hasConnection(results);
    } catch (_) {
      // Jika plugin gagal, biarkan percobaan API yang menentukan.
      _online = true;
    }
  }

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((result) => result != ConnectivityResult.none);
  }

  Future<void> _refreshPending() async {
    _pending = await db.pendingOutboxCount(userId: db.currentUserId);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
