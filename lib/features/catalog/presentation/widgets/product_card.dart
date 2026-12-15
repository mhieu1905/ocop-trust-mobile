import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/shimmer_skeleton.dart';
import '../../data/catalog_models.dart';

/// Clean, tight OCOP product card inspired by modern organic commerce:
/// 1:1 image with compact gold OCOP tag, translucent quick-cart icon on image,
/// bold crimson price, and zero vertical dead space.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.onQuickAdd,
  });

  final ProductModel product;
  final VoidCallback onTap;
  final VoidCallback? onQuickAdd;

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
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowSoft,
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Clean 1:1-proportioned product image
              SizedBox(
                height: 158,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imageUrl != null)
                      CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => const ShimmerBox(
                          height: 158,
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
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brandGold,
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
                                color: Colors.white,
                              ),
                            ),
                            if (hasHash) ...[
                              const SizedBox(width: 3),
                              const Icon(
                                Icons.verified_rounded,
                                size: 11,
                                color: Colors.white,
                              ),
                            ],
                          ],
                        ),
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
                    // Bottom-right translucent quick-cart icon on image
                    if (onQuickAdd != null)
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Material(
                          color: Colors.black.withValues(alpha: 0.44),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              onQuickAdd!();
                            },
                            child: const SizedBox(
                              width: 32,
                              height: 32,
                              child: Icon(
                                Icons.add_shopping_cart_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              // Tight, balanced 3-line info section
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
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: Text(
                                  AppFormatters.formatVnd(minPrice),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                    color: AppColors.priceRed,
                                  ),
                                ),
                              ),
                              if (discountPct != null &&
                                  originalPrice != null) ...[
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    AppFormatters.formatVnd(originalPrice),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: AppColors.textMuted,
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                                ),
                              ],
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
