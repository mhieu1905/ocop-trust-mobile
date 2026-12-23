import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/shimmer_skeleton.dart';
import '../../../shared/widgets/load_more_footer.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../cart/data/cart_api.dart';
import '../../cart/presentation/cart_controller.dart';
import '../../catalog/data/catalog_models.dart';
import '../../catalog/presentation/widgets/product_card.dart';
import '../../chat/presentation/chat_navigation_helper.dart';
import '../data/shop_api.dart';

/// Public OCOP shop storefront screen wired to
/// `GET /shops/:id`, `GET /shops/:id/products`, and `POST/DELETE /me/following-shops/:id`.
class ShopStorefrontScreen extends ConsumerStatefulWidget {
  const ShopStorefrontScreen({super.key, required this.shopId});

  final String shopId;

  @override
  ConsumerState<ShopStorefrontScreen> createState() =>
      _ShopStorefrontScreenState();
}

class _ShopStorefrontScreenState extends ConsumerState<ShopStorefrontScreen> {
  final TextEditingController _searchController = TextEditingController();
  String? _searchKeyword;
  int? _selectedOcopStar;
  CatalogSortBy _sortBy = CatalogSortBy.newest;
  bool _isTogglingFollow = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  ShopProductsQueryKey get _productsKey => ShopProductsQueryKey(
        shopId: widget.shopId,
        search: _searchKeyword,
        ocopStar: _selectedOcopStar,
        sortBy: _sortBy,
      );

