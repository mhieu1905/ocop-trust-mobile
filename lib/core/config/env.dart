/// Runtime environment configuration supplied via `--dart-define`.
class Env {
  Env._();

  static const String _definedApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  /// Production API base URL deployed at `api.ocop-trust.online`.
  static const String _defaultProductionApiBaseUrl =
      'https://api.ocop-trust.online/api';

  /// Resolves the backend base URL, defaulting to the live production server.
  static String get apiBaseUrl {
    if (_definedApiBaseUrl.isNotEmpty) {
      return _definedApiBaseUrl;
    }
    return _defaultProductionApiBaseUrl;
  }
}
