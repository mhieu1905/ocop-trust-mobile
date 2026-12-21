import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/features/checkout/data/voucher_models.dart';
import 'package:ocop_trust_mobile/features/seller_onboarding/data/seller_onboarding_models.dart';
import 'package:ocop_trust_mobile/features/seller_onboarding/presentation/seller_onboarding_screen.dart';
import 'package:ocop_trust_mobile/features/traceability/data/scan_history_storage.dart';
import 'package:ocop_trust_mobile/features/vouchers/presentation/voucher_hub_screen.dart';
import 'package:ocop_trust_mobile/shared/utils/share_helper.dart';

void main() {
  group('Seller onboarding models', () {
    test('does not infer a seller type from missing or unknown data', () {
      expect(SellerEntityType.fromApi(null), isNull);
      expect(SellerEntityType.fromApi('unknown'), isNull);
    });

    test('parses pending seller application status and shop summary', () {
      final status = SellerApplicationStatusModel.fromJson(<String, dynamic>{
        'hasProfile': true,
        'id': 'sp-1',
        'sellerType': 'cooperative',
        'legalName': 'HTX Nong San Tay Bac',
        'taxCode': '0123456789',
        'bankName': 'Vietcombank',
        'bankAccountNumber': '0123456789012',
        'bankAccountHolder': 'HTX NONG SAN TAY BAC',
        'status': 'pending_review',
        'submittedAt': '2026-12-18T10:00:00.000Z',
        'shop': <String, dynamic>{
          'id': 'shop-1',
          'name': 'Dac San Tay Bac',
          'phone': '0912345678',
          'contactName': 'Nguyen Van A',
          'province': 'Son La',
          'ward': 'Moc Chau',
          'detailAddress': 'Ban Ang',
          'status': 'pending',
        },
      });

      expect(status.hasProfile, isTrue);
      expect(status.isPending, isTrue);
      expect(status.isApproved, isFalse);
      expect(
        SellerEntityType.fromApi(status.sellerType),
        SellerEntityType.cooperative,
      );
      expect(status.shop?.fullAddress, 'Ban Ang, Moc Chau, Son La');
    });

    test('serializes RegisterSellerPayload omitting empty optional fields', () {
      const payload = RegisterSellerPayload(
        sellerType: SellerEntityType.household,
        legalName: '  Ho Kinh Doanh Tra Thai  ',
        taxCode: '   ',
        bankName: 'Agribank',
        bankAccountNumber: '1234567890',
        bankAccountHolder: 'NGUYEN VAN B',
        shopName: 'Tra Tan Cuong OCOP',
        shopPhone: '0987654321',
        contactName: 'Nguyen Van B',
        provinceId: 'prov-1',
        wardId: 'ward-1',
        province: 'Thai Nguyen',
        ward: 'Tan Cuong',
        detailAddress: 'Xom Hong Thai',
      );

      final json = payload.toJson();
      expect(json['sellerType'], 'household');
      expect(json['legalName'], 'Ho Kinh Doanh Tra Thai');
      expect(json.containsKey('taxCode'), isFalse);
      expect(json['provinceId'], 'prov-1');
      expect(json['wardId'], 'ward-1');
    });
  });

  group('ShareHelper & ScanHistoryItem', () {
    test('builds canonical public share URLs and formatted share message', () {
      const sampleHash =
          'ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789';

      expect(
        ShareHelper.productUrl('prod-123'),
        'https://www.ocop-trust.online/products/prod-123',
      );
      expect(
        ShareHelper.shopUrl('shop-456'),
        'https://www.ocop-trust.online/shops/shop-456',
      );
      expect(
        ShareHelper.productTraceabilityUrl(sampleHash),
        'https://www.ocop-trust.online/traceability/verify/${sampleHash.toLowerCase()}',
      );
      expect(
        ShareHelper.batchTraceabilityUrl(sampleHash),
        'https://www.ocop-trust.online/traceability/batch/${sampleHash.toLowerCase()}',
      );

      final message = ShareHelper.buildShareMessage(
        title: 'Tra Shan Tuyet 5 sao',
        subtitle: 'Xuat xu Ha Giang',
        url: ShareHelper.productUrl('prod-123'),
      );
      expect(message, contains('Tra Shan Tuyet 5 sao'));
      expect(message, contains('Xuat xu Ha Giang'));
      expect(message, contains('https://www.ocop-trust.online/products/prod-123'));
    });

    test('round-trips ScanHistoryItem JSON and formats shortHash', () {
      const sampleHash =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      final item = ScanHistoryItem(
        hash: sampleHash,
        isBatch: true,
        scannedAt: DateTime.utc(2026, 12, 18, 12, 0),
        title: 'Lo LOT-2026-01',
        subtitle: 'Lam Dong',
        verified: true,
      );

      final restored = ScanHistoryItem.fromJson(item.toJson());
      expect(restored.hash, sampleHash);
      expect(restored.isBatch, isTrue);
      expect(restored.routePath, '/traceability/batch/$sampleHash');
      expect(restored.shortHash, '01234567…89abcdef');
      expect(restored.verified, isTrue);
    });
  });

  group('Group 1 widget smoke tests', () {
    testWidgets('VoucherHubScreen renders and filters platform/shipping vouchers',
        (tester) async {
      final mockVouchers = <VoucherModel>[
        const VoucherModel(
          id: 'v1',
          code: 'OCOP10',
          name: 'Giam 10% don OCOP',
          scope: 'PLATFORM',
          type: 'PRODUCT_DISCOUNT',
          discountType: 'PERCENTAGE',
          discountValue: 10,
          maxDiscountAmount: 30000,
          minOrderValue: 100000,
        ),
        const VoucherModel(
          id: 'v2',
          code: 'FREESHIP20',
          name: 'Mien phi van chuyen',
          scope: 'PLATFORM',
          type: 'SHIPPING_DISCOUNT',
          discountType: 'FIXED_AMOUNT',
          discountValue: 20000,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            availableVouchersHubProvider.overrideWith((ref) async => mockVouchers),
          ],
          child: const MaterialApp(home: VoucherHubScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('OCOP10'), findsOneWidget);
      expect(find.text('FREESHIP20'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Freeship'));
      await tester.pumpAndSettle();

      expect(find.text('FREESHIP20'), findsOneWidget);
      expect(find.text('OCOP10'), findsNothing);
    });

    testWidgets('SellerOnboardingScreen prompts login for guests',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: SellerOnboardingScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Vui lòng đăng nhập'), findsOneWidget);
      expect(find.text('Đăng nhập ngay'), findsOneWidget);
    });
  });
}
