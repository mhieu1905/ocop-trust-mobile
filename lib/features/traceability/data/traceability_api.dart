import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import 'traceability_models.dart';

/// Parsed QR target indicating whether a hash belongs to a product or a batch.
class ParsedTraceabilityQrTarget {
  const ParsedTraceabilityQrTarget({
    required this.hash,
    required this.isBatch,
  });

  final String hash;
  final bool isBatch;

  String get routePath =>
      isBatch ? '/traceability/batch/$hash' : '/traceability/$hash';
}

/// Public traceability verification API wired to
/// `GET /traceability/verify/:hash` and `GET /traceability/batches/verify/:hash`.
class TraceabilityApi {
  TraceabilityApi(this._apiClient);

  static final RegExp sha256Pattern = RegExp(r'^[a-fA-F0-9]{64}$');

  final ApiClient _apiClient;

  /// Parses raw QR payload or manual SHA-256 input into a normalized target.
  static ParsedTraceabilityQrTarget? parseQrTarget(
    String rawValue, {
    bool defaultIsBatch = false,
  }) {
    final trimmed = rawValue.trim();
    if (sha256Pattern.hasMatch(trimmed)) {
      return ParsedTraceabilityQrTarget(
        hash: trimmed.toLowerCase(),
        isBatch: defaultIsBatch,
      );
    }

    final uri = Uri.tryParse(trimmed);
    if (uri != null) {
      final lowerPath = uri.path.toLowerCase();
      final isBatchUrl = lowerPath.contains('/batch/') ||
          lowerPath.contains('/batches/') ||
          uri.queryParameters['type']?.toLowerCase() == 'batch';

      final queryHash = uri.queryParameters['hash'];
      if (queryHash != null && sha256Pattern.hasMatch(queryHash.trim())) {
        return ParsedTraceabilityQrTarget(
          hash: queryHash.trim().toLowerCase(),
          isBatch: isBatchUrl || defaultIsBatch,
        );
      }
      if (uri.pathSegments.isNotEmpty) {
        final last = uri.pathSegments.last.trim();
        if (sha256Pattern.hasMatch(last)) {
          return ParsedTraceabilityQrTarget(
            hash: last.toLowerCase(),
            isBatch: isBatchUrl || defaultIsBatch,
          );
        }
      }
    }
    return null;
  }

  Future<TraceabilityVerificationResult> verifyByHash(String hash) async {
    final normalized = hash.trim().toLowerCase();
    final response = await _apiClient.get<TraceabilityVerificationResult>(
      '/traceability/verify/$normalized',
      parser: (raw) => TraceabilityVerificationResult.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<BatchVerificationResultModel> verifyBatchByHash(String hash) async {
    final normalized = hash.trim().toLowerCase();
    final response = await _apiClient.get<BatchVerificationResultModel>(
      '/traceability/batches/verify/$normalized',
      parser: (raw) => BatchVerificationResultModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }
}

final traceabilityApiProvider = Provider<TraceabilityApi>((ref) {
  return TraceabilityApi(ref.watch(apiClientProvider));
});

/// Fetches SHA-256 product verification details for a given traceability hash.
final traceabilityVerificationProvider =
    FutureProvider.family<TraceabilityVerificationResult, String>(
  (ref, hash) async {
    return ref.watch(traceabilityApiProvider).verifyByHash(hash);
  },
);

/// Fetches SHA-256 production batch verification details & supply-chain timeline.
final batchTraceabilityVerificationProvider =
    FutureProvider.family<BatchVerificationResultModel, String>(
  (ref, hash) async {
    return ref.watch(traceabilityApiProvider).verifyBatchByHash(hash);
  },
);
