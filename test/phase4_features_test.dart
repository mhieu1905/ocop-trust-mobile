import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/core/network/api_client.dart';
import 'package:ocop_trust_mobile/core/utils/formatters.dart';
import 'package:ocop_trust_mobile/features/checkout/data/checkout_models.dart';
import 'package:ocop_trust_mobile/features/checkout/data/voucher_models.dart';
import 'package:ocop_trust_mobile/features/notifications/data/notification_models.dart';
import 'package:ocop_trust_mobile/features/orders/data/order_models.dart';
import 'package:ocop_trust_mobile/features/shop/data/shop_models.dart';
import 'package:ocop_trust_mobile/features/traceability/data/traceability_api.dart';
import 'package:ocop_trust_mobile/features/traceability/data/traceability_models.dart';

void main() {
  test('reads carrier delivery estimates from the shipping preview', () {
    final preview = ShippingPreviewResponse.fromJson({
      'shops': [
        {
          'availableServices': [
            {'serviceCode': 'STK', 'estimatedTime': ' 72 giờ '},
            {
              'serviceCode': 'VHT',
              'estimatedTime': '48 giờ',
              'estimatedDeliveryTime': '24 giờ',
            },
            {
              'serviceCode': 'LEGACY',
              'estimatedTime': ' ',
              'estimatedDeliveryTime': '2 - 4 days',
            },
            {'serviceCode': 'STANDARD'},
          ],
        },
      ],
    });

    expect(
      preview.shops.single.availableServices
          .map((option) => option.estimatedDeliveryTime),
      ['72 giờ', '48 giờ', '2 - 4 days', null],
    );
  });

  const sampleHash =
      '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08';

  group('Traceability v2 QR parsing and batch models', () {
    test('parses product and batch QR URLs into distinct routes', () {
      final productTarget = TraceabilityApi.parseQrTarget(
        'https://ocop-trust.online/traceability/$sampleHash',
      );
      expect(productTarget, isNotNull);
      expect(productTarget!.isBatch, isFalse);
      expect(productTarget.routePath, '/traceability/$sampleHash');

      final batchTarget = TraceabilityApi.parseQrTarget(
        'https://ocop-trust.online/traceability/batch/$sampleHash',
      );
      expect(batchTarget, isNotNull);
      expect(batchTarget!.isBatch, isTrue);
      expect(batchTarget.routePath, '/traceability/batch/$sampleHash');
    });

    test('parses BatchVerificationResultModel with 5-stage timeline and fileSha256', () {
      final result = BatchVerificationResultModel.fromJson(<String, dynamic>{
        'verified': true,
        'offChainValid': true,
        'onChainStatus': 'ANCHORED',
        'batchHash': sampleHash,
        'txHash': '0xabc123',
        'blockchainNetwork': 'sepolia',
        'batch': <String, dynamic>{
          'id': 'batch-1',
          'batchCode': 'LOT-2026-12',
          'manufactureDate': '2026-12-01',
          'expiryDate': '2027-12-01',
          'expired': false,
          'quantity': 500,
          'unit': 'hop',
          'timelineEvents': <Map<String, dynamic>>[
            <String, dynamic>{
              'stage': 'HARVESTED',
              'title': 'Thu hoach buoi da xanh',
              'occurredAt': '2026-11-28',
              'location': 'Ben Tre',
            },
            <String, dynamic>{
              'stage': 'QUALITY_TESTED',
              'title': 'Kiem dinh VietGAP',
              'occurredAt': '2026-11-30',
            },
          ],
        },
        'product': <String, dynamic>{
          'id': 'prod-1',
          'name': 'Gạo ST25 Sóc Trăng',
          'originProvince': 'Sóc Trăng',
          'originLocation': 'Mỹ Xuyên',
          'ocopStar': 5,
          'shopName': 'HTX Sóc Trăng',
          'traceabilityHash': sampleHash,
        },
        'certificate': <String, dynamic>{
          'no': 'OCOP-2026-01',
          'fileSha256': sampleHash,
          'expired': false,
        },
        'scanStats': <String, dynamic>{
          'totalScans': 12,
          'uniqueDevices24h': 3,
          'anomalyWarning': false,
        },
      });

      expect(result.verified, isTrue);
      expect(result.batch.batchCode, 'LOT-2026-12');
      expect(result.batch.timelineEvents.length, 2);
      expect(result.batch.timelineEvents.first.stageLabel, 'Thu hoạch');
      expect(result.certificate.fileSha256, sampleHash);
    });

    test('detects BATCH_RECALLED emergency notification metadata', () {
      final recallNotification = NotificationModel.fromJson(<String, dynamic>{
        'id': 'notif-1',
        'title': 'Cảnh báo thu hồi lô hàng',
        'body': 'Lô LOT-01 đã bị thu hồi.',
        'type': 'SYSTEM',
        'isRead': false,
        'createdAt': '2026-12-13T08:00:00.000Z',
        'metadata': <String, dynamic>{
          'eventType': 'BATCH_RECALLED',
          'orderId': 'order-99',
          'batchHash': sampleHash,
        },
      });

      expect(recallNotification.isBatchRecallAlert, isTrue);
      expect(recallNotification.orderId, 'order-99');
      expect(recallNotification.batchHash, sampleHash);
    });
  });

  group('Public Shop, Wishlist, Voucher, and Order Detail lifecycle', () {
    test('parses PublicShopDetailModel, WishlistItemModel, and VoucherModel', () {
      final shop = PublicShopDetailModel.fromJson(<String, dynamic>{
        'id': 'shop-1',
        'name': 'HTX Nông Sản Tây Bắc',
        'province': 'Sơn La',
        'ward': 'Mộc Châu',
        'followerCount': 240,
        'totalProducts': 18,
        'averageRating': 4.9,
        'totalReviews': 85,
      });
      expect(shop.formattedLocation, 'Mộc Châu, Sơn La');
      expect(shop.followerCount, 240);

      final wishlist = WishlistItemModel.fromJson(<String, dynamic>{
        'id': 'w-1',
        'productId': 'p-1',
        'name': 'Trà Shan Tuyết Cổ Thụ',
        'ocopStar': 5,
        'originProvince': 'Hà Giang',
        'minPrice': 195000,
        'shopId': 'shop-1',
        'mediaUrls': <String>['https://example.com/tea.jpg'],
      });
      expect(wishlist.displayImageUrl, 'https://example.com/tea.jpg');

      final voucher = VoucherModel.fromJson(<String, dynamic>{
        'id': 'v-1',
        'code': 'OCOPFREE30',
        'name': 'Freeship 30K',
        'scope': 'PLATFORM',
        'type': 'SHIPPING_DISCOUNT',
        'discountType': 'FIXED_AMOUNT',
        'discountValue': 30000,
        'minOrderValue': 150000,
      });
      expect(voucher.isShippingVoucher, isTrue);
      expect(voucher.badgeLabel, 'Freeship');
    });

    test('evaluates OrderModel PayOS resume, receipt completion, and batch links', () {
      final order = OrderModel.fromJson(<String, dynamic>{
        'id': 'ord-1',
        'orderNo': 'ORD-20261213-01',
        'shopId': 'shop-1',
        'shopName': 'HTX Bến Tre',
        'paymentMethod': 'PAYOS',
        'paymentStatus': 'PENDING',
        'orderStatus': 'PENDING',
        'subtotal': 200000,
        'shippingFee': 25000,
        'totalAmount': 215000,
        'voucherCode': 'OCOP10K',
        'productDiscountAmount': 10000,
        'payOsPaymentInfo': <String, dynamic>{
          'qrImageUrl': 'https://img.vietqr.io/test.png',
          'accountNumber': '123456789',
          'amount': 215000,
        },
        'createdAt': '2026-12-13T08:00:00.000Z',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'item-1',
            'productId': 'prod-1',
            'productVariantId': 'var-1',
            'productName': 'Mật ong hoa nhãn',
            'variantTitle': 'Chai 500ml',
            'price': 200000,
            'quantity': 1,
            'totalPrice': 200000,
            'batchCodeSnapshot': 'LOT-HONEY-01',
            'batchHashSnapshot': sampleHash,
          },
        ],
      });

      expect(order.canResumePayOs, isTrue);
      expect(order.items.first.hasBatchTraceability, isTrue);

      final deliveredWithPendingDispute = OrderModel.fromJson(<String, dynamic>{
        'id': 'ord-2',
        'orderNo': 'ORD-20261213-02',
        'shopId': 'shop-1',
        'paymentMethod': 'COD',
        'paymentStatus': 'PAID',
        'orderStatus': 'DELIVERED',
        'subtotal': 100000,
        'shippingFee': 20000,
        'totalAmount': 120000,
        'createdAt': '2026-12-13T08:00:00.000Z',
        'returnRequest': <String, dynamic>{
          'id': 'ret-1',
          'status': 'PENDING',
          'requestType': 'REFUND_ONLY',
          'reason': 'DAMAGED_EXPIRED',
        },
        'items': const <Map<String, dynamic>>[],
      });

      expect(deliveredWithPendingDispute.canConfirmReceipt, isFalse);
    });

    test('sanitizes downloaded PDF filenames and masks refund bank account PII', () {
      expect(
        ApiClient.sanitizeSafeFilename('../../etc/passwd'),
        'passwd',
      );
      expect(
        ApiClient.sanitizeSafeFilename(r'..\evil\hoa don #1.pdf'),
        'hoa_don__1.pdf',
      );
      expect(
        AppFormatters.maskBankAccount('0123456789'),
        '****6789',
      );
    });
  });
}
