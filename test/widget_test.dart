import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ocop_trust_mobile/app/app.dart';
import 'package:ocop_trust_mobile/app/router.dart';
import 'package:ocop_trust_mobile/core/network/api_envelope.dart';
import 'package:ocop_trust_mobile/features/auth/data/auth_models.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/auth_controller.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_models.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/catalog_providers.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/widgets/product_card.dart';
import 'package:ocop_trust_mobile/features/orders/data/order_models.dart';
import 'package:ocop_trust_mobile/features/seller/data/seller_channel_api.dart';
import 'package:ocop_trust_mobile/features/seller/presentation/seller_order_screen.dart';
import 'package:ocop_trust_mobile/features/seller/presentation/seller_product_screen.dart';
import 'package:ocop_trust_mobile/features/seller_onboarding/data/seller_onboarding_api.dart';
import 'package:ocop_trust_mobile/features/seller_onboarding/data/seller_onboarding_models.dart';

void main() {
  testWidgets('OCOP-Trust mobile app renders home shell', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoriesProvider
              .overrideWith((ref) async => const <CategoryModel>[]),
          featuredProductsProvider
              .overrideWith((ref) async => const <ProductModel>[]),
          newestProductsProvider
              .overrideWith((ref) async => const <ProductModel>[]),
          forYouRecommendationsProvider.overrideWith(
            (ref) async => const ProductRecommendationListModel(
              strategy: 'TRENDING_FALLBACK',
              items: [],
            ),
          ),
          catalogProductsProvider.overrideWith(_EmptyCatalogController.new),
        ],
        child: const OcopTrustApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('OCOP-Trust'), findsOneWidget);
    expect(find.byTooltip('Quét QR'), findsOneWidget);
    expect(find.text('Quét QR'), findsOneWidget);

    await tester.tap(find.text('Tìm đặc sản OCOP'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );

    await tester.tap(find.byTooltip('Trang chủ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tìm đặc sản OCOP'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets('seller dashboard opens product and filtered order screens', (
    tester,
  ) async {
    final product = SellerProduct.fromJson({
      'id': 'seller-product',
      'name': 'Gạo OCOP',
      'status': 'DRAFT',
    });
    final order = OrderModel.fromJson({
      'id': 'seller-order',
      'orderNo': 'SELLER-001',
      'orderStatus': 'CONFIRMED',
    });
    final router = await _pumpNavigationApp(
      tester,
      overrides: [
        authControllerProvider.overrideWith(_ApprovedSellerAuth.new),
        sellerApplicationStatusProvider.overrideWith(
          (_) async => SellerApplicationStatusModel.fromJson({
            'hasProfile': true,
            'status': 'approved',
            'shop': {
              'id': 'shop',
              'name': 'Gian hàng OCOP',
              'status': 'active',
            },
          }),
        ),
        sellerProductsProvider.overrideWith(
          (_, __) async => (items: [product], hasNext: false, total: 1),
        ),
        sellerProductProvider.overrideWith((_, __) async => product),
        sellerOrdersProvider.overrideWith((_, request) async {
          final items = request.status == null || request.status == 'CONFIRMED'
              ? [order]
              : <OrderModel>[];
          return (items: items, hasNext: false, total: items.length);
        }),
        sellerOrderProvider.overrideWith((_, __) async => order),
        sellerOverviewProvider.overrideWith(
          (_) async => {
            'orders': {'total': 1, 'deliverySuccessRate': 0},
            'revenue': {'grossRevenue': 195000},
          },
        ),
        sellerInventoryProvider.overrideWith(
          (_) async => {
            'summary': {'lowStockCount': 1},
            'lowStockVariants': [
              {
                'productId': 'seller-product',
                'productName': 'Gạo OCOP',
                'variantName': 'Túi 1 kg',
                'severity': 'LOW_STOCK',
                'stock': 3,
              },
            ],
          },
        ),
        sellerOperationsProvider.overrideWith(
          (_, __) async => (items: <SellerRecord>[], hasNext: false, total: 0),
        ),
        sellerShopProvider.overrideWith(
          (_) async => {
            'name': 'Gian hàng OCOP',
            'province': 'Quảng Trị',
          },
        ),
      ],
    );
    router.go('/account');
    await tester.pumpAndSettle();
    unawaited(router.push<void>('/seller'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Thêm sản phẩm'));
    await tester.pumpAndSettle();
    expect(find.byType(SellerProductEditor), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sản phẩm').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gạo OCOP'));
    await tester.pumpAndSettle();
    expect(find.byType(SellerProductScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tổng quan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gian hàng'));
    await tester.pumpAndSettle();
    expect(find.text('195.000đ'), findsOneWidget);
    await tester.tap(find.text('Tổng quan'));
    await tester.pumpAndSettle();
    final queue = find.text('Chờ đóng gói');
    await tester.scrollUntilVisible(
      queue,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(queue), alignment: 0.4);
    await tester.pumpAndSettle();
    await tester.tap(queue);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Đã xác nhận'))
          .selected,
      isTrue,
    );
    await tester.tap(find.text('SELLER-001'));
    await tester.pumpAndSettle();
    expect(find.byType(SellerOrderScreen), findsOneWidget);
  });

  testWidgets('system back returns from a direct order link to the home tab', (
    tester,
  ) async {
    final router = await _pumpNavigationApp(tester);

    router.go('/orders');
    await tester.pumpAndSettle();
    expect(find.text('Đơn mua của tôi'), findsOneWidget);
    expect(router.canPop(), isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/');
  });

  testWidgets('system back from a non-home root tab returns to home', (
    tester,
  ) async {
    final router = await _pumpNavigationApp(tester);

    router.go('/catalog');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/catalog');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/');
  });

  testWidgets('replacing checkout preserves the in-app caller', (
    tester,
  ) async {
    final router = await _pumpNavigationApp(tester);

    router.go('/catalog');
    await tester.pumpAndSettle();
    unawaited(router.push<void>('/checkout'));
    await tester.pumpAndSettle();
    unawaited(router.pushReplacement<void>('/checkout/payos'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/catalog');
  });

  testWidgets('Product card keeps the sale price visible at large text sizes', (
    tester,
  ) async {
    final product = ProductModel.fromJson({
      'name': 'Xoài Cát Chu Cao Lãnh Tươi Chuẩn VietGAP',
      'ocopStar': 4,
      'originProvince': 'Đồng Tháp',
      'variants': [
        {'price': 175000, 'originalPrice': 196000},
      ],
    });

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Builder(
            builder: (context) => Center(
              child: SizedBox(
                width: 138,
                height: ProductCard.extentOf(context),
                child: ProductCard(product: product, onTap: () {}),
              ),
            ),
          ),
        ),
      ),
    );

    final salePrice = find.text('175.000đ');
    expect(salePrice, findsOneWidget);
    expect(
      find.ancestor(of: salePrice, matching: find.byType(FittedBox)),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.text('196.000đ')).dy,
      greaterThan(tester.getTopLeft(salePrice).dy),
    );
    expect(tester.takeException(), isNull);
  });
}

Future<GoRouter> _pumpNavigationApp(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  final container = ProviderContainer(
    overrides: [
      ...overrides,
      categoriesProvider.overrideWith((ref) async => const <CategoryModel>[]),
      featuredProductsProvider
          .overrideWith((ref) async => const <ProductModel>[]),
      newestProductsProvider
          .overrideWith((ref) async => const <ProductModel>[]),
      forYouRecommendationsProvider.overrideWith(
        (ref) async => const ProductRecommendationListModel(
          strategy: 'TRENDING_FALLBACK',
          items: [],
        ),
      ),
      catalogProductsProvider.overrideWith(_EmptyCatalogController.new),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const OcopTrustApp(),
    ),
  );
  await tester.pumpAndSettle();
  return container.read(appRouterProvider);
}

class _EmptyCatalogController extends CatalogProductsController {
  @override
  Future<PaginatedProducts> build() async => const PaginatedProducts(
        items: [],
        pagination: ApiPagination(
          total: 0,
          currentPage: 1,
          totalPage: 1,
          perPage: 20,
        ),
      );
}

class _ApprovedSellerAuth extends AuthController {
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
