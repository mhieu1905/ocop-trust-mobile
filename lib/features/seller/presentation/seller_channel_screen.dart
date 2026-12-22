import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orders/data/order_models.dart';
import '../../seller_onboarding/data/seller_onboarding_api.dart';
import '../data/seller_channel_api.dart';

const sellerProductStatuses = {
  'DRAFT': 'Bản nháp',
  'PENDING_REVIEW': 'Chờ duyệt',
  'APPROVED': 'Đang bán',
  'REJECTED': 'Bị từ chối',
  'HIDDEN': 'Đã ẩn',
};

const sellerOrderStatuses = {
  'PENDING': 'Chờ xác nhận',
  'CONFIRMED': 'Đã xác nhận',
  'PROCESSING': 'Chờ lấy hàng',
  'SHIPPED': 'Đang giao',
  'DELIVERED': 'Đã giao',
  'COMPLETED': 'Hoàn thành',
  'CANCELLED': 'Đã hủy',
};

class SellerAccess extends ConsumerWidget {
  const SellerAccess({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(authControllerProvider.select((value) => value.user)) ==
        null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kênh Người bán')),
        body: EmptyStateView(
          icon: Icons.person_outline,
          title: 'Vui lòng đăng nhập',
          subtitle: 'Đăng nhập để quản lý gian hàng của bạn.',
          actionLabel: 'Đăng nhập',
          onAction: () => context.push('/login'),
        ),
      );
    }

    final status = ref.watch(sellerApplicationStatusProvider);
    if (status.valueOrNull?.canAccessSellerChannel == true &&
        !status.isLoading &&
        !status.hasError) {
      return child;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Kênh Người bán')),
      body: status.when(
        skipLoadingOnRefresh: false,
        loading: () => const LoadingStateView(),
        error: (_, __) => ErrorStateView(
          message: 'Không thể kiểm tra trạng thái gian hàng.',
          onRetry: () => ref.invalidate(sellerApplicationStatusProvider),
        ),
        data: (_) => EmptyStateView(
          icon: Icons.storefront_outlined,
          title: 'Gian hàng chưa đủ điều kiện hoạt động',
          subtitle: 'Bạn có thể kiểm tra trạng thái trong hồ sơ gian hàng.',
          actionLabel: 'Xem hồ sơ',
          onAction: () => context.push('/seller/onboarding'),
        ),
      ),
    );
  }
}

class SellerChannelScreen extends ConsumerStatefulWidget {
  const SellerChannelScreen({super.key});

  @override
  ConsumerState<SellerChannelScreen> createState() =>
      _SellerChannelScreenState();
}

class _SellerChannelScreenState extends ConsumerState<SellerChannelScreen> {
  int _section = 0;
  String? _orderStatus;
  int _orderFilterRevision = 0;

  void _showOrders(String? status) => setState(() {
        _orderStatus = status;
        _orderFilterRevision++;
        _section = 2;
      });

  @override
  Widget build(BuildContext context) {
    final shopName =
        ref.watch(sellerApplicationStatusProvider).valueOrNull?.shop?.name;
    return Scaffold(
      backgroundColor: AppColors.surfaceCanvas,
      appBar: AppBar(title: const Text('Kênh người bán')),
      body: switch (_section) {
        1 => _SellerList<SellerProduct>(
            statuses: sellerProductStatuses,
            isProducts: true,
            pageProvider: sellerProductsProvider.call,
            itemBuilder: _productTile,
          ),
        2 => _SellerList<OrderModel>(
            key: ValueKey(_orderFilterRevision),
            statuses: sellerOrderStatuses,
            initialStatus: _orderStatus,
            pageProvider: sellerOrdersProvider.call,
            itemBuilder: _orderTile,
          ),
        _ => _SellerOverview(
            shopName: shopName,
            onProducts: () => setState(() => _section = 1),
            onOrders: _showOrders,
          ),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _section,
        onDestinationSelected: (index) {
          if (index == _section) return;
          if (index == 2) {
            _showOrders(null);
          } else {
            setState(() => _section = index);
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Tổng quan',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            label: 'Sản phẩm',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Đơn bán',
          ),
        ],
      ),
    );
  }
}

class _SellerOverview extends ConsumerWidget {
  const _SellerOverview({
    required this.shopName,
    required this.onProducts,
    required this.onOrders,
  });

