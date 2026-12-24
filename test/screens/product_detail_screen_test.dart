import 'dart:async';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/review_models.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/catalog_repository.dart';
import 'package:ecormmerce_ma/repositories/review_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedInAuthRepo implements AuthRepository {
  final _user = const AuthSessionUser(id: 'uid-1', email: 'dara@example.com');
  final _ctrl = StreamController<AuthSessionUser?>.broadcast();

  @override
  String? get currentAccessToken => 'jwt-token';

  @override
  AuthSessionUser? get currentUser => _user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _ctrl.stream;

  @override
  Future<bool> refreshSession() async => true;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async => _user;

  @override
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async => AuthSignUpResult(user: _user, requiresEmailConfirmation: false);

  @override
  Future<void> resetPasswordForEmail(String email) async {}

  @override
  Future<void> signOut() async {}
}

class _FakeUserRepo implements UserRepository {
  @override
  Future<UserProfile> getCurrentUserProfile() async => UserProfile(
    id: 'uid-1',
    fullName: 'Dara',
    email: 'dara@example.com',
    avatarUrl: '',
    tier: 'Member',
    ordersCount: 1,
    wishlistCount: 0,
  );

  @override
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) => getCurrentUserProfile();
}

class _FakeCatalogRepo implements CatalogRepository {
  final Product detail;

  _FakeCatalogRepo(this.detail);

  @override
  Future<List<String>> getAvailableSizes() async => const ['S', 'M'];

  @override
  Future<Product> getProductById(int id) async => detail;

  @override
  Future<PaginationResponse<Product>> getProducts(
    CatalogProductQuery query,
  ) async => PaginationResponse<Product>(
    statusCode: 200,
    message: 'OK',
    page: 1,
    size: 6,
    totalElements: 0,
    totalPages: 1,
    first: true,
    last: true,
    empty: true,
    hasNext: false,
    hasPrevious: false,
    payload: const [],
  );
}

class _FakeReviewRepo implements ReviewRepository {
  final bool eligible;
  ProductReview? createdReview;

  _FakeReviewRepo({this.eligible = true});

  @override
  Future<ProductReview> createReview(
    int productId, {
    required double rating,
    String? title,
    String? comment,
  }) async {
    createdReview = ProductReview(
      id: 'rev-new',
      productId: productId,
      reviewerName: 'Dara',
      rating: rating,
      title: title,
      comment: comment,
      verifiedPurchase: true,
    );
    return createdReview!;
  }

  @override
  Future<void> deleteReview(int productId, String reviewId) async {}

  @override
  Future<CustomerProductReviewStatus> getMyReviewStatus(int productId) async =>
      CustomerProductReviewStatus(
        productId: productId,
        eligibleToReview: eligible,
        hasReviewed: createdReview != null,
        review: createdReview,
      );

  @override
  Future<PaginationResponse<ProductReview>> getProductReviews(
    int productId, {
    int page = 0,
    int size = 10,
  }) async => PaginationResponse<ProductReview>(
    statusCode: 200,
    message: 'OK',
    page: 1,
    size: 10,
    totalElements: 1,
    totalPages: 1,
    first: true,
    last: true,
    empty: false,
    hasNext: false,
    hasPrevious: false,
    payload: const [
      ProductReview(
        id: 'rev-existing',
        productId: 101,
        reviewerName: 'Bopha',
        rating: 5.0,
        title: 'Tailored perfection',
        comment: 'Fits true to size.',
        verifiedPurchase: true,
      ),
    ],
  );

  @override
  Future<ProductRatingSummary> getRatingSummary(int productId) async =>
      const ProductRatingSummary(
        productId: 101,
        averageRating: 5.0,
        reviewCount: 1,
        ratingDistribution: {5: 1},
      );

  @override
  Future<ProductReview> updateReview(
    int productId,
    String reviewId, {
    required double rating,
    String? title,
    String? comment,
  }) async => createReview(productId, rating: rating, title: title, comment: comment);
}

void main() {
  final sampleProduct = Product.fromApiJson({
    'id': 101,
    'uuidId': 'uuid-101',
    'title': 'Atelier Cashmere Overcoat',
    'brand': 'MA Atelier',
    'basePrice': 296.0,
    'originalPrice': 370.0,
    'discountPercent': 20,
    'rating': 5.0,
    'reviewCount': 1,
    'isNew': true,
    'isFeatured': true,
    'description': 'Virgin wool overcoat.',
    'variants': [
      {
        'id': 'var-s',
        'sku': 'COAT-S',
        'colorName': 'Black',
        'colorHex': '#000000',
        'size': 'S',
        'stockQuantity': 0,
        'priceOverride': null,
      },
      {
        'id': 'var-m',
        'sku': 'COAT-M',
        'colorName': 'Black',
        'colorHex': '#000000',
        'size': 'M',
        'stockQuantity': 3,
        'priceOverride': 310.0,
      },
    ],
  });

  testWidgets('ProductDetailScreen enforces variant stock and submits verified review', (
    tester,
  ) async {
    final reviewRepo = _FakeReviewRepo(eligible: true);
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _SignedInAuthRepo(),
      userRepository: _FakeUserRepo(),
      catalogRepository: _FakeCatalogRepo(sampleProduct),
      reviewRepository: reviewRepo,
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: MaterialApp(home: ProductDetailScreen(product: sampleProduct)),
      ),
    );
    await tester.pumpAndSettle();

    // Opens on 'M', the first in-stock variant
    expect(find.text('ONLY 3 LEFT'), findsOneWidget);

    // Open SizePickerBottomSheet via the size selector pill and pick sold-out 'S'
    await tester.ensureVisible(find.text('SIZE:'));
    await tester.tap(find.text('M').first);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CupertinoPicker), const Offset(0, 44));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SELECT SIZE'));
    await tester.pumpAndSettle();
    expect(find.text('OUT OF STOCK'), findsNWidgets(2));

    // Back to 'M'
    await tester.tap(find.text('S').first);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CupertinoPicker), const Offset(0, -44));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SELECT SIZE'));
    await tester.pumpAndSettle();

    expect(find.text('ONLY 3 LEFT'), findsOneWidget);
    expect(find.text('\$310'), findsOneWidget);
    expect(find.text('ADD TO BAG'), findsOneWidget);

    // Public review renders and verified buyer can write a review
    expect(find.text('Tailored perfection'), findsOneWidget);
    await tester.ensureVisible(find.text('WRITE A REVIEW'));
    await tester.tap(find.text('WRITE A REVIEW'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Worth it');
    await tester.enterText(find.byType(TextField).at(1), 'Amazing fabric');
    await tester.tap(find.text('SUBMIT RATING'));
    await tester.pumpAndSettle();

    expect(reviewRepo.createdReview?.title, 'Worth it');
    expect(reviewRepo.createdReview?.comment, 'Amazing fabric');
  });
}
