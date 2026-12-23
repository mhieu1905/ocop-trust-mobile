import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/app/theme/app_theme.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_models.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/catalog_providers.dart';
import 'package:ocop_trust_mobile/features/seller/data/seller_channel_api.dart';
import 'package:ocop_trust_mobile/features/seller/presentation/seller_operations_screen.dart';
import 'package:ocop_trust_mobile/features/seller/presentation/seller_product_screen.dart';
import 'package:ocop_trust_mobile/shared/widgets/inline_character_counter.dart';

void main() {
  testWidgets(
      'product category uses body weight and counters stay inside inputs',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        categoriesProvider.overrideWith((ref) async => [
              const CategoryModel(id: 'fruit', name: 'Trái cây', slug: 'fruit'),
            ])
      ],
      child:
          MaterialApp(theme: AppTheme.light, home: const SellerProductEditor()),
    ));
    await tester.pumpAndSettle();
    final input = find.byType(TextFormField).first;
    final counter = find.descendant(
        of: input, matching: find.byType(InlineCharacterCounter));
    expect(tester.getRect(input).contains(tester.getCenter(counter)), isTrue);
    await tester.enterText(input, '🥭');
    await tester.pump();
    expect(find.text('1/255'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    final item = find.text('Trái cây').last;
    expect(DefaultTextStyle.of(tester.element(item)).style.fontWeight,
        FontWeight.w400);
    await tester.tap(item);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'shop image actions do not cover the preview and name counter updates',
      (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sellerShopProvider.overrideWith((ref) async => {'name': 'HTX VIP'})
      ],
      child: MaterialApp(
          theme: AppTheme.light, home: const SellerShopEditorScreen()),
    ));
    await tester.pumpAndSettle();
    final cover = find.byType(AspectRatio);
    final action = find.widgetWithText(TextButton, 'Đổi ảnh bìa');
    expect(tester.getRect(action).top,
        greaterThanOrEqualTo(tester.getRect(cover).bottom));
    expect(find.text('Logo gian hàng'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Đổi logo'), findsOneWidget);
    final input = find.byType(TextFormField).first;
    expect(find.text('7/200'), findsOneWidget);
    await tester.enterText(input, 'Gian hàng');
    await tester.pump();
    expect(find.text('9/200'), findsOneWidget);
    expect(tester.getRect(input).contains(tester.getCenter(find.text('9/200'))),
        isTrue);
    expect(tester.takeException(), isNull);
  });
}