  Future<void> _handleToggleFollow() async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng đăng nhập để theo dõi gian hàng OCOP.'),
        ),
      );
      await context.push('/login');
      return;
    }

    await HapticFeedback.lightImpact();
    setState(() => _isTogglingFollow = true);
    try {
      final nowFollowing = await ref
          .read(followingShopIdsProvider.notifier)
          .toggle(widget.shopId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nowFollowing
                  ? 'Đã theo dõi gian hàng.'
                  : 'Đã bỏ theo dõi gian hàng.',
            ),
          ),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isTogglingFollow = false);
      }
    }
  }

  Future<void> _quickAddProduct(ProductModel product) async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isAuthenticated) {
      await context.push('/login');
      return;
    }
    final availableVariant =
        product.variants.where((v) => v.isInStock).toList();
    if (availableVariant.isEmpty) {
      await context.push('/products/${product.id}');
      return;
    }
    try {
      await ref.read(cartApiProvider).addItem(
            productVariantId: availableVariant.first.id,
            quantity: 1,
          );
      ref.invalidate(cartControllerProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã thêm "${product.name}" vào giỏ hàng.')),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopAsync = ref.watch(publicShopDetailProvider(widget.shopId));
    final productsAsync = ref.watch(shopProductsPagesProvider(_productsKey));
    final productsController =
        ref.read(shopProductsPagesProvider(_productsKey).notifier);
    final isFollowing = ref
            .watch(followingShopIdsProvider)
            .valueOrNull
            ?.contains(widget.shopId) ??
        false;

    return Scaffold(
      backgroundColor: AppColors.surfaceCanvas,
      body: shopAsync.when(
        loading: () => Scaffold(
          appBar: AppBar(title: const Text('Gian hàng OCOP')),
          body: const LoadingStateView(
            message: 'Đang tải thông tin gian hàng...',
          ),
        ),
        error: (error, _) => Scaffold(
          appBar: AppBar(title: const Text('Gian hàng OCOP')),
          body: ErrorStateView(
            message: error is ApiException
                ? error.message
                : 'Không thể tải thông tin gian hàng.',
            onRetry: () =>
                ref.invalidate(publicShopDetailProvider(widget.shopId)),
          ),
        ),
        data: (shop) {
          return RefreshIndicator(
            color: AppColors.brandPrimary,
            onRefresh: () async {
              ref.invalidate(publicShopDetailProvider(widget.shopId));
              ref.invalidate(shopProductsPagesProvider(_productsKey));
              await ref.read(publicShopDetailProvider(widget.shopId).future);
            },
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  expandedHeight: 200,
                  pinned: true,
                  backgroundColor: AppColors.brandPrimary,
                  foregroundColor: Colors.white,
                  title: Text(
                    shop.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (shop.coverUrl != null &&
                            shop.coverUrl!.trim().isNotEmpty)
                          CachedNetworkImage(
                            imageUrl: shop.coverUrl!,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) =>
                                const _ShopBannerGradient(),
                          )
                        else
                          const _ShopBannerGradient(),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.3),
                                AppColors.brandPrimaryDeep
                                    .withValues(alpha: 0.88),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: Column(
                      children: [
                        SurfaceCard(
                          borderRadius: 20,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      color: AppColors.brandPrimarySoft,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: AppColors.borderSubtle,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: shop.logoUrl != null &&
                                            shop.logoUrl!.trim().isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: shop.logoUrl!,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, __, ___) =>
                                                const Icon(
                                              Icons.storefront_rounded,
                                              color: AppColors.brandPrimary,
                                              size: 30,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.storefront_rounded,
                                            color: AppColors.brandPrimary,
                                            size: 30,
                                          ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const StatusPill(
                                          label: 'Chủ thể OCOP Chính hãng',
                                          backgroundColor:
                                              AppColors.brandPrimarySoft,
                                          foregroundColor:
                                              AppColors.brandPrimaryDark,
                                          icon: Icons.verified_rounded,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          shop.name,
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.25,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.location_on_outlined,
                                              size: 14,
                                              color: AppColors.textSecondary,
                                            ),
                                            const SizedBox(width: 3),
                                            Expanded(
                                              child: Text(
                                                shop.formattedLocation,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (shop.description != null &&
                                  shop.description!.trim().isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Text(
                                  shop.description!,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                child: Divider(height: 1),
                              ),
                              Row(
                                children: [
                                  _ShopMetricItem(
                                    value: '${shop.totalProducts}',
                                    label: 'Sản phẩm',
                                  ),
                                  _ShopMetricItem(
                                    value: shop.averageRating > 0
                                        ? '${shop.averageRating.toStringAsFixed(1)}★'
                                        : 'Mới',
                                    label: '${shop.totalReviews} đánh giá',
                                  ),
                                  _ShopMetricItem(
                                    value: '${shop.followerCount}',
                                    label: 'Người theo dõi',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  if (shop.createdAt != null)
                                    Expanded(
                                      child: Text(
                                        'Tham gia: ${AppFormatters.formatDate(shop.createdAt!)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    )
                                  else
                                    const Spacer(),
                                  SizedBox(
                                    height: 40,
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 40),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                      ),
                                      onPressed: () => openShopChat(
                                        context: context,
                                        ref: ref,
                                        shopId: shop.id,
                                        shopName: shop.name,
                                        shopLogoUrl: shop.logoUrl,
                                      ),
                                      icon: const Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Nhắn tin'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    height: 40,
                                    child: isFollowing
                                        ? OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              minimumSize: const Size(140, 40),
                                            ),
                                            onPressed: _isTogglingFollow
                                                ? null
                                                : _handleToggleFollow,
                                            icon: const Icon(
                                              Icons.check_rounded,
                                              size: 18,
                                            ),
                                            label: const Text('Đang theo dõi'),
                                          )
                                        : ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              minimumSize: const Size(140, 40),
                                            ),
                                            onPressed: _isTogglingFollow
                                                ? null
                                                : _handleToggleFollow,
                                            icon: const Icon(
                                              Icons.add_rounded,
                                              size: 18,
                                            ),
                                            label: const Text('Theo dõi shop'),
                                          ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Search & Filter controls
                        TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (val) => setState(
                            () => _searchKeyword =
                                val.trim().isEmpty ? null : val.trim(),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tìm nông sản trong gian hàng...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: (_searchKeyword != null &&
                                    _searchKeyword!.isNotEmpty)
                                ? IconButton(
                                    tooltip: 'Xóa từ khóa tìm kiếm',
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchKeyword = null);
                                    },
                                    icon: const Icon(Icons.close_rounded),
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    ChoiceChip(
                                      selected: _selectedOcopStar == null,
                                      label: const Text('Tất cả'),
                                      onSelected: (_) => setState(
                                        () => _selectedOcopStar = null,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    ...[5, 4, 3].map((star) {
                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(right: 6),
                                        child: ChoiceChip(
                                          selected: _selectedOcopStar == star,
                                          label: Text('OCOP $star★'),
                                          onSelected: (_) => setState(
                                            () => _selectedOcopStar =
                                                _selectedOcopStar == star
                                                    ? null
                                                    : star,
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            PopupMenuButton<CatalogSortBy>(
                              initialValue: _sortBy,
                              tooltip: 'Sắp xếp',
                              onSelected: (value) =>
                                  setState(() => _sortBy = value),
                              itemBuilder: (context) => CatalogSortBy.values
                                  .map(
                                    (mode) => PopupMenuItem<CatalogSortBy>(
                                      value: mode,
                                      child: Text(mode.label),
                                    ),
                                  )
                                  .toList(),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceCard,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.borderSubtle,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.sort_rounded,
                                      size: 17,
                                      color: AppColors.brandPrimary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _sortBy.label,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                productsAsync.when(
                  loading: () => const SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: ProductGridSkeleton(itemCount: 4),
                    ),
                  ),
                  error: (error, _) => SliverToBoxAdapter(
                    child: ErrorStateView(
                      message: error is ApiException
                          ? error.message
                          : 'Không thể tải danh sách sản phẩm gian hàng.',
                      onRetry: () => ref
                          .invalidate(shopProductsPagesProvider(_productsKey)),
                    ),
                  ),
                  data: (paginated) {
                    if (paginated.items.isEmpty) {
                      return const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: EmptyStateView(
                            icon: Icons.inventory_2_outlined,
                            title: 'Chưa tìm thấy sản phẩm phù hợp',
                            subtitle:
                                'Thử xóa bộ lọc hạng sao OCOP hoặc đổi từ khóa tìm kiếm.',
                          ),
                        ),
                      );
                    }

                    return SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          mainAxisExtent: ProductCard.extentOf(context),
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final product = paginated.items[index];
                            return ProductCard(
                              product: product,
                              onTap: () =>
                                  context.push('/products/${product.id}'),
                              onQuickAdd: () => _quickAddProduct(product),
                            );
                          },
                          childCount: paginated.items.length,
                        ),
                      ),
                    );
                  },
                ),
                if (productsAsync.asData?.value.hasNextPage == true)
                  SliverToBoxAdapter(
                    child: LoadMoreFooter(
                      isLoading: productsAsync.asData!.value.isLoadingMore,
                      hasError: productsAsync.asData!.value.loadMoreFailed,
                      onLoadMore: productsController.loadMore,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ShopBannerGradient extends StatelessWidget {
  const _ShopBannerGradient();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.brandPrimaryDeep, AppColors.brandPrimary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    );
  }
}

class _ShopMetricItem extends StatelessWidget {
  const _ShopMetricItem({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.brandPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
