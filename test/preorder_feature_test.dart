import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/features/cart/data/cart_models.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_models.dart';
import 'package:ocop_trust_mobile/features/checkout/data/checkout_models.dart';
import 'package:ocop_trust_mobile/features/orders/data/order_models.dart';

void main() {
  group('Pre-order mobile models', () {
    test('ProductModel and CatalogProductQuery parse and serialize pre-order fields', () {
      final product = ProductModel.fromJson(<String, dynamic>{
        'id': 'prod-pre-1',
        'shopId': 'shop-1',
        'categoryId': 'cat-1',
        'name': 'Luc Ngan Lychee Pre-order',
        'originProvince': 'Bac Giang',
        'originLocation': 'Luc Ngan',
        'ocopStar': 4,
        'manufactureDate': '2026-12-01',
        'shelfLifeMonths': 1,
        'isPreOrder': true,
        'preOrderLeadDays': 7,
      });

      expect(product.isPreOrder, isTrue);
      expect(product.preOrderLeadDays, 7);

      const query = CatalogProductQuery(isPreOrder: true);
      expect(query.hasActiveFilters, isTrue);
      expect(query.toQueryParameters()['isPreOrder'], isTrue);
      expect(query.copyWith(clearIsPreOrder: true).isPreOrder, isNull);
    });

    test('CartItemModel and ShopShippingPreviewModel expose pre-order and groupKey', () {
      final cartItem = CartItemModel.fromJson(<String, dynamic>{
        'id': 'ci-1',
        'productVariantId': 'var-1',
        'productName': 'Seasonal Lychee',
        'variantTitle': '5kg Box',
        'price': 250000,
        'quantity': 2,
        'totalPrice': 500000,
        'stock': 20,
        'shopId': 'shop-1',
        'shopName': 'HTX Luc Ngan',
        'isPreOrder': true,
        'preOrderLeadDays': 10,
      });

      expect(cartItem.isPreOrder, isTrue);
      expect(cartItem.preOrderLeadDays, 10);

      final shipping = ShopShippingPreviewModel.fromJson(<String, dynamic>{
        'groupKey': 'shop-1:preorder',
        'shopId': 'shop-1',
        'shopName': 'HTX Luc Ngan',
        'isPreOrder': true,
        'preOrderLeadDays': 10,
        'expectedShipDate': '2027-01-01',
        'subtotal': 500000,
        'totalWeightGram': 10000,
        'shippingFee': 35000,
        'selectedServiceCode': 'VCN',
      });

      expect(shipping.effectiveGroupKey, 'shop-1:preorder');
      expect(shipping.isPreOrder, isTrue);
      expect(shipping.preOrderLeadDays, 10);
      expect(shipping.expectedShipDate, '2027-01-01');
    });

    test('OrderModel and OrderItemModel parse pre-order snapshots and expectedShipDate', () {
      final order = OrderModel.fromJson(<String, dynamic>{
        'id': 'ord-1',
        'orderNo': 'ORD-PRE-01',
        'shopId': 'shop-1',
        'paymentMethod': 'COD',
        'paymentStatus': 'PENDING',
        'orderStatus': 'PENDING',
        'subtotal': 500000,
        'shippingFee': 35000,
        'totalAmount': 535000,
        'isPreOrder': true,
        'preOrderLeadDays': 10,
        'expectedShipDate': '2027-01-01',
        'createdAt': '2026-12-22T08:00:00.000Z',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'oi-1',
            'productId': 'prod-pre-1',
            'productVariantId': 'var-1',
            'productName': 'Seasonal Lychee',
            'variantTitle': '5kg Box',
            'price': 250000,
            'quantity': 2,
            'totalPrice': 500000,
            'isPreOrderSnapshot': true,
            'preOrderLeadDaysSnapshot': 10,
          },
        ],
      });

      expect(order.isPreOrder, isTrue);
      expect(order.preOrderLeadDays, 10);
      expect(order.expectedShipDate, '2027-01-01');
      expect(order.items.single.isPreOrderSnapshot, isTrue);
      expect(order.items.single.preOrderLeadDaysSnapshot, 10);
    });
  });
}
