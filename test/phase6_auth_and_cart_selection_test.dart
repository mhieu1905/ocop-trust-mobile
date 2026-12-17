import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/features/cart/data/cart_models.dart';
import 'package:ocop_trust_mobile/features/checkout/data/checkout_models.dart';

void main() {
  group('CartModel selection helpers', () {
    const itemA1 = CartItemModel(
      id: 'item-a1',
      productVariantId: 'var-a1',
      productName: 'Trà Shan Tuyết 5★',
      variantTitle: 'Hộp 250g',
      price: 150000,
      quantity: 2,
      totalPrice: 300000,
      stock: 10,
      shopId: 'shop-a',
      shopName: 'HTX Suối Giàng',
    );
    const itemA2 = CartItemModel(
      id: 'item-a2',
      productVariantId: 'var-a2',
      productName: 'Mật Ong Hoa Rừng',
      variantTitle: 'Chai 500ml',
      price: 200000,
      quantity: 1,
      totalPrice: 200000,
      stock: 5,
      shopId: 'shop-a',
      shopName: 'HTX Suối Giàng',
    );
    const itemB1 = CartItemModel(
      id: 'item-b1',
      productVariantId: 'var-b1',
      productName: 'Gạo ST25 OCOP 5★',
      variantTitle: 'Túi 5kg',
      price: 180000,
      quantity: 3,
      totalPrice: 540000,
      stock: 20,
      shopId: 'shop-b',
      shopName: 'HTX Sóc Trăng',
    );

    const sampleCart = CartModel(
      id: 'cart-1',
      totalItems: 3,
      totalQuantity: 6,
      totalAmount: 1040000,
      shopGroups: <ShopCartGroupModel>[
        ShopCartGroupModel(
          shopId: 'shop-a',
          shopName: 'HTX Suối Giàng',
          items: <CartItemModel>[itemA1, itemA2],
          shopTotal: 500000,
        ),
        ShopCartGroupModel(
          shopId: 'shop-b',
          shopName: 'HTX Sóc Trăng',
          items: <CartItemModel>[itemB1],
          shopTotal: 540000,
        ),
      ],
    );

    test('allItemIds returns every item id across shop groups', () {
      expect(
        sampleCart.allItemIds,
        equals(<String>{'item-a1', 'item-a2', 'item-b1'}),
      );
    });

    test('findItemByVariantId finds matching item or returns null', () {
      expect(sampleCart.findItemByVariantId('var-b1')?.id, equals('item-b1'));
      expect(sampleCart.findItemByVariantId('missing-var'), isNull);
    });

    test('subsetByItemIds recalculates shop groups, quantities, and totals', () {
      final subset = sampleCart.subsetByItemIds(<String>{'item-a2', 'item-b1'});

      expect(subset.shopGroups.length, equals(2));
      expect(subset.shopGroups.first.items.length, equals(1));
      expect(subset.shopGroups.first.shopTotal, equals(200000));
      expect(subset.shopGroups.last.shopTotal, equals(540000));
      expect(subset.totalItems, equals(2));
      expect(subset.totalQuantity, equals(4));
      expect(subset.totalAmount, equals(740000));
    });

    test('subsetByItemIds omits empty shop groups and returns empty when none selected', () {
      final singleShop = sampleCart.subsetByItemIds(<String>{'item-a1'});
      expect(singleShop.shopGroups.length, equals(1));
      expect(singleShop.shopGroups.first.shopId, equals('shop-a'));
      expect(singleShop.totalAmount, equals(300000));

      final emptySubset = sampleCart.subsetByItemIds(<String>{});
      expect(emptySubset.isEmpty, isTrue);
      expect(emptySubset.totalAmount, equals(0));
    });
  });

  test('CheckoutRouteArgs preserves optional cartItemIds', () {
    const args = CheckoutRouteArgs(cartItemIds: <String>['item-a1']);
    expect(args.cartItemIds, equals(<String>['item-a1']));
  });
}
