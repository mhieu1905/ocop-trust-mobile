import 'package:dio/dio.dart';

/// Typed API exception extracted from the backend error envelope.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.errorCode,
  });

  final String message;
  final int? statusCode;
  final String? errorCode;

  factory ApiException.fromDioException(DioException error) {
    final response = error.response;
    final data = response?.data;

    if (data is Map<String, dynamic>) {
      final rawMessage = data['message'];
      final message = rawMessage is List
          ? rawMessage.join(', ')
          : (rawMessage?.toString() ?? _fallbackMessage(error));
      return ApiException(
        message: message,
        statusCode: response?.statusCode,
        errorCode: (data['errorCode'] ?? data['error'])?.toString(),
      );
    }

    return ApiException(
      message: _fallbackMessage(error),
      statusCode: response?.statusCode,
    );
  }

  static String _fallbackMessage(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'Kết nối tới máy chủ quá thời gian chờ. Vui lòng thử lại.';
      case DioExceptionType.connectionError:
        return 'Không thể kết nối tới máy chủ OCOP-Trust. Kiểm tra lại mạng.';
      default:
        return 'Đã xảy ra lỗi không mong muốn. Vui lòng thử lại sau.';
    }
  }

  @override
  String toString() => 'ApiException($statusCode, $errorCode): $message';
}
