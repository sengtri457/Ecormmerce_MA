import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/helpers/app_dimensions.dart';
import 'package:ecormmerce_ma/helpers/quick_add_helper.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/screens/home/home_screen.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/screens/wishlist/widgets/size_picker_bottom_sheet.dart';
import 'package:ecormmerce_ma/widgets/atelier_glass_surface.dart';
import 'package:ecormmerce_ma/widgets/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

final _product = Product.fromApiJson({
  'id': 101,
  'title': 'Wool Blazer',
  'brand': 'MA Atelier',
  'price': 80,
  'originalPrice': 100,
  'discountPercent': 20,
  'colors': [
    for (final name in ['Black', 'Ivory', 'Camel', 'Navy', 'Olive', 'Rust'])
      {'name': name},
  ],
});

Future<FakeAppHarness> _pump(
  WidgetTester tester,
  Widget child, {
  bool reduceMotion = false,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = buildFakeAppHarness(signedIn: true);
  await harness.dependencies.storefrontController.bootstrap();
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: MaterialApp(
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: app!,
        ),
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return harness;
}

Widget _card({
  String? scope,
  VoidCallback? onTap,
  Future<void> Function()? onQuickAdd,
}) => SizedBox(
  width: 170,
  height: 360,
  child: ProductCard(
    product: _product,
    heroScope: scope,
    onTap: onTap,
    onQuickAdd: onQuickAdd,
  ),
);

Product _variantOf({
  int id = 101,
  List<String> colors = const [],
  bool isNew = false,
  int discount = 0,
}) => Product.fromApiJson({
  'id': id,
  'title': 'Wool Blazer $id',
  'brand': 'MA Atelier',
  'price': 80,
  'originalPrice': discount > 0 ? 100 : 80,
  'discountPercent': discount,
  'isNew': isNew,
  'reviewCount': 12,
  'rating': 4.5,
  'colors': [
    for (final name in colors) {'name': name},
  ],
});

void main() {
  testWidgets('neighbours line up with and without color dots', (tester) async {
    await _pump(
      tester,
      Row(
        children: [
          for (final (id, colors) in [
            (1, const <String>[]),
            (2, const ['Black', 'Ivory']),
          ])
            Builder(
              builder: (context) => SizedBox(
                width: 170,
                height: ProductCard.heightFor(context, 170),
                child: ProductCard(
                  product: _variantOf(id: id, colors: colors),
                  onQuickAdd: () async {},
                ),
              ),
            ),
        ],
      ),
    );
    double top(Finder finder, int index) =>
        tester.getTopLeft(finder.at(index)).dy;
    expect(
      tester.getTopLeft(find.text('Wool Blazer 1')).dy,
      tester.getTopLeft(find.text('Wool Blazer 2')).dy,
    );
    for (final finder in [find.text('MA Atelier'), find.text(r'$80.00')]) {
      expect(top(finder, 0), top(finder, 1));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a card shows one tag, no stars, and + beside the price', (
    tester,
  ) async {
    await _pump(
      tester,
      SizedBox(
        width: 170,
        height: 360,
        child: ProductCard(
          product: _variantOf(isNew: true, discount: 20),
          onQuickAdd: () async {},
        ),
      ),
    );
    expect(find.text('-20%'), findsOneWidget);
    expect(find.text('New'), findsNothing);
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    expect(
      tester.getCenter(find.byIcon(Icons.add)).dy,
      moreOrLessEquals(tester.getCenter(find.text(r'$80.00')).dy, epsilon: 1),
    );
  });

  testWidgets('one product in two lists opens from either photo', (
    tester,
  ) async {
    await _pump(
      tester,
      Row(
        children: [
          _card(scope: 'home_new'),
          _card(scope: 'home_trending'),
        ],
      ),
    );
    expect(tester.widgetList<Hero>(find.byType(Hero)).map((h) => h.tag), [
      'hero_home_new_101',
      'hero_home_trending_101',
    ]);
  });

  testWidgets('a photo is 3:4 and flies to the product page', (tester) async {
    await _pump(tester, const HomeScreen());
    final photo = find.byType(Hero).first;
    await tester.ensureVisible(photo);
    await tester.pumpAndSettle();
    final size = tester.getSize(photo);
    expect(size.width / size.height, closeTo(3 / 4, 0.01));

    final tag = tester.widget<Hero>(photo).tag;
    await tester.tap(photo);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester
          .widget<ProductDetailScreen>(find.byType(ProductDetailScreen))
          .heroTag,
      tag,
    );
  });

  testWidgets('shows four swatches, the rest as a number, and the sale tag', (
    tester,
  ) async {
    await _pump(tester, _card());

    expect(find.text('+2'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('6 colors')), findsOneWidget);
    final tag = tester.widget<Container>(
      find.ancestor(of: find.text('-20%'), matching: find.byType(Container)),
    );
    final decoration = tag.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.saleRed);
    expect(decoration.borderRadius, BorderRadius.circular(AppRadius.micro));
  });

  testWidgets('the card has a glass heart but never blurs while scrolling', (
    tester,
  ) async {
    await _pump(tester, _card(onQuickAdd: () async {}));

    expect(find.byType(AtelierGlassSurface), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(
      tester.widget<ClipRRect>(find.byType(ClipRRect).first).borderRadius,
      BorderRadius.circular(AppRadius.card),
    );
  });

  testWidgets('the product page blurs only its three round buttons', (
    tester,
  ) async {
    await _pump(tester, ProductDetailScreen(product: _product));

    expect(find.byType(BackdropFilter), findsNWidgets(3));
    for (final icon in [
      Icons.arrow_back_ios_new,
      Icons.ios_share,
      Icons.favorite_border,
    ]) {
      expect(
        find.ancestor(
          of: find.byIcon(icon).first,
          matching: find.byType(BackdropFilter),
        ),
        findsOneWidget,
      );
    }
    expect(
      tester.getSize(find.byTooltip('Share')).shortestSide,
      greaterThanOrEqualTo(44),
    );
  });

  testWidgets('the + button does not open the product', (tester) async {
    var opened = 0;
    var added = 0;
    await _pump(
      tester,
      _card(onTap: () => opened++, onQuickAdd: () async => added++),
    );

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect((opened, added), (0, 1));
  });

  testWidgets('quick add loads the sizes a list leaves out', (tester) async {
    late BuildContext context;
    final harness = await _pump(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );

    QuickAddHelper.open(
      context,
      Product.fromApiJson({'id': 101, 'title': 'Wool Blazer'}),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(SizePickerBottomSheet),
        matching: find.byType(ElevatedButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(harness.cartRepo.addItemCalls, 1);
  });

  for (final reduceMotion in [false, true]) {
    testWidgets('the heart bounces unless motion is off ($reduceMotion)', (
      tester,
    ) async {
      await _pump(tester, _card(), reduceMotion: reduceMotion);
      final scale = find.ancestor(
        of: find.byIcon(Icons.favorite_border),
        matching: find.byType(ScaleTransition),
      );
      final animation = tester.widget<ScaleTransition>(scale.first).scale;

      await tester.tap(find.byIcon(Icons.favorite_border));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(animation.value, reduceMotion ? 1.0 : greaterThan(1.1));
      await tester.pumpAndSettle();
      expect(animation.value, 1.0);
    });
  }
}
