import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/app/theme/app_colors.dart';
import 'package:ocop_trust_mobile/app/theme/app_theme.dart';
import 'package:ocop_trust_mobile/features/auth/data/auth_models.dart';
import 'package:ocop_trust_mobile/features/auth/presentation/auth_controller.dart';
import 'package:ocop_trust_mobile/features/cart/data/cart_models.dart';
import 'package:ocop_trust_mobile/features/cart/presentation/cart_controller.dart';
import 'package:ocop_trust_mobile/features/cart/presentation/cart_screen.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_models.dart';
import 'package:ocop_trust_mobile/features/catalog/presentation/catalog_providers.dart';
import 'package:ocop_trust_mobile/features/home/presentation/home_screen.dart';
import 'package:ocop_trust_mobile/features/notifications/data/notification_api.dart';

void main() {
  testWidgets('home targets are large and preorder text contrasts with gold',
      (tester) async {
    final preorderProduct = ProductModel.fromJson({
      'id': 'preorder',
      'name': 'Preorder product',
      'ocopStar': 5,
      'isPreOrder': true,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_SignedInAuth.new),
          unreadNotificationCountProvider
              .overrideWith(_NoUnreadNotifications.new),
          categoriesProvider.overrideWith((ref) async => []),
          featuredProductsProvider
              .overrideWith((ref) async => [preorderProduct]),
          newestProductsProvider.overrideWith((ref) async => []),
          forYouRecommendationsProvider.overrideWith(
            (ref) async => const ProductRecommendationListModel(
              strategy: 'TRENDING_FALLBACK',
              items: [],
            ),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    for (final label in ['Trợ lý AI OCOP', 'Thông báo']) {
      final size = tester.getSize(find.byTooltip(label));
      expect(size.width, greaterThanOrEqualTo(kMinInteractiveDimension));
      expect(size.height, greaterThanOrEqualTo(kMinInteractiveDimension));
    }
    final starPill = find
        .ancestor(
          of: find.text('5★ Quốc gia'),
          matching: find.byWidgetPredicate(
            (widget) => widget is InkWell || widget is GestureDetector,
          ),
        )
        .first;
    expect(
      tester.getSize(starPill).height,
      greaterThanOrEqualTo(kMinInteractiveDimension),
    );

    final badge = tester.widget<Text>(find.text('Đặt trước'));
    expect(
      _contrast(badge.style!.color!, AppColors.brandGold),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets('cart quantity controls respond at the edges on a narrow screen',
      (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (_) async => null,
    );
    final cart = _TestCart();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_SignedInAuth.new),
          cartControllerProvider.overrideWith(() => cart),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const CartScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final checkboxes = find.byType(Checkbox);
    expect(checkboxes, findsNWidgets(3));
    for (var index = 0; index < 3; index++) {
      final size = tester.getSize(checkboxes.at(index));
      expect(size.width, greaterThanOrEqualTo(kMinInteractiveDimension));
      expect(size.height, greaterThanOrEqualTo(kMinInteractiveDimension));
    }
    final deleteSize = tester.getSize(find.byTooltip('Xóa sản phẩm'));
    expect(deleteSize.width, greaterThanOrEqualTo(kMinInteractiveDimension));
    expect(deleteSize.height, greaterThanOrEqualTo(kMinInteractiveDimension));

    await tester.tapAt(
      tester.getCenter(find.byIcon(Icons.add_rounded)) + const Offset(19, 0),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(
      tester.getCenter(find.byIcon(Icons.remove_rounded)) - const Offset(19, 0),
    );
    await tester.pumpAndSettle();
    expect(cart.quantities, [3, 1]);

    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    final purchase = find.widgetWithText(ElevatedButton, 'Mua (0)');
    final button = tester.widget<ElevatedButton>(purchase);
    expect(button.onPressed, isNull);
    final foreground =
        button.style!.foregroundColor!.resolve({WidgetState.disabled});
    final background =
        button.style!.backgroundColor!.resolve({WidgetState.disabled});
    expect(_contrast(foreground!, background!), greaterThanOrEqualTo(4.5));
  });
}

double _contrast(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  return a > b ? (a + 0.05) / (b + 0.05) : (b + 0.05) / (a + 0.05);
}

class _NoUnreadNotifications extends UnreadNotificationCountNotifier {
  @override
  Future<int> build() async => 0;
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

class _TestCart extends CartController {
  final quantities = <int>[];

  @override
  Future<CartModel> build() async => const CartModel(
        id: 'cart',
        totalItems: 1,
        totalQuantity: 2,
        totalAmount: 200000,
        shopGroups: [
          ShopCartGroupModel(
            shopId: 'shop',
            shopName: 'Shop',
            shopTotal: 200000,
            items: [
              CartItemModel(
                id: 'item',
                productVariantId: 'variant',
                productName: 'Tea',
                variantTitle: '250 g',
                price: 100000,
                quantity: 2,
                totalPrice: 200000,
                stock: 4,
                shopId: 'shop',
                shopName: 'Shop',
              ),
            ],
          ),
        ],
      );

  @override
  Future<void> updateQuantity({
    required String itemId,
    required int quantity,
  }) async {
    quantities.add(quantity);
  }
}
