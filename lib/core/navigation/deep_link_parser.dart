/// Normalizes incoming Android App Links, iOS Universal Links, and custom
/// `ocoptrust://` URIs into internal GoRouter locations.
class DeepLinkParser {
  DeepLinkParser._();

  static const Set<String> _supportedWebHosts = <String>{
    'www.ocop-trust.online',
    'ocop-trust.online',
  };

  static final RegExp _sha256Pattern = RegExp(r'^[a-fA-F0-9]{64}$');

  /// Converts an incoming [Uri] into an internal route path when a rewrite is
  /// needed, or returns `null` if GoRouter should handle the URI as-is.
  static String? resolveRedirectPath(Uri uri) {
    // Handle custom URI scheme: ocoptrust://products/123 -> /products/123
    if (uri.scheme.toLowerCase() == 'ocoptrust') {
      final segments = <String>[
        if (uri.host.isNotEmpty) uri.host,
        ...uri.pathSegments.where((s) => s.isNotEmpty),
      ];
      return _normalizeSegments(segments, uri.queryParameters);
    }

    // Handle HTTPS web URLs from OCOP-Trust domain.
    if ((uri.scheme.toLowerCase() == 'https' ||
            uri.scheme.toLowerCase() == 'http') &&
        _supportedWebHosts.contains(uri.host.toLowerCase())) {
      final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      return _normalizeSegments(segments, uri.queryParameters);
    }

    // Handle path-only redirects such as /traceability/verify/:hash
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length >= 3 &&
        segments[0] == 'traceability' &&
        segments[1] == 'verify' &&
        _sha256Pattern.hasMatch(segments[2])) {
      return '/traceability/${segments[2].toLowerCase()}';
    }

    return null;
  }

  static String _normalizeSegments(
    List<String> segments,
    Map<String, String> queryParameters,
  ) {
    if (segments.isEmpty) {
      return '/';
    }

    final first = segments[0].toLowerCase();

    // /traceability/verify/:hash -> /traceability/:hash
    if (first == 'traceability' &&
        segments.length >= 3 &&
        segments[1].toLowerCase() == 'verify' &&
        _sha256Pattern.hasMatch(segments[2])) {
      return '/traceability/${segments[2].toLowerCase()}';
    }

    // /traceability/batch/:hash -> /traceability/batch/:hash
    if (first == 'traceability' &&
        segments.length >= 3 &&
        segments[1].toLowerCase() == 'batch' &&
        _sha256Pattern.hasMatch(segments[2])) {
      return '/traceability/batch/${segments[2].toLowerCase()}';
    }

    // /traceability/:hash
    if (first == 'traceability' &&
        segments.length >= 2 &&
        _sha256Pattern.hasMatch(segments[1])) {
      return '/traceability/${segments[1].toLowerCase()}';
    }

    final path = '/${segments.join('/')}';
    if (queryParameters.isEmpty) {
      return path;
    }
    return Uri(path: path, queryParameters: queryParameters).toString();
  }
}
