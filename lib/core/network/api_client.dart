import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/env.dart';
import '../storage/token_storage.dart';
import 'api_envelope.dart';
import 'api_exception.dart';
import 'auth_interceptor.dart';

/// Broadcasts session expiration events so auth state resets cleanly.
final sessionExpiredCounterProvider = StateProvider<int>((ref) => 0);

/// Central HTTP client configured for the `ocop-trust` NestJS backend.
class ApiClient {
  ApiClient({required Dio dio}) : _dio = dio;

  final Dio _dio;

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
    required T Function(Object? rawData) parser,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        path,
        data: data,
        queryParameters: queryParameters,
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
