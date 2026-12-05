import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';

/// Pembungkus tipis Dio: menambahkan Bearer token, menerjemahkan error,
/// dan memberi sinyal ketika sesi (token) sudah tidak berlaku.
class ApiClient {
  ApiClient(this._tokenStorage) : _dio = Dio(_baseOptions()) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _tokenStorage.token;
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final status = error.response?.statusCode;
          final path = error.requestOptions.path;
          final isAuthRequest = path.contains('/auth/login') ||
              path.contains('/auth/register') ||
              path.contains('/auth/google');

          if (status == 401 &&
              !isAuthRequest &&
              _tokenStorage.token != null) {
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio _dio;
  final TokenStorage _tokenStorage;

  /// Dipanggil sekali oleh [main] untuk mengarahkan ke AuthBloc.
  void Function()? onUnauthorized;

  static BaseOptions _baseOptions() => BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 30),
        headers: const {'Accept': 'application/json'},
      );

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? query,
  }) {
    return _send(() => _dio.get<dynamic>(path, queryParameters: query));
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? body,
  }) {
    return _send(() => _dio.post<dynamic>(path, data: body));
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    Object? body,
  }) {
    return _send(() => _dio.put<dynamic>(path, data: body));
  }

  Future<Map<String, dynamic>> putMultipart(
    String path, {
    required FormData data,
  }) {
    return _send(() => _dio.put<dynamic>(path, data: data));
  }

  Future<Map<String, dynamic>> _send(
    Future<Response<dynamic>> Function() request,
  ) async {
    try {
      final response = await request();
      final data = response.data;
      if (data is Map<String, dynamic>) return data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return <String, dynamic>{};
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
