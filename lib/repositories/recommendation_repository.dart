import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/recommendation_models.dart';

abstract class RecommendationRepository {
  Future<RecommendationFeed> getForYou({
    int limit = 8,
    String? departmentId,
    List<int> recentProductIds = const [],
    List<int> excludeProductIds = const [],
  });

  Future<RecommendationFeed> getSimilarProducts(
    int productId, {
    int limit = 6,
  });

  Future<RecommendationFeed> getCartCrossSell({
    int limit = 6,
    List<int> seedProductIds = const [],
  });

  Future<void> recordProductView(int productId);

  Future<void> recordEvent(RecommendationEventPayload event);
}

class RemoteRecommendationRepository implements RecommendationRepository {
  final ApiClient _apiClient;

  RemoteRecommendationRepository(this._apiClient);

  static String? _formatIdCsv(List<int> ids, {required int maxCount}) {
    final unique = <int>{};
    for (final id in ids) {
      if (id > 0) {
        unique.add(id);
        if (unique.length >= maxCount) break;
      }
    }
    if (unique.isEmpty) return null;
    return unique.join(',');
  }

  @override
  Future<RecommendationFeed> getForYou({
    int limit = 8,
    String? departmentId,
    List<int> recentProductIds = const [],
    List<int> excludeProductIds = const [],
  }) async {
    final clampedLimit = limit.clamp(1, 20);
    final cleanDept = departmentId?.trim();
    final recentCsv = _formatIdCsv(recentProductIds, maxCount: 10);
    final excludeCsv = _formatIdCsv(excludeProductIds, maxCount: 20);

    final json = await _apiClient.get(
      '/recommendations/for-you',
      queryParameters: <String, dynamic>{
        'limit': clampedLimit,
        if (cleanDept != null && cleanDept.isNotEmpty)
          'departmentId': cleanDept,
        'recentProductIds': ?recentCsv,
        'excludeProductIds': ?excludeCsv,
      },
    );
    return _parseFeed(json);
  }

  @override
  Future<RecommendationFeed> getSimilarProducts(
    int productId, {
    int limit = 6,
  }) async {
    if (productId <= 0) {
      return const RecommendationFeed.empty(
        surface: RecommendationSurface.productSimilar,
      );
    }
    final json = await _apiClient.get(
      '/recommendations/products/$productId/similar',
      queryParameters: <String, dynamic>{'limit': limit.clamp(1, 20)},
    );
    return _parseFeed(json);
  }

  @override
  Future<RecommendationFeed> getCartCrossSell({
    int limit = 6,
    List<int> seedProductIds = const [],
  }) async {
    final seedCsv = _formatIdCsv(seedProductIds, maxCount: 20);
    final json = await _apiClient.get(
      '/recommendations/cart-cross-sell',
      queryParameters: <String, dynamic>{
        'limit': limit.clamp(1, 20),
        'seedProductIds': ?seedCsv,
      },
    );
    return _parseFeed(json);
  }

  @override
  Future<void> recordProductView(int productId) async {
    if (productId <= 0) return;
    await _apiClient.post(
      '/recommendations/views',
      data: <String, dynamic>{'productId': productId},
    );
  }

  @override
  Future<void> recordEvent(RecommendationEventPayload event) async {
    if (event.productId <= 0) return;
    await _apiClient.post('/recommendations/events', data: event.toJson());
  }

  RecommendationFeed _parseFeed(Map<String, dynamic> json) {
    final envelope = SuccessResponse<RecommendationFeed>.fromJson(
      json,
      (raw) => RecommendationFeed.fromJson(
        Map<String, dynamic>.from(raw as Map),
      ),
    );
    return envelope.payload;
  }
}
