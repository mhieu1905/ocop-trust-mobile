import 'dart:async';
import 'package:dio/dio.dart';
import '../storage/token_storage.dart';

/// Attaches `Authorization: Bearer <accessToken>` to outgoing requests and
/// performs single-flight Refresh Token Rotation on HTTP 401 responses.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required Dio dio,
    required Dio refreshDio,
    required TokenStorage tokenStorage,
    required void Function() onSessionExpired,
  })  : _dio = dio,
        _refreshDio = refreshDio,
        _tokenStorage = tokenStorage,
        _onSessionExpired = onSessionExpired;

  static const String _retriedFlag = '_authRetried';
  static const List<String> _publicAuthPaths = <String>[
    '/auth/login',
    '/auth/register',
    '/auth/verify-email',
    '/auth/resend-verification-otp',
    '/auth/refresh',
    '/auth/forgot-password',
    '/auth/reset-password',
  ];

  final Dio _dio;
  final Dio _refreshDio;
  final TokenStorage _tokenStorage;
  final void Function() _onSessionExpired;

  Completer<String?>? _refreshCompleter;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isPublicAuthPath(options.path)) {
      final accessToken = await _tokenStorage.getAccessToken();
      if (accessToken != null && accessToken.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $accessToken';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final requestOptions = err.requestOptions;
    final alreadyRetried = requestOptions.extra[_retriedFlag] == true;

    if (statusCode != 401 ||
        alreadyRetried ||
        _isPublicAuthPath(requestOptions.path)) {
      handler.next(err);
      return;
    }

    final newAccessToken = await _refreshAccessTokenSingleFlight();
    if (newAccessToken == null) {
      handler.next(err);
      return;
    }

    try {
      requestOptions.extra[_retriedFlag] = true;
      requestOptions.headers['Authorization'] = 'Bearer $newAccessToken';
      final response = await _dio.fetch<Object?>(requestOptions);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  bool _isPublicAuthPath(String path) {
    return _publicAuthPaths.any((publicPath) => path.endsWith(publicPath));
  }

  Future<String?> _refreshAccessTokenSingleFlight() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    final completer = Completer<String?>();
    _refreshCompleter = completer;

    try {
      final storedRefreshToken = await _tokenStorage.getRefreshToken();
      if (storedRefreshToken == null || storedRefreshToken.isEmpty) {
        await _handleExpiredSession();
        completer.complete(null);
        return null;
      }

      final response = await _refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: <String, dynamic>{'refreshToken': storedRefreshToken},
      );

      final payload = response.data?['data'];
      if (payload is! Map<String, dynamic>) {
        await _handleExpiredSession();
        completer.complete(null);
        return null;
      }

      final newAccessToken = payload['accessToken']?.toString();
      final newRefreshToken = payload['refreshToken']?.toString();

      if (newAccessToken == null ||
          newAccessToken.isEmpty ||
          newRefreshToken == null ||
          newRefreshToken.isEmpty) {
        await _handleExpiredSession();
        completer.complete(null);
        return null;
      }

      await _tokenStorage.saveTokens(
        accessToken: newAccessToken,
        refreshToken: newRefreshToken,
      );
      completer.complete(newAccessToken);
      return newAccessToken;
    } catch (_) {
      await _handleExpiredSession();
      completer.complete(null);
      return null;
    } finally {
      _refreshCompleter = null;
    }
  }

  Future<void> _handleExpiredSession() async {
    await _tokenStorage.clearTokens();
    _onSessionExpired();
  }
}
