import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/user_model.dart';

/// Menyimpan token & data user terakhir agar sesi bisa dipulihkan saat app dibuka.
class TokenStorage {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'auth_user';

  SharedPreferences? _prefs;
  String? _token;
  UserModel? _cachedUser;

  String? get token => _token;
  UserModel? get cachedUser => _cachedUser;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _token = _prefs?.getString(_tokenKey);

    final rawUser = _prefs?.getString(_userKey);
    if (rawUser != null) {
      try {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map) {
          _cachedUser = UserModel.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {
        // Data cache rusak: abaikan, nanti diambil ulang dari API.
      }
    }
  }

  Future<void> saveSession({
    required String token,
    required UserModel user,
  }) async {
    _token = token;
    _cachedUser = user;
    await _prefs?.setString(_tokenKey, token);
    await _prefs?.setString(_userKey, jsonEncode(user.toJson()));
  }

  Future<void> saveUser(UserModel user) async {
    _cachedUser = user;
    await _prefs?.setString(_userKey, jsonEncode(user.toJson()));
  }

  Future<void> clear() async {
    _token = null;
    _cachedUser = null;
    await _prefs?.remove(_tokenKey);
    await _prefs?.remove(_userKey);
  }
}