  final String? shopName;
  final VoidCallback onProducts;
  final ValueChanged<String?> onOrders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentProvider = sellerOrdersProvider((page: 1, status: null));
    final recent = ref.watch(recentProvider);
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(sellerOrdersProvider);
        await ref
            .read(recentProvider.future)
            .then<void>((_) {}, onError: (Object _) {});
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          SurfaceCard(
            color: AppColors.brandPrimaryDeep,
            borderColor: AppColors.brandPrimary,
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: AppColors.brandPrimarySoft,
                  foregroundColor: AppColors.brandPrimary,
                  child: Icon(Icons.storefront_rounded),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    shopName?.trim().isNotEmpty == true
                        ? shopName!
                        : 'Gian hàng của bạn',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => context.push('/seller/products/new'),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Thêm sản phẩm'),
          ),
          OutlinedButton.icon(
            onPressed: onProducts,
            icon: const Icon(Icons.inventory_2_outlined),
            label: const Text('Quản lý sản phẩm'),
          ),
          const SizedBox(height: 16),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppSectionHeader(title: 'Đơn cần xử lý'),
                const SizedBox(height: 8),
                for (final (status, label, icon) in const [
                  ('PENDING', 'Chờ xác nhận', Icons.fact_check_outlined),
                  ('CONFIRMED', 'Chờ đóng gói', Icons.inventory_2_outlined),
                  ('PROCESSING', 'Chờ lấy hàng', Icons.local_shipping_outlined),
                ])
                  _OrderQueueTile(
                    status: status,
                    label: label,
                    icon: icon,
                    onTap: () => onOrders(status),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          AppSectionHeader(
            title: 'Đơn bán gần đây',
            actionLabel: 'Xem tất cả',
            onAction: () => onOrders(null),
          ),
          const SizedBox(height: 8),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: recent.when(
              loading: () => const LoadingStateView(),
              error: (_, __) => ErrorStateView(
                message: 'Không thể tải đơn bán.',
                onRetry: () => ref.invalidate(recentProvider),
              ),
              data: (page) => page.items.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.receipt_long_outlined,
                      title: 'Chưa có đơn bán',
                      subtitle: 'Đơn mới của gian hàng sẽ xuất hiện tại đây.',
                    )
                  : Column(
                      children: [
                        for (final order in page.items.take(3))
                          _orderTile(context, order),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderQueueTile extends ConsumerWidget {
  const _OrderQueueTile({
    required this.status,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String status;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(sellerOrdersProvider((page: 1, status: status)));
    final data = page.valueOrNull;
    final count = data?.total ??
        (data == null || data.hasNext ? null : data.items.length);

    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: CircleAvatar(
          backgroundColor: AppColors.brandPrimarySoft,
          foregroundColor: AppColors.brandPrimary,
          child: Icon(icon, size: 20),
        ),
        title: Text(label),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (count != null)
              StatusPill(
                label: '$count',
                backgroundColor: AppColors.brandPrimarySoft,
                foregroundColor: AppColors.brandPrimary,
              ),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

Widget _productTile(BuildContext context, SellerProduct entry) {
  final product = entry.product;
  return Material(
    type: MaterialType.transparency,
    child: ListTile(
      leading: product.mediaUrls.isEmpty
          ? const Icon(Icons.inventory_2_outlined)
          : ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CachedNetworkImage(
                imageUrl: product.mediaUrls.first,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => const Icon(Icons.image_outlined),
              ),
            ),
      title: Text(product.name),
      subtitle:
          Text(sellerProductStatuses[entry.status] ?? 'Chưa rõ trạng thái'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('/seller/products/${product.id}'),
    ),
  );
}

Widget _orderTile(BuildContext context, OrderModel order) {
  return Material(
    type: MaterialType.transparency,
    child: ListTile(
      title: Text(order.orderNo),
      subtitle: Text(
        '${sellerOrderStatuses[order.orderStatus] ?? order.statusLabel} · '
        '${AppFormatters.formatDate(order.createdAt)}\n'
        '${AppFormatters.formatVnd(order.totalAmount)}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('/seller/orders/${order.id}'),
    ),
  );
}

class _SellerList<T> extends ConsumerStatefulWidget {
  const _SellerList({
    super.key,
    this.initialStatus,
    required this.statuses,
    required this.pageProvider,
    required this.itemBuilder,
    this.isProducts = false,
  });

  final Map<String, String> statuses;
  final ProviderListenable<AsyncValue<SellerPage<T>>> Function(
    SellerPageRequest,
  ) pageProvider;
  final Widget Function(BuildContext, T) itemBuilder;
  final bool isProducts;
  final String? initialStatus;

  @override
  ConsumerState<_SellerList<T>> createState() => _SellerListState<T>();
}

class _SellerListState<T> extends ConsumerState<_SellerList<T>> {
  int _page = 1;
  late String? _status = widget.initialStatus;

  @override
  Widget build(BuildContext context) {
    final provider = widget.pageProvider((page: _page, status: _status));
    final page = ref.watch(provider);
    void refresh() {
      if (widget.isProducts) {
        ref.invalidate(sellerProductsProvider);
      } else {
        ref.invalidate(sellerOrdersProvider);
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _status ?? '',
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Trạng thái'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Tất cả')),
                    for (final entry in widget.statuses.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    _status = value?.isEmpty == true ? null : value;
                    _page = 1;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Làm mới',
                onPressed: refresh,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
        if (widget.isProducts)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => context.push('/seller/products/new'),
                icon: const Icon(Icons.add),
                label: const Text('Thêm sản phẩm'),
              ),
            ),
          ),
        Expanded(
          child: page.when(
            loading: () => const LoadingStateView(),
            error: (error, _) => ErrorStateView(
              message: error is ApiException && error.statusCode == 403
                  ? 'Không thể truy cập Kênh Người bán. Nếu gian hàng vừa được '
                      'duyệt, hãy đăng nhập lại để cập nhật quyền.'
                  : widget.isProducts
                      ? 'Không thể tải sản phẩm của gian hàng.'
                      : 'Không thể tải đơn bán.',
              onRetry: refresh,
            ),
            data: (result) => Column(
              children: [
                Expanded(
                  child: result.items.isEmpty
                      ? EmptyStateView(
                          icon: widget.isProducts
                              ? Icons.inventory_2_outlined
                              : Icons.receipt_long_outlined,
                          subtitle: 'Không có kết quả cho trạng thái đã chọn.',
                          title: widget.isProducts
                              ? 'Chưa có sản phẩm'
                              : 'Chưa có đơn bán',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: result.items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) => SurfaceCard(
                            padding: EdgeInsets.zero,
                            borderColor: AppColors.borderSubtle,
                            child: widget.itemBuilder(
                              context,
                              result.items[index],
                            ),
                          ),
                        ),
                ),
                if (_page > 1 || result.hasNext)
                  SafeArea(
                    top: false,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Trang trước',
                          onPressed:
                              _page > 1 ? () => setState(() => _page--) : null,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Text('Trang $_page'),
                        IconButton(
                          tooltip: 'Trang sau',
                          onPressed: result.hasNext
                              ? () => setState(() => _page++)
                              : null,
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
