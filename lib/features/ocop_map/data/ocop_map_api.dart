import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../catalog/data/catalog_api.dart';
import '../../catalog/data/catalog_models.dart';
import 'ocop_map_models.dart';

/// Public OCOP Map API wired to `GET /ocop-map/summary`.
class OcopMapApi {
  OcopMapApi(this._apiClient);

  final ApiClient _apiClient;

  Future<OcopMapSummaryModel> getSummary({int? ocopStar}) async {
    final response = await _apiClient.get<OcopMapSummaryModel>(
      '/ocop-map/summary',
      queryParameters: <String, dynamic>{
        if (ocopStar != null) 'ocopStar': ocopStar,
      },
      parser: (raw) => OcopMapSummaryModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }
}

final ocopMapApiProvider = Provider<OcopMapApi>((ref) {
  return OcopMapApi(ref.watch(apiClientProvider));
});

/// Fetches 34-province OCOP summary filtered optionally by [ocopStar].
final ocopMapSummaryProvider =
    FutureProvider.family<OcopMapSummaryModel, int?>((ref, ocopStar) async {
  return ref.watch(ocopMapApiProvider).getSummary(ocopStar: ocopStar);
});

/// Query key for fetching preview products of a tapped province.
class ProvincePreviewKey {
  const ProvincePreviewKey({required this.provinceCode, this.ocopStar});

  final String provinceCode;
  final int? ocopStar;

  @override
  bool operator ==(Object other) =>
      other is ProvincePreviewKey &&
      other.provinceCode == provinceCode &&
      other.ocopStar == ocopStar;

  @override
  int get hashCode => Object.hash(provinceCode, ocopStar);
}

final provincePreviewProductsProvider =
    FutureProvider.family<List<ProductModel>, ProvincePreviewKey>(
  (ref, key) async {
    final result = await ref.watch(catalogApiProvider).getProducts(
          CatalogProductQuery(
            page: 1,
            limit: 6,
            provinceCode: key.provinceCode,
            ocopStar: key.ocopStar,
            sortBy: CatalogSortBy.ratingDesc,
          ),
        );
    return result.items;
  },
);
