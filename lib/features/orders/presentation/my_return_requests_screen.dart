import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../data/orders_api.dart';

class MyReturnRequestsScreen extends ConsumerStatefulWidget {
  const MyReturnRequestsScreen({super.key});

  @override
  ConsumerState<MyReturnRequestsScreen> createState() =>
      _MyReturnRequestsScreenState();
}

class _MyReturnRequestsScreenState
    extends ConsumerState<MyReturnRequestsScreen> {
  int _page = 1;

  @override
  Widget build(BuildContext context) {
    final provider = myReturnRequestsProvider(_page);
    return Scaffold(
      appBar: AppBar(title: const Text('Trả hàng và hoàn tiền')),
      body: ref.watch(provider).when(
            loading: () => const LoadingStateView(),
            error: (_, __) => ErrorStateView(
              message: 'Không thể tải yêu cầu trả hàng và hoàn tiền.',
              onRetry: () => ref.invalidate(provider),
            ),
            data: (result) {
              if (result.items.isEmpty && _page == 1) {
                return EmptyStateView(
                  icon: Icons.assignment_return_outlined,
                  title: 'Chưa có yêu cầu',
                  subtitle:
                      'Các yêu cầu trả hàng và hoàn tiền của bạn sẽ xuất hiện tại đây.',
                  actionLabel: 'Xem đơn mua',
                  onAction: () => context.push('/orders'),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => ref.refresh(provider.future),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final request in result.items)
                      Card(
                        child: ListTile(
                          title: Text(request.requestTypeLabel),
                          subtitle: Text(
                            [
                              if (request.orderNo case final orderNo?)
                                'Đơn $orderNo',
                              request.statusLabel,
                              if (request.createdAt case final date?)
                                AppFormatters.formatDate(date),
                            ].join(' • '),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            await context
                                .push('/return-requests/${request.id}');
                            if (mounted) ref.invalidate(provider);
                          },
                        ),
                      ),
                    if (_page > 1 || result.hasNextPage)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton(
                            onPressed: _page > 1
                                ? () => setState(() => _page--)
                                : null,
                            child: const Text('Trang trước'),
                          ),
                          Text('Trang $_page'),
                          TextButton(
                            onPressed: result.hasNextPage
                                ? () => setState(() => _page++)
                                : null,
                            child: const Text('Trang sau'),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
    );
  }
}

class MyReturnRequestDetailScreen extends ConsumerWidget {
  const MyReturnRequestDetailScreen({super.key, required this.requestId});

  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = myReturnRequestProvider(requestId);
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết yêu cầu')),
      body: ref.watch(provider).when(
            loading: () => const LoadingStateView(),
            error: (_, __) => ErrorStateView(
              message: 'Không thể tải chi tiết yêu cầu.',
              onRetry: () => ref.invalidate(provider),
            ),
            data: (request) => RefreshIndicator(
              onRefresh: () async => ref.refresh(provider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Text(
                          request.requestTypeLabel,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          request.statusLabel,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (request.orderNo case final orderNo?)
                          Text('Đơn $orderNo'),
                        if (request.createdAt case final date?)
                          Text('Ngày gửi · ${AppFormatters.formatDate(date)}'),
                        Text('Lý do · ${request.reasonLabel}'),
                        if (request.description case final description?
                            when description.isNotEmpty)
                          Text(description),
                        Text(
                          'Số tiền yêu cầu · ${AppFormatters.formatVnd(request.requestedAmount)}',
                        ),
                        if (request.refundAmount case final amount?)
                          Text(
                            'Số tiền được duyệt · ${AppFormatters.formatVnd(amount)}',
                          ),
                        if (request.sellerNote case final note?
                            when note.isNotEmpty)
                          Text('Phản hồi của gian hàng · $note'),
                        if (request.adminNote case final note?
                            when note.isNotEmpty)
                          Text('Phản hồi của sàn · $note'),
                        if (request.returnShippingCode case final code?
                            when code.isNotEmpty)
                          Text('Mã gửi trả hàng · $code'),
                      ],
                    ),
                  ),
                  if (request.orderId case final orderId?
                      when orderId.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () async {
                        await context.push('/orders/$orderId');
                        if (context.mounted) ref.invalidate(provider);
                      },
                      child: const Text('Xem đơn mua'),
                    ),
                  ],
                ],
              ),
            ),
          ),
    );
  }
}
