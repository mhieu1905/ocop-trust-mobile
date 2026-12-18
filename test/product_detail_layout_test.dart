import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_models.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/catalog_providers.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/product_detail_screen.dart';
import 'package:ocop_trust_mobile/shared/widgets/surface_card.dart';

void main() {
  testWidgets('Product media aligns with details and long text expands', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final description =
        List.filled(12, 'Selected rice from the cooperative.').join(' ');
    final story =
        List.filled(12, 'Farmers pass down their growing methods.').join(' ');
    final product = ProductModel.fromJson({
      'id': 'rice',
      'name': 'Cooperative rice',
      'description': description,
      'originStory': story,
    });
    const emptyRecommendations = ProductRecommendationListModel(
      strategy: 'TRENDING_FALLBACK',
      items: [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productDetailProvider.overrideWith((ref, id) async => product),
          productReviewsProvider.overrideWith(
            (ref, key) async => ProductReviewSummary.fromJson({}),
          ),
          boughtTogetherProductsProvider.overrideWith(
            (ref, id) async => emptyRecommendations,
          ),
          similarProductsProvider.overrideWith(
            (ref, id) async => emptyRecommendations,
          ),
        ],
        child: const MaterialApp(home: ProductDetailScreen(productId: 'rice')),
      ),
    );
    await tester.pumpAndSettle();

    final gallery = tester.getRect(
      find.ancestor(
        of: find.byIcon(Icons.eco_rounded).first,
        matching: find.byType(ClipRRect),
      ),
    );
    final details = tester.getRect(
      find.ancestor(
        of: find.text(product.name),
        matching: find.byType(SurfaceCard),
      ),
    );
    expect(gallery.left, closeTo(details.left, 1));
    expect(gallery.right, closeTo(details.right, 1));

    for (final body in [description, story]) {
      final text = find.text(body);
      await tester.scrollUntilVisible(
        text,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      final card = find.ancestor(of: text, matching: find.byType(SurfaceCard));
      Finder button(String label) =>
          find.descendant(of: card, matching: find.text(label));

      expect(tester.widget<Text>(text).maxLines, 4);
      expect(tester.widget<Text>(text).overflow, TextOverflow.ellipsis);
      await _showButton(tester, button('Đọc thêm'));
      await tester.tap(button('Đọc thêm'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(text).maxLines, isNull);

      await _showButton(tester, button('Thu gọn'));
      await tester.tap(button('Thu gọn'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(text).maxLines, 4);
    }
    expect(tester.takeException(), isNull);
  });
}

Future<void> _showButton(WidgetTester tester, Finder button) async {
  final scrollable =
      tester.state<ScrollableState>(find.byType(Scrollable).first);
  final position = scrollable.position;
  for (var attempt = 0; attempt < 12; attempt++) {
    if (button.hitTestable().evaluate().isNotEmpty) {
      return;
    }
    final offset = button.evaluate().isEmpty
        ? 180.0
        : tester.getCenter(button, warnIfMissed: false).dy - 360;
    position.jumpTo(
      (position.pixels + offset)
          .clamp(position.minScrollExtent, position.maxScrollExtent),
    );
    await tester.pumpAndSettle();
  }
  expect(button.hitTestable(), findsOneWidget);
}
