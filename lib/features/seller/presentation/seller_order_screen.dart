import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../orders/data/order_models.dart';
import '../../orders/data/orders_api.dart';
import '../data/seller_channel_api.dart';
import 'seller_channel_screen.dart';

class SellerOrderScreen extends ConsumerStatefulWidget {
  const SellerOrderScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<SellerOrderScreen> createState() => _SellerOrderScreenState();
}

class _SellerOrderScreenState extends ConsumerState<SellerOrderScreen> {
  bool _busy = false;

  void _refresh() {
    ref.invalidate(sellerOrderProvider(widget.id));
    ref.invalidate(orderTrackingProvider(widget.id));
    ref.invalidate(sellerOrdersProvider);
  }

  Future<void> _update(
    String status, {
    String? reason,
    Map<String, String> batches = const {},
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(sellerChannelApiProvider).updateOrder(
            widget.id,
            status,
            reason: reason,
            batches: batches,
          );
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã cập nhật đơn bán.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.errorCode == 'INVALID_ORDER_STATUS_TRANSITION' ||
          error.errorCode == 'ORDER_STATUS_CHANGED') {
        _refresh();
      }
      final message = switch (error.errorCode) {
        'INVALID_ORDER_STATUS_TRANSITION' ||
        'ORDER_STATUS_CHANGED' =>
          'Đơn đã thay đổi hoặc bước này không còn khả dụng.',
        'SHIPPING_CREATE_FAILED' =>
          'Không thể tạo vận đơn. Vui lòng kiểm tra địa chỉ lấy hàng rồi thử lại.',
        'BATCH_PRODUCT_MISMATCH' ||
        'BATCH_REVOKED_CANNOT_ASSIGN' ||
        'BATCH_NOT_FOUND' =>
          'Lô đã chọn không còn hợp lệ. Vui lòng chọn lại.',
        _ => 'Không thể cập nhật đơn bán. Vui lòng thử lại.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    var reason = '';
    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Hủy đơn bán'),
          content: TextField(
            autofocus: true,
            maxLines: 3,
            onChanged: (value) => setDialogState(() => reason = value.trim()),
            decoration: const InputDecoration(labelText: 'Lý do hủy đơn'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              onPressed: reason.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(reason),
              child: const Text('Xác nhận hủy'),
            ),
          ],
        ),
      ),
    );
    if (mounted && result != null) await _update('CANCELLED', reason: result);
  }

  Future<void> _pack(OrderModel order) async {
    final batches = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _PackOrderSheet(order: order),
    );
    if (mounted && batches != null) {
      await _update('PROCESSING', batches: batches);
    }
  }

  Future<void> _openTracking(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return;
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      // The platform may have no browser available.
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể mở liên kết vận chuyển.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(sellerOrderProvider(widget.id));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết đơn bán'),
        actions: [
          IconButton(
            tooltip: 'Làm mới đơn bán',
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: async.when(
        loading: () => const LoadingStateView(),
        error: (_, __) => ErrorStateView(
          message: 'Không thể tải thông tin đơn bán.',
          onRetry: _refresh,
        ),
        data: _buildOrder,
      ),
    );
  }

  Widget _buildOrder(OrderModel order) {
    final paidOrCod = order.paymentMethod != 'PAYOS' || order.isPaid;
    final pending = order.orderStatus == 'PENDING';
    final confirmed = order.orderStatus == 'CONFIRMED';
    final processing = order.orderStatus == 'PROCESSING';
    final address = order.shippingAddressSnapshot;
    final titleStyle = Theme.of(context).textTheme.titleMedium;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(order.orderNo, style: titleStyle),
              Text(sellerOrderStatuses[order.orderStatus] ?? order.statusLabel),
              Text(AppFormatters.formatDateTime(order.createdAt)),
              if (order.isPreOrder) ...[
                const SizedBox(height: 6),
                Text(
                  order.expectedShipDate != null
                      ? 'Đơn đặt trước · Dự kiến gửi ${order.expectedShipDate} (${order.preOrderLeadDays ?? 2} ngày)'
                      : 'Đơn đặt trước · Chuẩn bị ${order.preOrderLeadDays ?? 2} ngày',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                '${order.paymentMethod == 'COD' ? 'Thanh toán khi nhận hàng' : 'PayOS'} · ${order.paymentStatusLabel}',
              ),
              Text(
                'Tổng thanh toán: ${AppFormatters.formatVnd(order.totalAmount)}',
              ),
              if (order.cancelledReasonLabel case final reason?)
                Text('Lý do hủy: $reason'),
            ],
          ),
        ),
        if (address != null) ...[
          const SizedBox(height: 12),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Người nhận', style: titleStyle),
                Text('${address.recipientName} · ${address.phone}'),
                Text(address.fullAddress),
                if (order.buyerNote?.isNotEmpty == true)
                  Text('Ghi chú: ${order.buyerNote}'),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sản phẩm', style: titleStyle),
              for (final item in order.items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: SellerOrderThumbnail(productId: item.productId),
                  title: Text(item.productName),
                  subtitle: Text(
                    '${item.variantTitle} × ${item.quantity} · '
                    '${AppFormatters.formatVnd(item.totalPrice)}'
                    '${item.batchCodeSnapshot == null ? '' : '\nLô: ${item.batchCodeSnapshot}'}',
                  ),
                ),
            ],
          ),
        ),
        if (order.shippingOrderCode?.isNotEmpty == true) ...[
          const SizedBox(height: 12),
          _TrackingCard(order: order, openTracking: _openTracking),
        ],
        if (pending || confirmed || processing) ...[
          const SizedBox(height: 16),
          if (_busy) const LinearProgressIndicator(),
          if (!paidOrCod && (pending || confirmed))
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Chờ người mua thanh toán qua PayOS để xử lý đơn.'),
            ),
          if (paidOrCod && pending)
            FilledButton(
              onPressed: _busy ? null : () => _update('CONFIRMED'),
              child: const Text('Xác nhận đơn'),
            ),
          if (paidOrCod && confirmed)
            FilledButton(
              onPressed: _busy ? null : () => _pack(order),
              child: const Text('Đóng gói và tạo vận đơn'),
            ),
          OutlinedButton(
            onPressed: _busy ? null : _cancel,
            child: const Text('Hủy đơn'),
          ),
        ],
      ],
    );
  }
}

