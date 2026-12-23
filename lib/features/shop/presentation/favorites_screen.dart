import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/ocop_star_badge.dart';
import '../../../shared/widgets/shimmer_skeleton.dart';
import '../../../shared/widgets/load_more_footer.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/shop_api.dart';

/// Combined Wishlist & Followed OCOP Shops screen (`/favorites`).
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  final int initialTabIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Yêu thích & Theo dõi')),
        body: EmptyStateView(
          icon: Icons.favorite_border_rounded,
          title: 'Đăng nhập để lưu danh sách yêu thích',
          subtitle:
              'Lưu lại các nông sản OCOP tâm đắc và theo dõi gian hàng bạn tin tưởng.',
          actionLabel: 'Đăng nhập',
          onAction: () => context.push('/login'),
        ),
      );
    }

    return DefaultTabController(
      length: 2,
      initialIndex: initialTabIndex.clamp(0, 1),
      child: Scaffold(
        backgroundColor: AppColors.surfaceCanvas,
        appBar: AppBar(
          title: const Text('Yêu thích & Theo dõi'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Sản phẩm yêu thích'),
              Tab(text: 'Gian hàng theo dõi'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _WishlistProductsTab(),
            _FollowedShopsTab(),
          ],
        ),
      ),
    );
  }
}

class _WishlistProductsTab extends ConsumerWidget {
  const _WishlistProductsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wishlistAsync = ref.watch(myWishlistPagesProvider('all'));

    return wishlistAsync.when(
      loading: () => const CardListSkeleton(itemCount: 4),
      error: (error, _) => ErrorStateView(
        message: error is ApiException
            ? error.message
            : 'Không thể tải danh sách sản phẩm yêu thích.',
        onRetry: () => ref.invalidate(myWishlistPagesProvider('all')),
      ),
      data: (paginated) {
        final items = paginated.items;
        if (items.isEmpty) {
          return EmptyStateView(
            icon: Icons.favorite_border_rounded,
            title: 'Chưa có nông sản yêu thích',
            subtitle:
                'Bấm biểu tượng trái tim trên sản phẩm OCOP để lưu nhanh vào danh sách này.',
            actionLabel: 'Khám phá nông sản',
            onAction: () => context.go('/catalog'),
          );
        }

        return RefreshIndicator(
          color: AppColors.brandPrimary,
          onRefresh: () async => ref.invalidate(myWishlistPagesProvider('all')),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            itemCount: items.length + (paginated.hasNextPage ? 1 : 0),
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (index == items.length) {
                return LoadMoreFooter(
                  isLoading: paginated.isLoadingMore,
                  hasError: paginated.loadMoreFailed,
                  onLoadMore: ref
                      .read(myWishlistPagesProvider('all').notifier)
                      .loadMore,
                );
              }
              final item = items[index];
              return SurfaceCard(
                padding: const EdgeInsets.all(12),
                onTap: () => context.push('/products/${item.productId}'),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 82,
                        height: 82,
                        child: item.displayImageUrl != null
                            ? CachedNetworkImage(
                                imageUrl: item.displayImageUrl!,
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) => Container(
                                  color: AppColors.brandPrimaryTint,
                                  child: const Icon(
                                    Icons.eco_rounded,
                                    color: AppColors.brandPrimary,
                                  ),
                                ),
                              )
                            : Container(
                                color: AppColors.brandPrimaryTint,
                                child: const Icon(
                                  Icons.eco_rounded,
                                  color: AppColors.brandPrimary,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          OcopStarBadge(stars: item.ocopStar),
                          const SizedBox(height: 5),
                          Text(
                            item.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.shopName?.isNotEmpty == true
                                ? '${item.shopName} • ${item.originProvince}'
                                : item.originProvince,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            AppFormatters.formatVnd(item.minPrice),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.brandPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Bỏ yêu thích',
                      onPressed: () async {
                        await HapticFeedback.lightImpact();
                        await ref
                            .read(wishlistIdsProvider.notifier)
                            .toggle(item.productId, currentlySaved: true);
                      },
                      icon: const Icon(
                        Icons.favorite_rounded,
                        color: AppColors.statusDanger,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _FollowedShopsTab extends ConsumerWidget {
  const _FollowedShopsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopsAsync = ref.watch(myFollowingShopsPagesProvider('all'));

    return shopsAsync.when(
      loading: () => const CardListSkeleton(itemCount: 4),
      error: (error, _) => ErrorStateView(
        message: error is ApiException
            ? error.message
            : 'Không thể tải danh sách gian hàng đang theo dõi.',
        onRetry: () => ref.invalidate(myFollowingShopsPagesProvider('all')),
      ),
      data: (paginated) {
        final shops = paginated.items;
        if (shops.isEmpty) {
          return EmptyStateView(
            icon: Icons.storefront_outlined,
            title: 'Chưa theo dõi gian hàng nào',
            subtitle:
                'Theo dõi các gian hàng OCOP để truy cập nhanh gian hàng và sản phẩm mới.',
            actionLabel: 'Khám phá ngay',
            onAction: () => context.go('/catalog'),
          );
        }

        return RefreshIndicator(
          color: AppColors.brandPrimary,
          onRefresh: () async =>
              ref.invalidate(myFollowingShopsPagesProvider('all')),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            itemCount: shops.length + (paginated.hasNextPage ? 1 : 0),
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (index == shops.length) {
                return LoadMoreFooter(
                  isLoading: paginated.isLoadingMore,
                  hasError: paginated.loadMoreFailed,
                  onLoadMore: ref
                      .read(myFollowingShopsPagesProvider('all').notifier)
                      .loadMore,
                );
              }
              final shop = shops[index];
              return SurfaceCard(
                padding: const EdgeInsets.all(14),
                onTap: () => context.push('/shops/${shop.shopId}'),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.brandPrimarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: shop.logoUrl != null &&
                              shop.logoUrl!.trim().isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: shop.logoUrl!,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => const Icon(
                                Icons.storefront_rounded,
                                color: AppColors.brandPrimary,
                              ),
                            )
                          : const Icon(
                              Icons.storefront_rounded,
                              color: AppColors.brandPrimary,
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            shop.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${shop.province} • ${shop.followerCount} người theo dõi',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () async {
                        await HapticFeedback.lightImpact();
                        await ref
                            .read(followingShopIdsProvider.notifier)
                            .toggle(shop.shopId, currentlySaved: true);
                      },
                      child: const Text('Bỏ theo dõi'),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
