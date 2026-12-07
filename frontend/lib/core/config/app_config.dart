import 'package:flutter/foundation.dart';

/// Konfigurasi global aplikasi.
///
/// Base URL bisa dioverride saat run/build:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3001/api
class AppConfig {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Client ID OAuth Google (tipe "Web application").
  /// Samakan dengan GOOGLE_CLIENT_ID di .env backend.
  static const String googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
  );

  static String get apiBaseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    // Emulator Android mengakses localhost mesin host lewat 10.0.2.2.
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3001/api';
    }
    return 'http://localhost:3001/api';
  }
}
