class ProductReview {
  final String id;
  final int productId;
  final String productTitle;
  final String userId;
  final String reviewerName;
  final double rating;
  final String? title;
  final String? comment;
  final bool verifiedPurchase;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ProductReview({
    required this.id,
    required this.productId,
    this.productTitle = '',
    this.userId = '',
    this.reviewerName = '',
    required this.rating,
    this.title,
    this.comment,
    this.verifiedPurchase = false,
    this.createdAt,
    this.updatedAt,
  });

  factory ProductReview.fromJson(Map<String, dynamic> json) {
    return ProductReview(
      id: json['id']?.toString() ?? '',
      productId: (json['productId'] as num?)?.toInt() ?? 0,
      productTitle: json['productTitle'] as String? ?? '',
      userId: json['userId']?.toString() ?? '',
      reviewerName: json['reviewerName'] as String? ?? 'Verified Client',
      rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
      title: json['title'] as String?,
      comment: json['comment'] as String?,
      verifiedPurchase: json['verifiedPurchase'] as bool? ?? false,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}

class ProductRatingSummary {
  final int productId;
  final double averageRating;
  final int reviewCount;
  final Map<int, int> ratingDistribution;

  const ProductRatingSummary({
    required this.productId,
    required this.averageRating,
    required this.reviewCount,
    this.ratingDistribution = const {},
  });

  factory ProductRatingSummary.fromJson(Map<String, dynamic> json) {
    final rawDist = json['ratingDistribution'];
    final dist = <int, int>{};
    if (rawDist is Map) {
      for (final entry in rawDist.entries) {
        final star = int.tryParse(entry.key.toString());
        final count = (entry.value as num?)?.toInt();
        if (star != null && count != null) {
          dist[star] = count;
        }
      }
    }

    return ProductRatingSummary(
      productId: (json['productId'] as num?)?.toInt() ?? 0,
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      ratingDistribution: dist,
    );
  }
}

class CustomerProductReviewStatus {
  final int productId;
  final bool eligibleToReview;
  final bool hasReviewed;
  final ProductReview? review;

  const CustomerProductReviewStatus({
    required this.productId,
    this.eligibleToReview = false,
    this.hasReviewed = false,
    this.review,
  });

  factory CustomerProductReviewStatus.fromJson(Map<String, dynamic> json) {
    final rawReview = json['review'];
    return CustomerProductReviewStatus(
      productId: (json['productId'] as num?)?.toInt() ?? 0,
      eligibleToReview: json['eligibleToReview'] as bool? ?? false,
      hasReviewed: json['hasReviewed'] as bool? ?? false,
      review: rawReview is Map
          ? ProductReview.fromJson(Map<String, dynamic>.from(rawReview))
          : null,
    );
  }
}
