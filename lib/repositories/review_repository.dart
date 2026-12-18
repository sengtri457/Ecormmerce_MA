import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/review_models.dart';

abstract class ReviewRepository {
  Future<PaginationResponse<ProductReview>> getProductReviews(
    int productId, {
    int page = 0,
    int size = 10,
  });

  Future<ProductRatingSummary> getRatingSummary(int productId);

  Future<CustomerProductReviewStatus> getMyReviewStatus(int productId);

  Future<ProductReview> createReview(
    int productId, {
    required double rating,
    String? title,
    String? comment,
  });

  Future<ProductReview> updateReview(
    int productId,
    String reviewId, {
    required double rating,
    String? title,
    String? comment,
  });

  Future<void> deleteReview(int productId, String reviewId);
}

class RemoteReviewRepository implements ReviewRepository {
  final ApiClient _apiClient;

  RemoteReviewRepository(this._apiClient);

  @override
  Future<PaginationResponse<ProductReview>> getProductReviews(
    int productId, {
    int page = 0,
    int size = 10,
  }) async {
    final json = await _apiClient.get(
      '/catalog/products/$productId/reviews',
      queryParameters: {'page': page, 'size': size},
    );
    return PaginationResponse<ProductReview>.fromJson(
      json,
      (item) => ProductReview.fromJson(Map<String, dynamic>.from(item as Map)),
    );
  }

  @override
  Future<ProductRatingSummary> getRatingSummary(int productId) async {
    final json = await _apiClient.get(
      '/catalog/products/$productId/reviews/summary',
    );
    final envelope = SuccessResponse<ProductRatingSummary>.fromJson(
      json,
      (raw) => ProductRatingSummary.fromJson(
        Map<String, dynamic>.from(raw as Map),
      ),
    );
    return envelope.payload;
  }

  @override
  Future<CustomerProductReviewStatus> getMyReviewStatus(int productId) async {
    final json = await _apiClient.get('/products/$productId/reviews/me');
    final envelope = SuccessResponse<CustomerProductReviewStatus>.fromJson(
      json,
      (raw) => CustomerProductReviewStatus.fromJson(
        Map<String, dynamic>.from(raw as Map),
      ),
    );
    return envelope.payload;
  }

  @override
  Future<ProductReview> createReview(
    int productId, {
    required double rating,
    String? title,
    String? comment,
  }) async {
    final body = _buildReviewPayload(rating: rating, title: title, comment: comment);
    final json = await _apiClient.post('/products/$productId/reviews', data: body);
    final envelope = SuccessResponse<ProductReview>.fromJson(
      json,
      (raw) => ProductReview.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  @override
  Future<ProductReview> updateReview(
    int productId,
    String reviewId, {
    required double rating,
    String? title,
    String? comment,
  }) async {
    final body = _buildReviewPayload(rating: rating, title: title, comment: comment);
    final json = await _apiClient.put(
      '/products/$productId/reviews/$reviewId',
      data: body,
    );
    final envelope = SuccessResponse<ProductReview>.fromJson(
      json,
      (raw) => ProductReview.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  @override
  Future<void> deleteReview(int productId, String reviewId) async {
    await _apiClient.delete('/products/$productId/reviews/$reviewId');
  }

  Map<String, dynamic> _buildReviewPayload({
    required double rating,
    String? title,
    String? comment,
  }) {
    final cleanTitle = title?.trim();
    final cleanComment = comment?.trim();
    return {
      'rating': rating,
      if (cleanTitle != null && cleanTitle.isNotEmpty) 'title': cleanTitle,
      if (cleanComment != null && cleanComment.isNotEmpty)
        'comment': cleanComment,
    };
  }
}
