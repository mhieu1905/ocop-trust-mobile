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

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (!uri.hasScheme &&
        segments.isNotEmpty &&
        segments.first == 'traceability') {
      final destination = _traceabilityPath(segments);
      return destination == uri.path ? null : destination;
    }
    return null;
  }

  static String _traceabilityPath(List<String> segments) {
    if (segments.length == 3 && _sha256Pattern.hasMatch(segments.last)) {
      final hash = segments.last.toLowerCase();
      if (segments[1].toLowerCase() == 'verify') return '/traceability/$hash';
      if (segments[1].toLowerCase() == 'batch') {
        return '/traceability/batch/$hash';
      }
    }
    if (segments.length == 2 && _sha256Pattern.hasMatch(segments.last)) {
      return '/traceability/${segments.last.toLowerCase()}';
    }
    return '/scan';
  }

  static String _normalizeSegments(
    List<String> segments,
    Map<String, String> queryParameters,
  ) {
    if (segments.isEmpty) {
      return '/';
    }

    final first = segments[0].toLowerCase();

    if (first == 'traceability') {
      return _traceabilityPath(segments);
    }

    final path = '/${segments.join('/')}';
    if (queryParameters.isEmpty) {
      return path;
    }
    return Uri(path: path, queryParameters: queryParameters).toString();
  }
}
