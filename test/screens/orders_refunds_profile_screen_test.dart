import 'dart:async';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/models/department_taxonomy.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/refund_models.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/order_repository.dart';
import 'package:ecormmerce_ma/repositories/refund_repository.dart';
import 'package:ecormmerce_ma/repositories/storefront_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_history_screen.dart';
import 'package:ecormmerce_ma/screens/profile/edit_profile_screen.dart';
import 'package:ecormmerce_ma/screens/profile/user_profile_screen.dart';
import 'package:ecormmerce_ma/screens/refunds/refund_request_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepo implements AuthRepository {
  AuthSessionUser? _user;
  final _controller = StreamController<AuthSessionUser?>.broadcast();

  _FakeAuthRepo({AuthSessionUser? initialUser}) : _user = initialUser;

  @override
  String? get currentAccessToken => _user != null ? 'fake-token' : null;

  @override
  AuthSessionUser? get currentUser => _user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _controller.stream;

  @override
  Future<bool> refreshSession() async => _user != null;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async => _user!;

  @override
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async => AuthSignUpResult(user: _user, requiresEmailConfirmation: false);

  @override
  Future<void> resetPasswordForEmail(String email) async {}

  @override
  Future<AuthSessionUser?> signInWithGoogle() async => null;

  @override
  Future<void> updatePassword(String password) async {}

  @override
  Future<void> signOut() async {
    _user = null;
    _controller.add(null);
  }
}

class _FakeUserRepo implements UserRepository {
  @override
  Future<void> deleteCurrentUser() async {}

  UserProfile profile;
  Map<String, String?>? lastUpdate;

  _FakeUserRepo(this.profile);

  @override
  Future<UserProfile> getCurrentUserProfile() async => profile;

  @override
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) async {
    lastUpdate = {
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'avatarUrl': avatarUrl,
    };
    profile = profile.copyWith(
      fullName: fullName,
      phoneNumber: phoneNumber,
      avatarUrl: avatarUrl,
    );
    return profile;
  }
}

class _FakeStorefrontRepo implements StorefrontRepository {
  @override
  Future<List<StoreBanner>> getBanners() async => const [];

  @override
  Future<PublicStoreSettings> getSettings() async => const PublicStoreSettings(
    storeName: 'MA Atelier',
    supportEmail: 'help@ma-atelier.test',
    supportPhone: '+855 23 888 999',
    refundWindowDays: 14,
    refundPolicySummary: 'Refunds accepted within 14 days of payment.',
  );

  @override
  Future<List<DepartmentTaxonomy>> getDepartments() async => const [];

  @override
  Future<List<CategoryItem>> getCategoriesByDepartment(
    String departmentId, {
    String departmentSlug = '',
  }) async => const [];

  @override
  Future<HomePageProducts> getHomePageProducts({int size = 4}) async =>
      const HomePageProducts();

  @override
  Future<DepartmentProducts> getDepartmentProducts(
    String departmentId, {
    int size = 4,
  }) async => const DepartmentProducts();
}

class _FakeOrderRepo implements OrderRepository {
  @override
  Future<CheckoutOrder> switchToCash(String orderId) =>
      throw UnimplementedError();

  final List<OrderStatus?> requestedFilters = [];
  OrderDetail detailToReturn;
  final List<OrderSummary> page0;
  final List<OrderSummary> page1;

  _FakeOrderRepo({
    required this.detailToReturn,
    this.page0 = const [],
    this.page1 = const [],
  });

  @override
  Future<PaginationResponse<OrderSummary>> getOrders({
    OrderStatus? status,
    String? orderNumber,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  }) async {
    requestedFilters.add(status);
    final source = page == 0 ? page0 : page1;
    final filtered = status == null
        ? source
        : source.where((o) => o.status == status).toList();
    return PaginationResponse<OrderSummary>(
      statusCode: 200,
      message: 'ok',
      page: page + 1,
      size: size,
      totalElements: page0.length + page1.length,
      totalPages: page1.isEmpty ? 1 : 2,
      first: page == 0,
      last: page > 0 || page1.isEmpty,
      empty: filtered.isEmpty,
      hasNext: page == 0 && page1.isNotEmpty && status == null,
      hasPrevious: page > 0,
      payload: filtered,
    );
  }

