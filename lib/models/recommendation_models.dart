import 'product.dart';

enum RecommendationSurface {
  homeForYou('HOME_FOR_YOU'),
  productSimilar('PRODUCT_SIMILAR'),
  bagCrossSell('BAG_CROSS_SELL');

  final String apiValue;
  const RecommendationSurface(this.apiValue);

  static RecommendationSurface fromApiValue(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in RecommendationSurface.values) {
      if (value.apiValue == normalized) return value;
    }
    return RecommendationSurface.homeForYou;
  }
}

enum RecommendationEventType {
  impression('IMPRESSION'),
  click('CLICK'),
  addToBag('ADD_TO_BAG');

  final String apiValue;
  const RecommendationEventType(this.apiValue);

  static RecommendationEventType fromApiValue(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in RecommendationEventType.values) {
      if (value.apiValue == normalized) return value;
    }
    return RecommendationEventType.impression;
  }
}

enum RecommendationStrategy {
  hybrid('HYBRID'),
  similar('SIMILAR'),
  coPurchase('CO_PURCHASE'),
  complementary('COMPLEMENTARY'),
  trendingFallback('TRENDING_FALLBACK');

  final String apiValue;
  const RecommendationStrategy(this.apiValue);

  static RecommendationStrategy fromApiValue(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in RecommendationStrategy.values) {
      if (value.apiValue == normalized) return value;
    }
    return RecommendationStrategy.trendingFallback;
  }
}

class RecommendedProductItem {
  final Product product;
  final String reason;
  final double score;
  final RecommendationStrategy strategy;

  const RecommendedProductItem({
    required this.product,
    required this.reason,
    required this.score,
    required this.strategy,
  });

  /// Empty when the reason only repeats the [heading] above the products.
  String reasonUnder(String heading) =>
      reason.toLowerCase() == heading.toLowerCase() ? '' : reason;

  factory RecommendedProductItem.fromJson(Map<String, dynamic> json) {
    final rawProduct = json['product'];
    if (rawProduct is! Map) {
      throw const FormatException(
        'RecommendedProductItem requires a product map.',
      );
    }
    return RecommendedProductItem(
      product: Product.fromApiJson(Map<String, dynamic>.from(rawProduct)),
      reason: (json['reason'] as String?)?.trim() ?? '',
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      strategy: RecommendationStrategy.fromApiValue(
        json['strategy']?.toString(),
      ),
    );
  }
}

class RecommendationFeed {
  final RecommendationSurface surface;
  final RecommendationStrategy strategy;
  final List<RecommendedProductItem> items;

  const RecommendationFeed({
    required this.surface,
    required this.strategy,
    required this.items,
  });

  const RecommendationFeed.empty({
    this.surface = RecommendationSurface.homeForYou,
    this.strategy = RecommendationStrategy.trendingFallback,
  }) : items = const [];

  bool get isEmpty => items.isEmpty;
  bool get isNotEmpty => items.isNotEmpty;
  List<Product> get products =>
      items.map((item) => item.product).toList(growable: false);

  factory RecommendationFeed.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List? ?? const [];
    final parsedItems = rawItems
        .whereType<Map>()
        .map(
          (item) =>
              RecommendedProductItem.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();

    return RecommendationFeed(
      surface: RecommendationSurface.fromApiValue(json['surface']?.toString()),
      strategy: RecommendationStrategy.fromApiValue(
        json['strategy']?.toString(),
      ),
      items: parsedItems,
    );
  }
}

class RecommendationEventPayload {
  final RecommendationSurface surface;
  final RecommendationEventType eventType;
  final int productId;
  final int? sourceProductId;
  final RecommendationStrategy strategy;
  final int? position;
  final String? sessionKey;

  const RecommendationEventPayload({
    required this.surface,
    required this.eventType,
    required this.productId,
    this.sourceProductId,
    required this.strategy,
    this.position,
    this.sessionKey,
  });

  Map<String, dynamic> toJson() {
    final rawSession = sessionKey?.trim();
    final safeSession = (rawSession != null && rawSession.isNotEmpty)
        ? (rawSession.length > 64 ? rawSession.substring(0, 64) : rawSession)
        : null;

    return <String, dynamic>{
      'surface': surface.apiValue,
      'eventType': eventType.apiValue,
      'productId': productId,
      if (sourceProductId != null && sourceProductId! > 0)
        'sourceProductId': sourceProductId,
      'strategy': strategy.apiValue,
      if (position != null && position! >= 0) 'position': position,
      'sessionKey': ?safeSession,
    };
  }
}
