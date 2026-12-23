import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/ocop_star_badge.dart';
import '../../../shared/widgets/shimmer_skeleton.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../cart/data/cart_api.dart';
import '../../cart/presentation/cart_controller.dart';
import '../../chat/presentation/chat_navigation_helper.dart';
import '../../checkout/data/checkout_models.dart';
import '../../shop/data/shop_api.dart';
import '../data/catalog_models.dart';
import 'catalog_providers.dart';
import 'widgets/product_recommendation_shelf.dart';

/// Product detail screen wired to `GET /products/:id`,
/// `GET /products/:id/reviews`, and `POST /cart/items`.
class ProductDetailScreen extends ConsumerStatefulWidget {
  const ProductDetailScreen({super.key, required this.productId});

  final String productId;

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  String? _selectedVariantId;
  int _quantity = 1;
  int _currentImageIndex = 0;
  int? _reviewStarFilter;
  bool _reviewHasImagesOnly = false;
  bool _isAddingToCart = false;
  bool _isBuyingNow = false;
  bool _isDescriptionExpanded = false;
  bool _isStoryExpanded = false;

  ProductVariantModel? _resolveSelectedVariant(ProductModel product) {
    if (product.variants.isEmpty) {
      return null;
    }
    if (_selectedVariantId != null) {
      for (final variant in product.variants) {
        if (variant.id == _selectedVariantId) {
          return variant;
        }
      }
    }
    for (final variant in product.variants) {
      if (variant.isInStock) {
        return variant;
      }
    }
    return product.variants.first;
  }

