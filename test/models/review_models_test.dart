import 'package:ecormmerce_ma/models/review_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Review DTOs', () {
    test('ProductReview parses backend ReviewResponse', () {
      final review = ProductReview.fromJson({
        'id': 'rev-uuid-1',
        'productId': 101,
        'productTitle': 'Atelier Cashmere Overcoat',
        'userId': 'user-uuid-1',
        'reviewerName': 'Sok Dara',
        'rating': 5.0,
        'title': 'Impeccable drape',
        'comment': 'Warm virgin wool and clean tailoring.',
        'verifiedPurchase': true,
        'createdAt': '2026-12-16T10:00:00Z',
      });

      expect(review.id, 'rev-uuid-1');
      expect(review.productId, 101);
      expect(review.rating, 5.0);
      expect(review.verifiedPurchase, isTrue);
      expect(review.title, 'Impeccable drape');
    });

    test('ProductRatingSummary parses stringified star distribution map', () {
      final summary = ProductRatingSummary.fromJson({
        'productId': 101,
        'averageRating': 4.75,
        'reviewCount': 4,
        'ratingDistribution': {'5': 3, '4': 1, '3': 0, '2': 0, '1': 0},
      });

      expect(summary.averageRating, 4.75);
      expect(summary.reviewCount, 4);
      expect(summary.ratingDistribution[5], 3);
      expect(summary.ratingDistribution[4], 1);
    });

    test('CustomerProductReviewStatus parses eligibility and existing review', () {
      final status = CustomerProductReviewStatus.fromJson({
        'productId': 101,
        'eligibleToReview': true,
        'hasReviewed': true,
        'review': {
          'id': 'rev-uuid-1',
          'productId': 101,
          'reviewerName': 'Dara',
          'rating': 4.0,
          'title': 'Great',
          'verifiedPurchase': true,
        },
      });

      expect(status.eligibleToReview, isTrue);
      expect(status.hasReviewed, isTrue);
      expect(status.review?.id, 'rev-uuid-1');
    });
  });
}
