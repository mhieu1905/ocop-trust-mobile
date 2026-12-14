import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_envelope.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/data/catalog_models.dart';
import 'shop_models.dart';

/// Public Shop Storefront, Wishlist, and Shop Follow API service.
class ShopApi {
  ShopApi(this._apiClient);

  final ApiClient _apiClient;

  Future<PublicShopDetailModel> getShopDetail(String shopId) async {
    final response = await _apiClient.get<PublicShopDetailModel>(
      '/shops/$shopId',
      parser: (raw) => PublicShopDetailModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<PaginatedProducts> getShopProducts(
    String shopId,
    CatalogProductQuery query,
  ) async {
    final response = await _apiClient.get<List<ProductModel>>(
      '/shops/$shopId/products',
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

  Future<List<WishlistItemModel>> getMyWishlist({
    int page = 1,
    int limit = 50,
  }) async {
    final response = await _apiClient.get<List<WishlistItemModel>>(
      '/me/wishlist',
      queryParameters: <String, dynamic>{'page': page, 'limit': limit},
      parser: (raw) {
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(WishlistItemModel.fromJson)
              .toList();
        }
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(WishlistItemModel.fromJson)
              .toList();
        }
        return const <WishlistItemModel>[];
      },
    );
    return response.data;
  }

  Future<Set<String>> checkWishlisted(List<String> productIds) async {
    if (productIds.isEmpty) {
      return const <String>{};
    }
    final response = await _apiClient.post<Set<String>>(
      '/me/wishlist/check',
      data: <String, dynamic>{'productIds': productIds},
      parser: (raw) {
        if (raw is Map<String, dynamic> && raw['wishlistedIds'] is List) {
          return (raw['wishlistedIds'] as List)
              .map((e) => e.toString())
              .toSet();
        }
        return const <String>{};
      },
    );
    return response.data;
  }

  Future<void> addToWishlist(String productId) async {
    await _apiClient.post<Object?>(
      '/me/wishlist/$productId',
      parser: (raw) => raw,
    );
  }

  Future<void> removeFromWishlist(String productId) async {
    await _apiClient.delete<Object?>(
      '/me/wishlist/$productId',
      parser: (raw) => raw,
    );
  }

  Future<List<FollowedShopModel>> getFollowingShops({
    int page = 1,
    int limit = 50,
  }) async {
    final response = await _apiClient.get<List<FollowedShopModel>>(
      '/me/following-shops',
      queryParameters: <String, dynamic>{'page': page, 'limit': limit},
      parser: (raw) {
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(FollowedShopModel.fromJson)
              .toList();
        }
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(FollowedShopModel.fromJson)
              .toList();
        }
        return const <FollowedShopModel>[];
      },
    );
    return response.data;
  }

  Future<Set<String>> checkFollowingShops(List<String> shopIds) async {
    if (shopIds.isEmpty) {
      return const <String>{};
    }
    final response = await _apiClient.post<Set<String>>(
      '/me/following-shops/check',
      data: <String, dynamic>{'shopIds': shopIds},
      parser: (raw) {
        if (raw is Map<String, dynamic> && raw['followingShopIds'] is List) {
          return (raw['followingShopIds'] as List)
              .map((e) => e.toString())
              .toSet();
        }
        return const <String>{};
      },
    );
    return response.data;
  }

  Future<void> followShop(String shopId) async {
    await _apiClient.post<Object?>(
      '/me/following-shops/$shopId',
      parser: (raw) => raw,
    );
  }

  Future<void> unfollowShop(String shopId) async {
    await _apiClient.delete<Object?>(
      '/me/following-shops/$shopId',
      parser: (raw) => raw,
    );
  }
}

final shopApiProvider = Provider<ShopApi>((ref) {
  return ShopApi(ref.watch(apiClientProvider));
});

/// Fetches public shop storefront details by `shopId`.
final publicShopDetailProvider =
    FutureProvider.family<PublicShopDetailModel, String>((ref, shopId) async {
  return ref.watch(shopApiProvider).getShopDetail(shopId);
});

