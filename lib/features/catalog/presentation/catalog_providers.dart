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
  bool _hasLoadMoreError = false;
  int _requestGeneration = 0;

  bool get isLoadingMore => _isLoadingMore;
  bool get hasLoadMoreError => _hasLoadMoreError;

  @override
  Future<PaginatedProducts> build() async {
    _requestGeneration++;
    ref.onDispose(() => _requestGeneration++);
    final filter = ref.watch(catalogFilterProvider);
    _isLoadingMore = false;
    _hasLoadMoreError = false;
    return ref.watch(catalogApiProvider).getProducts(filter.copyWith(page: 1));
  }

  Future<void> refresh() async {
    final generation = ++_requestGeneration;
    _isLoadingMore = false;
    _hasLoadMoreError = false;
    final filter = ref.read(catalogFilterProvider);
    state = const AsyncValue.loading();
    final result = await AsyncValue.guard(
      () => ref.read(catalogApiProvider).getProducts(filter.copyWith(page: 1)),
    );
    if (generation != _requestGeneration) {
      return;
    }
    if (filter == ref.read(catalogFilterProvider)) {
      state = result;
    }
  }

  Future<void> loadMore({bool retry = false}) async {
    final current = state.asData?.value;
    if (current == null ||
        state.isLoading ||
        _isLoadingMore ||
        (_hasLoadMoreError && !retry) ||
        !current.pagination.hasNextPage) {
      return;
    }

    final generation = _requestGeneration;
    final filter = ref.read(catalogFilterProvider);
    _isLoadingMore = true;
    _hasLoadMoreError = false;
    state = AsyncValue.data(current);
    try {
      final nextPage = current.pagination.currentPage + 1;
      final next = await ref
          .read(catalogApiProvider)
          .getProducts(filter.copyWith(page: nextPage));

      if (generation != _requestGeneration ||
          filter != ref.read(catalogFilterProvider)) {
        return;
      }
      _isLoadingMore = false;
      state = AsyncValue.data(
        PaginatedProducts(
          items: <ProductModel>[...current.items, ...next.items],
          pagination: next.pagination,
        ),
      );
    } catch (_) {
      if (generation == _requestGeneration &&
          filter == ref.read(catalogFilterProvider)) {
        _isLoadingMore = false;
        _hasLoadMoreError = true;
        state = AsyncValue.data(current);
      }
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
