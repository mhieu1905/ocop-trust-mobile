import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_envelope.dart';
import 'catalog_models.dart';

/// Public catalog API service for categories, products, and product reviews.
class CatalogApi {
  CatalogApi(this._apiClient);

  final ApiClient _apiClient;

  Future<List<CategoryModel>> getCategories() async {
    final response = await _apiClient.get<List<CategoryModel>>(
      '/categories',
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(CategoryModel.fromJson)
              .toList();
        }
        return const <CategoryModel>[];
      },
    );
    return response.data;
  }

  Future<PaginatedProducts> getProducts(CatalogProductQuery query) async {
    final response = await _apiClient.get<List<ProductModel>>(
      '/products',
      queryParameters: query.toQueryParameters(),
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(ProductModel.fromJson)
              .toList();
        }
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(ProductModel.fromJson)
              .toList();
        }
        return const <ProductModel>[];
      },
    );

    final pagination = response.pagination ??
        ApiPagination(
          total: response.data.length,
          currentPage: query.page,
          totalPage: 1,
          perPage: query.limit,
        );

    return PaginatedProducts(
      items: response.data,
      pagination: pagination,
    );
  }

  Future<ProductModel> getProductDetail(String productId) async {
    final response = await _apiClient.get<ProductModel>(
      '/products/$productId',
      parser: (raw) => ProductModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<ProductReviewSummary> getProductReviews(
    String productId, {
    int page = 1,
    int limit = 10,
    int? rating,
    bool? hasImages,
  }) async {
    final response = await _apiClient.get<ProductReviewSummary>(
      '/products/$productId/reviews',
      queryParameters: <String, dynamic>{
        'page': page,
        'limit': limit,
        if (rating != null) 'rating': rating,
        if (hasImages == true) 'hasImages': true,
      },
      parser: (raw) => ProductReviewSummary.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<ProductRecommendationListModel> getPersonalizedRecommendations({
    int limit = 8,
  }) async {
    final response = await _apiClient.get<ProductRecommendationListModel>(
      '/recommendations/for-you',
      queryParameters: <String, dynamic>{'limit': limit},
      parser: (raw) => ProductRecommendationListModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<ProductRecommendationListModel> getSimilarProducts(
    String productId, {
    int limit = 6,
  }) async {
    final response = await _apiClient.get<ProductRecommendationListModel>(
      '/recommendations/products/$productId/similar',
      queryParameters: <String, dynamic>{'limit': limit},
      parser: (raw) => ProductRecommendationListModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<ProductRecommendationListModel> getBoughtTogetherProducts(
    String productId, {
    int limit = 6,
  }) async {
    final response = await _apiClient.get<ProductRecommendationListModel>(
      '/recommendations/products/$productId/bought-together',
      queryParameters: <String, dynamic>{'limit': limit},
      parser: (raw) => ProductRecommendationListModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }
}

final catalogApiProvider = Provider<CatalogApi>((ref) {
  return CatalogApi(ref.watch(apiClientProvider));
});
