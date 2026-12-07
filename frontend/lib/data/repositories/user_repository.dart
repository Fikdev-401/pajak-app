import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/connectivity_status.dart';
import '../local/app_database.dart';
import '../models/user_model.dart';

/// Profil pengguna: API-first, dengan fallback baca/tulis ke SQLite.
///
/// Perubahan profil (termasuk avatar) yang dibuat saat offline masuk ke
/// outbox dan diunggah otomatis oleh [SyncService] ketika kembali online.
class UserRepository {
  UserRepository(this._api, this._db);

  final ApiClient _api;
  final AppDatabase _db;

  Future<UserModel> getProfile() async {
    if (await hasNetworkConnection()) {
      try {
        final response = await _api.getJson('/users/profile');
        final data = _dataMap(response);
        await _db.upsertUserFromJson(data, force: true);
        final id = AppDatabase.asInt(data['id']);
        if (id != null) _db.currentUserId = id;
        final user = await _db.userById(id);
        if (user != null) return user;
      } on ApiException catch (error) {
        // 401/403 harus diteruskan agar AuthBloc membersihkan sesi.
        if (error.statusCode != null) rethrow;
      }
    }

    final cached = await _db.currentUser();
    if (cached != null) return cached;

    throw ApiException(
      message:
          'Profil belum tersedia offline. Sambungkan internet sekali '
          'untuk mengunduh data profil.',
    );
  }

  Future<UserModel> updateProfile({
    required String name,
    String? phone,
    required bool notificationUpdates,
    required bool notificationOrders,
    String? avatarPath,
  }) async {
    final user = await _requireUser();

    _AvatarBytes? avatar;
    if (avatarPath != null && avatarPath.isNotEmpty) {
      avatar = await _readAvatar(avatarPath);
    }

    if (await hasNetworkConnection()) {
      try {
        final form = FormData.fromMap({
          'name': name.trim(),
          'phone': phone?.trim() ?? '',
          'notificationUpdates': notificationUpdates.toString(),
          'notificationOrders': notificationOrders.toString(),
          if (avatar != null)
            'avatar': MultipartFile.fromBytes(
              avatar.bytes,
              filename: avatar.fileName,
            ),
        });
        final response = await _api.putMultipart('/users/profile', data: form);
        final data = _dataMap(response);
        await _db.upsertUserFromJson(data, force: true);

        if (avatar != null) {
          final localPath = await _storeLocalAvatar(user.id, avatar);
          await _db.updateUserFields(user.id, {
            'avatar_url': localPath,
            'dirty': 0,
          });
        }
        return (await _db.userById(user.id)) ?? user;
      } on ApiException catch (error) {
        if (error.statusCode != null) rethrow;
      }
    }

    // Offline: simpan optimistis, lalu antrekan ke outbox.
    var avatarUrl = user.avatarUrl;
    if (avatar != null) {
      avatarUrl = await _storeLocalAvatar(user.id, avatar);
    }

    await _db.updateUserFields(user.id, {
      'name': name.trim(),
      'phone': phone?.trim() ?? '',
      'notification_updates': notificationUpdates ? 1 : 0,
      'notification_orders': notificationOrders ? 1 : 0,
      'avatar_url': avatarUrl,
      'dirty': 1,
    });

    await _db.enqueue(
      entity: 'profile',
      action: 'update',
      serverId: user.id,
      payload: {
        'name': name.trim(),
        'phone': phone?.trim() ?? '',
        'notificationUpdates': notificationUpdates,
        'notificationOrders': notificationOrders,
        'avatarPath': ?avatarUrl,
      },
    );

    return (await _db.userById(user.id)) ?? user;
  }

  Future<UserModel> changeEmail({
    required String newEmail,
    required String currentPassword,
  }) async {
    final user = await _requireUser();
    await _requireOnline('Perubahan email membutuhkan koneksi internet.');

    final response = await _api.putJson(
      '/users/email',
      body: {
        'newEmail': newEmail.trim().toLowerCase(),
        'currentPassword': currentPassword,
      },
    );
    final data = _dataMap(response);
    await _db.upsertUserFromJson(data, force: true);
    return (await _db.userById(user.id)) ?? user;
  }

  Future<String> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _requireUser();
    await _requireOnline('Perubahan kata sandi membutuhkan koneksi internet.');

    final response = await _api.putJson(
      '/users/password',
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
    return response['message']?.toString() ?? 'Kata sandi berhasil diubah.';
  }

  Future<UserModel> _requireUser() async {
    final id = _db.currentUserId;
    if (id == null) {
      throw ApiException(
        message: 'Sesi tidak ditemukan. Silakan masuk kembali.',
        statusCode: 401,
      );
    }
    final user = await _db.userById(id);
    if (user == null) {
      throw ApiException(
        message: 'Data pengguna tidak ditemukan. Silakan masuk kembali.',
        statusCode: 401,
      );
    }
    return user;
  }

  Future<void> _requireOnline(String message) async {
    if (!await hasNetworkConnection()) {
      throw ApiException(message: message, statusCode: 503);
    }
  }

  Map<String, dynamic> _dataMap(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is Map) return Map<String, dynamic>.from(data);
    throw ApiException(
      message: 'Respons server tidak menyertakan data.',
      statusCode: 500,
    );
  }

  Future<_AvatarBytes?> _readAvatar(String sourcePath) async {
    try {
      final file = File(sourcePath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      final extension = p.extension(sourcePath).toLowerCase();
      final fileName = 'avatar${extension.isEmpty ? '.jpg' : extension}';
      return _AvatarBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType: _mimeTypeFor(extension),
      );
    } catch (_) {
      return null;
    }
  }

  /// Menyimpan BLOB ke SQLite (untuk sync) dan file di dokumen aplikasi
  /// (untuk ditampilkan lewat [Image.file] saat offline).
  Future<String> _storeLocalAvatar(int userId, _AvatarBytes avatar) async {
    await _db.saveLocalFile(
      ownerType: 'user_avatar',
      ownerRef: '$userId',
      bytes: avatar.bytes,
      fileName: avatar.fileName,
      mimeType: avatar.mimeType,
    );

    try {
      final dir = await getApplicationDocumentsDirectory();
      final avatarDir = Directory(p.join(dir.path, 'avatars'));
      if (!await avatarDir.exists()) {
        await avatarDir.create(recursive: true);
      }
      final extension = p.extension(avatar.fileName);
      final destination = p.join(
        avatarDir.path,
        'avatar_${userId}_${DateTime.now().millisecondsSinceEpoch}'
        '${extension.isEmpty ? '.jpg' : extension}',
      );
      await File(destination).writeAsBytes(avatar.bytes, flush: true);
      return destination;
    } catch (_) {
      return '';
    }
  }

  String _mimeTypeFor(String extension) {
    switch (extension) {
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.gif':
        return 'image/gif';
      case '.heic':
        return 'image/heic';
      default:
        return 'image/jpeg';
    }
  }
}

class _AvatarBytes {
  const _AvatarBytes({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String fileName;
  final String mimeType;
}