  @override
  Future<OrderDetail> getOrderDetail(String orderId) async => detailToReturn;

  @override
  Future<OrderDetail> cancelOrder(String orderId, {String? note}) async {
    detailToReturn = OrderDetail(
      orderId: detailToReturn.orderId,
      orderNumber: detailToReturn.orderNumber,
      status: OrderStatus.cancelled,
      subtotal: detailToReturn.subtotal,
      shippingFee: detailToReturn.shippingFee,
      discountAmount: detailToReturn.discountAmount,
      totalAmount: detailToReturn.totalAmount,
      estimatedShipDate: null,
    );
    return detailToReturn;
  }
}

class _FakeRefundRepo implements RefundRepository {
  RefundModel? current;

  _FakeRefundRepo({this.current});

  @override
  Future<RefundModel> submitRefundRequest({
    required String orderId,
    required String reason,
    required String idempotencyKey,
    String? customerRefundAccount,
  }) async {
    current = RefundModel(
      refundId: 'ref-new',
      orderId: orderId,
      orderNumber: 'MA-PAID',
      status: RefundStatus.requested,
      amount: 120,
      reason: reason,
      customerRefundAccount: customerRefundAccount,
    );
    return current!;
  }

  @override
  Future<RefundModel?> getOrderRefund(String orderId) async => current;

  @override
  Future<PaginationResponse<RefundModel>> getRefunds({
    RefundStatus? status,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  }) async => throw UnimplementedError();
}

Future<AppDependencies> _buildDeps({
  OrderRepository? orderRepo,
  RefundRepository? refundRepo,
  UserRepository? userRepo,
}) async {
  final user = const AuthSessionUser(
    id: 'user-1',
    email: 'chan@example.com',
    fullName: 'Chan Lina',
  );
  final deps = AppDependencies.createDefault(
    config: AppConfig.resolve(isAndroid: false),
    authRepository: _FakeAuthRepo(initialUser: user),
    userRepository:
        userRepo ??
        _FakeUserRepo(
          UserProfile(
            id: 'user-1',
            fullName: 'Chan Lina',
            email: 'chan@example.com',
            phoneNumber: '+85512000111',
            avatarUrl: '',
            tier: 'GOLD',
            ordersCount: 4,
            wishlistCount: 3,
            addressesCount: 2,
          ),
        ),
    storefrontRepository: _FakeStorefrontRepo(),
    orderRepository:
        orderRepo ??
        _FakeOrderRepo(
          detailToReturn: const OrderDetail(
            orderId: 'ord-1',
            orderNumber: 'MA-001',
            status: OrderStatus.paid,
            subtotal: 120,
            shippingFee: 0,
            discountAmount: 0,
            totalAmount: 120,
          ),
        ),
    refundRepository: refundRepo ?? _FakeRefundRepo(),
  );
  await deps.authController.restoreSession();
  await deps.storefrontController.bootstrap();
  return deps;
}

