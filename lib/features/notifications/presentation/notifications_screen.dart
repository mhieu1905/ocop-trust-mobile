import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/load_more_footer.dart';
import '../../../shared/widgets/shimmer_skeleton.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../data/notification_api.dart';
import '../data/notification_models.dart';

/// Notification inbox screen connected to `/me/notifications/*`
/// with urgent Blockchain `BATCH_RECALLED` alert banner and deep actions.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _unreadOnly = false;
  bool _isMarkingAll = false;

  void _refresh() {
    ref.invalidate(notificationsListProvider(_unreadOnly));
    ref.read(unreadNotificationCountProvider.notifier).refresh();
  }

  Future<void> _markAllRead() async {
    setState(() => _isMarkingAll = true);
    try {
      await ref.read(notificationApiProvider).markAllAsRead();
      _refresh();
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
        setState(() => _isMarkingAll = false);
      }
    }
  }

  Future<void> _handleItemTap(NotificationModel item) async {
    if (!item.isRead) {
      try {
        await ref.read(notificationApiProvider).markAsRead(item.id);
        _refresh();
      } catch (_) {}
    }
    if (!mounted) {
      return;
    }
    if (item.orderId != null) {
      await context.push('/orders/${item.orderId}');
    } else if (item.batchHash != null) {
      await context.push('/traceability/batch/${item.batchHash}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final listProvider = notificationsListProvider(_unreadOnly);
    final listAsync = ref.watch(listProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông báo'),
        actions: [
          TextButton(
            onPressed: _isMarkingAll ? null : _markAllRead,
            child: const Text('Đọc tất cả'),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surfaceCard,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Row(
              children: [
                _FilterTabPill(
                  label: 'Tất cả',
                  selected: !_unreadOnly,
                  onTap: () => setState(() => _unreadOnly = false),
                ),
                const SizedBox(width: 8),
                _FilterTabPill(
                  label: 'Chưa đọc',
                  selected: _unreadOnly,
                  onTap: () => setState(() => _unreadOnly = true),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: listAsync.when(
              skipLoadingOnRefresh: false,
              loading: () => const CardListSkeleton(itemCount: 4),
              error: (error, _) => ErrorStateView(
                message: error is ApiException
                    ? error.message
                    : 'Không thể tải danh sách thông báo.',
                onRetry: _refresh,
              ),
              data: (page) {
                final items = page.items;
                if (items.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.notifications_none_rounded,
                    title: _unreadOnly
                        ? 'Không có thông báo chưa đọc'
                        : 'Chưa có thông báo nào',
                    subtitle:
                        'Các cập nhật đơn hàng, thanh toán và cảnh báo lô hàng sẽ hiển thị tại đây.',
                  );
                }

                return RefreshIndicator(
                  color: AppColors.brandPrimary,
                  onRefresh: () async => _refresh(),
                  child: ListView.separated(
                    key: ValueKey(_unreadOnly),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: items.length + (page.hasNextPage ? 1 : 0),
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index == items.length) {
                        return LoadMoreFooter(
                          isLoading: page.isLoadingMore,
                          hasError: page.loadMoreFailed,
                          onLoadMore: ref.read(listProvider.notifier).loadMore,
                        );
                      }
                      final item = items[index];
                      final isRecall = item.isBatchRecallAlert;

                      final cardColor = isRecall
                          ? AppColors.statusDangerSoft.withValues(alpha: 0.65)
                          : item.isRead
                              ? AppColors.surfaceCard
                              : AppColors.brandPrimaryTint;
                      final borderColor = isRecall
                          ? AppColors.statusDanger.withValues(alpha: 0.45)
                          : item.isRead
                              ? AppColors.borderSubtle
                              : AppColors.brandPrimary.withValues(alpha: 0.28);

                      return SurfaceCard(
                        padding: const EdgeInsets.all(14),
                        color: cardColor,
                        borderColor: borderColor,
                        onTap: (!item.isRead ||
                                item.orderId != null ||
                                item.batchHash != null)
                            ? () => _handleItemTap(item)
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: isRecall
                                        ? AppColors.statusDanger
                                        : item.isRead
                                            ? AppColors.surfaceMuted
                                            : AppColors.brandPrimary,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    isRecall
                                        ? Icons.gpp_bad_rounded
                                        : Icons.notifications_rounded,
                                    size: 19,
                                    color: (!isRecall && item.isRead)
                                        ? AppColors.textMuted
                                        : Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (isRecall) ...[
                                        const StatusPill(
                                          label: 'KHẨN CẤP • THU HỒI LÔ HÀNG',
                                          backgroundColor:
                                              AppColors.statusDanger,
                                          foregroundColor: Colors.white,
                                          icon: Icons.warning_amber_rounded,
                                        ),
                                        const SizedBox(height: 6),
                                      ],
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.title,
                                              style: TextStyle(
                                                fontWeight:
                                                    (isRecall || !item.isRead)
                                                        ? FontWeight.w800
                                                        : FontWeight.w600,
                                                fontSize: 14,
                                                color: isRecall
                                                    ? AppColors.statusDanger
                                                    : AppColors.textPrimary,
                                              ),
                                            ),
                                          ),
                                          if (!item.isRead)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              margin: const EdgeInsets.only(
                                                left: 6,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isRecall
                                                    ? AppColors.statusDanger
                                                    : AppColors.brandPrimary,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        item.body,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textSecondary,
                                          height: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        AppFormatters.formatDateTime(
                                          item.createdAt,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (isRecall &&
                                (item.orderId != null ||
                                    item.batchHash != null)) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (item.batchHash != null)
                                    FilledButton.tonalIcon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: AppColors.statusDanger,
                                        minimumSize: const Size(0, 34),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                      ),
                                      onPressed: () => context.push(
                                        '/traceability/batch/${item.batchHash}',
                                      ),
                                      icon: const Icon(
                                        Icons.qr_code_2_rounded,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Xem chứng thư thu hồi',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  if (item.orderId != null)
                                    FilledButton.tonalIcon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: AppColors.textPrimary,
                                        minimumSize: const Size(0, 34),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                      ),
                                      onPressed: () => context.push(
                                        '/orders/${item.orderId}',
                                      ),
                                      icon: const Icon(
                                        Icons.receipt_long_outlined,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Xem đơn hàng ảnh hưởng',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterTabPill extends StatelessWidget {
  const _FilterTabPill({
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
        duration: const Duration(milliseconds: 170),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandPrimary : AppColors.surfaceCanvas,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.brandPrimary : AppColors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
