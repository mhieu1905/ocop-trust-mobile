import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/core/network/api_exception.dart';
import 'package:ocop_trust_mobile/features/orders/data/order_models.dart';
import 'package:ocop_trust_mobile/features/orders/data/orders_api.dart';
import 'package:ocop_trust_mobile/features/orders/presentation/order_detail_screen.dart';

void main() {
  Future<void> pumpOrder(
    WidgetTester tester,
    Future<OrderModel> Function() loadOrder,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderDetailProvider.overrideWith((ref, id) => loadOrder()),
          orderTrackingProvider.overrideWith((ref, id) async => []),
        ],
        child: const MaterialApp(home: OrderDetailScreen(orderId: 'order')),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('aligns all lifecycle markers when labels wrap', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(550, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpOrder(tester, () async {
      return OrderModel.fromJson({'orderStatus': 'PROCESSING'});
    });

    expect(
      tester.getSize(find.text('Hoàn thành')).height,
      greaterThan(tester.getSize(find.text('Đã giao')).height),
    );
    final reached = find.byIcon(Icons.check_rounded);
    final upcoming = find.byIcon(Icons.circle);
    expect(reached, findsNWidgets(3));
    expect(upcoming, findsNWidgets(3));
    final centerY = tester.getCenter(reached.first).dy;
    for (var index = 0; index < 3; index++) {
      expect(tester.getCenter(reached.at(index)).dy, centerY);
      expect(tester.getCenter(upcoming.at(index)).dy, centerY);
    }
  });

  testWidgets('localizes the stored PayOS expiration cancellation reason', (
    tester,
  ) async {
    await pumpOrder(tester, () async {
      return OrderModel.fromJson({
        'orderStatus': 'CANCELLED',
        'cancelledReason': 'Auto-cancelled due to payment expiration (PayOS)',
      });
    });

    expect(
      find.textContaining('hết thời hạn thanh toán qua PayOS'),
      findsOneWidget,
    );
    expect(find.textContaining('Auto-cancelled'), findsNothing);
    expect(find.text('Hành trình vận đơn ViettelPost'), findsNothing);
  });

  testWidgets('shows a localized API error and a retry action', (tester) async {
    await pumpOrder(tester, () async {
      throw const ApiException(
        message: 'Order not found',
        errorCode: 'ORDER_NOT_FOUND',
      );
    });

    expect(find.text('Không tìm thấy đơn hàng.'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
  });
}
