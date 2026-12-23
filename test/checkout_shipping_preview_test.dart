import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/core/network/api_exception.dart';
import 'package:ocop_trust_mobile/features/account/data/address_api.dart';
import 'package:ocop_trust_mobile/features/account/data/address_models.dart';
import 'package:ocop_trust_mobile/features/cart/data/cart_models.dart';
import 'package:ocop_trust_mobile/features/cart/presentation/cart_controller.dart';
import 'package:ocop_trust_mobile/features/checkout/data/checkout_api.dart';
import 'package:ocop_trust_mobile/features/checkout/data/checkout_models.dart';
import 'package:ocop_trust_mobile/features/checkout/presentation/checkout_screen.dart';

void main() {
  testWidgets('clears the previous quote and requires a valid replacement',
      (tester) async {
    final api = await _openCheckout(tester);
    expect(_orderButton(tester).onPressed, isNull);

    api.requests.single.response.complete(_quote(12000));
    await tester.pumpAndSettle();
    expect(_orderButton(tester).onPressed, isNotNull);
    expect(find.text('Đặt hàng & Tạo mã VietQR (112.000đ)'), findsOneWidget);

    await _selectAddress(tester, 'Second recipient');
    expect(api.requests.last.addressId, 'second');
    expect(_orderButton(tester).onPressed, isNull);
    expect(find.textContaining('112.000đ'), findsNothing);

    api.requests.last.response.completeError(
      const ApiException(message: 'Không thể tải báo giá.'),
    );
    await tester.pumpAndSettle();
    expect(_orderButton(tester).onPressed, isNull);
    await tester.scrollUntilVisible(find.text('Thử lại'), 350);
    await tester.ensureVisible(find.text('Thử lại'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thử lại'));
    await tester.pump();
    expect(api.requests, hasLength(3));
    expect(api.requests.last.addressId, 'second');

    api.requests.last.response.complete(
      const ShippingPreviewResponse(totalShippingFee: 0, shops: []),
    );
    await tester.pumpAndSettle();
    expect(_orderButton(tester).onPressed, isNull);
    expect(
      find.text('Chưa có báo giá vận chuyển đầy đủ cho đơn hàng.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Thử lại'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thử lại'));
    await tester.pump();
    expect(api.requests, hasLength(4));
    api.requests.last.response.complete(_quote(0));
    await tester.pumpAndSettle();
    expect(find.text('Đặt hàng & Tạo mã VietQR (100.000đ)'), findsOneWidget);
    expect(_orderButton(tester).onPressed, isNotNull);
  });

  testWidgets('ignores a late quote after switching delivery addresses',
      (tester) async {
    final api = await _openCheckout(tester);
    final firstRequest = api.requests.single;

    await _selectAddress(tester, 'Second recipient');
    api.requests.last.response.complete(_quote(23000));
    await tester.pumpAndSettle();
    expect(find.text('Đặt hàng & Tạo mã VietQR (123.000đ)'), findsOneWidget);

    firstRequest.response.complete(_quote(12000));
    await tester.pumpAndSettle();
    expect(find.text('Đặt hàng & Tạo mã VietQR (123.000đ)'), findsOneWidget);
    expect(_orderButton(tester).onPressed, isNotNull);
  });
}

Future<_CheckoutApi> _openCheckout(WidgetTester tester) async {
  final api = _CheckoutApi();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        cartControllerProvider.overrideWith(_CartController.new),
        addressesProvider.overrideWith(
          (ref) async => [
            _address('first', 'First recipient', isDefault: true),
            _address('second', 'Second recipient'),
          ],
        ),
        checkoutApiProvider.overrideWithValue(api),
      ],
      child: const MaterialApp(home: CheckoutScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

Future<void> _selectAddress(WidgetTester tester, String name) async {
  await tester.tap(find.textContaining(name));
  await tester.pump();
}

ElevatedButton _orderButton(WidgetTester tester) => tester.widget(
      find.ancestor(
        of: find.textContaining('Đặt hàng & Tạo mã VietQR'),
        matching: find.byType(ElevatedButton),
      ),
    );

UserAddressModel _address(
  String id,
  String name, {
  bool isDefault = false,
}) =>
    UserAddressModel.fromJson({
      'id': id,
      'recipientName': name,
      'phone': '0900000000',
      'fullAddress': 'Delivery address $id',
      'isDefault': isDefault,
    });

ShippingPreviewResponse _quote(num fee) => ShippingPreviewResponse(
      totalShippingFee: fee,
      shops: [
        ShopShippingPreviewModel(
          shopId: 'shop',
          shopName: 'Shop',
          subtotal: 100000,
          totalWeightGram: 100,
          shippingFee: fee,
          selectedServiceCode: 'STANDARD',
        ),
      ],
    );

class _CheckoutApi implements CheckoutApi {
  final requests =
      <({String addressId, Completer<ShippingPreviewResponse> response})>[];

  @override
  Future<ShippingPreviewResponse> previewShipping({
    required String addressId,
    required String paymentMethod,
    Map<String, String>? shopShippingServices,
    List<String>? cartItemIds,
  }) {
    final response = Completer<ShippingPreviewResponse>();
    requests.add((addressId: addressId, response: response));
    return response.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CartController extends CartController {
  @override
  Future<CartModel> build() async => const CartModel(
        id: 'cart',
        totalItems: 1,
        totalQuantity: 1,
        totalAmount: 100000,
        shopGroups: [
          ShopCartGroupModel(
            shopId: 'shop',
            shopName: 'Shop',
            shopTotal: 100000,
            items: [
              CartItemModel(
                id: 'item',
                productVariantId: 'variant',
                productName: 'Product',
                variantTitle: 'Variant',
                price: 100000,
                quantity: 1,
                totalPrice: 100000,
                stock: 1,
                shopId: 'shop',
                shopName: 'Shop',
              ),
            ],
          ),
        ],
      );
}
