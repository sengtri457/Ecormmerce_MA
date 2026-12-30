import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/review_models.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_bottom_bar.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_color_selector.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_gallery_carousel.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_reviews_section.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_size_selector.dart';
import 'package:ecormmerce_ma/screens/product/widgets/rate_product_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

final _product = Product.fromApiJson({'id': 101, 'title': 'Wool Blazer'});

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    AppScope(
      dependencies: buildFakeAppHarness(signedIn: true).dependencies,
      child: MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a review card shows its rating and date, not a count', (
    tester,
  ) async {
    await _pump(
      tester,
      ProductReviewsSection(
        summary: null,
        reviews: [
          ProductReview(
            id: 'r1',
            productId: 101,
            reviewerName: 'Bopha',
            rating: 5,
            createdAt: DateTime(2026, 12, 20),
          ),
        ],
        myReviewStatus: null,
        isLoggedIn: true,
        isLoading: false,
        hasNext: false,
        onWriteOrEditReview: () {},
        onSignInToReview: () {},
      ),
    );

    expect(find.text('5.0'), findsOneWidget);
    expect(find.text('(0)'), findsNothing);
    expect(find.text('Dec 20, 2026'), findsOneWidget);
  });

  testWidgets('sizes are picked in one tap and unavailable ones are struck', (
    tester,
  ) async {
    String? picked;
    await _pump(
      tester,
      ProductSizeSelector(
        sizes: const ['S', 'M'],
        unavailableSizes: const {'S'},
        selectedSize: 'M',
        isOneSize: false,
        onSizeSelected: (size) => picked = size,
        onOpenSizeGuide: () {},
      ),
    );

    TextDecoration? decoration(String size) =>
        tester.widget<Text>(find.text(size)).style?.decoration;
    expect(decoration('S'), TextDecoration.lineThrough);
    expect(decoration('M'), isNot(TextDecoration.lineThrough));
    expect(find.bySemanticsLabel('S, unavailable'), findsOneWidget);

    final chip = find.ancestor(
      of: find.text('S'),
      matching: find.byType(InkWell),
    );
    expect(tester.getSize(chip).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(chip).height, greaterThanOrEqualTo(44));
    await tester.tap(chip);
    expect(picked, 'S');
  });

  testWidgets('color swatches announce their name and selection', (
    tester,
  ) async {
    await _pump(
      tester,
      ProductColorSelector(
        colors: [ProductColor(name: 'Ivory', hex: '#FFFFF0')],
        selectedColor: 'Ivory',
        onColorSelected: (_) {},
      ),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel('Ivory')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
  });

  testWidgets('gallery counts photos and zooms into each of them', (
    tester,
  ) async {
    await _pump(
      tester,
      ProductGalleryCarousel(
        product: _product,
        images: const ['assets/a.png', 'assets/b.png', 'assets/c.png'],
      ),
    );

    expect(find.text('1 / 3'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);

    await tester.tap(find.byType(PageView));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
  });

  testWidgets('deleting a review asks first', (tester) async {
    var deletes = 0;
    await _pump(
      tester,
      RateProductBottomSheet(
        product: _product,
        existingReview: const ProductReview(
          id: 'r1',
          productId: 101,
          rating: 4,
        ),
        onSubmitReview: (_, _, _) async {},
        onDeleteReview: () async => deletes++,
      ),
    );

    Future<void> tapText(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tapText('Delete review');
    await tapText('Cancel');
    expect(deletes, 0);

    await tapText('Delete review');
    await tapText('Delete');
    expect(deletes, 1);
  });

  testWidgets('the buy bar shows the price, then confirms', (tester) async {
    Future<void> pumpBar({bool isSuccess = false, bool isOut = false}) => _pump(
      tester,
      ProductBottomBar(
        selectedSize: 'M',
        unitPrice: 120,
        isSuccess: isSuccess,
        isOutOfStock: isOut,
        onAddToBag: () {},
        onOpenSizePicker: () {},
      ),
    );

    await pumpBar();
    expect(find.text('Add to bag · \$120.00'), findsOneWidget);
    await pumpBar(isSuccess: true);
    expect(find.text('Added to bag'), findsOneWidget);
    await pumpBar(isOut: true);
    expect(find.text('Out of stock'), findsOneWidget);
  });
}
