import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/env.dart';
import '../storage/token_storage.dart';
import 'api_envelope.dart';
import 'api_exception.dart';
import 'auth_interceptor.dart';
import 'network_status_provider.dart';

/// Broadcasts session expiration events so auth state resets cleanly.
final sessionExpiredCounterProvider = StateProvider<int>((ref) => 0);

/// Raw binary download payload returned by document export endpoints.
class DownloadedBinaryFile {
  const DownloadedBinaryFile({
    required this.bytes,
    required this.filename,
    required this.contentType,
  });

  final Uint8List bytes;
  final String filename;
  final String contentType;
}

/// Central HTTP client configured for the `ocop-trust` NestJS backend.
class ApiClient {
  ApiClient({required Dio dio}) : _dio = dio;

  static final RegExp _contentDispositionFilenamePattern =
      RegExp(r'filename="?([^";\r\n]+)"?', caseSensitive: false);
  static final RegExp _unsafeFilenameChars = RegExp(r'[^a-zA-Z0-9._-]');

  final Dio _dio;

  /// Strips directory traversal sequences and restricts characters to an allow-list.
  static String sanitizeSafeFilename(
    String rawFilename, {
    String fallback = 'document.pdf',
  }) {
    final normalized = rawFilename.replaceAll('\\', '/').trim();
    final basename = normalized.split('/').last.trim();
    final cleaned = basename
        .replaceAll(_unsafeFilenameChars, '_')
        .replaceAll('..', '_');
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '_') {
      return fallback;
    }
    return cleaned;
  }

  Future<ApiEnvelope<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    required T Function(Object? rawData) parser,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: queryParameters,
      );
      return ApiEnvelope.fromJson(response.data ?? <String, dynamic>{}, parser);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  Future<ApiEnvelope<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    required T Function(Object? rawData) parser,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: headers != null ? Options(headers: headers) : null,
      );
      return ApiEnvelope.fromJson(response.data ?? <String, dynamic>{}, parser);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  Future<ApiEnvelope<T>> patch<T>(
    String path, {
    Object? data,
    required T Function(Object? rawData) parser,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        path,
        data: data,
      );
      return ApiEnvelope.fromJson(response.data ?? <String, dynamic>{}, parser);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  Future<ApiEnvelope<T>> put<T>(
    String path, {
    Object? data,
    required T Function(Object? rawData) parser,
  }) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        path,
        data: data,
      );
      return ApiEnvelope.fromJson(response.data ?? <String, dynamic>{}, parser);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  Future<ApiEnvelope<T>> delete<T>(
    String path, {
    Object? data,
    required T Function(Object? rawData) parser,
  }) async {
    try {
      final response = await _dio.delete<Map<String, dynamic>>(
        path,
        data: data,
      );
      return ApiEnvelope.fromJson(response.data ?? <String, dynamic>{}, parser);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  /// Downloads binary stream files (such as A4 PDF order invoices) safely.
  Future<DownloadedBinaryFile> downloadBinary(
    String path, {
    String fallbackFilename = 'invoice.pdf',
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        options: Options(
          responseType: ResponseType.bytes,
          headers: const <String, String>{
            'Accept': 'application/pdf, application/octet-stream',
          },
        ),
      );
      final rawBytes = response.data ?? const <int>[];
      final disposition =
          response.headers.value('content-disposition') ?? '';
      final match = _contentDispositionFilenamePattern.firstMatch(disposition);
      final extractedName = match?.group(1) ?? fallbackFilename;
      final safeName = sanitizeSafeFilename(
        extractedName,
        fallback: fallbackFilename,
      );
      final contentType =
          response.headers.value('content-type') ?? 'application/pdf';

      return DownloadedBinaryFile(
        bytes: Uint8List.fromList(rawBytes),
        filename: safeName,
        contentType: contentType,
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStorage = ref.watch(tokenStorageProvider);
  final baseOptions = BaseOptions(
    baseUrl: Env.apiBaseUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 20),
    headers: const <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    },
  );

  final dio = Dio(baseOptions);
  final refreshDio = Dio(baseOptions);

  dio.interceptors.add(
    InterceptorsWrapper(
      onResponse: (response, handler) {
        ref.read(networkStatusProvider.notifier).reportNetworkSuccess();
        handler.next(response);
      },
      onError: (error, handler) {
        if (error.type == DioExceptionType.connectionError ||
            error.type == DioExceptionType.connectionTimeout) {
          ref.read(networkStatusProvider.notifier).reportNetworkFailure();
        } else if (error.response != null) {
          ref.read(networkStatusProvider.notifier).reportNetworkSuccess();
        }
        handler.next(error);
      },
    ),
  );

  dio.interceptors.add(
    AuthInterceptor(
      dio: dio,
      refreshDio: refreshDio,
      tokenStorage: tokenStorage,
      onSessionExpired: () {
        ref.read(sessionExpiredCounterProvider.notifier).state++;
      },
    ),
  );

  return ApiClient(dio: dio);
});
