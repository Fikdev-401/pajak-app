import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/user_model.dart';

/// Endpoint khusus ADMIN di bawah /api/admin.
class AdminRepository {
  AdminRepository(this._api);

  final ApiClient _api;

  /// Role yang diterima backend.
  static const List<String> roles = [
    'CUSTOMER',
    'ADMIN',
    'SUPER_ADMIN',
    'PIMPINAN',
    'OPD',
    'PEMUNGUT',
    'PEMILIK_PESTA',
  ];

  Future<List<UserModel>> getUsers() async {
    final json = await _api.getJson('/admin/users');
    final data = json['data'];
    if (data is! List) {
      throw ApiException(
        message: 'Daftar pengguna tidak ditemukan pada respons server.',
        statusCode: 500,
      );
    }
    return data
        .whereType<Map>()
        .map((item) => UserModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<UserModel> updateWilayah({
    required int userId,
    required List<String> kecamatan,
  }) async {
    final json = await _api.putJson(
      '/admin/users/$userId/wilayah',
      body: {'kecamatan': kecamatan},
    );
    final data = json['data'];
    if (data is! Map) {
      throw ApiException(
        message: 'Data pengguna tidak ditemukan pada respons server.',
        statusCode: 500,
      );
    }
    return UserModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<UserModel> updateRole({
    required int userId,
    required String newRole,
  }) async {
    final json = await _api.putJson(
      '/admin/users/$userId/role',
      body: {'newRole': newRole},
    );
    final data = json['data'];
    if (data is! Map) {
      throw ApiException(
        message: 'Data pengguna tidak ditemukan pada respons server.',
        statusCode: 500,
      );
    }
    return UserModel.fromJson(Map<String, dynamic>.from(data));
  }
}
