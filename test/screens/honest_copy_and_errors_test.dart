import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_accordion_section.dart';
import 'package:ecormmerce_ma/screens/refunds/refund_request_screen.dart';
import 'package:ecormmerce_ma/services/department_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

Product _product({String material = '', String care = ''}) => Product(
  id: 7,
  uuidId: 'p-7',
  title: 'Leather Tote',
  brand: 'MA ATELIER',
  category: 'accessory',
  subcategory: 'bags',
  price: 100,
  originalPrice: 100,
  discountPercent: 0,
  rating: 0,
  reviewCount: 0,
  isNew: false,
  isFeatured: false,
  description: '',
  material: material,
  care: care,
  colors: const [],
  sizes: const [],
  images: const [],
);

final _paidOrder = OrderDetail(
  orderId: 'o-1',
  orderNumber: 'MA-0001',
  status: OrderStatus.paid,
  createdAt: DateTime.now(),
  subtotal: 100,
  shippingFee: 0,
  discountAmount: 0,
  totalAmount: 100,
);

Future<void> _pumpAccordion(WidgetTester tester, Product product) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 1600);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ProductAccordionSection(
            product: product,
            settings: const PublicStoreSettings(),
            onOpenSizeGuide: () {},
            onContactSupport: () {},
          ),
        ),
      ),
    ),
  );
  for (final title in [
    'Details',
    'Size & fit',
    'Delivery & returns',
    'Customer care',
  ]) {
    if (find.text(title).evaluate().isEmpty) continue;
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
  }
}

Future<FakeAppHarness> _pumpScreen(
  WidgetTester tester,
  FakeAppHarness harness,
  Widget screen,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 2400);
  addTearDown(tester.view.reset);
  await harness.dependencies.authController.restoreSession();
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
  return harness;
}

void main() {
  testWidgets('a product without material or care says nothing about them', (
    tester,
  ) async {
    await _pumpAccordion(tester, _product());

    expect(find.text('Details'), findsNothing);
    for (final claim in [
      'Virgin Wool',
      'dry clean',
      'shoulders',
      'stitching',
      'silhouette',
      'Carbon-neutral',
      '24/7',
    ]) {
      expect(find.textContaining(claim), findsNothing, reason: claim);
    }
    expect(find.text('Customer care'), findsOneWidget);
  });

  testWidgets('the material and care from the product are shown', (
    tester,
  ) async {
    await _pumpAccordion(tester, _product(material: 'Calfskin'));
    expect(find.text('Material: Calfskin'), findsOneWidget);
    expect(find.textContaining('Care:'), findsNothing);
  });

  test('built-in department content announces no sale', () {
    for (final department in DepartmentRepository.departments) {
      final slides = DepartmentRepository().getContent(department.id).slides;
      expect(slides, isNotEmpty, reason: department.name);
      for (final s in slides) {
        expect(
          '${s.title} ${s.subtitle} ${s.cta} ${s.category}',
          isNot(matches(RegExp(r'%|\bsale\b|\boff\b', caseSensitive: false))),
        );
      }
    }
  });

  testWidgets('a refund that fails to load shows the error, not a new form', (
    tester,
  ) async {
    final harness = buildFakeAppHarness(signedIn: true);
    harness.refundRepo.failLoad = true;
    await _pumpScreen(tester, harness, RefundRequestScreen(order: _paidOrder));

    expect(find.text('Server error'), findsOneWidget);
    expect(find.text('Submit refund request'), findsNothing);

    harness.refundRepo.failLoad = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Server error'), findsNothing);
    expect(find.text('Submit refund request'), findsOneWidget);
  });

  testWidgets('reviews that fail to load are not called missing', (
    tester,
  ) async {
    final harness = buildFakeAppHarness(signedIn: true, products: [_product()]);
    harness.reviewRepo.failLoad = true;
    await _pumpScreen(
      tester,
      harness,
      ProductDetailScreen(product: _product()),
    );

    expect(find.textContaining('No reviews yet'), findsNothing);
    expect(find.text('Unable to load reviews.'), findsOneWidget);

    harness.reviewRepo.failLoad = false;
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Unable to load reviews.'), findsNothing);
    expect(find.textContaining('No reviews yet'), findsOneWidget);
    // A score with nobody behind it.
    expect(find.byIcon(Icons.star_rounded), findsNothing);
  });
}
