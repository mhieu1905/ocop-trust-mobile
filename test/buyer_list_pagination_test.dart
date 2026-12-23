import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/core/network/api_client.dart';
import 'package:ocop_trust_mobile/features/auth/data/auth_models.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/auth_controller.dart';
import 'package:ocop_trust_mobile/features/chat/data/chat_api.dart';
import 'package:ocop_trust_mobile/features/chat/presentation/chat_list_screen.dart';
import 'package:ocop_trust_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:ocop_trust_mobile/features/orders/presentation/orders_screen.dart';

void main() {
  testWidgets('orders retry the same page without clearing existing orders',
      (tester) async {
    final requests = <Map<String, dynamic>>[];
    await _openScreen(tester, const OrdersScreen(), (options, handler) {
      expect(options.path, '/orders');
      requests.add(options.queryParameters);
      final page = options.queryParameters['page'];
      if (page == 2 && requests.length == 2) {
        final response = Response<Map<String, dynamic>>(
          requestOptions: options,
          statusCode: 503,
          data: {'message': 'Service unavailable'},
        );
        handler.reject(
          DioException.badResponse(
            statusCode: 503,
            requestOptions: options,
            response: response,
          ),
        );
        return;
      }
      _respond(
        options,
        handler,
        [
          {'id': 'order-$page', 'orderNo': 'ORDER-$page'},
        ],
        total: 21,
      );
    });

    await _tapLabel(tester, 'Tải thêm');
    expect(find.textContaining('ORDER-1'), findsOneWidget);
    expect(find.text('Không thể tải thêm dữ liệu.'), findsOneWidget);

    await _tapLabel(tester, 'Thử lại');
    expect(find.textContaining('ORDER-2'), findsOneWidget);
    expect(find.text('Tải thêm'), findsNothing);
    expect(requests.map((query) => query['page']), [1, 2, 2]);
  });

  testWidgets('notification pages follow the selected unread filter',
      (tester) async {
    final requests = <(int, bool)>[];
    final oldPage = Completer<void>();
    await _openScreen(tester, const NotificationsScreen(),
        (options, handler) async {
      expect(options.path, '/me/notifications');
      final page = options.queryParameters['page'] as int;
      final unreadOnly = options.queryParameters['unreadOnly'] == true;
      requests.add((page, unreadOnly));
      if (page == 2 && !unreadOnly) await oldPage.future;
      final label = unreadOnly ? 'Unread' : 'All';
      _respond(
        options,
        handler,
        [
          {'id': '$label-$page', 'title': '$label notification $page'},
        ],
        total: 21,
      );
    });

    await _tapLabel(tester, 'Tải thêm');
    expect(find.text('Đang tải thêm…'), findsOneWidget);
    expect(find.text('All notification 1'), findsOneWidget);
    await _tapLabel(tester, 'Chưa đọc');
    await _tapLabel(tester, 'Tải thêm');
    oldPage.complete();
    await tester.pumpAndSettle();

    expect(requests, [(1, false), (2, false), (1, true), (2, true)]);
    expect(find.text('Unread notification 1'), findsOneWidget);
    expect(find.text('Unread notification 2'), findsOneWidget);
    expect(find.text('All notification 2'), findsNothing);
    expect(find.text('Tải thêm'), findsNothing);
  });

  testWidgets('conversation pagination appends unique older conversations',
      (tester) async {
    final pages = <int>[];
    await _openScreen(tester, const ChatListScreen(), (options, handler) {
      expect(options.path, '/conversations');
      expect(options.queryParameters['role'], 'buyer');
      final page = options.queryParameters['page'] as int;
      pages.add(page);
      _respond(
        options,
        handler,
        [
          {'id': 'recent', 'shopName': 'Recent conversation'},
          if (page == 2) {'id': 'older', 'shopName': 'Older conversation'},
        ],
        total: 31,
      );
    });

    await _tapLabel(tester, 'Tải thêm');
    expect(pages, [1, 2]);
    expect(find.text('Recent conversation'), findsOneWidget);
    expect(find.text('Older conversation'), findsOneWidget);
    expect(find.text('Tải thêm'), findsNothing);
  });

  testWidgets('refresh discards an in-flight conversation page',
      (tester) async {
    final pages = <int>[];
    final oldPage = Completer<void>();
    await _openScreen(tester, const ChatListScreen(), (options, handler) async {
      final page = options.queryParameters['page'] as int;
      pages.add(page);
      if (page == 2) await oldPage.future;
      _respond(
        options,
        handler,
        [
          {'id': 'shop-$page', 'shopName': 'Conversation $page'},
        ],
        total: page == 1 && pages.length == 1 ? 31 : 1,
      );
    });

    await _tapLabel(tester, 'Tải thêm');
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatListScreen)),
    );
    container.invalidate(chatConversationsProvider);
    await tester.pumpAndSettle();
    oldPage.complete();
    await tester.pumpAndSettle();

    expect(pages, [1, 2, 1]);
    expect(find.text('Conversation 1'), findsOneWidget);
    expect(find.text('Conversation 2'), findsNothing);
    expect(find.text('Tải thêm'), findsNothing);
  });
}

Future<void> _tapLabel(WidgetTester tester, String label) async {
  final text = find.text(label);
  await tester.ensureVisible(text);
  await tester.tap(text);
  await tester.pumpAndSettle();
}

Future<void> _openScreen(
  WidgetTester tester,
  Widget screen,
  void Function(RequestOptions, RequestInterceptorHandler) onRequest,
) async {
  final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
  addTearDown(() => dio.close(force: true));
  dio.interceptors.add(InterceptorsWrapper(onRequest: onRequest));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(_SignedInAuth.new),
        apiClientProvider.overrideWithValue(ApiClient(dio: dio)),
      ],
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

void _respond(
  RequestOptions options,
  RequestInterceptorHandler handler,
  List<Map<String, dynamic>> items, {
  required int total,
}) {
  handler.resolve(
    Response<Map<String, dynamic>>(
      requestOptions: options,
      statusCode: 200,
      data: {
        'data': items,
        'pagination': {
          'total': total,
          'currentPage': options.queryParameters['page'],
          'perPage': options.queryParameters['limit'],
        },
      },
    ),
  );
}

class _SignedInAuth extends AuthController {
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
