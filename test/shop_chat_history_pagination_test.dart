import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/app/theme/app_theme.dart';
import 'package:ocop_trust_mobile/core/network/api_client.dart';
import 'package:ocop_trust_mobile/features/auth/data/auth_models.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/auth_controller.dart';
import 'package:ocop_trust_mobile/features/chat/presentation/chat_room_screen.dart';
import 'package:ocop_trust_mobile/features/chat/data/chat_models.dart';
import 'package:ocop_trust_mobile/features/assistant/presentation/assistant_screen.dart';
import 'package:ocop_trust_mobile/features/shop/presentation/favorites_screen.dart';
import 'package:ocop_trust_mobile/features/shop/presentation/shop_storefront_screen.dart';

void main() {
  testWidgets('assistant header fits narrow screens with enlarged text',
      (tester) async {
    await _open(
      tester,
      const AssistantScreen(),
      (options, handler) => _respond(options, handler, <Object?>[]),
    );
    await tester.binding.setSurfaceSize(const Size(320, 700));
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Cuộc trò chuyện mới').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Cuộc trò chuyện mới'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Đã bắt đầu cuộc trò chuyện mới.'),
      findsOneWidget,
    );
  });
  testWidgets('chat exposes named send and context removal actions',
      (tester) async {
    await _open(
      tester,
      const ChatRoomScreen(
        conversationId: 'conversation',
        args: ChatRoomRouteArgs(
          contextProductId: 'product', contextProductName: 'Rice',
        ),
      ),
      (options, handler) => _respond(options, handler, <Object?>[]),
    );
    expect(find.byTooltip('Gửi tin nhắn'), findsOneWidget);
    final remove = find.byTooltip('Bỏ nội dung đính kèm');
    expect(tester.getSize(remove).height, greaterThanOrEqualTo(48));
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.text('Đính kèm SP: Rice'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('storefront retries the same filtered product page',
      (tester) async {
    final requests = <(int, String?, int?)>[];
    var nextRequests = 0;
    await _open(
      tester,
      const ShopStorefrontScreen(shopId: 'shop'),
      (options, handler) {
        if (options.path == '/shops/shop') {
          _respond(options, handler, {'id': 'shop', 'name': 'Cooperative'});
          return;
        }
        if (options.path == '/me/following-shops') {
          _respond(options, handler, {'items': <Object?>[], 'total': 0});
          return;
        }
        expect(options.path, '/shops/shop/products');
        final page = options.queryParameters['page'] as int;
        requests.add(
          (
            page,
            options.queryParameters['search'] as String?,
            options.queryParameters['ocopStar'] as int?,
          ),
        );
        if (page == 2 && ++nextRequests == 1) {
          _fail(options, handler);
          return;
        }
        _respondPage(
          options,
          handler,
          [
            {'id': 'product-$page', 'name': 'Product page $page'},
          ],
          total: 21,
        );
      },
    );

    final star = find.widgetWithText(ChoiceChip, 'OCOP 5★');
    await tester.ensureVisible(star);
    await tester.tap(star);
    await tester.pumpAndSettle();
    final search = find.byType(TextField);
    await tester.enterText(search, 'rice');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    await _tapText(tester, 'Tải thêm');
    expect(requests.last, (2, 'rice', 5));
    expect(find.text('Product page 1'), findsOneWidget);
    await _tapText(tester, 'Thử lại');
    expect(
      requests.sublist(requests.length - 2),
      [(2, 'rice', 5), (2, 'rice', 5)],
    );
    await _showText(tester, 'Product page 2');
    expect(find.text('Product page 2'), findsOneWidget);
    expect(find.text('Tải thêm'), findsNothing);
    await tester.ensureVisible(find.byTooltip('Xóa từ khóa tìm kiếm'));
    await tester.tap(find.byTooltip('Xóa từ khóa tìm kiếm'));
    await tester.pumpAndSettle();
    expect(requests.last, (1, null, 5));
  });

  for (final (tabIndex, path, idKey, removeLabel) in [
    (0, '/me/wishlist', 'productId', 'Bỏ yêu thích'),
    (1, '/me/following-shops', 'shopId', 'Bỏ theo dõi'),
  ]) {
    testWidgets(
      'favorites tab $tabIndex loads and removes items beyond page one',
      (tester) async {
        final pageRequests = <int>[];
        final mutations = <(String, String)>[];
        var removed = false;
        await _open(
          tester,
          FavoritesScreen(initialTabIndex: tabIndex),
          (options, handler) {
            if (options.method != 'GET') {
              mutations.add((options.method, options.path));
              removed = true;
              _respond(options, handler, null);
              return;
            }
            expect(options.path, path);
            final page = options.queryParameters['page'] as int;
            final limit = options.queryParameters['limit'] as int;
            pageRequests.add(page);
            _respond(options, handler, {
              'items': [
                {
                  'id': 'record-$page',
                  idKey: 'item-$page',
                  'name': 'Saved item $page',
                },
              ],
              'total': removed ? 1 : limit + 1,
              'page': page,
              'limit': limit,
              'totalPage': removed ? 1 : 2,
            });
          },
        );

        await _tapText(tester, 'Tải thêm');
        expect(pageRequests.take(2), [1, 2]);
        expect(find.text('Saved item 1'), findsOneWidget);
        expect(find.text('Saved item 2'), findsOneWidget);
        expect(find.text('Tải thêm'), findsNothing);

        final remove = tabIndex == 0
            ? find.byTooltip(removeLabel)
            : find.widgetWithText(OutlinedButton, removeLabel);
        await tester.ensureVisible(remove.last);
        await tester.tap(remove.last);
        await tester.pumpAndSettle();
        expect(mutations, [('DELETE', '$path/item-2')]);
        expect(find.text('Saved item 2'), findsNothing);
      },
    );
  }

  testWidgets('chat retries older messages without moving the reading position',
      (tester) async {
    final historyRequests = <(int, int)>[];
    final pollRequests = <String>[];
    await _open(
      tester,
      const ChatRoomScreen(conversationId: 'conversation'),
      (options, handler) {
        if (options.method == 'PATCH') {
          _respond(options, handler, null);
          return;
        }
        expect(options.path, '/conversations/conversation/messages');
        if (options.queryParameters.containsKey('after')) {
          pollRequests.add(options.queryParameters['after'] as String);
          _respondPage(options, handler, [_message(25)], total: 1);
          return;
        }
        final page = options.queryParameters['page'] as int;
        final limit = options.queryParameters['limit'] as int;
        historyRequests.add((page, limit));
        if (page == 2 && historyRequests.length == 2) {
          _fail(options, handler);
          return;
        }
        _respondPage(
          options,
          handler,
          page == 1
              ? [for (var i = 24; i >= 5; i--) _message(i)]
              : [_message(5), _message(4), _message(3)],
          total: limit + 2,
        );
      },
    );

    final list = tester.widget<ScrollView>(
      find.byWidgetPredicate(
        (widget) => widget is ScrollView && widget.controller != null,
      ),
    );
    final position = list.controller!.position;
    final timestamps = tester.widgetList<Text>(find.byType(Text)).where(
          (text) => text.style?.fontSize == 10.5,
        );
    expect(timestamps, isNotEmpty);
    for (final timestamp in timestamps) {
      final luminance = timestamp.style!.color!.computeLuminance();
      expect(1.05 / (luminance + 0.05), greaterThanOrEqualTo(4.5));
    }
    position.jumpTo(
      list.reverse ? position.maxScrollExtent : position.minScrollExtent,
    );
    await tester.pumpAndSettle();
    await _tapText(tester, 'Tải tin nhắn cũ');
    expect(find.text('Message 5'), findsOneWidget);
    final anchor = tester.getCenter(find.text('Message 5')).dy;
    await _tapText(tester, 'Thử lại tải tin nhắn cũ');

    final limit = historyRequests.first.$2;
    expect(historyRequests, [(1, limit), (2, limit), (2, limit)]);
    expect(find.text('Message 5'), findsOneWidget);
    expect(
      tester.getCenter(find.text('Message 5')).dy,
      closeTo(anchor, 2),
    );
    position.jumpTo(
      list.reverse ? position.maxScrollExtent : position.minScrollExtent,
    );
    await tester.pumpAndSettle();
    expect(find.text('Message 3'), findsOneWidget);
    expect(find.text('Tải tin nhắn cũ'), findsNothing);
    final historyAnchor = tester.getCenter(find.text('Message 3')).dy;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(pollRequests, isNotEmpty);
    expect(
      tester.getCenter(find.text('Message 3')).dy,
      closeTo(historyAnchor, 2),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Map<String, Object?> _message(int ordinal) => {
      'id': 'message-$ordinal',
      'conversationId': 'conversation',
      'senderId': 'seller',
      'content': 'Message $ordinal',
      'createdAt': DateTime.utc(2026, 12, 19, 10, ordinal).toIso8601String(),
    };

Future<void> _open(
  WidgetTester tester,
  Widget screen,
  void Function(RequestOptions, RequestInterceptorHandler) onRequest,
) async {
  await tester.binding.setSurfaceSize(const Size(550, 850));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (_) async => null,
  );
  final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
  addTearDown(() => dio.close(force: true));
  dio.interceptors.add(InterceptorsWrapper(onRequest: onRequest));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(ApiClient(dio: dio)),
        authControllerProvider.overrideWith(_SignedInAuth.new),
      ],
      child: MaterialApp(theme: AppTheme.light, home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _showText(WidgetTester tester, String label) async {
  final text = find.text(label);
  if (text.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      text,
      180,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(text);
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String label) async {
  final text = find.text(label);
  if (text.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      text,
      180,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(text);
  await tester.pumpAndSettle();
  await tester.tap(text);
  await tester.pumpAndSettle();
}

void _respondPage(
  RequestOptions options,
  RequestInterceptorHandler handler,
  List<Map<String, Object?>> items, {
  required int total,
}) =>
    _respond(
      options,
      handler,
      items,
      pagination: {
        'total': total,
        'currentPage': options.queryParameters['page'],
        'perPage': options.queryParameters['limit'],
      },
    );

void _respond(
  RequestOptions options,
  RequestInterceptorHandler handler,
  Object? data, {
  Map<String, Object?>? pagination,
}) {
  handler.resolve(
    Response<Map<String, Object?>>(
      requestOptions: options,
      statusCode: 200,
      data: {'data': data, if (pagination != null) 'pagination': pagination},
    ),
  );
}

void _fail(RequestOptions options, RequestInterceptorHandler handler) {
  handler.reject(
    DioException.badResponse(
      statusCode: 503,
      requestOptions: options,
      response: Response<Map<String, Object?>>(
        requestOptions: options,
        statusCode: 503,
        data: {'message': 'Service unavailable'},
      ),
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