  Future<void> _handleAddToCart(ProductVariantModel variant) async {
    final authState = ref.read(authControllerProvider);
    if (!authState.isAuthenticated) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vui lòng đăng nhập để thêm sản phẩm vào giỏ hàng.'),
          ),
        );
        await context.push('/login');
      }
      return;
    }

    await HapticFeedback.mediumImpact();
    setState(() => _isAddingToCart = true);
    try {
      await ref.read(cartApiProvider).addItem(
            productVariantId: variant.id,
            quantity: _quantity,
          );
      ref.invalidate(cartControllerProvider);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã thêm $_quantity × ${variant.name} vào giỏ hàng.'),
          action: SnackBarAction(
            label: 'Xem giỏ',
            onPressed: () => context.go('/cart'),
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message),
          backgroundColor: AppColors.statusDanger,
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể thêm vào giỏ hàng. Vui lòng thử lại.'),
          backgroundColor: AppColors.statusDanger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isAddingToCart = false);
      }
    }
  }

  Future<void> _handleBuyNow(ProductVariantModel variant) async {
    final authState = ref.read(authControllerProvider);
    if (!authState.isAuthenticated) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vui lòng đăng nhập để mua ngay nông sản OCOP.'),
          ),
        );
        await context.push('/login');
      }
      return;
    }

    await HapticFeedback.mediumImpact();
    setState(() => _isBuyingNow = true);
    try {
      final updatedCart = await ref.read(cartApiProvider).addItem(
            productVariantId: variant.id,
            quantity: _quantity,
          );
      ref.invalidate(cartControllerProvider);
      if (!mounted) {
        return;
      }
      final matchedItem = updatedCart.findItemByVariantId(variant.id);
      await context.push(
        '/checkout',
        extra: matchedItem != null
            ? CheckoutRouteArgs(cartItemIds: <String>[matchedItem.id])
            : null,
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message),
          backgroundColor: AppColors.statusDanger,
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể chuyển sang thanh toán. Vui lòng thử lại.'),
          backgroundColor: AppColors.statusDanger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isBuyingNow = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final productAsync = ref.watch(productDetailProvider(widget.productId));
    final cartCount =
        ref.watch(cartControllerProvider).valueOrNull?.totalQuantity ?? 0;
    final isWishlisted = ref
            .watch(wishlistIdsProvider)
            .valueOrNull
            ?.contains(widget.productId) ??
        false;

    return productAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Chi tiết nông sản')),
        body: const LoadingStateView(message: 'Đang tải thông tin sản phẩm...'),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: const Text('Chi tiết nông sản')),
        body: ErrorStateView(
          message: error is ApiException
              ? error.message
              : 'Không thể tải thông tin sản phẩm.',
          onRetry: () =>
              ref.invalidate(productDetailProvider(widget.productId)),
        ),
      ),
      data: (product) {
        final selectedVariant = _resolveSelectedVariant(product);
        final description = product.description?.trim() ?? '';
        final originStory = product.originStory?.trim() ?? '';
        final gallery = <String>[
          ...product.mediaUrls,
          if (selectedVariant?.imageUrl != null &&
              selectedVariant!.imageUrl!.isNotEmpty &&
              !product.mediaUrls.contains(selectedVariant.imageUrl))
            selectedVariant.imageUrl!,
        ];

        final maxStock = selectedVariant?.stock ?? 0;
        final safeQty = maxStock > 0 ? _quantity.clamp(1, maxStock) : 1;
        if (safeQty != _quantity) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() => _quantity = safeQty);
            }
          });
        }

        return Scaffold(
          backgroundColor: AppColors.surfaceCanvas,
          body: RefreshIndicator(
            color: AppColors.brandPrimary,
            onRefresh: () async {
              ref.invalidate(productDetailProvider(widget.productId));
              ref.invalidate(
                productReviewsProvider(
                  ProductReviewQueryKey(
                    productId: widget.productId,
                    rating: _reviewStarFilter,
                    hasImages: _reviewHasImagesOnly,
                  ),
                ),
              );
              await ref.read(productDetailProvider(widget.productId).future);
            },
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  pinned: true,
                  backgroundColor: AppColors.surfaceCanvas,
                  surfaceTintColor: Colors.transparent,
                  title: const Text('Chi tiết nông sản'),
                  leading: const BackButton(),
                  actions: [
                    IconButton(
                      tooltip: isWishlisted
                          ? 'Bỏ yêu thích'
                          : 'Lưu sản phẩm yêu thích',
                      icon: Icon(
                        isWishlisted
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isWishlisted
                            ? AppColors.statusDanger
                            : AppColors.textPrimary,
                      ),
                      onPressed: () async {
                        final auth = ref.read(authControllerProvider);
                        if (!auth.isAuthenticated) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Vui lòng đăng nhập để lưu sản phẩm yêu thích.',
                              ),
                            ),
                          );
                          await context.push('/login');
                          return;
                        }
                        await HapticFeedback.lightImpact();
                        try {
                          final added = await ref
                              .read(wishlistIdsProvider.notifier)
                              .toggle(product.id);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  added
                                      ? 'Đã lưu vào Sản phẩm yêu thích.'
                                      : 'Đã bỏ khỏi Sản phẩm yêu thích.',
                                ),
                              ),
                            );
                          }
                        } on ApiException catch (err) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(err.message),
                                backgroundColor: AppColors.statusDanger,
                              ),
                            );
                          }
                        }
                      },
                    ),
                    IconButton(
                      tooltip: 'Giỏ hàng',
                      onPressed: () => context.go('/cart'),
                      icon: Badge(
                        isLabelVisible: cartCount > 0,
                        backgroundColor: AppColors.statusDanger,
                        label: Text(cartCount > 99 ? '99+' : '$cartCount'),
                        child: const Icon(Icons.shopping_bag_outlined),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      SurfaceCard(
                        padding: EdgeInsets.zero,
                        elevated: false,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(17),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 360),
                            child: AspectRatio(
                              aspectRatio: 4 / 3,
                              child: _MediaGallery(
                                images: gallery,
                                currentIndex: _currentImageIndex,
                                onPageChanged: (index) =>
                                    setState(() => _currentImageIndex = index),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Title, badges & price card
                      SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                OcopStarBadge(stars: product.ocopStar),
                                if (product.isPreOrder)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.brandGoldSoft,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AppColors.brandGold,
                                      ),
                                    ),
                                    child: Text(
                                      'Đặt trước • chuẩn bị ${product.preOrderLeadDays ?? 2} ngày',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.brandGoldDark,
                                      ),
                                    ),
                                  ),
                                if (product.standard != null &&
                                    product.standard!.isNotEmpty)
                                  StatusPill(
                                    label: product.standard!,
                                    backgroundColor: AppColors.brandPrimarySoft,
                                    foregroundColor: AppColors.brandPrimaryDark,
                                    icon: Icons.eco_rounded,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              product.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontSize: 20),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 18,
                                  color: AppColors.brandGold,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  product.averageRating > 0
                                      ? product.averageRating.toStringAsFixed(1)
                                      : 'Mới lên sàn',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                if (product.totalReviews > 0) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '(${product.totalReviews})',
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 10),
                                  child: Text(
                                    '•',
                                    style:
                                        TextStyle(color: AppColors.textMuted),
                                  ),
                                ),
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 15,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    product.originProvince,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (selectedVariant != null) ...[
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                child: Divider(height: 1),
                              ),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    AppFormatters.formatVnd(
                                      selectedVariant.price,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                      color: AppColors.priceRed,
                                    ),
                                  ),
                                  if (selectedVariant.hasDiscount) ...[
                                    const SizedBox(width: 10),
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Text(
                                        AppFormatters.formatVnd(
                                          selectedVariant.originalPrice!,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          color: AppColors.textMuted,
                                          decoration:
                                              TextDecoration.lineThrough,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                            if (product.variants.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              const Text(
                                'Quy cách / Phân loại',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: product.variants.map((variant) {
                                  final isSelected =
                                      selectedVariant?.id == variant.id;
                                  final label = variant.isInStock
                                      ? '${variant.name} · Còn ${variant.stock}'
                                      : '${variant.name} (Hết hàng)';
                                  void selectVariant() {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      _selectedVariantId = variant.id;
                                      _quantity = 1;
                                    });
                                  }

                                  final onSelect =
                                      variant.isInStock ? selectVariant : null;
                                  return Semantics(
                                    container: true,
                                    excludeSemantics: true,
                                    label: label,
                                    button: true,
                                    enabled: variant.isInStock,
                                    selected: isSelected,
                                    inMutuallyExclusiveGroup: true,
                                    onTap: onSelect,
                                    child: GestureDetector(
                                      onTap: onSelect,
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 160),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 13,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          color: !variant.isInStock
                                              ? AppColors.surfaceMuted
                                              : isSelected
                                                  ? AppColors.brandPrimaryTint
                                                  : AppColors.surfaceCard,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: isSelected
                                                ? AppColors.brandPrimary
                                                : AppColors.borderSubtle,
                                            width: isSelected ? 1.5 : 1,
                                          ),
                                        ),
                                        child: Text(
                                          label,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: isSelected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: !variant.isInStock
                                                ? AppColors.textMuted
                                                : isSelected
                                                    ? AppColors.brandPrimaryDark
                                                    : AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              if (selectedVariant != null) ...[
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    const Text(
                                      'Số lượng',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceCanvas,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: AppColors.borderSubtle,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: _quantity > 1
                                                ? () =>
                                                    setState(() => _quantity--)
                                                : null,
                                            icon: const Icon(
                                              Icons.remove_rounded,
                                              size: 18,
                                            ),
                                          ),
                                          SizedBox(
                                            width: 32,
                                            child: Text(
                                              '$_quantity',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: _quantity <
                                                    selectedVariant.stock
                                                ? () => setState(
                                                      () => _quantity++,
                                                    )
                                                : null,
                                            icon: const Icon(
                                              Icons.add_rounded,
                                              size: 18,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      const _TrustPillarsStrip(),
                      const SizedBox(height: 16),
                      _ShopInfoCard(product: product),
                      if (product.traceabilityHash != null &&
                          product.traceabilityHash!.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _TraceabilityCard(product: product),
                      ],
                      const SizedBox(height: 14),
                      _ProductSpecsCard(product: product),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _ProductTextCard(
                          title: 'Mô tả sản phẩm',
                          body: description,
                          isExpanded: _isDescriptionExpanded,
                          onToggle: () => setState(() {
                            _isDescriptionExpanded = !_isDescriptionExpanded;
                          }),
                        ),
                      ],
                      if (originStory.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _ProductTextCard(
                          title: 'Câu chuyện nguồn gốc OCOP',
                          body: originStory,
                          story: true,
                          isExpanded: _isStoryExpanded,
                          onToggle: () => setState(() {
                            _isStoryExpanded = !_isStoryExpanded;
                          }),
                        ),
                      ],
                      const SizedBox(height: 20),
                      _ReviewsSection(
                        productId: product.id,
                        averageRating: product.averageRating,
                        totalReviews: product.totalReviews,
                        selectedStar: _reviewStarFilter,
                        hasImagesOnly: _reviewHasImagesOnly,
                        onStarChanged: (star) =>
                            setState(() => _reviewStarFilter = star),
                        onHasImagesChanged: (value) =>
                            setState(() => _reviewHasImagesOnly = value),
                      ),
                      const SizedBox(height: 22),
                      ProductRecommendationShelf(
                        title: 'Thường được mua cùng nhau',
                        asyncData: ref.watch(
                          boughtTogetherProductsProvider(product.id),
                        ),
                      ),
                      const SizedBox(height: 20),
                      ProductRecommendationShelf(
                        title: 'Sản phẩm OCOP tương tự',
                        asyncData: ref.watch(
                          similarProductsProvider(product.id),
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: selectedVariant == null
              ? null
              : Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCard,
                    border: const Border(
                      top: BorderSide(color: AppColors.borderSubtle),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.shadowMedium,
                        blurRadius: 18,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: Row(
                        children: [
                          SizedBox(
                            height: 48,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.brandPrimary,
                                side: const BorderSide(
                                  color: AppColors.brandPrimary,
                                ),
                                minimumSize: const Size(0, 48),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: (!selectedVariant.isInStock ||
                                      _isAddingToCart ||
                                      _isBuyingNow)
                                  ? null
                                  : () => _handleAddToCart(selectedVariant),
                              child: _isAddingToCart
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.brandPrimary,
                                      ),
                                    )
                                  : const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.add_shopping_cart_rounded,
                                          size: 18,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          'Thêm giỏ',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.brandGoldCta,
                                foregroundColor: AppColors.brandGoldCtaText,
                                disabledBackgroundColor: AppColors.borderSubtle,
                                disabledForegroundColor: AppColors.textMuted,
                                elevation: 0,
                                minimumSize: const Size(0, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: (!selectedVariant.isInStock ||
                                      _isAddingToCart ||
                                      _isBuyingNow)
                                  ? null
                                  : () => _handleBuyNow(selectedVariant),
                              icon: _isBuyingNow
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.brandGoldCtaText,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.bolt_rounded,
                                      size: 20,
                                    ),
                              label: Text(
                                selectedVariant.isInStock
                                    ? 'Mua ngay • ${AppFormatters.formatVnd(selectedVariant.price * _quantity)}'
                                    : 'Hết hàng',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _TrustPillarsStrip extends StatelessWidget {
  const _TrustPillarsStrip();

  @override
  Widget build(BuildContext context) {
    const items = <(IconData, String)>[
      (Icons.workspace_premium_outlined, 'OCOP\nViệt Nam'),
      (Icons.verified_user_outlined, 'Nguồn gốc\nminh bạch'),
      (Icons.local_shipping_outlined, 'Giao hàng\ntoàn quốc'),
      (Icons.eco_outlined, 'Nông sản\nxanh sạch'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: items.map((item) {
          return Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    color: AppColors.brandPrimarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    item.$1,
                    size: 16,
                    color: AppColors.brandPrimary,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  item.$2,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ProductTextCard extends StatelessWidget {
  const _ProductTextCard({
    required this.title,
    required this.body,
    required this.isExpanded,
    required this.onToggle,
    this.story = false,
  });

  static const _previewLines = 4;

  final String title;
  final String body;
  final bool isExpanded;
  final VoidCallback onToggle;
  final bool story;

  @override
  Widget build(BuildContext context) {
    final bodyStyle = TextStyle(
      color: story ? AppColors.textPrimary : AppColors.textSecondary,
      height: 1.55,
    );

    return SurfaceCard(
      elevated: false,
      color: story ? AppColors.brandPrimaryTint : AppColors.surfaceCard,
      borderColor: story ? AppColors.brandPrimarySoft : AppColors.borderSubtle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (story) ...[
                const Icon(
                  Icons.auto_stories_outlined,
                  size: 18,
                  color: AppColors.brandPrimary,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: story
                        ? AppColors.brandPrimaryDark
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final defaults = DefaultTextStyle.of(context);
              final style = defaults.style.merge(bodyStyle);
              final painter = TextPainter(
                text: TextSpan(
                  text: body,
                  style: MediaQuery.boldTextOf(context)
                      ? style.copyWith(fontWeight: FontWeight.bold)
                      : style,
                ),
                textDirection: Directionality.of(context),
                locale: Localizations.maybeLocaleOf(context),
                textScaler: MediaQuery.textScalerOf(context),
                textWidthBasis: defaults.textWidthBasis,
                textHeightBehavior: defaults.textHeightBehavior,
                maxLines: _previewLines,
                ellipsis: '…',
              )..layout(maxWidth: constraints.maxWidth);
              final hasMore = painter.didExceedMaxLines;
              painter.dispose();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    body,
                    style: bodyStyle,
                    maxLines: isExpanded ? null : _previewLines,
                    overflow: isExpanded
                        ? TextOverflow.visible
                        : TextOverflow.ellipsis,
                  ),
                  if (hasMore)
                    TextButton.icon(
                      onPressed: onToggle,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 48),
                      ),
                      icon: Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 18,
                      ),
                      label: Text(isExpanded ? 'Thu gọn' : 'Đọc thêm'),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MediaGallery extends StatelessWidget {
  const _MediaGallery({
    required this.images,
    required this.currentIndex,
    required this.onPageChanged,
  });

  final List<String> images;
  final int currentIndex;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.brandPrimaryTint, AppColors.brandPrimarySoft],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Center(
          child: Icon(
            Icons.eco_rounded,
            size: 72,
            color: AppColors.brandPrimary,
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: images.length,
          onPageChanged: onPageChanged,
          itemBuilder: (context, index) {
            return CachedNetworkImage(
              imageUrl: images[index],
              fit: BoxFit.cover,
              width: double.infinity,
              placeholder: (_, __) => const ShimmerBox(
                height: 330,
                borderRadius: 0,
              ),
              errorWidget: (_, __, ___) => Container(
                color: AppColors.surfaceMuted,
                child: const Center(
                  child: Icon(
                    Icons.image_not_supported_outlined,
                    size: 48,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            );
          },
        ),
        if (images.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 14,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(images.length, (index) {
                final active = index == currentIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: active
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}

class _ShopInfoCard extends ConsumerWidget {
  const _ShopInfoCard({required this.product});

  final ProductModel product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopSummary = product.shop;
    final resolvedShopId =
        (shopSummary?.id.isNotEmpty == true) ? shopSummary!.id : product.shopId;
    final isFollowing = resolvedShopId.isNotEmpty &&
        (ref
                .watch(followingShopIdsProvider)
                .valueOrNull
                ?.contains(resolvedShopId) ??
            false);

    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: resolvedShopId.isNotEmpty
          ? () => context.push('/shops/$resolvedShopId')
          : null,
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.brandPrimarySoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: (shopSummary?.logoUrl != null &&
                        shopSummary!.logoUrl!.trim().isNotEmpty)
                    ? CachedNetworkImage(
                        imageUrl: shopSummary.logoUrl!,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const Icon(
                          Icons.storefront_rounded,
                          color: AppColors.brandPrimary,
                          size: 24,
                        ),
                      )
                    : const Icon(
                        Icons.storefront_rounded,
                        color: AppColors.brandPrimary,
                        size: 24,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.displayShopName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      product.originLocation.isNotEmpty
                          ? '${product.originLocation}, ${product.originProvince}'
                          : (shopSummary?.province?.isNotEmpty == true
                              ? shopSummary!.province!
                              : product.originProvince),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const StatusPill(
                label: 'Chính hãng',
                backgroundColor: AppColors.brandPrimaryTint,
                foregroundColor: AppColors.brandPrimary,
                icon: Icons.verified_rounded,
              ),
            ],
          ),
          if (shopSummary != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceCanvas,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _MiniShopStat(
                    label: 'Sản phẩm',
                    value: '${shopSummary.totalProducts}',
                  ),
                  _MiniShopStat(
                    label: 'Đánh giá',
                    value: shopSummary.averageRating > 0
                        ? '${shopSummary.averageRating.toStringAsFixed(1)}★'
                        : 'Mới',
                  ),
                  _MiniShopStat(
                    label: 'Theo dõi',
                    value: '${shopSummary.followerCount}',
                  ),
                ],
              ),
            ),
          ],
          if (resolvedShopId.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () async {
                      final auth = ref.read(authControllerProvider);
                      if (!auth.isAuthenticated) {
                        await context.push('/login');
                        return;
                      }
                      await HapticFeedback.lightImpact();
                      try {
                        await ref
                            .read(followingShopIdsProvider.notifier)
                            .toggle(resolvedShopId);
                      } on ApiException catch (err) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(err.message),
                              backgroundColor: AppColors.statusDanger,
                            ),
                          );
                        }
                      }
                    },
                    icon: Icon(
                      isFollowing ? Icons.check_rounded : Icons.add_rounded,
                      size: 16,
                    ),
                    label: Text(
                      isFollowing ? 'Đang theo dõi' : 'Theo dõi shop',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.brandPrimarySoft,
                      foregroundColor: AppColors.brandPrimaryDark,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () => context.push('/shops/$resolvedShopId'),
                    icon: const Icon(Icons.storefront_outlined, size: 16),
                    label: const Text(
                      'Xem gian hàng',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  foregroundColor: AppColors.brandPrimary,
                  side: BorderSide(
                    color: AppColors.brandPrimary.withValues(alpha: 0.45),
                  ),
                ),
                onPressed: () => openShopChat(
                  context: context,
                  ref: ref,
                  shopId: resolvedShopId,
                  shopName: product.displayShopName,
                  shopLogoUrl: shopSummary?.logoUrl,
                  contextProductId: product.id,
                  contextProductName: product.name,
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                label: const Text(
                  'Nhắn tin với gian hàng',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniShopStat extends StatelessWidget {
  const _MiniShopStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: AppColors.brandPrimary,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _TraceabilityCard extends StatelessWidget {
  const _TraceabilityCard({required this.product});

  final ProductModel product;

  @override
  Widget build(BuildContext context) {
    final hash = product.traceabilityHash!;
    final shortHash = hash.length > 20
        ? '${hash.substring(0, 10)}...${hash.substring(hash.length - 8)}'
        : hash;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.brandPrimaryTint, AppColors.brandPrimarySoft],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.brandPrimary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.brandPrimary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.verified_user_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Đã niêm phong truy xuất SHA-256',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brandPrimaryDeep,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.brandPrimary.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Text(
                        shortHash,
                        style: GoogleFonts.robotoMono(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (product.ocopCertificateNo != null &&
                  product.ocopCertificateNo!.isNotEmpty)
                Expanded(
                  child: Text(
                    'Số CN: ${product.ocopCertificateNo}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                )
              else
                const Spacer(),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.brandPrimaryDark,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                onPressed: () => context.push('/traceability/$hash'),
                icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                label: const Text(
                  'Xem chứng nhận',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductSpecsCard extends StatelessWidget {
  const _ProductSpecsCard({required this.product});

  final ProductModel product;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      ('Xuất xứ', product.originProvince),
      if (product.originLocation.isNotEmpty)
        ('Vùng trồng', product.originLocation),
      if (product.manufactureDate.isNotEmpty)
        ('Ngày sản xuất', product.manufactureDate),
      if (product.shelfLifeMonths > 0)
        ('Hạn sử dụng', '${product.shelfLifeMonths} tháng'),
      if (product.ocopCertificateIssuer != null &&
          product.ocopCertificateIssuer!.isNotEmpty)
        ('Đơn vị cấp OCOP', product.ocopCertificateIssuer!),
    ];

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Thông tin nông sản',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Divider(height: 1, color: AppColors.borderLight),
              ),
            _SpecRow(label: rows[i].$1, value: rows[i].$2),
          ],
        ],
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 124,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ReviewsSection extends ConsumerWidget {
  const _ReviewsSection({
    required this.productId,
    required this.averageRating,
    required this.totalReviews,
    required this.selectedStar,
    required this.hasImagesOnly,
    required this.onStarChanged,
    required this.onHasImagesChanged,
  });

  final String productId;
  final double averageRating;
  final int totalReviews;
  final int? selectedStar;
  final bool hasImagesOnly;
  final ValueChanged<int?> onStarChanged;
  final ValueChanged<bool> onHasImagesChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queryKey = ProductReviewQueryKey(
      productId: productId,
      rating: selectedStar,
      hasImages: hasImagesOnly,
    );
    final reviewsAsync = ref.watch(productReviewsProvider(queryKey));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Đánh giá từ người mua',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
            ),
            if (averageRating > 0)
              StatusPill(
                label: '${averageRating.toStringAsFixed(1)} ($totalReviews)',
                backgroundColor: AppColors.brandGoldSoft,
                foregroundColor: AppColors.brandGoldDark,
                icon: Icons.star_rounded,
              ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                selected: selectedStar == null && !hasImagesOnly,
                label: const Text('Tất cả'),
                onSelected: (_) {
                  onStarChanged(null);
                  onHasImagesChanged(false);
                },
              ),
              const SizedBox(width: 8),
              FilterChip(
                selected: hasImagesOnly,
                label: const Text('Có hình ảnh'),
                onSelected: onHasImagesChanged,
              ),
              const SizedBox(width: 8),
              ...[5, 4, 3, 2, 1].map((star) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: selectedStar == star,
                    label: Text('$star★'),
                    onSelected: (_) =>
                        onStarChanged(selectedStar == star ? null : star),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        reviewsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: LoadingStateView(message: 'Đang tải đánh giá...'),
          ),
          error: (error, _) => ErrorStateView(
            message: error is ApiException
                ? error.message
                : 'Không thể tải danh sách đánh giá.',
            onRetry: () => ref.invalidate(productReviewsProvider(queryKey)),
          ),
          data: (summary) {
            if (summary.items.isEmpty) {
              return const SurfaceCard(
                elevated: false,
                child: Text(
                  'Chưa có đánh giá nào phù hợp với bộ lọc hiện tại.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              );
            }

            return Column(
              children: summary.items.map((review) {
                final displayName = review.userName?.isNotEmpty == true
                    ? review.userName!
                    : 'Người mua OCOP';
                final initial = displayName.trim().isNotEmpty
                    ? displayName.trim()[0].toUpperCase()
                    : 'O';

                return SurfaceCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: AppColors.brandPrimarySoft,
                            child: Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.brandPrimaryDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Row(
                                  children: List.generate(5, (index) {
                                    return Icon(
                                      index < review.rating
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      size: 14,
                                      color: AppColors.brandGold,
                                    );
                                  }),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            AppFormatters.formatDate(review.createdAt),
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      if (review.content != null &&
                          review.content!.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          review.content!,
                          style: const TextStyle(height: 1.45),
                        ),
                      ],
                      if (review.imageUrls.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 72,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: review.imageUrls.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, imgIndex) {
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: CachedNetworkImage(
                                  imageUrl: review.imageUrls[imgIndex],
                                  width: 72,
                                  height: 72,
                                  fit: BoxFit.cover,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      if (review.sellerReply != null &&
                          review.sellerReply!.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCanvas,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Phản hồi của gian hàng',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.brandPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                review.sellerReply!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
