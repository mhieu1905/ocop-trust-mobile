import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/app/theme/app_colors.dart';
import 'package:ocop_trust_mobile/app/theme/app_theme.dart';
import 'package:ocop_trust_mobile/core/network/paginated_list_controller.dart';
import 'package:ocop_trust_mobile/core/utils/formatters.dart';
import 'package:ocop_trust_mobile/features/auth/data/auth_models.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/auth_controller.dart';
import 'package:ocop_trust_mobile/features/checkout/data/voucher_models.dart';
import 'package:ocop_trust_mobile/features/notifications/data/notification_api.dart';
import 'package:ocop_trust_mobile/features/notifications/data/notification_models.dart';
import 'package:ocop_trust_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:ocop_trust_mobile/features/orders/data/order_models.dart';
import 'package:ocop_trust_mobile/features/orders/data/orders_api.dart';
import 'package:ocop_trust_mobile/features/orders/presentation/orders_screen.dart';
import 'package:ocop_trust_mobile/features/vouchers/presentation/voucher_hub_screen.dart';
import 'package:ocop_trust_mobile/shared/widgets/surface_card.dart';

void main() {
  testWidgets(
      'order reference and date meet minimum contrast on the order card',
      (tester) async {
    final order = OrderModel.fromJson({
      'id': 'order',
      'orderNo': 'OCOP-001',
      'createdAt': '2026-12-17T10:30:00',
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_BuyerAuth.new),
          myOrdersProvider.overrideWith(
            () => PaginatedListController<OrderModel, String?>(
              (_, __) => (_) async => (items: [order], hasNextPage: false),
              (item) => item.id,
            ),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const OrdersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    _expectReadable(
      tester,
      'Mã đơn: OCOP-001 • ${AppFormatters.formatDateTime(order.createdAt)}',
    );
  });

  testWidgets(
      'notification timestamps contrast on read, unread and recall cards',
      (tester) async {
    final notifications = [
      _notification('read', 16, isRead: true),
      _notification('unread', 17),
      _notification('recall', 18, isRecall: true),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsListProvider.overrideWith(
            () => PaginatedListController<NotificationModel, bool>(
              (_, __) => (_) async => (
                    items: notifications,
                    hasNextPage: false,
                  ),
              (item) => item.id,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const NotificationsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final notification in notifications) {
      _expectReadable(
        tester,
        AppFormatters.formatDateTime(notification.createdAt),
      );
    }
  });

  testWidgets('voucher expiry and remaining uses meet minimum contrast',
      (tester) async {
    final voucher = VoucherModel(
      id: 'voucher',
      code: 'OCOP10',
      name: 'Seasonal offer',
      scope: 'PLATFORM',
      type: 'PRODUCT_DISCOUNT',
      discountType: 'PERCENTAGE',
      discountValue: 10,
      usageLimit: 10,
      usedCount: 3,
      endAt: DateTime(2030, 12, 31),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          availableVouchersHubProvider.overrideWith((ref) async => [voucher]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const VoucherHubScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    _expectReadable(tester, 'Còn 7 lượt');
    _expectReadable(tester, 'HSD: 31/12/2030');
  });
}

void _expectReadable(WidgetTester tester, String label) {
  final finder = find.text(label);
  final text = tester.widget<Text>(finder);
  final card = tester.widget<SurfaceCard>(
    find.ancestor(of: finder, matching: find.byType(SurfaceCard)).first,
  );
  final background = Color.alphaBlend(card.color, AppColors.surfaceCanvas);
  final foreground = Color.alphaBlend(text.style!.color!, background);
  final bg = background.computeLuminance();
  final fg = foreground.computeLuminance();
  final contrast =
      bg > fg ? (bg + 0.05) / (fg + 0.05) : (fg + 0.05) / (bg + 0.05);
  expect(contrast, greaterThanOrEqualTo(4.5), reason: label);
}

NotificationModel _notification(
  String id,
  int day, {
  bool isRead = false,
  bool isRecall = false,
}) =>
    NotificationModel(
      id: id,
      title: 'Notification $id',
      body: 'Notification details',
      type: 'SYSTEM',
      isRead: isRead,
      createdAt: DateTime(2026, 12, day, 10, 30),
      metadata: {if (isRecall) 'eventType': 'BATCH_RECALLED'},
    );

class _BuyerAuth extends AuthController {
  @override
  AuthState build() => const AuthState(
        isInitialized: true,
        user: AuthUser(
          id: 'buyer',
          email: 'buyer@example.test',
          fullName: 'Buyer',
          role: 'CONSUMER',
        ),
      );
}
