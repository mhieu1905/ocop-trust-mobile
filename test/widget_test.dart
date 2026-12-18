import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/app/app.dart';
import 'package:ocop_trust_mobile/core/network/api_envelope.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_models.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/catalog_providers.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/widgets/product_card.dart';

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
