import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/shimmer_skeleton.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../data/catalog_models.dart';
import 'product_card.dart';

/// Reusable horizontal shelf for pgvector / co-purchase product recommendations.
class ProductRecommendationShelf extends StatelessWidget {
  const ProductRecommendationShelf({
    super.key,
    required this.title,
    required this.asyncData,
    this.subtitle,
    this.onQuickAdd,
    this.preOrderLabelColor = Colors.white,
  });

  final String title;
  final String? subtitle;
  final AsyncValue<ProductRecommendationListModel> asyncData;
  final ValueChanged<ProductModel>? onQuickAdd;
  final Color preOrderLabelColor;

  @override
  Widget build(BuildContext context) {
    return asyncData.when(
      loading: () => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(title: title, subtitle: subtitle),
          const SizedBox(height: 12),
          SizedBox(
            height: 256,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 3,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, __) => const SizedBox(
                width: 168,
                child: ShimmerBox(height: 256, borderRadius: 18),
              ),
            ),
          ),
        ],
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (result) {
        if (result.items.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.25,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusPill(
                  label: result.strategyBadgeLabel,
                  backgroundColor: AppColors.brandPrimarySoft,
                  foregroundColor: AppColors.brandPrimaryDark,
                  icon: Icons.auto_awesome_rounded,
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: ProductCard.extentOf(context),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: result.items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final product = result.items[index];
                  return SizedBox(
                    width: 168,
                    child: ProductCard(
                      product: product,
                      onTap: () => context.push('/products/${product.id}'),
                      onQuickAdd: onQuickAdd != null
                          ? () => onQuickAdd!(product)
                          : null,
                      preOrderLabelColor: preOrderLabelColor,
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
