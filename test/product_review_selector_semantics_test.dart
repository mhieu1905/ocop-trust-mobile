import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/app/theme/app_theme.dart';
import 'package:ocop_trust_mobile/core/network/paginated_list_controller.dart';
import 'package:ocop_trust_mobile/features/auth/data/auth_models.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/auth_controller.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_models.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/catalog_providers.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/product_detail_screen.dart';
import 'package:ocop_trust_mobile/features/orders/data/order_models.dart';
import 'package:ocop_trust_mobile/features/orders/data/orders_api.dart';
import 'package:ocop_trust_mobile/features/orders/presentation/order_detail_screen.dart';
import 'package:ocop_trust_mobile/features/orders/presentation/orders_screen.dart';
import 'package:ocop_trust_mobile/features/reviews/data/review_models.dart';
import 'package:ocop_trust_mobile/features/reviews/data/reviews_api.dart';
import 'package:ocop_trust_mobile/features/reviews/presentation/my_reviews_screen.dart';
import 'package:ocop_trust_mobile/features/reviews/presentation/widgets/review_rating_selector.dart';

void main() {
  testWidgets('product variants expose stock, selection and accessibility taps',
      (tester) async {
    final product = ProductModel.fromJson({
      'id': 'rice',
      'name': 'Cooperative rice',
      'variants': [
        {'id': 'small', 'name': 'Túi 1 kg', 'price': 30000, 'stock': 3},
        {'id': 'medium', 'name': 'Túi 2 kg', 'price': 55000, 'stock': 4},
        {'id': 'large', 'name': 'Túi 5 kg', 'price': 130000, 'stock': 0},
      ],
    });
    const recommendations = ProductRecommendationListModel(
      strategy: 'TRENDING_FALLBACK',
      items: [],
    );
    await _pumpScreen(
      tester,
      const ProductDetailScreen(productId: 'rice'),
      [
        authControllerProvider.overrideWith(() => _TestAuth(signedIn: false)),
        productDetailProvider.overrideWith((ref, id) async => product),
        productReviewsProvider.overrideWith(
          (ref, query) async => ProductReviewSummary.fromJson({}),
        ),
        boughtTogetherProductsProvider.overrideWith(
          (ref, id) async => recommendations,
        ),
        similarProductsProvider
            .overrideWith((ref, id) async => recommendations),
      ],
    );

    const first = 'Túi 1 kg · Còn 3';
    const second = 'Túi 2 kg · Còn 4';
    const unavailable = 'Túi 5 kg (Hết hàng)';
    await _showText(tester, unavailable);
    _expectChoice(first, selected: true);
    _expectChoice(second, selected: false);
    _expectChoice(unavailable, selected: false, enabled: false);

    tester.semantics.tap(find.semantics.byLabel(second));
    await tester.pumpAndSettle();
    _expectChoice(first, selected: false);
    _expectChoice(second, selected: true);
    _expectChoice(unavailable, selected: false, enabled: false);
  });

  for (final (description, screen, action, initialRating) in [
    ('new review in review hub', const MyReviewsScreen(), 'Viết đánh giá', 5),
    (
      'edit review in review hub',
      const MyReviewsScreen(initialTabIndex: 1),
      'Sửa',
      3,
    ),
    ('new review in orders list', const OrdersScreen(), 'Đánh giá', 5),
    (
      'new review in order detail',
      const OrderDetailScreen(orderId: 'order'),
      'Đánh giá',
      5,
    ),
  ]) {
    testWidgets('$description has exactly one accessible selected rating',
        (tester) async {
      await _pumpScreen(tester, screen, _reviewOverrides());
      await _showText(tester, action);
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();

      _expectRating(initialRating);
      tester.semantics.tap(find.semantics.byLabel('2 sao'));
      await tester.pumpAndSettle();
      _expectRating(2);
      expect(
        find.descendant(
          of: find.byType(ReviewRatingSelector),
          matching: find.byIcon(Icons.star_rounded),
        ),
        findsNWidgets(2),
      );
    });
  }
}

void _expectChoice(
  String label, {
  required bool selected,
  bool enabled = true,
}) {
  final node = find.semantics.byLabel(label).evaluate().single;
  expect(
    node,
    isSemantics(
      label: label,
      isButton: true,
      isSelected: selected,
      hasSelectedState: true,
      isInMutuallyExclusiveGroup: true,
      hasEnabledState: true,
      isEnabled: enabled,
      hasTapAction: enabled,
    ),
  );
}

void _expectRating(int rating) {
  for (var star = 1; star <= 5; star++) {
    _expectChoice('$star sao', selected: star == rating);
  }
}

Future<void> _showText(WidgetTester tester, String label) async {
  final text = find.text(label);
  if (text.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      text,
      200,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await tester.ensureVisible(text);
  await tester.pumpAndSettle();
}

Future<void> _pumpScreen(
  WidgetTester tester,
  Widget screen,
  List<Override> overrides,
) async {
  await tester.binding.setSurfaceSize(
    Size(screen is OrderDetailScreen ? 550 : 390, 844),
  );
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

List<Override> _reviewOverrides() {
  final order = OrderModel.fromJson({
    'id': 'order',
    'orderNo': 'OCOP-001',
    'orderStatus': 'COMPLETED',
    'items': [
      {'id': 'item', 'productName': 'Rice', 'variantTitle': '1 kg'},
    ],
  });
  return [
    authControllerProvider.overrideWith(() => _TestAuth(signedIn: true)),
    myOrdersProvider.overrideWith(
      () => PaginatedListController<OrderModel, String?>(
        (_, __) => (_) async => (items: [order], hasNextPage: false),
        (item) => item.id,
      ),
    ),
    orderDetailProvider.overrideWith((ref, id) async => order),
    orderTrackingProvider.overrideWith((ref, id) async => []),
    pendingReviewsProvider.overrideWith(
      (ref) async => [
        PendingReviewItemModel.fromJson({
          'orderId': 'order',
          'orderItemId': 'item',
          'productName': 'Rice',
        }),
      ],
    ),
    myReviewsProvider.overrideWith(
      (ref) async => [
        MyReviewModel.fromJson({
          'id': 'review',
          'orderItemId': 'item',
          'rating': 3,
          'createdAt': DateTime.now().toIso8601String(),
        }),
      ],
    ),
  ];
}

class _TestAuth extends AuthController {
  _TestAuth({required this.signedIn});

  final bool signedIn;

  @override
  AuthState build() => AuthState(
        isInitialized: true,
        user: signedIn
            ? const AuthUser(
                id: 'buyer',
                email: 'buyer@example.test',
                fullName: 'Buyer',
                role: 'CONSUMER',
              )
            : null,
      );
}
