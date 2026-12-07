import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_exception.dart';

/// Mengambil ID token Google yang dikirim ke POST /api/auth/google.
class GoogleAuthService {
  Future<String> getIdToken() async {
    if (AppConfig.googleClientId.isEmpty) {
      throw ApiException(
        message:
            'GOOGLE_CLIENT_ID belum dikonfigurasi. Isi GOOGLE_CLIENT_ID di '
            'frontend/.env (atau jalankan dengan --dart-define=GOOGLE_CLIENT_ID=...).',
      );
    }

    try {
      final googleSignIn = GoogleSignIn(
        scopes: const ['email', 'profile'],
        serverClientId: AppConfig.googleClientId,
      );

      final account = await googleSignIn.signIn();
      if (account == null) {
        throw ApiException(message: 'Login Google dibatalkan.');
      }

      final auth = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw ApiException(
          message:
              'Google tidak mengembalikan ID token. Periksa '
              'serverClientId / SHA-1 aplikasi di Google Cloud Console.',
        );
      }
      return idToken;
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException(message: 'Gagal login dengan Google: $error');
    }
  }
}
