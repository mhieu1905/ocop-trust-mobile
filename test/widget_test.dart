import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/app/app.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_models.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/catalog_providers.dart';

void main() {
  testWidgets('OCOP-Trust mobile app renders home shell', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoriesProvider.overrideWith((ref) async => const <CategoryModel>[]),
          featuredProductsProvider
              .overrideWith((ref) async => const <ProductModel>[]),
          newestProductsProvider
              .overrideWith((ref) async => const <ProductModel>[]),
        ],
        child: const OcopTrustApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('OCOP-Trust'), findsOneWidget);
    expect(find.text('Quét QR'), findsAtLeastNWidgets(1));
  });
}
