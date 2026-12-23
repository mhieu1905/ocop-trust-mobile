import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../data/seller_channel_api.dart';
import 'seller_operations_screen.dart';

/// Compact 3-column KPI strip styled in soft mint tint with hairline dividers.
class SellerKpiStrip extends ConsumerWidget {
  const SellerKpiStrip({
    super.key,
    this.showDeliveryRate = false,
  });

  final bool showDeliveryRate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(sellerOverviewProvider);
    return async.when(
      loading: () => Container(
        height: 74,
        decoration: BoxDecoration(
          color: AppColors.brandPrimarySoft,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      error: (_, __) => InkWell(
        onTap: () => ref.invalidate(sellerOverviewProvider),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.brandPrimarySoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.refresh_rounded,
                size: 18,
                color: AppColors.brandPrimaryDark,
              ),
              SizedBox(width: 8),
              Text(
                'Không tải được chỉ số · Chạm để thử lại',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.brandPrimaryDark,
                ),
              ),
            ],
          ),
        ),
      ),
      data: (overview) {
        final orders = sellerRecordGroup(overview, 'orders');
        final rating = sellerRecordGroup(overview, 'rating');
        final revenue = sellerRecordGroup(overview, 'revenue');
        final orderCount = sellerRecordNumber(orders, 'total');
        final reviewCount = sellerRecordNumber(rating, 'totalReviews');
        final average = sellerRecordNumber(rating, 'averageRating');
        final deliveryRate = orders['deliverySuccessRate'];

        final ratingValue =
            reviewCount > 0 ? '${average.toStringAsFixed(1)}★' : '—';
        final revenueText = AppFormatters.formatVnd(
          sellerRecordNumber(revenue, 'grossRevenue'),
        );
        final rateText = orderCount > 0 && deliveryRate is num
            ? '${deliveryRate.toStringAsFixed(0)}%'
            : '—';

        final items = showDeliveryRate
            ? [
                (ratingValue, 'Đánh giá'),
                ('$orderCount', 'Đơn 7 ngày'),
                (rateText, 'Giao thành công'),
              ]
            : [
                ('$orderCount', 'Đơn 7 ngày'),
                (revenueText, 'Doanh thu'),
                (ratingValue, 'Đánh giá'),
              ];

        return Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: AppColors.brandPrimarySoft,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.brandPrimary.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0)
                  Container(
                    width: 1,
                    height: 32,
                    color: AppColors.brandPrimary.withValues(alpha: 0.12),
                  ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            items[i].$1,
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.brandPrimaryDeep,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        items[i].$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Compact amber attention strip mirroring the reference product alert banner.
class SellerAttentionBanner extends ConsumerWidget {
  const SellerAttentionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(sellerInventoryProvider).valueOrNull;
    if (data == null) return const SizedBox.shrink();

    final summary = sellerRecordGroup(data, 'summary');
    final low = sellerRecordNumber(summary, 'lowStockCount');
    final out = sellerRecordNumber(summary, 'outOfStockCount');
    final variants = sellerRecordList(data, 'lowStockVariants');
    final batches = sellerRecordList(data, 'expiringBatches');

    final totalAlerts = (low + out) > 0
        ? (low + out).toInt()
        : variants.length + batches.length;

    if (totalAlerts <= 0) return const SizedBox.shrink();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('/seller/inventory'),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.statusWarningTint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.statusWarning.withValues(alpha: 0.22),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 20,
                color: AppColors.statusWarning,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$totalAlerts sản phẩm cần chú ý',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const Text(
                'Xem tất cả',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.brandPrimaryDark,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.brandPrimaryDark,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SellerMetricsCard extends ConsumerWidget {
  const SellerMetricsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(sellerOverviewProvider)
      .when(
        loading: () => const SurfaceCard(
          child: LoadingStateView(message: 'Đang tải số liệu gian hàng…'),
        ),
        error: (_, __) => SurfaceCard(
          child: ErrorStateView(
            message: 'Không thể tải số liệu gian hàng.',
            onRetry: () => ref.invalidate(sellerOverviewProvider),
          ),
        ),
        data: (overview) {
          final orders = sellerRecordGroup(overview, 'orders');
          final rating = sellerRecordGroup(overview, 'rating');
          final revenue = sellerRecordGroup(overview, 'revenue');
          final orderCount = sellerRecordNumber(orders, 'total');
          final average = sellerRecordNumber(rating, 'averageRating');
          final deliveryRate = orders['deliverySuccessRate'];
          final period = sellerRecordGroup(overview, 'period');
          final start = DateTime.tryParse(sellerRecordText(period, 'fromDate'));
          final end = DateTime.tryParse(sellerRecordText(period, 'toDate'));
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.brandPrimaryDark, AppColors.brandPrimaryDeep],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Hiệu quả 7 ngày',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (start != null && end != null)
                      Text(
                        '${AppFormatters.formatDate(start)} – ${AppFormatters.formatDate(end)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.brandPrimarySoft,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _DarkMetric(
                        label: 'Doanh thu',
                        value: AppFormatters.formatVnd(
                          sellerRecordNumber(revenue, 'grossRevenue'),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _DarkMetric(
                        label: 'Đơn hàng',
                        value: '$orderCount',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _DarkMetric(
                        label: 'Đánh giá',
                        value: sellerRecordNumber(rating, 'totalReviews') > 0
                            ? '${average.toStringAsFixed(1)} ★'
                            : '—',
                      ),
                    ),
                    Expanded(
                      child: _DarkMetric(
                        label: 'Giao thành công',
                        value: orderCount > 0 && deliveryRate is num
                            ? '${deliveryRate.toStringAsFixed(1)}%'
                            : '—',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
}

class _DarkMetric extends StatelessWidget {
  const _DarkMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.brandGoldSoft,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.brandPrimarySoft,
            ),
          ),
        ],
      );
}

class SellerInventoryCard extends ConsumerWidget {
  const SellerInventoryCard({super.key, this.expanded = false});
  final bool expanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SurfaceCard(
        padding: const EdgeInsets.all(14),
        child: ref.watch(sellerInventoryProvider).when(
              loading: () =>
                  const LoadingStateView(message: 'Đang kiểm tra tồn kho…'),
              error: (_, __) => ErrorStateView(
                message: 'Không thể tải cảnh báo sản phẩm.',
                onRetry: () => ref.invalidate(sellerInventoryProvider),
              ),
              data: (data) {
                final summary = sellerRecordGroup(data, 'summary');
                final variants = sellerRecordList(data, 'lowStockVariants');
                final batches = sellerRecordList(data, 'expiringBatches');
                final low = sellerRecordNumber(summary, 'lowStockCount');
                final out = sellerRecordNumber(summary, 'outOfStockCount');
                final shownVariants =
                    variants.take(expanded ? variants.length : 3).toList();
                final shownBatches = (expanded || variants.isEmpty)
                    ? batches.take(expanded ? batches.length : 3).toList()
                    : const <SellerRecord>[];

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSectionHeader(
                      title: 'Cảnh báo kho',
                      subtitle: '$low sắp hết · $out hết hàng',
                      actionLabel: expanded ? null : 'Xem tất cả',
                      onAction: expanded
                          ? null
                          : () => context.push('/seller/inventory'),
                    ),
                    if (shownVariants.isEmpty && shownBatches.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 12, bottom: 4),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 18,
                              color: AppColors.statusSuccess,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tồn kho và hạn dùng đang ổn định.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (shownVariants.isNotEmpty || shownBatches.isNotEmpty)
                      const SizedBox(height: 8),
                    for (final item in shownVariants)
                      _AlertTile(
                        item: item,
                        label: item['severity'] == 'OUT_OF_STOCK'
                            ? 'Hết hàng'
                            : 'Sắp hết',
                        detail:
                            '${sellerRecordText(item, 'variantName')} · Còn ${sellerRecordNumber(item, 'stock')}',
                        icon: Icons.inventory_2_outlined,
                        isDanger: item['severity'] == 'OUT_OF_STOCK',
                      ),
                    for (final item in shownBatches)
                      _AlertTile(
                        item: item,
                        label: item['severity'] == 'EXPIRED'
                            ? 'Hết hạn'
                            : 'Sắp hết hạn',
                        detail: 'Lô ${sellerRecordText(item, 'batchCode')}',
                        icon: Icons.event_busy_outlined,
                        isDanger: item['severity'] == 'EXPIRED',
                      ),
                  ],
                );
              },
            ),
      );
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({
    required this.item,
    required this.label,
    required this.detail,
    required this.icon,
    required this.isDanger,
  });

  final SellerRecord item;
  final String label;
  final String detail;
  final IconData icon;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    final color = isDanger ? AppColors.priceRed : AppColors.brandGoldDark;
    final soft =
        isDanger ? AppColors.statusDangerSoft : AppColors.statusWarningTint;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context
            .push('/seller/products/${sellerRecordText(item, 'productId')}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: soft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sellerRecordText(item, 'productName'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$label · $detail',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SellerInventoryScreen extends ConsumerWidget {
  const SellerInventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        backgroundColor: AppColors.surfaceCanvas,
        appBar: AppBar(
          title: const Text('Cảnh báo sản phẩm'),
          backgroundColor: AppColors.surfaceCanvas,
        ),
        body: RefreshIndicator(
          onRefresh: () async {
            try {
              ref.invalidate(sellerInventoryProvider);
              await ref.read(sellerInventoryProvider.future);
            } catch (_) {
              // The card renders the error state.
            }
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: const [SellerInventoryCard(expanded: true)],
          ),
        ),
      );
}
