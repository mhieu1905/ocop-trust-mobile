import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/core/network/api_client.dart';
import 'package:ocop_trust_mobile/features/auth/data/auth_models.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/auth_controller.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_models.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/catalog_providers.dart';
import 'package:ocop_trust_mobile/features/orders/data/order_models.dart';
import 'package:ocop_trust_mobile/features/seller/data/seller_channel_api.dart';
import 'package:ocop_trust_mobile/features/seller/presentation/seller_channel_screen.dart';
import 'package:ocop_trust_mobile/features/seller/presentation/seller_order_screen.dart';
import 'package:ocop_trust_mobile/features/seller/presentation/seller_product_screen.dart';
import 'package:ocop_trust_mobile/features/seller_onboarding/data/seller_onboarding_api.dart';
import 'package:ocop_trust_mobile/features/seller_onboarding/data/seller_onboarding_models.dart';

void main() {
  testWidgets('blocks access when the approved shop is inactive',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_SellerAuth.new),
          sellerApplicationStatusProvider.overrideWith(
            (_) async => SellerApplicationStatusModel.fromJson({
              'hasProfile': true,
              'status': 'approved',
              'shop': {'id': 'shop', 'status': 'inactive'},
            }),
          ),
        ],
        child: const MaterialApp(
          home: SellerAccess(child: Text('Seller workspace')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gian hàng chưa đủ điều kiện hoạt động'), findsOneWidget);
    expect(find.text('Seller workspace'), findsNothing);
  });

  testWidgets('opens the channel for an approved active shop', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_SellerAuth.new),
          sellerApplicationStatusProvider.overrideWith(
            (_) async => SellerApplicationStatusModel.fromJson({
              'hasProfile': true,
              'status': 'approved',
              'shop': {'id': 'shop', 'status': 'active'},
            }),
          ),
        ],
        child: const MaterialApp(
          home: SellerAccess(child: Text('Seller workspace')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Seller workspace'), findsOneWidget);
  });

  testWidgets('validates product fields above the save action', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoriesProvider.overrideWith(
            (_) async => const [
              CategoryModel(id: 'category', name: 'Nông sản', slug: 'farm'),
            ],
          ),
        ],
        child: const MaterialApp(home: SellerProductEditor()),
      ),
    );
    await tester.pumpAndSettle();

    final save = find.text('Lưu bản nháp');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Vui lòng chọn danh mục.'), findsOneWidget);
    expect(find.text('Vui lòng chọn ngày.'), findsOneWidget);
  });

  testWidgets('unpaid PayOS orders cannot be confirmed', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sellerOrderProvider.overrideWith(
            (_, __) async => OrderModel.fromJson({
              'orderNo': 'ORD-001',
              'orderStatus': 'PENDING',
              'paymentMethod': 'PAYOS',
              'paymentStatus': 'UNPAID',
            }),
          ),
        ],
        child: const MaterialApp(home: SellerOrderScreen(id: 'order')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Xác nhận đơn'), findsNothing);
    expect(find.textContaining('Chờ người mua thanh toán'), findsOneWidget);
    expect(find.text('Hủy đơn'), findsOneWidget);
  });

  test('uses seller pagination and sends order item batch assignments',
      () async {
    final requests = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    addTearDown(dio.close);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: options.method == 'GET'
                  ? {
                      'data': [
                        {'id': 'order', 'orderNo': 'ORD-001'},
                      ],
                      'pagination': {
                        'total': 41,
                        'currentPage': 2,
                        'perPage': 20,
                      },
                    }
                  : {'data': <String, dynamic>{}},
            ),
          );
        },
      ),
    );
    final api = SellerChannelApi(ApiClient(dio: dio));

    final page = await api.orders((page: 2, status: 'CONFIRMED'));
    expect(page.items.single.orderNo, 'ORD-001');
    expect(page.hasNext, isTrue);
    expect(requests.first.path, '/seller/orders');
    expect(requests.first.queryParameters['status'], 'CONFIRMED');

    await api.updateOrder('order', 'PROCESSING', batches: {'item': 'batch'});
    expect(requests.last.path, '/seller/orders/order/status');
    expect(requests.last.method, 'PATCH');
    expect(requests.last.data, {
      'status': 'PROCESSING',
      'itemBatches': [
        {'orderItemId': 'item', 'batchId': 'batch'},
      ],
    });
  });
}

class _SellerAuth extends AuthController {
  @override
  AuthState build() => const AuthState(
        isInitialized: true,
        user: AuthUser(
          id: 'seller',
          email: 'seller@example.test',
          fullName: 'Seller',
          role: 'SELLER',
        ),
      );
}
