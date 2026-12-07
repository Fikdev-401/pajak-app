import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Konfigurasi global aplikasi.
///
/// Nilai dibaca berurutan dari:
///   1. `--dart-define` (menang, berguna untuk CI/build tertentu)
///   2. file `.env` di root folder `frontend/`
///   3. default per platform (emulator Android / desktop)
///
/// Ubah base URL cukup di `.env`, lalu jalankan ulang aplikasi.
class AppConfig {
  AppConfig._();

  static const String _dartDefineBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );
  static const String _dartDefineGoogleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
  );

  static String _env(String key) {
    if (!dotenv.isInitialized) return '';
    return dotenv.maybeGet(key)?.trim() ?? '';
  }

  /// Client ID OAuth Google (tipe "Web application").
  /// Samakan dengan GOOGLE_CLIENT_ID di .env backend.
  static String get googleClientId {
    if (_dartDefineGoogleClientId.isNotEmpty) return _dartDefineGoogleClientId;
    return _env('GOOGLE_CLIENT_ID');
  }

  static String get apiBaseUrl {
    if (_dartDefineBaseUrl.isNotEmpty) return _dartDefineBaseUrl;

    // Nilai khusus platform menang atas API_BASE_URL umum.
    final platformValue = _env(_platformKey);
    if (platformValue.isNotEmpty) return platformValue;

    final fromEnv = _env('API_BASE_URL');
    if (fromEnv.isNotEmpty) return fromEnv;

    // Emulator Android mengakses localhost mesin host lewat 10.0.2.2.
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3001/api';
    }
    return 'http://localhost:3001/api';
  }

  /// Nama key `.env` yang spesifik untuk platform aktif.
  static String get _platformKey {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'API_BASE_URL_ANDROID';
      case TargetPlatform.iOS:
        return 'API_BASE_URL_IOS';
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
      case TargetPlatform.fuchsia:
        return 'API_BASE_URL_DESKTOP';
    }
  }
}