void main() {
  testWidgets(
    'OrderHistoryScreen filters, paginates, and hides ship date on cancelled orders',
    (tester) async {
      final orderRepo = _FakeOrderRepo(
        detailToReturn: const OrderDetail(
          orderId: 'ord-1',
          orderNumber: 'MA-PAID',
          status: OrderStatus.paid,
          subtotal: 120,
          shippingFee: 0,
          discountAmount: 0,
          totalAmount: 120,
        ),
        page0: const [
          OrderSummary(
            orderId: 'ord-1',
            orderNumber: 'MA-PAID',
            status: OrderStatus.paid,
            itemCount: 1,
            totalAmount: 120,
            estimatedShipDate: '2026-12-25',
          ),
          OrderSummary(
            orderId: 'ord-2',
            orderNumber: 'MA-CANCELLED',
            status: OrderStatus.cancelled,
            itemCount: 1,
            totalAmount: 55,
            estimatedShipDate: '2026-12-26',
          ),
        ],
        page1: const [
          OrderSummary(
            orderId: 'ord-3',
            orderNumber: 'MA-PAGE2',
            status: OrderStatus.delivered,
            itemCount: 2,
            totalAmount: 210,
          ),
        ],
      );
      final deps = await _buildDeps(orderRepo: orderRepo);

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(home: OrderHistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('MA-PAID'), findsOneWidget);
      expect(find.text('MA-CANCELLED'), findsOneWidget);
      expect(find.text('Estimated ship date: Dec 25, 2026'), findsOneWidget);
      expect(find.text('Estimated ship date: Dec 26, 2026'), findsNothing);

      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(find.text('MA-PAGE2'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Active'));
      await tester.pumpAndSettle();
      expect(find.text('MA-PAID'), findsOneWidget);
      expect(find.text('MA-CANCELLED'), findsNothing);
    },
  );

  testWidgets(
    'OrderDetailScreen allows cancelling PAYMENT_PENDING and hides ship date afterwards',
    (tester) async {
      final fixedNow = DateTime.utc(2026, 12, 21, 10, 0);
      final orderRepo = _FakeOrderRepo(
        detailToReturn: OrderDetail(
          orderId: 'ord-p1',
          orderNumber: 'MA-PENDING',
          status: OrderStatus.paymentPending,
          subtotal: 80,
          shippingFee: 0,
          discountAmount: 0,
          totalAmount: 80,
          paymentExpiresAt: DateTime.utc(2026, 12, 21, 10, 15),
          estimatedShipDate: '2026-12-24',
        ),
      );
      final deps = await _buildDeps(orderRepo: orderRepo);

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: OrderDetailScreen(orderId: 'ord-p1', clock: () => fixedNow),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pay now'), findsOneWidget);
      expect(find.text('Cancel order'), findsOneWidget);
      // The time left to pay matters more than the ship date.
      expect(find.textContaining('Pay before'), findsOneWidget);

      await tester.ensureVisible(find.text('Cancel order').last);
      await tester.tap(find.text('Cancel order').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel order').last);
      await tester.pumpAndSettle();

      expect(find.text('Order cancelled'), findsOneWidget);
      expect(find.text('Pay now'), findsNothing);
      expect(find.text('Estimated ship date: Dec 24, 2026'), findsNothing);
    },
  );

  testWidgets(
    'OrderDetailScreen enforces refund window and opens RefundRequestScreen',
    (tester) async {
      final paidOrder = OrderDetail(
        orderId: 'ord-paid',
        orderNumber: 'MA-PAID',
        status: OrderStatus.paid,
        subtotal: 120,
        shippingFee: 0,
        discountAmount: 0,
        totalAmount: 120,
        refundEligibleUntil: DateTime.utc(2026, 12, 28, 10, 0),
      );
      final orderRepo = _FakeOrderRepo(detailToReturn: paidOrder);
      final deps = await _buildDeps(orderRepo: orderRepo);

      // Expired window hides REQUEST REFUND
      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: OrderDetailScreen(
              orderId: 'ord-paid',
              clock: () => DateTime.utc(2026, 12, 30),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Request refund'), findsNothing);
      expect(find.textContaining('Refund window expired on'), findsOneWidget);

      // Eligible window shows REQUEST REFUND and navigates cleanly
      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: OrderDetailScreen(
              orderId: 'ord-paid',
              key: UniqueKey(),
              clock: () => DateTime.utc(2026, 12, 22),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Request refund'), findsOneWidget);
      await tester.ensureVisible(find.text('Request refund'));
      await tester.tap(find.text('Request refund'));
      await tester.pumpAndSettle();
      expect(find.byType(RefundRequestScreen), findsOneWidget);

      // Submit validation and success flow
      await tester.tap(find.text('Submit refund request'));
      await tester.pump();
      expect(
        find.text('Please describe the reason for your refund request.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byType(TextFormField).first,
        'Zipper arrived broken',
      );
      await tester.tap(find.text('Submit refund request'));
      await tester.pump();
      expect(
        find.text('Please enter where to send your refund.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextFormField).last, 'dara@bkrt');
      await tester.ensureVisible(find.text('Submit refund request'));
      await tester.tap(find.text('Submit refund request'));
      await tester.pumpAndSettle();

      expect(find.text('Current refund status'), findsOneWidget);
      expect(find.text('Requested'), findsOneWidget);
      expect(find.text('Zipper arrived broken'), findsOneWidget);
    },
  );

  testWidgets(
    'RefundRequestScreen displays existing REJECTED note and allows resubmit',
    (tester) async {
      final order = OrderDetail(
        orderId: 'ord-paid',
        orderNumber: 'MA-PAID',
        status: OrderStatus.paid,
        subtotal: 120,
        shippingFee: 0,
        discountAmount: 0,
        totalAmount: 120,
        refundEligibleUntil: DateTime.utc(2026, 12, 28),
      );
      final refundRepo = _FakeRefundRepo(
        current: const RefundModel(
          refundId: 'ref-old',
          orderId: 'ord-paid',
          orderNumber: 'MA-PAID',
          status: RefundStatus.rejected,
          amount: 120,
          reason: 'Missing details',
          reviewNote: 'Please include photo reference',
        ),
      );
      final deps = await _buildDeps(refundRepo: refundRepo);

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: RefundRequestScreen(
              order: order,
              clock: () => DateTime.utc(2026, 12, 22),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rejected'), findsOneWidget);
      expect(find.text('Please include photo reference'), findsOneWidget);
      expect(find.text('Submit new request'), findsOneWidget);
    },
  );

  testWidgets(
    'UserProfileScreen shows live counts, hides Payment Methods & Notifications, and wires rows',
    (tester) async {
      final userRepo = _FakeUserRepo(
        UserProfile(
          id: 'user-1',
          fullName: 'Chan Lina',
          email: 'chan@example.com',
          phoneNumber: '+85512000111',
          avatarUrl: '',
          tier: 'GOLD',
          ordersCount: 4,
          wishlistCount: 3,
          addressesCount: 2,
        ),
      );
      final orderRepo = _FakeOrderRepo(
        detailToReturn: const OrderDetail(
          orderId: 'ord-1',
          orderNumber: 'MA-001',
          status: OrderStatus.paid,
          subtotal: 120,
          shippingFee: 0,
          discountAmount: 0,
          totalAmount: 120,
        ),
        page0: const [
          OrderSummary(
            orderId: 'ord-1',
            orderNumber: 'MA-001',
            status: OrderStatus.paid,
            itemCount: 1,
            totalAmount: 120,
          ),
        ],
      );
      final deps = await _buildDeps(userRepo: userRepo, orderRepo: orderRepo);

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(home: UserProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chan Lina'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Payment Methods'), findsNothing);
      expect(find.text('Notifications'), findsNothing);

      // Contact Us sheet
      await tester.ensureVisible(find.text('Contact us'));
      await tester.tap(find.text('Contact us'));
      await tester.pumpAndSettle();
      expect(find.text('help@ma-atelier.test'), findsWidgets);
      expect(find.text('+855 23 888 999'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Refund Policy sheet
      await tester.ensureVisible(find.text('Refund policy'));
      await tester.tap(find.text('Refund policy'));
      await tester.pumpAndSettle();
      expect(
        find.text('Refunds accepted within 14 days of payment.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Invoices & receipts
      await tester.ensureVisible(find.text('Invoices & receipts'));
      await tester.tap(find.text('Invoices & receipts'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderHistoryScreen), findsOneWidget);
      expect(find.text('Invoices & receipts'), findsOneWidget);
      expect(find.text('MA-001'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      await tester.pumpAndSettle();

      // Personal Information -> EditProfileScreen updates ProfileHeader
      await tester.ensureVisible(find.text('Personal information'));
      await tester.tap(find.text('Personal information'));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'Chan Dara');
      await tester.ensureVisible(find.text('Save changes'));
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(userRepo.lastUpdate?['fullName'], 'Chan Dara');
      expect(find.text('Chan Dara'), findsOneWidget);
    },
  );
}
