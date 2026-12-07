import 'package:connectivity_plus/connectivity_plus.dart';

/// Cek koneksi secara cepat sebelum memanggil API.
///
/// Bila plugin gagal, dianggap online dan biarkan pemanggilan API yang
/// menentukan (timeout/connection error tetap ditangani [ApiException]).
Future<bool> hasNetworkConnection() async {
  try {
    final results = await Connectivity().checkConnectivity();
    return results.any((result) => result != ConnectivityResult.none);
  } catch (_) {
    return true;
  }
}
