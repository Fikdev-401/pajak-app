import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/connectivity_status.dart';
import '../local/app_database.dart';
import '../models/user_model.dart';

class AuthResult {
  const AuthResult({required this.token, required this.user});

  final String token;
  final UserModel user;
}

class ForgotPasswordResult {
  const ForgotPasswordResult({
    required this.message,
    this.resetToken,
    this.emailSent = false,
  });

  final String message;
  final String? resetToken;
  final bool emailSent;
}

/// Autentikasi tetap online-only, tetapi sesi & profil di-cache ke SQLite
/// agar aplikasi bisa dibuka dan dipakai saat offline.
class AuthRepository {
  AuthRepository(this._api, this._db);

  final ApiClient _api;
  final AppDatabase _db;

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final response = await _api.postJson(
      '/auth/login',
      body: {'email': email.trim().toLowerCase(), 'password': password},
    );
    return await _consumeAuthResponse(response);
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _api.postJson(
      '/auth/register',
      body: {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );
    return await _consumeAuthResponse(response);
  }

  Future<AuthResult> loginWithGoogle(String idToken) async {
    final response = await _api.postJson(
      '/auth/google',
      body: {'token': idToken},
    );
    return await _consumeAuthResponse(response);
  }

  Future<String> verifyEmail(String token) async {
    if (token.trim().isEmpty) {
      throw ApiException(message: 'Token verifikasi wajib diisi.');
    }
    final response = await _api.postJson(
      '/auth/verify-email',
      body: {'token': token.trim()},
    );
    return response['message']?.toString() ??
        'Email berhasil diverifikasi. Silakan login.';
  }

  Future<ForgotPasswordResult> forgotPassword(String email) async {
    final response = await _api.postJson(
      '/auth/forgot-password',
      body: {'email': email.trim().toLowerCase()},
    );
    return ForgotPasswordResult(
      message:
          response['message']?.toString() ??
          'Jika email terdaftar, instruksi reset password telah dikirim.',
      resetToken: response['resetToken']?.toString(),
      emailSent: response['emailSent'] == true,
    );
  }

  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    final response = await _api.postJson(
      '/auth/reset-password',
      body: {'token': token.trim(), 'newPassword': newPassword},
    );
    return response['message']?.toString() ??
        'Password berhasil direset. Silakan login.';
  }

  Future<void> logout() async {
    if (await hasNetworkConnection()) {
      try {
        await _api.postJson('/auth/logout');
      } on ApiException {
        // Token tetap dihapus lokal walaupun server tidak bisa dihubungi.
      }
    }

    _db.currentUserId = null;
    // Cegah data pengguna sebelumnya terlihat oleh pengguna berikutnya.
    // Outbox tetap disimpan agar perubahan offline bisa dikirim saat login lagi.
    await _db.clearLocalCache(keepOutbox: true);
  }

  Future<AuthResult> _consumeAuthResponse(Map<String, dynamic> response) async {
    final token = response['token']?.toString() ?? '';
    if (token.isEmpty) {
      throw ApiException(
        message: 'Server tidak mengirim token autentikasi.',
        statusCode: 500,
      );
    }

    final data = response['data'];
    if (data is! Map) {
      throw ApiException(
        message: 'Server tidak mengirim data pengguna.',
        statusCode: 500,
      );
    }

    final userJson = Map<String, dynamic>.from(data);
    final user = UserModel.fromJson(userJson);
    _db.currentUserId = user.id;
    await _db.upsertUserFromJson(userJson, force: true);
    return AuthResult(token: token, user: user);
  }
}
