import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/catalog_api.dart';
import '../data/catalog_models.dart';

/// Fetches the active OCOP category tree from `GET /categories`.
final categoriesProvider = FutureProvider<List<CategoryModel>>((ref) async {
  return ref.watch(catalogApiProvider).getCategories();
});

/// Fetches top-rated OCOP products for the Home screen showcase.
final featuredProductsProvider =
    FutureProvider<List<ProductModel>>((ref) async {
  final result = await ref.watch(catalogApiProvider).getProducts(
        const CatalogProductQuery(
          page: 1,
          limit: 8,
          sortBy: CatalogSortBy.ratingDesc,
        ),
      );
  return result.items;
});

/// Fetches newest OCOP products for the Home screen.
final newestProductsProvider = FutureProvider<List<ProductModel>>((ref) async {
  final result = await ref.watch(catalogApiProvider).getProducts(
        const CatalogProductQuery(
          page: 1,
          limit: 8,
          sortBy: CatalogSortBy.newest,
        ),
      );
  return result.items;
});

/// Holds active catalog filter criteria.
final catalogFilterProvider = StateProvider<CatalogProductQuery>(
  (ref) => const CatalogProductQuery(),
);

/// Requests focus when the catalog is opened from the Home search control.
final catalogSearchFocusProvider = StateProvider<bool>((ref) => false);

/// Manages paginated product listing with filter updates and load-more support.
class CatalogProductsController extends AsyncNotifier<PaginatedProducts> {
  bool _isLoadingMore = false;

  bool get isLoadingMore => _isLoadingMore;

  @override
  Future<PaginatedProducts> build() async {
    final filter = ref.watch(catalogFilterProvider);
    return ref.watch(catalogApiProvider).getProducts(filter.copyWith(page: 1));
  }

  Future<void> refresh() async {
    final filter = ref.read(catalogFilterProvider);
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
      () => ref.read(catalogApiProvider).getProducts(filter.copyWith(page: 1)),
    );
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || _isLoadingMore || !current.pagination.hasNextPage) {
      return;
    }

    _isLoadingMore = true;
    try {
      final filter = ref.read(catalogFilterProvider);
      final nextPage = current.pagination.currentPage + 1;
      final next = await ref
          .read(catalogApiProvider)
          .getProducts(filter.copyWith(page: nextPage));

      state = AsyncValue.data(
        PaginatedProducts(
          items: <ProductModel>[...current.items, ...next.items],
          pagination: next.pagination,
        ),
      );
    } finally {
      _isLoadingMore = false;
    }
  }
}

final catalogProductsProvider =
    AsyncNotifierProvider<CatalogProductsController, PaginatedProducts>(
  CatalogProductsController.new,
);

/// Fetches full details and variants for a product from `GET /products/:id`.
final productDetailProvider =
    FutureProvider.family<ProductModel, String>((ref, productId) async {
  return ref.watch(catalogApiProvider).getProductDetail(productId);
});

/// Key for querying filtered product reviews.
class ProductReviewQueryKey {
  const ProductReviewQueryKey({
    required this.productId,
    this.rating,
    this.hasImages = false,
  });

  final String productId;
  final int? rating;
  final bool hasImages;

  @override
  bool operator ==(Object other) {
    return other is ProductReviewQueryKey &&
        other.productId == productId &&
        other.rating == rating &&
        other.hasImages == hasImages;
  }

  @override
  int get hashCode => Object.hash(productId, rating, hasImages);
}

/// Fetches public product reviews and rating distribution from `GET /products/:id/reviews`.
final productReviewsProvider =
    FutureProvider.family<ProductReviewSummary, ProductReviewQueryKey>(
  (ref, key) async {
    return ref.watch(catalogApiProvider).getProductReviews(
          key.productId,
          rating: key.rating,
          hasImages: key.hasImages,
        );
  },
);

/// Fetches personalized pgvector / trending recommendations from `GET /recommendations/for-you`.
final forYouRecommendationsProvider =
    FutureProvider<ProductRecommendationListModel>((ref) async {
  // Re-evaluate automatically when auth state changes.
  ref.watch(authControllerProvider.select((s) => s.user?.id));
  return ref.watch(catalogApiProvider).getPersonalizedRecommendations(limit: 8);
});

/// Fetches semantically similar OCOP products from `GET /recommendations/products/:id/similar`.
final similarProductsProvider =
    FutureProvider.family<ProductRecommendationListModel, String>(
  (ref, productId) async {
    return ref
        .watch(catalogApiProvider)
        .getSimilarProducts(productId, limit: 6);
  },
);

/// Fetches co-purchased OCOP products from `GET /recommendations/products/:id/bought-together`.
final boughtTogetherProductsProvider =
    FutureProvider.family<ProductRecommendationListModel, String>(
  (ref, productId) async {
    return ref
        .watch(catalogApiProvider)
        .getBoughtTogetherProducts(productId, limit: 6);
  },
);
