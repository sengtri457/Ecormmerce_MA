import 'package:ecormmerce_ma/models/recommendation_models.dart';
import 'package:ecormmerce_ma/services/recent_views_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Recommendation enums', () {
    test('parse backend API values and fall back gracefully on unknown', () {
      expect(
        RecommendationSurface.fromApiValue('HOME_FOR_YOU'),
        RecommendationSurface.homeForYou,
      );
      expect(
        RecommendationSurface.fromApiValue('product_similar'),
        RecommendationSurface.productSimilar,
      );
      expect(
        RecommendationSurface.fromApiValue('BAG_CROSS_SELL'),
        RecommendationSurface.bagCrossSell,
      );
      expect(
        RecommendationSurface.fromApiValue('UNKNOWN'),
        RecommendationSurface.homeForYou,
      );

      expect(
        RecommendationEventType.fromApiValue('ADD_TO_BAG'),
        RecommendationEventType.addToBag,
      );
      expect(
        RecommendationEventType.fromApiValue('bad'),
        RecommendationEventType.impression,
      );

      expect(
        RecommendationStrategy.fromApiValue('CO_PURCHASE'),
        RecommendationStrategy.coPurchase,
      );
      expect(
        RecommendationStrategy.fromApiValue('COMPLEMENTARY'),
        RecommendationStrategy.complementary,
      );
      expect(
        RecommendationStrategy.fromApiValue('OTHER'),
        RecommendationStrategy.trendingFallback,
      );
    });
  });

  group('RecommendationFeed DTO', () {
    test('parses feed and embedded ProductResponse items', () {
      final feed = RecommendationFeed.fromJson({
        'surface': 'PRODUCT_SIMILAR',
        'strategy': 'SIMILAR',
        'items': [
          {
            'product': {
              'id': 104,
              'uuidId': 'prod-uuid-104',
              'title': 'Merino Turtleneck',
              'brand': 'MA ATELIER',
              'basePrice': 85.0,
              'originalPrice': 110.0,
              'discountPercent': 23,
              'rating': 4.8,
              'reviewCount': 14,
              'isNew': true,
              'isFeatured': false,
              'images': [],
              'variants': [],
              'subcategory': {'id': 'sub-1', 'slug': 'knits', 'name': 'Knits'},
            },
            'reason': 'Similar style',
            'score': 84.5,
            'strategy': 'SIMILAR',
          },
        ],
      });

      expect(feed.surface, RecommendationSurface.productSimilar);
      expect(feed.strategy, RecommendationStrategy.similar);
      expect(feed.isNotEmpty, isTrue);
      expect(feed.items, hasLength(1));
      expect(feed.products.single.id, 104);
      expect(feed.products.single.title, 'Merino Turtleneck');
      expect(feed.items.single.reason, 'Similar style');
      expect(feed.items.single.score, 84.5);
      expect(feed.items.single.strategy, RecommendationStrategy.similar);
    });

    test('RecommendationEventPayload omits nulls and caps sessionKey to 64', () {
      final payload = RecommendationEventPayload(
        surface: RecommendationSurface.bagCrossSell,
        eventType: RecommendationEventType.click,
        productId: 104,
        strategy: RecommendationStrategy.complementary,
        position: -1,
        sessionKey: 's' * 80,
      ).toJson();

      expect(payload['surface'], 'BAG_CROSS_SELL');
      expect(payload['eventType'], 'CLICK');
      expect(payload['productId'], 104);
      expect(payload['strategy'], 'COMPLEMENTARY');
      expect(payload.containsKey('sourceProductId'), isFalse);
      expect(payload.containsKey('position'), isFalse);
      expect((payload['sessionKey'] as String).length, 64);
    });
  });

  group('RecentViewsStore', () {
    test('deduplicates, orders most-recent-first, caps at 10, and rotates sessionKey on clear', () {
      final store = RecentViewsStore();
      final initialKey = store.sessionKey;
      expect(initialKey, isNotEmpty);

      store.record(0);
      store.record(-5);
      expect(store.recentProductIds, isEmpty);

      for (var i = 1; i <= 12; i++) {
        store.record(i);
      }
      expect(store.recentProductIds, hasLength(10));
      expect(store.recentProductIds.first, 12);
      expect(store.recentProductIds.last, 3);

      store.record(5);
      expect(store.recentProductIds.first, 5);
      expect(store.recentProductIds.where((id) => id == 5), hasLength(1));

      store.clear(rotateSessionKey: true);
      expect(store.recentProductIds, isEmpty);
      expect(store.sessionKey, isNot(initialKey));
    });
  });
}
