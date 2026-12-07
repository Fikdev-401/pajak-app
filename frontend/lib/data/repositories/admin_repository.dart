import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/connectivity_status.dart';
import '../local/app_database.dart';
import '../models/user_model.dart';

/// Manajemen pengguna: baca dari cache SQLite, tulis API-first dengan
/// fallback ke outbox ketika offline.
class AdminRepository {
  AdminRepository(this._api, this._db);

  final ApiClient _api;
  final AppDatabase _db;

  /// Role yang dikenal aplikasi.
  ///
  /// USER adalah warga/pemilik pesta. CUSTOMER dan PEMILIK_PESTA sudah
  /// digabung ke USER.
  static const List<String> roles = [
    'USER',
    'PEMUNGUT',
    'PIMPINAN',
    'OPD',
    'ADMIN',
    'SUPER_ADMIN',
  ];

  Future<List<UserModel>> getUsers() async {
    if (await hasNetworkConnection()) {
      try {
        final response = await _api.getJson('/admin/users');
        for (final item in _asList(response['data'])) {
          await _db.upsertUserFromJson(item, force: true);
        }
      } on ApiException catch (error) {
        if (error.statusCode == 401 || error.statusCode == 403) rethrow;
        final cached = await _db.allUsers();
        if (cached.isEmpty) rethrow;
      }
    }

    final users = await _db.allUsers();
    if (users.isEmpty) {
      throw ApiException(
        message: 'Daftar pengguna belum tersedia offline.',
        statusCode: 503,
      );
    }
    return users;
  }

  Future<UserModel> updateWilayah({
    required int userId,
    required List<String> kecamatan,
  }) async {
    final cleaned = kecamatan
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();

    if (await hasNetworkConnection()) {
      try {
        final response = await _api.putJson(
          '/admin/users/$userId/wilayah',
          body: {'kecamatan': cleaned},
        );
        final data = _dataMap(response);
        await _db.upsertUserFromJson(data, force: true);
        await _db.replaceWilayah(userId, cleaned);
        return _updatedUser(userId);
      } on ApiException catch (error) {
        if (error.statusCode != null) rethrow;
      }
    }

    await _db.replaceWilayah(userId, cleaned);
    await _db.updateUserFields(userId, {'dirty': 1});
    await _db.enqueue(
      entity: 'admin_wilayah',
      action: 'update',
      serverId: userId,
      payload: {'userId': userId, 'kecamatan': cleaned},
    );
    return _updatedUser(userId);
  }

  Future<UserModel> updateRole({
    required int userId,
    required String newRole,
  }) async {
    final role = newRole.toUpperCase();

    if (await hasNetworkConnection()) {
      try {
        final response = await _api.putJson(
          '/admin/users/$userId/role',
          body: {'newRole': role},
        );
        final data = _dataMap(response);
        await _db.upsertUserFromJson(data, force: true);
        return _updatedUser(userId);
      } on ApiException catch (error) {
        if (error.statusCode != null) rethrow;
      }
    }

    await _db.updateUserFields(userId, {'role': role, 'dirty': 1});
    await _db.enqueue(
      entity: 'admin_role',
      action: 'update',
      serverId: userId,
      payload: {'userId': userId, 'newRole': role},
    );
    return _updatedUser(userId);
  }

  Future<UserModel> _updatedUser(int userId) async {
    final user = await _db.userById(userId);
    if (user == null) {
      throw ApiException(
        message: 'Data pengguna tidak ditemukan.',
        statusCode: 404,
      );
    }
    return user;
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
}