class _TrackingCard extends ConsumerWidget {
  const _TrackingCard({required this.order, required this.openTracking});

  final OrderModel order;
  final ValueChanged<String> openTracking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = orderTrackingProvider(order.id);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hành trình vận đơn',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text('Mã vận đơn: ${order.shippingOrderCode}'),
          if (order.shippingTrackingUrl?.isNotEmpty == true)
            TextButton.icon(
              onPressed: () => openTracking(order.shippingTrackingUrl!),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Tra cứu trên cổng vận chuyển'),
            ),
          ref.watch(provider).when(
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => TextButton(
                  onPressed: () => ref.invalidate(provider),
                  child: const Text('Không thể tải hành trình. Thử lại'),
                ),
                data: (events) => events.isEmpty
                    ? const Text('Chưa có cập nhật từ đơn vị vận chuyển.')
                    : Column(
                        children: [
                          for (final event in events)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                event.statusName ??
                                    'Trạng thái ${event.statusCode}',
                              ),
                              subtitle: Text(
                                [
                                  event.note,
                                  event.locationName,
                                  if (event.eventAt != null)
                                    AppFormatters.formatDateTime(
                                      event.eventAt!,
                                    ),
                                ]
                                    .whereType<String>()
                                    .where((value) => value.isNotEmpty)
                                    .join('\n'),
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

class _PackOrderSheet extends ConsumerStatefulWidget {
  const _PackOrderSheet({required this.order});

  final OrderModel order;

  @override
  ConsumerState<_PackOrderSheet> createState() => _PackOrderSheetState();
}

class _PackOrderSheetState extends ConsumerState<_PackOrderSheet> {
  final _selection = <String, String>{};

  @override
  Widget build(BuildContext context) {
    final items = widget.order.items;
    final products = {
      for (final item in items)
        item.productId: ref.watch(sellerBatchesProvider(item.productId)),
    };
    final loading = products.values.any((value) => value.isLoading);
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: 0.8,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(
              'Đóng gói và tạo vận đơn',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Bạn có thể gắn lô sản xuất cho từng mặt hàng trước khi tạo vận đơn.',
            ),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: products[item.productId]!.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => ListTile(
                    title: Text(item.productName),
                    subtitle: const Text('Không thể tải danh sách lô.'),
                    trailing: TextButton(
                      onPressed: () =>
                          ref.invalidate(sellerBatchesProvider(item.productId)),
                      child: const Text('Thử lại'),
                    ),
                  ),
                  data: (batches) => DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _selection[item.id] ?? '',
                    decoration: InputDecoration(
                      labelText: '${item.productName} · ${item.variantTitle}',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Không gắn lô'),
                      ),
                      for (final batch in batches)
                        DropdownMenuItem(
                          value: batch.id,
                          child: Text(batch.code),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null || value.isEmpty) {
                        _selection.remove(item.id);
                      } else {
                        _selection[item.id] = value;
                      }
                    },
                  ),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed:
                  loading ? null : () => Navigator.of(context).pop(_selection),
              child: const Text('Xác nhận đóng gói'),
            ),
          ],
        ),
      ),
    );
  }
}
