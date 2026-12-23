import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/app/theme/app_theme.dart';
import 'package:ocop_trust_mobile/core/network/api_envelope.dart';
import 'package:ocop_trust_mobile/core/network/api_exception.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_api.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_models.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/catalog_providers.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/catalog_screen.dart';
import 'package:ocop_trust_mobile/features/ocop_map/data/ocop_map_api.dart';
import 'package:ocop_trust_mobile/features/ocop_map/data/ocop_map_models.dart';
import 'package:ocop_trust_mobile/features/ocop_map/presentation/ocop_map_screen.dart';
import 'package:ocop_trust_mobile/features/orders/data/order_models.dart';
import 'package:ocop_trust_mobile/features/orders/data/orders_api.dart';
import 'package:ocop_trust_mobile/features/orders/presentation/order_detail_screen.dart';

const _loadError = ApiException(message: 'Service unavailable');

void main() {
  testWidgets('catalog retries the failed page and keeps the first page',
      (tester) async {
    final requests = <int>[];
    final firstPage = List.generate(10, (i) => _product('Product $i'));
    final nextProduct = _product('Recovered product');
    final api = _CatalogApi((query) async {
      requests.add(query.page);
      if (query.page == 1) return _page(firstPage, page: 1, totalPages: 2);
      if (requests.length == 2) throw _loadError;
      return _page([nextProduct], page: 2);
    });
    await _open(tester, const CatalogScreen(), [
      catalogApiProvider.overrideWithValue(api),
    ]);
    final screen = tester.element(find.byType(CatalogScreen));
    final container = ProviderScope.containerOf(screen);
    final controller = tester
        .widget<CustomScrollView>(find.byType(CustomScrollView))
        .controller!;
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();

    expect(requests, [1, 2]);
    expect(
      container.read(catalogProductsProvider).requireValue.items,
      firstPage,
    );
    expect(
      container.read(catalogProductsProvider.notifier).hasLoadMoreError,
      isTrue,
    );

    final bottom = controller.position.maxScrollExtent;
    controller.jumpTo(bottom - 30);
    controller.jumpTo(bottom);
    await tester.pumpAndSettle();
    expect(requests, [1, 2]);

    await _tapRetry(tester);
    expect(requests, [1, 2, 2]);
    expect(
      container.read(catalogProductsProvider).requireValue.items,
      [...firstPage, nextProduct],
    );
    expect(find.text('Thử lại'), findsNothing);
  });

  test('catalog discards a late page after the product filter changes',
      () async {
    final pendingPage = Completer<PaginatedProducts>();
    final requests = <(int, String?)>[];
    final filtered = _product('Filtered product');
    final container = ProviderContainer(
      overrides: [
        catalogApiProvider.overrideWithValue(
          _CatalogApi((query) async {
            requests.add((query.page, query.search));
            if (query.search != null) return _page([filtered], page: 1);
            if (query.page == 2) return pendingPage.future;
            return _page([_product('First product')], page: 1, totalPages: 2);
          }),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(catalogProductsProvider.future);
    final loading = container.read(catalogProductsProvider.notifier).loadMore();
    container.read(catalogFilterProvider.notifier).state =
        const CatalogProductQuery(search: 'filtered');
    await container.read(catalogProductsProvider.future);
    pendingPage.complete(_page([_product('Old result')], page: 2));
    await loading;

    expect(requests, [(1, null), (2, null), (1, 'filtered')]);
    expect(
      container.read(catalogProductsProvider).requireValue.items,
      [filtered],
    );
  });

  testWidgets('order tracking retry only reloads tracking for that order',
      (tester) async {
    var orderRequests = 0;
    final trackingRequests = <String>[];
    await _open(tester, const OrderDetailScreen(orderId: 'order'), [
      orderDetailProvider.overrideWith((ref, id) async {
        orderRequests++;
        return OrderModel.fromJson({
          'id': id,
          'orderNo': 'OCOP-001',
          'orderStatus': 'SHIPPED',
          'shippingOrderCode': 'Tracking code',
        });
      }),
      orderTrackingProvider.overrideWith((ref, id) async {
        trackingRequests.add(id);
        if (trackingRequests.length == 1) throw _loadError;
        return [
          ShipmentTrackingEventModel.fromJson({
            'statusName': 'Recovered checkpoint',
          }),
        ];
      }),
    ]);
    await _tapRetry(tester);
    expect(trackingRequests, ['order', 'order']);
    expect(orderRequests, 1);
    expect(find.text('Recovered checkpoint'), findsOneWidget);
    expect(find.text('Thử lại'), findsNothing);
  });

  testWidgets('province retry keeps the province and star filter',
      (tester) async {
    final summaryRequests = <int?>[];
    final previewRequests = <(String, int?)>[];
    await _open(tester, const OcopMapScreen(), [
      ocopMapSummaryProvider.overrideWith((ref, star) async {
        summaryRequests.add(star);
        return OcopMapSummaryModel.fromJson({
          'provinces': [
            {
              'code': 'HN',
              'name': 'Hà Nội',
              'region': 'NORTH',
              'totalProducts': 1,
              'star5Count': 1,
            },
          ],
        });
      }),
      provincePreviewProductsProvider.overrideWith((ref, query) async {
        previewRequests.add((query.provinceCode, query.ocopStar));
        if (previewRequests.length == 1) throw _loadError;
        return [_product('Recovered specialty')];
      }),
    ]);
    await tester.tap(find.widgetWithText(ChoiceChip, 'OCOP 5★'));
    await tester.pumpAndSettle();
    final province = find.widgetWithText(ActionChip, 'Hà Nội');
    if (province.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        province,
        250,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(province);
    await tester.tap(province);
    await tester.pumpAndSettle();
    await _tapRetry(tester);

    expect(previewRequests, [('HN', 5), ('HN', 5)]);
    expect(summaryRequests, [null, 5]);
    expect(find.text('Recovered specialty'), findsOneWidget);
    expect(find.text('Thử lại'), findsNothing);
  });
}

Future<void> _open(
  WidgetTester tester,
  Widget screen,
  List<Override> overrides,
) async {
  await tester.binding.setSurfaceSize(const Size(550, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (_) async => null,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(theme: AppTheme.light, home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapRetry(WidgetTester tester) async {
  final retry = find.text('Thử lại');
  if (retry.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      retry,
      150,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await tester.ensureVisible(retry);
  await tester.pumpAndSettle();
  await tester.tap(retry);
  await tester.pumpAndSettle();
}

ProductModel _product(String name) =>
    ProductModel.fromJson({'id': name, 'name': name, 'ocopStar': 5});

PaginatedProducts _page(
  List<ProductModel> items, {
  required int page,
  int totalPages = 2,
}) =>
    PaginatedProducts(
      items: items,
      pagination: ApiPagination(
        total: 11,
        currentPage: page,
        totalPage: totalPages,
        perPage: 10,
      ),
    );

class _CatalogApi implements CatalogApi {
  _CatalogApi(this.loadProducts);

  final Future<PaginatedProducts> Function(CatalogProductQuery) loadProducts;

  @override
  Future<List<CategoryModel>> getCategories() async => [];

  @override
  Future<PaginatedProducts> getProducts(CatalogProductQuery query) =>
      loadProducts(query);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
