import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/shimmer_skeleton.dart';
import '../../data/catalog_models.dart';

/// Shared product preview with pricing, OCOP classification, and origin.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.onQuickAdd,
    this.preOrderLabelColor = Colors.white,
  });

  final ProductModel product;
  final VoidCallback onTap;
  final VoidCallback? onQuickAdd;
  final Color preOrderLabelColor;

  static const _imageHeight = 152.0;

  static double extentOf(BuildContext context) =>
      _imageHeight + 30 + MediaQuery.textScalerOf(context).scale(100);

  int? _discountPercent(num price, num? originalPrice) {
    if (originalPrice == null || originalPrice <= price || originalPrice <= 0) {
      return null;
    }
    final pct = (((originalPrice - price) / originalPrice) * 100).round();
    return pct > 0 ? pct : null;
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = product.displayImageUrl;
    final minPrice = product.minPrice;
    final originalPrice = product.minOriginalPrice;
    final discountPct = _discountPercent(minPrice, originalPrice);
    final hasHash = product.traceabilityHash != null &&
        product.traceabilityHash!.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: _imageHeight,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imageUrl != null)
                      CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => const ShimmerBox(
                          height: _imageHeight,
                          borderRadius: 0,
                        ),
                        errorWidget: (_, __, ___) => const _ImagePlaceholder(),
                      )
                    else
                      const _ImagePlaceholder(),
                    // Top-left compact OCOP tag
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.brandGoldSoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'OCOP ${product.ocopStar}★',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.1,
                                    color: AppColors.brandGoldDark,
                                  ),
                                ),
                                if (hasHash) ...[
                                  const SizedBox(width: 3),
                                  const Icon(
                                    Icons.verified_rounded,
                                    size: 11,
                                    color: AppColors.brandGoldDark,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (product.isPreOrder) ...[
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.brandGold,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                product.preOrderLeadDays != null
                                    ? 'Đặt trước • ${product.preOrderLeadDays} ngày'
                                    : 'Đặt trước',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: preOrderLabelColor,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Top-right discount tag
                    if (discountPct != null)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.priceRed,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '-$discountPct%',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    if (onQuickAdd != null)
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: IconButton(
                          tooltip: 'Thêm vào giỏ',
                          style: IconButton.styleFrom(
                            foregroundColor: AppColors.brandPrimary,
                            minimumSize: const Size.square(48),
                            padding: EdgeInsets.zero,
                            tapTargetSize: MaterialTapTargetSize.padded,
                          ),
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            onQuickAdd!();
                          },
                          icon: const DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppColors.surfaceCard,
                              shape: BoxShape.circle,
                            ),
                            child: SizedBox.square(
                              dimension: 36,
                              child: Icon(
                                Icons.add_shopping_cart_rounded,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                          color: AppColors.textPrimary,
                          height: 1.25,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  AppFormatters.formatVnd(minPrice),
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    height: 1.2,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.priceRed,
                                  ),
                                ),
                              ),
                              if (discountPct != null && originalPrice != null)
                                Text(
                                  AppFormatters.formatVnd(originalPrice),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    height: 1.2,
                                    color: AppColors.textSecondary,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 13,
                                color: AppColors.brandGold,
                              ),
                              const SizedBox(width: 2),
                              Flexible(
                                child: Text(
                                  _buildMetaLine(product),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    height: 1.25,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _buildMetaLine(ProductModel p) {
    final ratingPart = p.averageRating > 0
        ? '${p.averageRating.toStringAsFixed(1)} (${p.totalReviews})'
        : 'Mới';
    final province = p.originProvince.trim();
    if (province.isEmpty) {
      return ratingPart;
    }
    return '$ratingPart • $province';
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.brandPrimaryTint,
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: const Icon(
            Icons.eco_outlined,
            color: AppColors.brandPrimary,
            size: 26,
          ),
        ),
      ),
    );
  }
}
