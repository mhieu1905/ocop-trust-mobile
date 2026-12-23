import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../shared/widgets/shimmer_skeleton.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../cart/data/cart_api.dart';
import '../../cart/presentation/cart_controller.dart';
import '../../catalog/data/catalog_models.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../../catalog/presentation/widgets/product_card.dart';
import '../../catalog/presentation/widgets/product_recommendation_shelf.dart';
import '../../notifications/data/notification_api.dart';

/// Organic Biophilic Consumer Home screen connected to `GET /categories`,
/// `GET /products`, `POST /cart/items`, and live notification/cart counts.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int? _selectedStarTab; // null = All, 5, 4, 3

  Future<void> _refreshAll() async {
    ref.invalidate(categoriesProvider);
    ref.invalidate(forYouRecommendationsProvider);
    ref.invalidate(featuredProductsProvider);
    ref.invalidate(newestProductsProvider);
    await Future.wait([
      ref.read(categoriesProvider.future),
      ref.read(forYouRecommendationsProvider.future),
      ref.read(featuredProductsProvider.future),
      ref.read(newestProductsProvider.future),
    ]);
  }

  void _openCatalogWithCategory(String categoryId) {
    ref.read(catalogFilterProvider.notifier).state = CatalogProductQuery(
      categoryId: categoryId,
    );
    context.go('/catalog');
  }

  Future<void> _quickAddToCart(ProductModel product) async {
    final authState = ref.read(authControllerProvider);
    if (!authState.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng đăng nhập để thêm sản phẩm vào giỏ hàng.'),
        ),
      );
      await context.push('/login');
      return;
    }

    final variant = product.variants.isNotEmpty ? product.variants.first : null;
    if (variant == null) {
      await context.push('/products/${product.id}');
      return;
    }

    try {
      await ref.read(cartApiProvider).addItem(
            productVariantId: variant.id,
            quantity: 1,
          );
      ref.invalidate(cartControllerProvider);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã thêm ${product.name} vào giỏ hàng.'),
          action: SnackBarAction(
            label: 'Xem giỏ',
            onPressed: () => context.go('/cart'),
          ),
        ),
      );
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
    final categoriesAsync = ref.watch(categoriesProvider);
    final forYouAsync = ref.watch(forYouRecommendationsProvider);
    final featuredAsync = ref.watch(featuredProductsProvider);
    final newestAsync = ref.watch(newestProductsProvider);
    final authState = ref.watch(authControllerProvider);
    final unreadCount =
        ref.watch(unreadNotificationCountProvider).valueOrNull ?? 0;

    return Scaffold(
      backgroundColor: AppColors.surfaceCanvas,
      body: RefreshIndicator(
        color: AppColors.brandPrimary,
        onRefresh: _refreshAll,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _EditorialHeader(
                userName: authState.user?.fullName,
                unreadCount: unreadCount,
                onTapAi: () => context.push('/assistant'),
                onTapNotifications: () => context.push('/notifications'),
                onTapSearch: () {
                  ref.read(catalogSearchFocusProvider.notifier).state = true;
                  context.go('/catalog');
                },
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _HeroBanner(
                    imageUrl: featuredAsync.valueOrNull
                        ?.map((product) => product.displayImageUrl)
                        .nonNulls
                        .firstOrNull,
                    onExploreCatalog: () => context.go('/catalog'),
                  ),
                  const SizedBox(height: 24),
                  AppSectionHeader(
                    title: 'Nông sản OCOP nổi bật',
                    actionLabel: 'Xem thêm',
                    onAction: () {
                      ref.read(catalogFilterProvider.notifier).state =
                          CatalogProductQuery(
                        ocopStar: _selectedStarTab,
                        sortBy: CatalogSortBy.ratingDesc,
                      );
                      context.go('/catalog');
                    },
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: kMinInteractiveDimension,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _MiniTabPill(
                          label: 'Tất cả',
                          selected: _selectedStarTab == null,
                          onTap: () => setState(() => _selectedStarTab = null),
                        ),
                        const SizedBox(width: 8),
                        _MiniTabPill(
                          label: '5★ Quốc gia',
                          selected: _selectedStarTab == 5,
                          onTap: () => setState(() => _selectedStarTab = 5),
                        ),
                        const SizedBox(width: 8),
                        _MiniTabPill(
                          label: '4★ Tỉnh',
                          selected: _selectedStarTab == 4,
                          onTap: () => setState(() => _selectedStarTab = 4),
                        ),
                        const SizedBox(width: 8),
                        _MiniTabPill(
                          label: '3★ Địa phương',
                          selected: _selectedStarTab == 3,
                          onTap: () => setState(() => _selectedStarTab = 3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  featuredAsync.when(
                    loading: () => const ProductGridSkeleton(itemCount: 2),
                    error: (error, _) => _InlineErrorCard(
                      message: _friendlyError(error),
                      onRetry: () => ref.invalidate(featuredProductsProvider),
                    ),
                    data: (products) {
                      final filtered = _selectedStarTab == null
                          ? products
                          : products
                              .where((p) => p.ocopStar == _selectedStarTab)
                              .toList();
                      if (filtered.isEmpty) {
                        return const _InlineEmptyText(
                          'Chưa có sản phẩm phù hợp hạng sao này.',
                        );
                      }
                      return _ProductGrid(
                        products: filtered.take(2).toList(),
                        onQuickAdd: _quickAddToCart,
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  AppSectionHeader(
                    title: 'Ngành hàng đặc sản',
                    actionLabel: 'Tất cả',
                    onAction: () {
                      ref.read(catalogFilterProvider.notifier).state =
                          const CatalogProductQuery();
                      context.go('/catalog');
                    },
                  ),
                  const SizedBox(height: 12),
                  categoriesAsync.when(
                    loading: () => const CategoryRowSkeleton(),
                    error: (error, _) => _InlineErrorCard(
                      message: _friendlyError(error),
                      onRetry: () => ref.invalidate(categoriesProvider),
                    ),
                    data: (categories) {
                      if (categories.isEmpty) {
                        return const _InlineEmptyText(
                          'Chưa có danh mục nông sản.',
                        );
                      }
                      return SizedBox(
                        height: 98,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: categories.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final category = categories[index];
                            return _CategoryTile(
                              index: index,
                              name: category.name,
                              onTap: () =>
                                  _openCatalogWithCategory(category.id),
                            );
                          },
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  ProductRecommendationShelf(
                    title: 'Gợi ý dành riêng cho bạn',
                    subtitle: 'Cá nhân hóa từ đặc sản bạn yêu thích',
                    asyncData: forYouAsync,
                    onQuickAdd: _quickAddToCart,
                    preOrderLabelColor: AppColors.brandGoldCtaText,
                  ),
                  const SizedBox(height: 24),
                  _OcopMapBannerCard(
                    onTap: () => context.push('/ocop-map'),
                  ),
                  const SizedBox(height: 24),
                  AppSectionHeader(
                    title: 'Mới lên sàn OCOP',
                    actionLabel: 'Xem thêm',
                    onAction: () {
                      ref.read(catalogFilterProvider.notifier).state =
                          const CatalogProductQuery(
                        sortBy: CatalogSortBy.newest,
                      );
                      context.go('/catalog');
                    },
                  ),
                  const SizedBox(height: 14),
                  newestAsync.when(
                    loading: () => const ProductGridSkeleton(itemCount: 4),
                    error: (error, _) => _InlineErrorCard(
                      message: _friendlyError(error),
                      onRetry: () => ref.invalidate(newestProductsProvider),
                    ),
                    data: (products) {
                      if (products.isEmpty) {
                        return const _InlineEmptyText(
                          'Chưa có sản phẩm mới nào.',
                        );
                      }
                      return _ProductGrid(
                        products: products,
                        onQuickAdd: _quickAddToCart,
                      );
                    },
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _friendlyError(Object error) {
    if (error is ApiException) {
      return error.message;
    }
    return 'Không thể kết nối máy chủ. Vui lòng thử lại.';
  }
}

class _EditorialHeader extends StatelessWidget {
  const _EditorialHeader({
    this.userName,
    required this.unreadCount,
    required this.onTapAi,
    required this.onTapNotifications,
    required this.onTapSearch,
  });

  final String? userName;
  final int unreadCount;
  final VoidCallback onTapAi;
  final VoidCallback onTapNotifications;
  final VoidCallback onTapSearch;

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) {
      return 'Chào buổi sáng';
    }
    if (hour < 14) {
      return 'Chào buổi trưa';
    }
    if (hour < 18) {
      return 'Chào buổi chiều';
    }
    return 'Chào buổi tối';
  }

  @override
  Widget build(BuildContext context) {
    final displayName = (userName != null && userName!.trim().isNotEmpty)
        ? userName!.trim()
        : null;

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 10,
        16,
        14,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFFE3F3EA),
            AppColors.surfaceCanvas,
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.brandPrimary,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.eco_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'OCOP-Trust',
                  style: TextStyle(
                    color: AppColors.brandPrimaryDeep,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              _HeaderIconButton(
                icon: Icons.auto_awesome_rounded,
                backgroundColor: AppColors.surfaceCard,
                iconColor: AppColors.brandGoldDark,
                onTap: onTapAi,
                tooltip: 'Trợ lý AI OCOP',
              ),
              const SizedBox(width: 8),
              _HeaderIconButton(
                icon: Icons.notifications_none_rounded,
                backgroundColor: AppColors.surfaceCard,
                iconColor: AppColors.textPrimary,
                badgeCount: unreadCount,
                onTap: onTapNotifications,
                tooltip: 'Thông báo',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              text: '${_timeGreeting()}, ',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
              children: [
                TextSpan(
                  text: displayName ?? 'bạn yêu nông sản Việt',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Material(
            color: AppColors.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.borderSubtle),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTapSearch,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Row(
                  children: [
                    Icon(
                      Icons.search_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tìm đặc sản OCOP',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
    required this.tooltip,
    this.badgeCount = 0,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback onTap;
  final String tooltip;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: backgroundColor,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: kMinInteractiveDimension,
                height: kMinInteractiveDimension,
                child: Icon(icon, color: iconColor, size: 20),
              ),
            ),
          ),
          if (badgeCount > 0)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                constraints: const BoxConstraints(minWidth: 18),
                decoration: BoxDecoration(
                  color: AppColors.statusDanger,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  badgeCount > 99 ? '99+' : '$badgeCount',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.imageUrl, required this.onExploreCatalog});

  final String? imageUrl;
  final VoidCallback onExploreCatalog;

  @override
  Widget build(BuildContext context) {
    final image = imageUrl;

    return Material(
      color: AppColors.brandPrimaryDeep,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onExploreCatalog,
        child: Stack(
          children: [
            if (image != null)
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, constraints) => Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: constraints.maxWidth * 0.48,
                      height: constraints.maxHeight,
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [Colors.transparent, Colors.white],
                          stops: [0, 0.44],
                        ).createShader(bounds),
                        child: CachedNetworkImage(
                          imageUrl: image,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            LayoutBuilder(
              builder: (context, constraints) => Padding(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.56,
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Đặc sản từ các gian hàng OCOP',
                        style: TextStyle(
                          fontSize: 21,
                          height: 1.22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'Khám phá nông sản',
                              style: TextStyle(
                                color: AppColors.brandGoldSoft,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_rounded,
                            color: AppColors.brandGoldSoft,
                            size: 16,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.index,
    required this.name,
    required this.onTap,
  });

  static const List<IconData> _icons = <IconData>[
    Icons.grass_rounded,
    Icons.emoji_food_beverage_rounded,
    Icons.eco_rounded,
    Icons.local_florist_rounded,
    Icons.spa_rounded,
  ];

  final int index;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: SizedBox(
        width: 76,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderSubtle),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadowSoft,
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(
                _icons[index % _icons.length],
                color: AppColors.brandPrimary,
                size: 25,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniTabPill extends StatelessWidget {
  const _MiniTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          constraints: const BoxConstraints(
            minWidth: kMinInteractiveDimension,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.brandPrimary : AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.brandPrimary : AppColors.borderSubtle,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({
    required this.products,
    required this.onQuickAdd,
  });

  final List<ProductModel> products;
  final Future<void> Function(ProductModel product) onQuickAdd;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: products.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: ProductCard.extentOf(context),
      ),
      itemBuilder: (context, index) {
        final product = products[index];
        return ProductCard(
          product: product,
          onTap: () => context.push('/products/${product.id}'),
          onQuickAdd: () => onQuickAdd(product),
          preOrderLabelColor: AppColors.brandGoldCtaText,
        );
      },
    );
  }
}

class _InlineErrorCard extends StatelessWidget {
  const _InlineErrorCard({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      borderColor: AppColors.statusDangerSoft,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: AppColors.statusDangerSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.wifi_off_rounded,
              size: 18,
              color: AppColors.statusDanger,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }
}

class _InlineEmptyText extends StatelessWidget {
  const _InlineEmptyText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      elevated: false,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.textSecondary),
      ),
    );
  }
}

class _OcopMapBannerCard extends StatelessWidget {
  const _OcopMapBannerCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.brandPrimaryTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                Icons.map_outlined,
                color: AppColors.brandPrimary,
                size: 24,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bản đồ OCOP Việt Nam',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Tìm đặc sản theo tỉnh, thành',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.brandPrimary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
