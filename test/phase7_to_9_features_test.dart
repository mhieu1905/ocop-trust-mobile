import 'package:flutter_test/flutter_test.dart';
import 'package:ocop_trust_mobile/features/assistant/data/assistant_models.dart';
import 'package:ocop_trust_mobile/features/catalog/data/catalog_models.dart';
import 'package:ocop_trust_mobile/features/chat/data/chat_models.dart';
import 'package:ocop_trust_mobile/features/ocop_map/data/ocop_map_models.dart';
import 'package:ocop_trust_mobile/features/ocop_map/data/vietnam_provinces_map_data.dart';
import 'package:ocop_trust_mobile/features/reviews/data/review_models.dart';

void main() {
  group('Batch 7: Smart Recommendations, Chatbot History, My Reviews', () {
    test('ProductRecommendationListModel parses strategy and badge label', () {
      final model = ProductRecommendationListModel.fromJson(<String, dynamic>{
        'strategy': 'PGVECTOR_SEMANTIC',
        'seedCount': 3,
        'items': <Map<String, dynamic>>[],
      });

      expect(model.strategy, equals('PGVECTOR_SEMANTIC'));
      expect(model.seedCount, equals(3));
      expect(model.strategyBadgeLabel, equals('Gợi ý ngữ nghĩa AI'));
    });

    test('CatalogProductQuery serializes provinceCode cleanly', () {
      const query = CatalogProductQuery(provinceCode: 'tn', ocopStar: 5);
      final params = query.toQueryParameters();

      expect(query.hasActiveFilters, isTrue);
      expect(params['provinceCode'], equals('TN'));
      expect(params['ocopStar'], equals(5));
    });

    test('AssistantChatMessage.fromHistoryJson maps USER and ASSISTANT roles', () {
      final userMsg = AssistantChatMessage.fromHistoryJson(<String, dynamic>{
        'id': 'm1',
        'role': 'USER',
        'content': 'Tìm trà OCOP 5 sao',
      });
      final aiMsg = AssistantChatMessage.fromHistoryJson(<String, dynamic>{
        'id': 'm2',
        'role': 'ASSISTANT',
        'content': 'Gợi ý Trà Tân Cương 5★',
        'metadata': <String, dynamic>{
          'suggestedFollowUps': <String>['Xem giá dưới 300k'],
        },
      });

      expect(userMsg.isUser, isTrue);
      expect(aiMsg.isUser, isFalse);
      expect(aiMsg.suggestedFollowUps, equals(<String>['Xem giá dưới 300k']));
    });

    test('MyReviewModel.canEdit enforces 30-day window', () {
      final recent = MyReviewModel(
        id: 'r1',
        productId: 'p1',
        orderItemId: 'oi1',
        rating: 5,
        createdAt: DateTime.now().subtract(const Duration(days: 5)),
      );
      final expired = MyReviewModel(
        id: 'r2',
        productId: 'p1',
        orderItemId: 'oi2',
        rating: 4,
        createdAt: DateTime.now().subtract(const Duration(days: 40)),
      );

      expect(recent.canEdit, isTrue);
      expect(expired.canEdit, isFalse);
    });
  });

  group('Batch 8: Buyer-Seller Chat models', () {
    test('ChatMessageModel parses embedded Product and Order context cards', () {
      final msg = ChatMessageModel.fromJson(<String, dynamic>{
        'id': 'msg-1',
        'conversationId': 'conv-1',
        'senderId': 'user-1',
        'content': 'Shop ơi lô này còn không?',
        'imageUrls': <String>['https://cdn.ocop-trust.online/chat/1.jpg'],
        'contextType': 'PRODUCT',
        'contextProductId': 'prod-1',
        'contextProduct': <String, dynamic>{
          'id': 'prod-1',
          'name': 'Trà Shan Tuyết 5★',
          'ocopStar': 5,
        },
        'createdAt': '2026-12-17T08:00:00.000Z',
      });

      expect(msg.imageUrls.length, equals(1));
      expect(msg.contextProduct?.name, equals('Trà Shan Tuyết 5★'));
      expect(msg.contextProduct?.ocopStar, equals(5));
    });
  });

  group('Batch 9: Interactive 34-Province OCOP Map', () {
    test('contains all 34 canonical provinces and both archipelagos', () {
      expect(kVietnamProvinceShapes.length, equals(34));
      expect(kVietnamArchipelagos.length, equals(2));
      expect(
        kVietnamArchipelagos.map((a) => a.id),
        containsAll(<String>['HOANG_SA', 'TRUONG_SA']),
      );
    });

    test('parseSvgPolygonPath builds valid non-empty hit-testable paths', () {
      for (final shape in kVietnamProvinceShapes) {
        final path = parseSvgPolygonPath(shape.pathData);
        final bounds = path.getBounds();
        expect(bounds.isEmpty, isFalse, reason: 'Empty bounds for ${shape.code}');
        expect(bounds.width, greaterThan(0));
        expect(bounds.height, greaterThan(0));
      }

      final square = parseSvgPolygonPath('M0,0L10,0L10,10L0,10Z');
      expect(square.contains(const Offset(5, 5)), isTrue);
      expect(square.contains(const Offset(20, 20)), isFalse);
    });

    test('OcopMapSummaryModel indexes provinces by code', () {
      final summary = OcopMapSummaryModel.fromJson(<String, dynamic>{
        'totals': <String, dynamic>{
          'totalProducts': 24,
          'totalShops': 8,
          'coveredProvinces': 5,
          'star3Count': 6,
          'star4Count': 10,
          'star5Count': 8,
        },
        'provinces': <Map<String, dynamic>>[
          <String, dynamic>{
            'code': 'TN',
            'name': 'Thái Nguyên',
            'region': 'NORTH',
            'totalProducts': 7,
            'star3Count': 1,
            'star4Count': 2,
            'star5Count': 4,
            'totalShops': 2,
            'featuredShops': <Map<String, dynamic>>[],
          },
        ],
      });

      expect(summary.totals.totalProducts, equals(24));
      expect(summary.byCode['TN']?.name, equals('Thái Nguyên'));
      expect(summary.byCode['TN']?.regionLabel, equals('Miền Bắc'));
    });
  });
}
