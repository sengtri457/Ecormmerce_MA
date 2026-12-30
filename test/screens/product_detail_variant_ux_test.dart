import 'dart:async';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_bottom_bar.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_color_selector.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_size_selector.dart';
import 'package:ecormmerce_ma/screens/wishlist/widgets/size_picker_bottom_sheet.dart';
import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:ecormmerce_ma/widgets/atelier_glass_surface.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

Map<String, dynamic> _variant(
  String id,
  String color,
  String size,
  int stock,
) => {
  'id': id,
  'sku': id,
  'colorName': color,
  'colorHex': '#000000',
  'size': size,
  'stockQuantity': stock,
};

Product _product([List<Map<String, dynamic>>? variants]) =>
    Product.fromApiJson({
      'id': 101,
      'uuidId': 'prod-uuid-101',
      'title': 'Structured Wool Blazer',
      'brand': 'MA ATELIER',
      'basePrice': 120.0,
      'variants':
          variants ??
          [
            _variant('black-s', 'Black', 'S', 0),
            _variant('black-m', 'Black', 'M', 5),
            _variant('ivory-l', 'Ivory', 'L', 4),
          ],
    });

Future<void> _pumpScreen(
  WidgetTester tester,
  FakeAppHarness harness, {
  bool settle = true,
  Product? initial,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: MaterialApp(
        home: ProductDetailScreen(
          product: initial ?? harness.catalogRepo.products.first,
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

void _selectColor(WidgetTester tester, String color) => tester
    .widget<ProductColorSelector>(find.byType(ProductColorSelector))
    .onColorSelected(color);

void _selectSize(WidgetTester tester, String size) => tester
    .widget<ProductSizeSelector>(find.byType(ProductSizeSelector))
    .onSizeSelected(size);

void main() {
  final sizePill = find.descendant(
    of: find.byType(ProductBottomBar),
    matching: find.byIcon(Icons.keyboard_arrow_down),
  );

  FakeAppHarness harnessFor([Product? product]) =>
      buildFakeAppHarness(signedIn: true, products: [product ?? _product()]);

  testWidgets('the top buttons are glass on the photo and plain after it', (
    tester,
  ) async {
    final harness = harnessFor();
    final product = harness.catalogRepo.products.first;
    await _pumpScreen(tester, harness);
    // Short enough that the page scrolls well past the photo.
    tester.view.physicalSize = const Size(780, 1300);
    await tester.pumpAndSettle();
    await harness.dependencies.wishlistController.toggleFavorite(product);
    await tester.pumpAndSettle();
    Finder inBar(Finder matching) =>
        find.descendant(of: find.byType(NavigationToolbar), matching: matching);
    Color heart() =>
        tester.widget<Icon>(inBar(find.byIcon(Icons.favorite))).color!;

    final glass = tester
        .widgetList<AtelierGlassSurface>(
          inBar(find.byType(AtelierGlassSurface)),
        )
        .toList();
    expect(glass, hasLength(3));
    expect(glass.map((g) => g.opacity), everyElement(0.6));
    // Red is too faint on clear glass over a dark photo.
    expect(heart(), AppColors.black);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(inBar(find.byType(AtelierGlassSurface)), findsNothing);
    expect(heart(), AppColors.saleRed);
    for (final tooltip in ['Back', 'Share']) {
      final size = tester.getSize(find.byTooltip(tooltip));
      expect(size.shortestSide, greaterThanOrEqualTo(44), reason: tooltip);
    }
  });

  testWidgets('the size button stays whole on a small phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final scale in [1.0, 1.3, 2.0]) {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: app!,
          ),
          home: Scaffold(
            bottomNavigationBar: ProductBottomBar(
              selectedSize: null,
              unitPrice: 129,
              onAddToBag: () {},
              onOpenSizePicker: () {},
            ),
          ),
        ),
      );
      final label = tester.renderObject<RenderParagraph>(
        find.textContaining('ize'),
      );
      expect(label.didExceedMaxLines, isFalse, reason: 'scale $scale');
      // The main action keeps more than half of the bar.
      expect(
        tester.getSize(find.byType(AppButton)).width,
        greaterThan(160),
        reason: 'scale $scale',
      );
    }
  });

  testWidgets('asks for a size before adding to the bag', (tester) async {
    final harness = harnessFor();
    await _pumpScreen(tester, harness);
    expect(
      find.descendant(
        of: find.byType(ProductBottomBar),
        matching: find.text('Size'),
      ),
      findsOneWidget,
    );
    expect(find.text('Only 5 left'), findsNothing);

    await tester.tap(find.textContaining('Add to bag'));
    await tester.pumpAndSettle();
    expect(harness.cartRepo.addItemCalls, 0);
    // The wheel starts on a size that can be bought.
    expect(find.text('Only 5 left'), findsOneWidget);
    await tester.tap(find.widgetWithText(AppButton, 'Add to bag'));
    await tester.pumpAndSettle();
    expect(harness.cartRepo.items.single.variantId, 'black-m');
    expect(find.text('Size M'), findsOneWidget);
  });

  testWidgets('a missing combination is UNAVAILABLE and cannot be added', (
    tester,
  ) async {
    final harness = harnessFor();
    await _pumpScreen(tester, harness);

    _selectSize(tester, 'M');
    _selectColor(tester, 'Ivory');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unavailable'));
    await tester.pumpAndSettle();

    expect(harness.cartRepo.addItemCalls, 0);
  });

  testWidgets('choosing a color in the size sheet updates the page color', (
    tester,
  ) async {
    final harness = harnessFor();
    await _pumpScreen(tester, harness);

    await tester.tap(sizePill);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Ivory'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select size'));
    await tester.pumpAndSettle();

    expect(find.text('Color: Ivory'), findsOneWidget);
    await tester.tap(find.textContaining('Add to bag'));
    await tester.pumpAndSettle();
    expect(harness.cartRepo.items.single.variantId, 'ivory-l');
  });

  testWidgets('double tap adds once and confirms what was actually added', (
    tester,
  ) async {
    final harness = harnessFor();
    harness.cartRepo.addItemGate = Completer<void>();
    await _pumpScreen(tester, harness);
    _selectSize(tester, 'M');
    await tester.pump();

    final button = tester.getCenter(find.textContaining('Add to bag'));
    await tester.tapAt(button);
    await tester.pump();
    await tester.tapAt(button);
    await tester.pump();
    _selectColor(tester, 'Ivory');
    await tester.pump();
    harness.cartRepo.addItemGate!.complete();
    await tester.pumpAndSettle();

    expect(harness.cartRepo.addItemCalls, 1);
    expect(find.textContaining('(Black, M)'), findsOneWidget);
  });

  testWidgets('ADD TO BAG is locked while variants load', (tester) async {
    final harness = harnessFor();
    harness.catalogRepo.detailGate = Completer<void>();
    await _pumpScreen(tester, harness, settle: false);

    expect(
      find.descendant(
        of: find.byType(ProductBottomBar),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Add to bag'), findsNothing);

    harness.catalogRepo.detailGate!.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('Add to bag'), findsOneWidget);
  });

  // A list card: colors and sizes are known, variants are not yet.
  Product listProduct() => Product.fromApiJson({
    'id': 101,
    'title': 'Structured Wool Blazer',
    'colors': [
      {'name': 'Black'},
      {'name': 'Ivory'},
    ],
    'sizes': ['S', 'M', 'L'],
  });

  Future<FakeAppHarness> chooseWhileLoading(
    WidgetTester tester,
    String color,
    String size,
  ) async {
    final harness = harnessFor();
    harness.catalogRepo.detailGate = Completer<void>();
    await _pumpScreen(tester, harness, settle: false, initial: listProduct());

    _selectColor(tester, color);
    tester
        .widget<ProductSizeSelector>(find.byType(ProductSizeSelector))
        .onSizeSelected(size);
    await tester.pump();
    harness.catalogRepo.detailGate!.complete();
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Add to bag'));
    await tester.pumpAndSettle();
    return harness;
  }

  testWidgets('a choice made while details load is kept', (tester) async {
    final harness = await chooseWhileLoading(tester, 'Ivory', 'L');

    expect(harness.cartRepo.items.single.variantId, 'ivory-l');
  });

  testWidgets('a choice the fetched product lacks is asked for again', (
    tester,
  ) async {
    final harness = await chooseWhileLoading(tester, 'Ivory', 'S');

    expect(harness.cartRepo.items, isEmpty);
    expect(find.byType(SizePickerBottomSheet), findsOneWidget);
  });

  testWidgets('a failed detail request releases the lock', (tester) async {
    final harness = harnessFor();
    harness.catalogRepo.failDetail = true;
    await _pumpScreen(tester, harness);

    expect(find.textContaining('Add to bag'), findsOneWidget);
  });

  // A real list response: no variants, colors or sizes.
  Future<FakeAppHarness> openBareProduct(WidgetTester tester) async {
    final harness = harnessFor(
      _product([
        _variant('black-m', 'Black', 'M', 5),
        _variant('black-l', 'Black', 'L', 4),
      ]),
    );
    harness.catalogRepo.detailGate = Completer<void>();
    await _pumpScreen(
      tester,
      harness,
      settle: false,
      initial: Product.fromApiJson({
        'id': 101,
        'title': 'Structured Wool Blazer',
      }),
    );
    return harness;
  }

  testWidgets('the size sheet stays closed while details load', (tester) async {
    final harness = await openBareProduct(tester);

    // Sizes are unknown, so none may be offered.
    expect(find.text('XS'), findsNothing);
    await tester.tap(sizePill);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SizePickerBottomSheet), findsNothing);

    harness.catalogRepo.detailGate!.complete();
    await tester.pumpAndSettle();
    await tester.tap(sizePill);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CupertinoPicker), const Offset(0, -44));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select size'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Add to bag'));
    await tester.pumpAndSettle();

    expect(harness.cartRepo.items.single.variantId, 'black-l');
  });

  testWidgets('the size sheet opens after a failed detail request', (
    tester,
  ) async {
    final harness = await openBareProduct(tester);
    harness.catalogRepo.failDetail = true;
    harness.catalogRepo.detailGate!.complete();
    await tester.pumpAndSettle();
    // The error message covers the bar until it times out.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(sizePill);
    await tester.pumpAndSettle();

    expect(find.byType(SizePickerBottomSheet), findsOneWidget);
  });

  testWidgets('a variant with an empty color name can be bought', (
    tester,
  ) async {
    final harness = harnessFor(_product([_variant('plain-m', '', 'M', 3)]));
    await _pumpScreen(tester, harness);

    // Confirming the size sheet must not pick a placeholder color.
    await tester.tap(sizePill);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select size'));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Add to bag'));
    await tester.pumpAndSettle();

    expect(harness.cartRepo.addItemCalls, 1);
    expect(find.textContaining('(M)'), findsOneWidget);
  });
}
