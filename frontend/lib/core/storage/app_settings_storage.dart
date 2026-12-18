import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_branding.dart';

/// Penyimpanan preferensi aplikasi lokal (biaya admin, profil dinas, ukuran kertas).
class AppSettingsStorage extends ChangeNotifier {
  static const String _biayaAdminKey = 'app_settings_biaya_admin';
  static const String _tampilkanBiayaAdminKey =
      'app_settings_tampilkan_biaya_admin';
  static const String _namaDinasKey = 'app_settings_nama_dinas';
  static const String _nomorWaAduanKey = 'app_settings_nomor_wa_aduan';
  static const String _ukuranKertasKey = 'app_settings_ukuran_kertas';

  static const List<String> supportedPaperSizes = <String>[
    '58mm',
    '80mm',
    'A4',
  ];

  SharedPreferences? _prefs;
  int _biayaAdmin = AppBranding.defaultBiayaAdmin;
  bool _tampilkanBiayaAdmin = true;
  String _namaDinas = AppBranding.defaultDinasName;
  String _nomorWaAduan = AppBranding.defaultWaAduan;
  String _ukuranKertas = '80mm';

  int get biayaAdmin => _biayaAdmin;
  bool get tampilkanBiayaAdmin => _tampilkanBiayaAdmin;
  int get biayaAdminAktif => _tampilkanBiayaAdmin ? _biayaAdmin : 0;
  String get namaDinas => _namaDinas;
  String get nomorWaAduan => _nomorWaAduan;
  String get ukuranKertas => _ukuranKertas;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();

    final storedBiaya = _prefs?.getInt(_biayaAdminKey);
    _biayaAdmin = (storedBiaya != null && storedBiaya >= 0)
        ? storedBiaya
        : AppBranding.defaultBiayaAdmin;

    _tampilkanBiayaAdmin = _prefs?.getBool(_tampilkanBiayaAdminKey) ?? true;

    final storedDinas = _prefs?.getString(_namaDinasKey)?.trim();
    if (storedDinas == null ||
        storedDinas.isEmpty ||
        storedDinas.toLowerCase() == 'dinas pariwisata dan kebudayaan') {
      _namaDinas = AppBranding.defaultDinasName;
      if (storedDinas != null &&
          storedDinas.toLowerCase() == 'dinas pariwisata dan kebudayaan') {
        await _prefs?.setString(_namaDinasKey, AppBranding.defaultDinasName);
      }
    } else {
      _namaDinas = storedDinas;
    }

    final storedWa = _prefs?.getString(_nomorWaAduanKey)?.trim();
    _nomorWaAduan = (storedWa != null && storedWa.isNotEmpty)
        ? storedWa
        : AppBranding.defaultWaAduan;

    _ukuranKertas = _normalizeUkuranKertas(_prefs?.getString(_ukuranKertasKey));
    notifyListeners();
  }

  Future<void> setBiayaAdmin(int value) async {
    final sanitized = value < 0 ? 0 : value;
    _biayaAdmin = sanitized;
    await _prefs?.setInt(_biayaAdminKey, sanitized);
    notifyListeners();
  }

  Future<void> setTampilkanBiayaAdmin(bool value) async {
    _tampilkanBiayaAdmin = value;
    await _prefs?.setBool(_tampilkanBiayaAdminKey, value);
    notifyListeners();
  }

  Future<void> setNamaDinas(String value) async {
    final trimmed = value.trim();
    final sanitized = trimmed.isEmpty ? AppBranding.defaultDinasName : trimmed;
    _namaDinas = sanitized;
    await _prefs?.setString(_namaDinasKey, sanitized);
    notifyListeners();
  }

  Future<void> setNomorWaAduan(String value) async {
    final trimmed = value.trim();
    final sanitized = trimmed.isEmpty ? AppBranding.defaultWaAduan : trimmed;
    _nomorWaAduan = sanitized;
    await _prefs?.setString(_nomorWaAduanKey, sanitized);
    notifyListeners();
  }

  Future<void> setUkuranKertas(String value) async {
    final normalized = _normalizeUkuranKertas(value);
    _ukuranKertas = normalized;
    await _prefs?.setString(_ukuranKertasKey, normalized);
    notifyListeners();
  }

  Future<void> resetDefaults() async {
    _biayaAdmin = AppBranding.defaultBiayaAdmin;
    _tampilkanBiayaAdmin = true;
    _namaDinas = AppBranding.defaultDinasName;
    _nomorWaAduan = AppBranding.defaultWaAduan;
    _ukuranKertas = '80mm';

    await _prefs?.remove(_biayaAdminKey);
    await _prefs?.remove(_tampilkanBiayaAdminKey);
    await _prefs?.remove(_namaDinasKey);
    await _prefs?.remove(_nomorWaAduanKey);
    await _prefs?.remove(_ukuranKertasKey);
    notifyListeners();
  }

  static String _normalizeUkuranKertas(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return '80mm';
    switch (trimmed.toUpperCase()) {
      case '58MM':
        return '58mm';
      case '80MM':
        return '80mm';
      case 'A4':
        return 'A4';
      default:
        return '80mm';
    }
  }
}
