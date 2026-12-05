import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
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

  /// Hanya dikirim backend saat mode development tanpa konfigurasi SMTP.
  final String? resetToken;
  final bool emailSent;
}

/// Endpoint publik di bawah /api/auth.
class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final json = await _api.postJson(
      '/auth/login',
      body: {'email': email.trim(), 'password': password},
    );
    return _parseAuthResult(json);
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final json = await _api.postJson(
      '/auth/register',
      body: {'name': name.trim(), 'email': email.trim(), 'password': password},
    );
    return _parseAuthResult(json);
  }

  Future<String> verifyEmail(String token) async {
    final json = await _api.postJson(
      '/auth/verify-email',
      body: {'token': token.trim()},
    );
    return json['message'] as String? ?? 'Email berhasil diverifikasi.';
  }

  Future<AuthResult> loginWithGoogle(String idToken) async {
    final json = await _api.postJson('/auth/google', body: {'token': idToken});
    return _parseAuthResult(json);
  }

  Future<ForgotPasswordResult> forgotPassword(String email) async {
    final json = await _api.postJson(
      '/auth/forgot-password',
      body: {'email': email.trim()},
    );

    return ForgotPasswordResult(
      message: json['message'] as String? ??
          'Jika email terdaftar, instruksi reset password telah dikirim.',
      resetToken: json['resetToken'] as String?,
      emailSent: json['emailSent'] == true,
    );
  }

  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    final json = await _api.postJson(
      '/auth/reset-password',
      body: {'token': token.trim(), 'newPassword': newPassword},
    );
    return json['message'] as String? ?? 'Password berhasil direset.';
  }

  Future<void> logout() async {
    await _api.postJson('/auth/logout');
  }

  AuthResult _parseAuthResult(Map<String, dynamic> json) {
    final token = json['token'];
    if (token is! String || token.isEmpty) {
      throw ApiException(
        message: 'Respons server tidak menyertakan token.',
        statusCode: 500,
      );
    }

    final data = json['data'];
    if (data is! Map) {
      throw ApiException(
        message: 'Respons server tidak menyertakan data pengguna.',
        statusCode: 500,
      );
    }

    return AuthResult(
      token: token,
      user: UserModel.fromJson(Map<String, dynamic>.from(data)),
    );
  }
}

/// Helper agar repository lain tidak perlu import dio secara langsung.
typedef FormDataBuilder = FormData Function();
