import 'package:dio/dio.dart';

/// Exception tunggal untuk semua kegagalan pemanggilan API.
class ApiException implements Exception {
  ApiException({
    required this.message,
    this.statusCode,
    this.needsVerification = false,
  });

  final String message;
  final int? statusCode;
  final bool needsVerification;

  factory ApiException.fromDio(DioException error) {
    final dynamic body = error.response?.data;

    String? message;
    bool needsVerification = false;

    if (body is Map) {
      final dynamic rawMessage = body['message'];
      if (rawMessage is String && rawMessage.trim().isNotEmpty) {
        message = rawMessage;
      }
      needsVerification = body['needsVerification'] == true;
    }

    if (message == null) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.transformTimeout:
          message = 'Koneksi ke server timeout. Silakan coba lagi.';
          break;
        case DioExceptionType.connectionError:
          message =
              'Tidak dapat terhubung ke server. Pastikan backend berjalan dan URL API benar.';
          break;
        case DioExceptionType.badCertificate:
          message = 'Sertifikat server tidak valid.';
          break;
        case DioExceptionType.cancel:
          message = 'Permintaan dibatalkan.';
          break;
        case DioExceptionType.badResponse:
          message =
              'Terjadi kesalahan pada server (${error.response?.statusCode}).';
          break;
        case DioExceptionType.unknown:
          message = 'Terjadi kesalahan tak terduga. Silakan coba lagi.';
          break;
      }
    }

    return ApiException(
      message: message,
      statusCode: error.response?.statusCode,
      needsVerification: needsVerification,
    );
  }

  @override
  String toString() => message;
}
