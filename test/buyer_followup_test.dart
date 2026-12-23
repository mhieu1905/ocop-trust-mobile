import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/core/network/api_client.dart';
import 'package:ocop_trust_mobile/core/network/paginated_list_controller.dart';
import 'package:ocop_trust_mobile/features/checkout/data/checkout_api.dart';
import 'package:ocop_trust_mobile/features/checkout/data/checkout_models.dart';
import 'package:ocop_trust_mobile/features/checkout/presentation/payos_payment_screen.dart';
import 'package:ocop_trust_mobile/features/orders/data/order_models.dart';
import 'package:ocop_trust_mobile/features/orders/data/orders_api.dart';

void main() {
  testWidgets('manual payment check joins an in-flight status refresh',
      (tester) async {
    final api = _PaymentApi()..pendingResponse = Completer<void>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [checkoutApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          home: PayOsPaymentScreen(
            checkoutResult: CheckoutResponseModel.fromJson({
              'paymentMethod': 'PAYOS',
              'orders': [
                {'id': 'one'},
              ],
            }),
          ),
        ),
      ),
    );
    await tester.pump();
    final checkButton = find.textContaining('Kiểm tra ngay');
    await tester.ensureVisible(checkButton);
    await tester.tap(checkButton);
    api.pendingResponse!.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(api.calls, 1);
    expect(
      find.textContaining('Hệ thống chưa ghi nhận giao dịch'),
      findsOneWidget,
    );
  });

  testWidgets('a confirmed payment refreshes the order list', (tester) async {
    final api = _PaymentApi();
    int reads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          checkoutApiProvider.overrideWithValue(api),
          myOrdersProvider.overrideWith(
            () => PaginatedListController<OrderModel, String?>(
              (_, __) => (_) async {
                reads++;
                return (items: <OrderModel>[], hasNextPage: false);
              },
              (order) => order.id,
            ),
          ),
        ],
        child: Consumer(
          builder: (context, ref, child) {
            ref.watch(myOrdersProvider(null));
            return child!;
          },
          child: MaterialApp(
            home: PayOsPaymentScreen(
              checkoutResult: CheckoutResponseModel.fromJson({
                'paymentMethod': 'PAYOS',
                'orders': [
                  {'id': 'one'},
                ],
              }),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(reads, 1);
    api.paymentStatus = 'PAID';
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    await tester.pump();
    expect(find.text('Thanh toán thành công!'), findsOneWidget);
    expect(reads, 2);
  });

  test('a withdrawn request does not block another eligible return', () {
    final order = OrderModel.fromJson({
      'orderStatus': 'DELIVERED',
      'returnRequest': {'id': 'withdrawn', 'status': 'CANCELLED'},
    });
    expect(order.canCreateReturnRequest, isTrue);
  });

  testWidgets('refreshes on resume and stops polling a late payment',
      (tester) async {
    final api = _PaymentApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [checkoutApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          home: PayOsPaymentScreen(
            checkoutResult: CheckoutResponseModel.fromJson({
              'paymentMethod': 'PAYOS',
              'orders': [
                {
                  'id': 'one',
                  'orderStatus': 'PENDING',
                  'paymentStatus': 'PENDING',
                },
              ],
            }),
          ),
        ),
      ),
    );
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    api.paymentStatus = 'REFUND_PENDING';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(find.text('Đang hoàn tiền'), findsOneWidget);
    final calls = api.calls;
    await tester.pump(const Duration(seconds: 12));
    expect(api.calls, calls);
  });

  test('does not offer a return after the 48 hour window', () {
    final order = OrderModel.fromJson({
      'orderStatus': 'DELIVERED',
      'deliveredAt': DateTime.now()
          .subtract(const Duration(hours: 49))
          .toIso8601String(),
    });
    expect(order.canCreateReturnRequest, isFalse);
  });

  testWidgets('hides payment actions when the order has expired',
      (tester) async {
    final api = _PaymentApi()..expired = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [checkoutApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          home: PayOsPaymentScreen(
            checkoutResult: CheckoutResponseModel.fromJson({
              'paymentMethod': 'PAYOS',
              'paymentUrl': 'https://example.com/payment',
              'orders': [
                {'id': 'one'},
              ],
            }),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Đã hết hạn thanh toán'), findsOneWidget);
    expect(find.text('Mở trang thanh toán PayOS'), findsNothing);
  });

  test('loads return requests and derives the next page from the total',
      () async {
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            expect(options.path, '/me/return-requests');
            expect(options.queryParameters['page'], 2);
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                data: {
                  'data': [
                    {
                      'id': 'return',
                      'order': {'orderNo': 'OCOP-123'},
                    },
                  ],
                  'pagination': {'total': 41, 'currentPage': 2, 'perPage': 20},
                },
              ),
            );
          },
        ),
      );
    final page =
        await OrdersApi(ApiClient(dio: dio)).getMyReturnRequests(page: 2);
    expect(page.items.single.orderNo, 'OCOP-123');
    expect(page.hasNextPage, isTrue);
  });

  test('parses decimal amounts from a return request response', () {
    final request = ReturnRequestSummaryModel.fromJson({
      'id': 'return',
      'requestedAmount': '12000.00',
      'refundAmount': '10000.00',
    });
    expect(request.requestedAmount, 12000);
    expect(request.refundAmount, 10000);
  });
}

class _PaymentApi extends CheckoutApi {
  _PaymentApi() : super(_UnusedApiClient());

  String paymentStatus = 'PENDING';
  int calls = 0;
  bool expired = false;
  Completer<void>? pendingResponse;

  @override
  Future<CheckoutOrderSummary> getOrderStatus(String orderId) async {
    calls++;
    await pendingResponse?.future;
    return CheckoutOrderSummary.fromJson({
      'id': orderId,
      'orderStatus': switch (paymentStatus) {
        'PAID' => 'CONFIRMED',
        'PENDING' when !expired => 'PENDING',
        _ => 'CANCELLED',
      },
      if (expired)
        'cancelledReason': 'Auto-cancelled due to payment expiration (PayOS)',
      'paymentStatus': paymentStatus,
    });
  }
}

class _UnusedApiClient implements ApiClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
