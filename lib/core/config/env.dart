import 'dart:io';

/// Runtime environment configuration supplied via `--dart-define`.
class Env {
  Env._();

  static const String _definedApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  /// Resolves the backend base URL for local development across platforms.
  static String get apiBaseUrl {
    if (_definedApiBaseUrl.isNotEmpty) {
      return _definedApiBaseUrl;
    }
    if (Platform.isAndroid) {
      return 'http://10.0.2.2:9000/api';
    }
    return 'http://127.0.0.1:9000/api';
  }
}
