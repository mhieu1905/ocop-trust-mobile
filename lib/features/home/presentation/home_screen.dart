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

  void _openCatalogWithStar(int star) {
    ref.read(catalogFilterProvider.notifier).state = CatalogProductQuery(
      ocopStar: star,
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
                onTapSearch: () => context.go('/catalog'),
                onTapScan: () => context.go('/scan'),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _HeroBanner(
                    onExploreCatalog: () => context.go('/catalog'),
                  ),
                  const SizedBox(height: 18),
                  _QuickFeatureGrid(
                    onScan: () => context.go('/scan'),
                    onAi: () => context.push('/assistant'),
                    onFiveStar: () => _openCatalogWithStar(5),
                    onCatalog: () => context.go('/catalog'),
                  ),
                  const SizedBox(height: 16),
                  _OcopMapBannerCard(
                    onTap: () => context.push('/ocop-map'),
                  ),
                  const SizedBox(height: 22),
                  AppSectionHeader(
                    title: 'Ưu đãi OCOP hôm nay',
                    subtitle: 'Mã giảm giá trực tiếp từ Hợp tác xã',
                    actionLabel: 'Khám phá',
                    onAction: () => context.go('/catalog'),
                  ),
                  const SizedBox(height: 12),
                  _VoucherTeaserStrip(
                    onApplyTap: () => context.go('/catalog'),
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
                  ),
                  const SizedBox(height: 24),
                  AppSectionHeader(
                    title: 'Nông sản OCOP nổi bật',
                    actionLabel: 'Xem thêm',
                    onAction: () {
                      ref.read(catalogFilterProvider.notifier).state =
                          const CatalogProductQuery(
                        sortBy: CatalogSortBy.ratingDesc,
                      );
                      context.go('/catalog');
                    },
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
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
                    loading: () => const ProductGridSkeleton(itemCount: 4),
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
                        products: filtered,
                        onQuickAdd: _quickAddToCart,
                      );
                    },
                  ),
                  const SizedBox(height: 26),
                  AppSectionHeader(
                    title: 'Mới lên sàn OCOP',
                    subtitle: 'Thu hoạch & niêm phong mới nhất',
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
    required this.onTapScan,
  });

  final String? userName;
  final int unreadCount;
  final VoidCallback onTapAi;
  final VoidCallback onTapNotifications;
  final VoidCallback onTapSearch;
  final VoidCallback onTapScan;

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
          // Crisp floating pill Search Bar
          Container(
            height: 46,
            padding: const EdgeInsets.only(left: 14, right: 6),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.borderSubtle),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadowSoft,
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: onTapSearch,
                    behavior: HitTestBehavior.opaque,
                    child: const Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          color: AppColors.textMuted,
                          size: 20,
                        ),
                        SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'Bạn muốn mua đặc sản OCOP gì hôm nay?',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Material(
                  color: AppColors.brandPrimarySoft,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onTapScan,
                    child: const SizedBox(
                      width: 36,
                      height: 36,
                      child: Icon(
                        Icons.qr_code_scanner_rounded,
                        color: AppColors.brandPrimary,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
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
                width: 40,
                height: 40,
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
  const _HeroBanner({required this.onExploreCatalog});

  final VoidCallback onExploreCatalog;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AppColors.brandPrimaryDeep,
            AppColors.brandPrimary,
            Color(0xFF1E9B4B),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandGlow,
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -36,
            top: -36,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: -24,
            child: Icon(
              Icons.eco_rounded,
              size: 120,
              color: Colors.white.withValues(alpha: 0.09),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4.5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_user_rounded,
                        size: 13,
                        color: AppColors.brandPrimarySoft,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'TRUY XUẤT NGUỒN GỐC SHA-256',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Đặc Sản OCOP 5★\nTươi Ngon Từ Hợp Tác Xã',
                  style: TextStyle(
                    fontSize: 20.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.45,
                    color: Colors.white,
                    height: 1.22,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Minh bạch từng lô thu hoạch • Quét mã QR kiểm chứng tức thì',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.88),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandGoldSoft,
                    foregroundColor: AppColors.brandGoldDark,
                    minimumSize: const Size(140, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: onExploreCatalog,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Khám phá ngay',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded, size: 16),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickFeatureGrid extends StatelessWidget {
  const _QuickFeatureGrid({
    required this.onScan,
    required this.onAi,
    required this.onFiveStar,
    required this.onCatalog,
  });

  final VoidCallback onScan;
  final VoidCallback onAi;
  final VoidCallback onFiveStar;
  final VoidCallback onCatalog;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _QuickFeatureTile(
            icon: Icons.qr_code_scanner_rounded,
            label: 'Quét QR\nnguồn gốc',
            bgColor: AppColors.brandPrimarySoft,
            iconColor: AppColors.brandPrimary,
            onTap: onScan,
          ),
          _QuickFeatureTile(
            icon: Icons.auto_awesome_rounded,
            label: 'Trợ lý AI\nOCOP',
            bgColor: AppColors.brandGoldSoft,
            iconColor: AppColors.brandGoldDark,
            onTap: onAi,
          ),
          _QuickFeatureTile(
            icon: Icons.workspace_premium_rounded,
            label: 'OCOP\n5 Sao',
            bgColor: AppColors.statusInfoSoft,
            iconColor: AppColors.statusInfo,
            onTap: onFiveStar,
          ),
          _QuickFeatureTile(
            icon: Icons.storefront_rounded,
            label: 'Tất cả\nđặc sản',
            bgColor: AppColors.surfaceMuted,
            iconColor: AppColors.textPrimary,
            onTap: onCatalog,
          ),
        ],
      ),
    );
  }
}

class _QuickFeatureTile extends StatelessWidget {
  const _QuickFeatureTile({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color bgColor;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: iconColor, size: 23),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoucherTeaserStrip extends StatelessWidget {
  const _VoucherTeaserStrip({required this.onApplyTap});

  final VoidCallback onApplyTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 78,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _VoucherCard(
            title: 'GIẢM 25K',
            subtitle: 'Đơn từ 200K • Toàn sàn OCOP',
            tintColor: AppColors.brandGoldSoft,
            accentColor: AppColors.brandGoldDark,
            icon: Icons.confirmation_number_outlined,
            onTap: onApplyTap,
          ),
          const SizedBox(width: 12),
          _VoucherCard(
            title: 'FREESHIP',
            subtitle: 'Giao toàn quốc từ 150K',
            tintColor: AppColors.brandPrimarySoft,
            accentColor: AppColors.brandPrimaryDark,
            icon: Icons.local_shipping_outlined,
            onTap: onApplyTap,
          ),
        ],
      ),
    );
  }
}

class _VoucherCard extends StatelessWidget {
  const _VoucherCard({
    required this.title,
    required this.subtitle,
    required this.tintColor,
    required this.accentColor,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color tintColor;
  final Color accentColor;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 266,
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowSoft,
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Container(
            width: 56,
            color: tintColor,
            child: Center(
              child: Icon(icon, color: accentColor, size: 24),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: accentColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Material(
              color: accentColor,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: onTap,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Text(
                    'Dùng',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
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
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: products.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 262,
      ),
      itemBuilder: (context, index) {
        final product = products[index];
        return ProductCard(
          product: product,
          onTap: () => context.push('/products/${product.id}'),
          onQuickAdd: () => onQuickAdd(product),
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
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.brandPrimaryDeep, AppColors.brandPrimary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.map_outlined,
                color: Colors.white,
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Bản đồ Nông sản OCOP 34 Tỉnh/Thành',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Khám phá đặc sản 3★–5★ & Hợp tác xã theo từng vùng miền Việt Nam',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.white,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}