/// Composite query key for `GET /shops/:id/products`.
class ShopProductsQueryKey {
  const ShopProductsQueryKey({
    required this.shopId,
    this.search,
    this.ocopStar,
    this.sortBy = CatalogSortBy.newest,
    this.page = 1,
  });

  final String shopId;
  final String? search;
  final int? ocopStar;
  final CatalogSortBy sortBy;
  final int page;

  @override
  bool operator ==(Object other) {
    return other is ShopProductsQueryKey &&
        other.shopId == shopId &&
        other.search == search &&
        other.ocopStar == ocopStar &&
        other.sortBy == sortBy &&
        other.page == page;
  }

  @override
  int get hashCode => Object.hash(shopId, search, ocopStar, sortBy, page);
}

final shopProductsProvider =
    FutureProvider.family<PaginatedProducts, ShopProductsQueryKey>(
  (ref, key) async {
    return ref.watch(shopApiProvider).getShopProducts(
          key.shopId,
          CatalogProductQuery(
            page: key.page,
            limit: 20,
            search: key.search,
            ocopStar: key.ocopStar,
            sortBy: key.sortBy,
          ),
        );
  },
);

/// Fetches the user's wishlisted products list.
final myWishlistListProvider =
    FutureProvider<List<WishlistItemModel>>((ref) async {
  final auth = ref.watch(authControllerProvider);
  if (!auth.isAuthenticated) {
    return const <WishlistItemModel>[];
  }
  return ref.watch(shopApiProvider).getMyWishlist();
});

/// Fetches the user's followed OCOP shops list.
final myFollowingShopsListProvider =
    FutureProvider<List<FollowedShopModel>>((ref) async {
  final auth = ref.watch(authControllerProvider);
  if (!auth.isAuthenticated) {
    return const <FollowedShopModel>[];
  }
  return ref.watch(shopApiProvider).getFollowingShops();
});

/// Optimistic controller tracking wishlisted product IDs for instant heart toggles.
class WishlistIdsController extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final auth = ref.watch(authControllerProvider);
    if (!auth.isAuthenticated) {
      return const <String>{};
    }
    final items = await ref.watch(shopApiProvider).getMyWishlist(limit: 100);
    return items.map((e) => e.productId).toSet();
  }

  Future<bool> toggle(String productId) async {
    final current = Set<String>.from(state.valueOrNull ?? const <String>{});
    final wasWishlisted = current.contains(productId);
    final updated = Set<String>.from(current);
    if (wasWishlisted) {
      updated.remove(productId);
    } else {
      updated.add(productId);
    }
    state = AsyncData(updated);

    try {
      if (wasWishlisted) {
        await ref.read(shopApiProvider).removeFromWishlist(productId);
      } else {
        await ref.read(shopApiProvider).addToWishlist(productId);
      }
      ref.invalidate(myWishlistListProvider);
      return !wasWishlisted;
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }
}

final wishlistIdsProvider =
    AsyncNotifierProvider<WishlistIdsController, Set<String>>(
  WishlistIdsController.new,
);

/// Optimistic controller tracking followed OCOP shop IDs.
class FollowingShopIdsController extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final auth = ref.watch(authControllerProvider);
    if (!auth.isAuthenticated) {
      return const <String>{};
    }
    final items =
        await ref.watch(shopApiProvider).getFollowingShops(limit: 100);
    return items.map((e) => e.shopId).toSet();
  }

  Future<bool> toggle(String shopId) async {
    final current = Set<String>.from(state.valueOrNull ?? const <String>{});
    final wasFollowing = current.contains(shopId);
    final updated = Set<String>.from(current);
    if (wasFollowing) {
      updated.remove(shopId);
    } else {
      updated.add(shopId);
    }
    state = AsyncData(updated);

    try {
      if (wasFollowing) {
        await ref.read(shopApiProvider).unfollowShop(shopId);
      } else {
        await ref.read(shopApiProvider).followShop(shopId);
      }
      ref.invalidate(myFollowingShopsListProvider);
      ref.invalidate(publicShopDetailProvider(shopId));
      return !wasFollowing;
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }
}

final followingShopIdsProvider =
    AsyncNotifierProvider<FollowingShopIdsController, Set<String>>(
  FollowingShopIdsController.new,
);
