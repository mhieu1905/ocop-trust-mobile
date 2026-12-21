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

class SellerChannelScreen extends ConsumerWidget {
  const SellerChannelScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopName =
        ref.watch(sellerApplicationStatusProvider).valueOrNull?.shop?.name;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title:
              Text(shopName?.isNotEmpty == true ? shopName! : 'Kênh Người bán'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Sản phẩm'), Tab(text: 'Đơn bán')],
          ),
        ),
        body: TabBarView(
          children: [
            _SellerList<SellerProduct>(
              statuses: sellerProductStatuses,
              isProducts: true,
              pageProvider: sellerProductsProvider.call,
              itemBuilder: _productTile,
            ),
            _SellerList<OrderModel>(
              statuses: sellerOrderStatuses,
              pageProvider: sellerOrdersProvider.call,
              itemBuilder: _orderTile,
            ),
          ],
        ),
      ),
    );
  }
}

Widget _productTile(BuildContext context, SellerProduct entry) {
  final product = entry.product;
  return ListTile(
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
    subtitle: Text(sellerProductStatuses[entry.status] ?? 'Chưa rõ trạng thái'),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => context.push('/seller/products/${product.id}'),
  );
}

Widget _orderTile(BuildContext context, OrderModel order) {
  return ListTile(
    title: Text(order.orderNo),
    subtitle: Text(
      '${sellerOrderStatuses[order.orderStatus] ?? order.statusLabel} · '
      '${AppFormatters.formatDate(order.createdAt)}\n'
      '${AppFormatters.formatVnd(order.totalAmount)}',
    ),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => context.push('/seller/orders/${order.id}'),
  );
}

class _SellerList<T> extends ConsumerStatefulWidget {
  const _SellerList({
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

  @override
  ConsumerState<_SellerList<T>> createState() => _SellerListState<T>();
}

class _SellerListState<T> extends ConsumerState<_SellerList<T>> {
  int _page = 1;
  String? _status;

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
