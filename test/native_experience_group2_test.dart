import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/core/navigation/deep_link_parser.dart';
import 'package:ocop_trust_mobile/core/network/network_status_provider.dart';
import 'package:ocop_trust_mobile/features/notifications/data/notification_api.dart';
import 'package:ocop_trust_mobile/features/notifications/data/notification_models.dart';
import 'package:ocop_trust_mobile/shared/widgets/in_app_notification_banner.dart';
import 'package:ocop_trust_mobile/shared/widgets/offline_connectivity_banner.dart';

void main() {
  const sampleHash =
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

  test('a malformed camera QR opens the scanner fallback', () {
    expect(
      DeepLinkParser.resolveRedirectPath(
        Uri.parse('https://www.ocop-trust.online/traceability/batch/invalid'),
      ),
      '/scan',
    );
  });

  group('DeepLinkParser', () {
    test('resolves HTTPS OCOP-Trust web URLs into internal routes', () {
      expect(
        DeepLinkParser.resolveRedirectPath(
          Uri.parse('https://www.ocop-trust.online/products/prod-42'),
        ),
        '/products/prod-42',
      );
      expect(
        DeepLinkParser.resolveRedirectPath(
          Uri.parse(
            'https://www.ocop-trust.online/traceability/verify/${sampleHash.toUpperCase()}',
          ),
        ),
        '/traceability/$sampleHash',
      );
      expect(
        DeepLinkParser.resolveRedirectPath(
          Uri.parse(
            'https://ocop-trust.online/traceability/batch/$sampleHash',
          ),
        ),
        '/traceability/batch/$sampleHash',
      );
    });

    test('resolves custom ocoptrust:// scheme URIs cleanly', () {
      expect(
        DeepLinkParser.resolveRedirectPath(
          Uri.parse('ocoptrust://shops/shop-99'),
        ),
        '/shops/shop-99',
      );
      expect(
        DeepLinkParser.resolveRedirectPath(
          Uri.parse('ocoptrust://vouchers'),
        ),
        '/vouchers',
      );
      expect(
        DeepLinkParser.resolveRedirectPath(
          Uri.parse('ocoptrust://traceability/verify/$sampleHash'),
        ),
        '/traceability/$sampleHash',
      );
    });
  });

  group('Notification SSE parsing & target routing', () {
    test('parses SSE data line and routes urgent batch recall alerts', () {
      final parsed = UnreadNotificationCountNotifier.parseSsePayload(
        'data: {"id":"n-1","title":"Cảnh báo thu hồi","body":"Lô hàng bị thu hồi","type":"SYSTEM","isRead":false,"createdAt":"2026-12-18T12:00:00.000Z","metadata":{"eventType":"BATCH_RECALLED","batchHash":"$sampleHash"}}',
      );

      expect(parsed, isNotNull);
      expect(parsed!.isBatchRecallAlert, isTrue);
      expect(parsed.targetRoute, '/traceability/batch/$sampleHash');
    });

    test('routes chat and order notifications to exact detail screens', () {
      final chatNotif = NotificationModel(
        id: 'n-2',
        title: 'Tin nhắn mới',
        body: 'HTX đã phản hồi',
        type: 'NEW_MESSAGE',
        isRead: false,
        createdAt: DateTime.utc(2026, 12, 18),
        metadata: const <String, dynamic>{'conversationId': 'conv-7'},
      );
      expect(chatNotif.targetRoute, '/chats/conv-7');

      final orderNotif = NotificationModel(
        id: 'n-3',
        title: 'Đơn hàng đang giao',
        body: 'ViettelPost đã lấy hàng',
        type: 'ORDER_SHIPPED',
        isRead: false,
        createdAt: DateTime.utc(2026, 12, 18),
        metadata: const <String, dynamic>{'orderId': 'ord-88'},
      );
      expect(orderNotif.targetRoute, '/orders/ord-88');
    });
  });

  group('Offline connectivity & In-App notification widgets', () {
    testWidgets('OfflineConnectivityBanner displays offline state and recovers',
        (tester) async {
      var probeReachable = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectivityProbeProvider.overrideWithValue(
              () async => probeReachable,
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: OfflineConnectivityBanner()),
          ),
        ),
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(OfflineConnectivityBanner)),
      );
      container.read(networkStatusProvider.notifier).reportNetworkFailure();
      await tester.pumpAndSettle();

      expect(find.textContaining('Không có kết nối mạng'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);

      probeReachable = true;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();

      expect(find.text('Đã khôi phục kết nối mạng'), findsOneWidget);

      // Flush the 3-second reconnected auto-hide timer before test disposal.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Đã khôi phục kết nối mạng'), findsNothing);
    });

    testWidgets('InAppNotificationBanner surfaces urgent recall alert banner',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(body: InAppNotificationBanner()),
          ),
        ),
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(InAppNotificationBanner)),
      );
      container.read(incomingNotificationProvider.notifier).state =
          NotificationModel(
        id: 'n-recall',
        title: 'Thu hồi lô mật ong rừng',
        body: 'Vui lòng ngừng sử dụng lô LOT-2026',
        type: 'SYSTEM',
        isRead: false,
        createdAt: DateTime.utc(2026, 12, 18),
        metadata: const <String, dynamic>{
          'eventType': 'BATCH_RECALLED',
          'batchHash': sampleHash,
        },
      );
      await tester.pump();

      expect(find.text('CẢNH BÁO THU HỒI KHẨN CẤP'), findsOneWidget);
      expect(find.text('Thu hồi lô mật ong rừng'), findsOneWidget);

      await tester.tap(find.byTooltip('Đóng thông báo'));
      await tester.pumpAndSettle();
      expect(find.text('Thu hồi lô mật ong rừng'), findsNothing);
    });
  });
}
