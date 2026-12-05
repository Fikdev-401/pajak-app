import 'dart:io';

import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/user_model.dart';

/// Endpoint terproteksi di bawah /api/users.
class UserRepository {
  UserRepository(this._api);

  final ApiClient _api;

  Future<UserModel> getProfile() async {
    final json = await _api.getJson('/users/profile');
    return _parseUser(json);
  }

  Future<UserModel> updateProfile({
    required String name,
    String? phone,
    required bool notificationUpdates,
    required bool notificationOrders,
    String? avatarPath,
  }) async {
    final fields = <String, dynamic>{
      'name': name.trim(),
      'phone': phone?.trim() ?? '',
      'notificationUpdates': notificationUpdates.toString(),
      'notificationOrders': notificationOrders.toString(),
    };

    if (avatarPath != null && avatarPath.isNotEmpty) {
      fields['avatar'] = await MultipartFile.fromFile(
        avatarPath,
        filename: avatarPath.split(Platform.pathSeparator).last,
      );
    }

    final json = await _api.putMultipart(
      '/users/profile',
      data: FormData.fromMap(fields),
    );
    return _parseUser(json);
  }

  Future<UserModel> changeEmail({
    required String newEmail,
    required String currentPassword,
  }) async {
    final json = await _api.putJson(
      '/users/email',
      body: {
        'newEmail': newEmail.trim(),
        'currentPassword': currentPassword,
      },
    );
    return _parseUser(json);
  }

  Future<String> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final json = await _api.putJson(
      '/users/password',
      body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
    return json['message'] as String? ?? 'Kata sandi berhasil diubah.';
  }

  UserModel _parseUser(Map<String, dynamic> json) {
    final data = json['data'];
    if (data is! Map) {
      throw ApiException(
        message: 'Data profil tidak ditemukan pada respons server.',
        statusCode: 500,
      );
    }
    return UserModel.fromJson(Map<String, dynamic>.from(data));
  }
}
