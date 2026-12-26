import 'dart:async';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/screens/auth/sign_in_screen.dart';
import 'package:ecormmerce_ma/screens/auth/sign_up_screen.dart';
import 'package:ecormmerce_ma/screens/bag/widgets/bag_promo_code_input.dart';
import 'package:ecormmerce_ma/screens/catalog/widgets/catalog_toolbar.dart';
import 'package:ecormmerce_ma/screens/category/category_screen.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_bottom_bar.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_color_selector.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_gallery_carousel.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_recommendations.dart';
import 'package:ecormmerce_ma/screens/profile/saved_addresses_screen.dart';
import 'package:ecormmerce_ma/screens/splash/splash_screen.dart';
import 'package:ecormmerce_ma/screens/wishlist/widgets/wishlist_item_card.dart';
import 'package:ecormmerce_ma/widgets/app_rating_stars.dart';
import 'package:ecormmerce_ma/widgets/app_text_field.dart';
import 'package:ecormmerce_ma/widgets/app_wireframe.dart';
import 'package:ecormmerce_ma/widgets/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

final _product = Product.fromJson(const {
  'id': 1,
  'title': 'Linen Shirt',
  'images': ['https://example.com/a.png'],
});

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool disableAnimations = false,
  AppDependencies? deps,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      dependencies: deps ?? buildFakeAppDependencies(),
      child: MaterialApp(
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: disableAnimations),
          child: app!,
        ),
        home: Scaffold(body: child),
      ),
    ),
  );
}

/// The tappable widget around [inner].
Finder _tapTarget(Finder inner) {
  // The ink inside an IconButton is smaller than the area that takes the tap.
  final button = find.ancestor(of: inner, matching: find.byType(IconButton));
  if (button.evaluate().isNotEmpty) return button.first;
  return find
      .ancestor(
        of: inner,
        matching: find.byWidgetPredicate(
          (w) => w is InkWell || w is GestureDetector,
        ),
      )
      .first;
}

void _expectLargeEnough(WidgetTester tester, Finder inner) {
  final size = tester.getSize(_tapTarget(inner));
  expect(size.width, greaterThanOrEqualTo(44), reason: '$inner');
  expect(size.height, greaterThanOrEqualTo(44), reason: '$inner');
}

void main() {
  testWidgets('wishlist card controls are easy to hit and named', (
    tester,
  ) async {
    var removed = 0;
    var selected = 0;
    await _pump(
      tester,
      WishlistItemCard(
        item: WishlistItem.fromProduct(_product),
        isSelected: true,
        onTap: () => fail('the product opened instead'),
        onSelectedChanged: (_) => selected++,
        onRemove: () => removed++,
        onMoveToBag: () {},
      ),
    );

    for (final inner in [
      find.byIcon(Icons.check),
      find.byIcon(Icons.close),
      find.byIcon(Icons.keyboard_arrow_down),
      find.text('ADD TO BAG'),
    ]) {
      _expectLargeEnough(tester, inner);
    }

    // The far corners of the hit area work, not only the visible icon.
    final box = tester.getRect(_tapTarget(find.byIcon(Icons.check)));
    await tester.tapAt(box.topLeft + const Offset(2, 2));
    await tester.tapAt(box.bottomRight - const Offset(2, 2));
    expect(selected, 2);
    final close = tester.getCenter(find.byIcon(Icons.close));
    await tester.tapAt(close + const Offset(-20, 20));
    expect(removed, 1);

    expect(find.byTooltip('Remove from wishlist'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Select Linen Shirt')),
      isSemantics(isChecked: true, hasTapAction: true),
    );
  });

  testWidgets('product page controls are easy to hit and named', (
    tester,
  ) async {
    await _pump(
      tester,
      Column(
        children: [
          ProductGalleryCarousel(product: _product, images: _product.images),
          ProductColorSelector(
            colors: [
              ProductColor(name: 'Ivory', hex: '#FFFFF0'),
              ProductColor(name: 'Black', hex: '#000000'),
            ],
            selectedColor: 'Ivory',
            onColorSelected: (_) {},
          ),
          ProductBottomBar(
            selectedSize: 'M',
            isOneSize: false,
            quantity: 1,
            onIncrement: () {},
            onDecrement: () {},
            onAddToBag: () {},
            onOpenSizePicker: () {},
          ),
        ],
      ),
    );

    _expectLargeEnough(tester, find.byIcon(Icons.favorite_border));
    _expectLargeEnough(tester, find.byIcon(Icons.remove));
    _expectLargeEnough(tester, find.byIcon(Icons.add));
    for (final name in ['Ivory', 'Black']) {
      final swatch = find.bySemanticsLabel(name);
      expect(tester.getSize(swatch).shortestSide, greaterThanOrEqualTo(44));
      expect(
        tester.getSemantics(swatch),
        isSemantics(isButton: true, isSelected: name == 'Ivory'),
      );
    }
    expect(
      tester.getSemantics(find.bySemanticsLabel('Decrease quantity')),
      isSemantics(isButton: true, isEnabled: false),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Increase quantity')),
      isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
    );
  });

  testWidgets('toolbar, promo code and rating stars are easy to hit', (
    tester,
  ) async {
    double? rated;
    await _pump(
      tester,
      Column(
        children: [
          CatalogToolbar(
            itemCount: 3,
            isGridView: true,
            onToggleView: () {},
            onOpenFilter: () {},
          ),
          BagPromoCodeInput(
            controller: TextEditingController(),
            onApply: () {},
            appliedCode: 'SAVE10',
            onClear: () {},
          ),
          AppRatingStars.interactive(
            rating: 2,
            onRatingChanged: (value) => rated = value,
          ),
        ],
      ),
    );

    _expectLargeEnough(tester, find.text('FILTER'));
    _expectLargeEnough(tester, find.byIcon(Icons.view_agenda_outlined));
    _expectLargeEnough(tester, find.text('APPLY'));
    _expectLargeEnough(tester, find.text('REMOVE'));
    _expectLargeEnough(tester, find.byIcon(Icons.star_rounded).first);
    await tester.tap(find.bySemanticsLabel('4 stars'));
    expect(rated, 4);
  });

  testWidgets('product hearts are easy to hit and act as buttons', (
    tester,
  ) async {
    for (final widget in [
      SizedBox(width: 180, height: 340, child: ProductCard(product: _product)),
      ProductRecommendations(
        currentProduct: _product,
        recommendedProducts: [_product],
      ),
    ]) {
      await _pump(tester, SingleChildScrollView(child: widget));
      _expectLargeEnough(tester, find.byIcon(Icons.favorite_border));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Add to wishlist')),
        isSemantics(isButton: true, hasTapAction: true),
        reason: '${widget.runtimeType}',
      );
    }
  });

  testWidgets('category view toggles are easy to hit and named', (
    tester,
  ) async {
    await _pump(tester, const CategoryScreen());
    await tester.pumpAndSettle();
    _expectLargeEnough(tester, find.byIcon(Icons.crop_16_9_outlined));
    _expectLargeEnough(tester, find.byIcon(Icons.grid_view_sharp));
    await tester.tap(find.bySemanticsLabel('Grid view'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Grid view')),
      isSemantics(isButton: true, isSelected: true),
    );
  });

  testWidgets('saved address links are easy to hit', (tester) async {
    final harness = buildFakeAppHarness(
      signedIn: true,
      initialAddresses: [
        UserAddress(
          id: 'a',
          label: 'Home',
          recipientName: 'Dara',
          phone: '+85512345678',
          street: 'Street 1',
          city: 'Phnom Penh',
          country: 'Cambodia',
          isDefault: false,
        ),
      ],
    );
    await _pump(
      tester,
      const SavedAddressesScreen(selectionMode: true),
      deps: harness.dependencies,
    );
    await tester.pumpAndSettle();

    for (final label in ['SELECT', 'SET DEFAULT', 'EDIT', 'DELETE']) {
      _expectLargeEnough(tester, find.text(label));
    }
  });

  testWidgets('AppWireframe holds still when animations are off', (
    tester,
  ) async {
    double opacity() => tester
        .widget<Opacity>(
          find.descendant(
            of: find.byType(AppWireframe),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;

    const wireframe = AppWireframe(child: SizedBox(width: 10, height: 10));
    await _pump(tester, wireframe);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);

    await _pump(tester, wireframe, disableAnimations: true);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(opacity(), 0.65);

    await _pump(tester, wireframe);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('AppTextField passes keyboard options and names its parts', (
    tester,
  ) async {
    String? submitted;
    await _pump(
      tester,
      AppTextField(
        label: 'Password',
        hint: 'hint',
        isPassword: true,
        autofillHints: const [AutofillHints.password],
        textInputAction: TextInputAction.done,
        onFieldSubmitted: (value) => submitted = value,
      ),
    );

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.autofillHints, [AutofillHints.password]);
    expect(field.textInputAction, TextInputAction.done);

    await tester.enterText(find.byType(TextField), 'secret');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(submitted, 'secret');

    // Still announced by name once it has a value.
    expect(
      tester.getSemantics(find.byType(EditableText)),
      isSemantics(label: 'Password\nhint', isTextField: true),
    );

    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);
  });

  testWidgets('the keyboard walks through the sign-in and sign-up fields', (
    tester,
  ) async {
    bool focused(String label) => tester
        .state<EditableTextState>(
          find.descendant(
            of: find.widgetWithText(AppTextField, label),
            matching: find.byType(EditableText),
          ),
        )
        .widget
        .focusNode
        .hasFocus;

    Future<void> next(String from) async {
      await tester.showKeyboard(find.widgetWithText(AppTextField, from));
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
    }

    await _pump(tester, const SignInScreen());
    await next('EMAIL ADDRESS');
    expect(focused('PASSWORD'), isTrue);

    await _pump(tester, const SignUpScreen());
    await next('FULL NAME');
    expect(focused('EMAIL ADDRESS'), isTrue);
    await next('EMAIL ADDRESS');
    expect(focused('PASSWORD'), isTrue);
    await next('PASSWORD');
    expect(focused('CONFIRM PASSWORD'), isTrue);
  });

  testWidgets('SplashScreen leaves as soon as the data is ready', (
    tester,
  ) async {
    await _pump(tester, const SplashScreen());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(MainNavScreen), findsOneWidget);
  });

  testWidgets('SplashScreen still waits for slow data with reduced motion', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final harness = buildFakeAppHarness();
    final gate = harness.storefrontRepo.departmentsGate = Completer<void>();
    await _pump(
      tester,
      const SplashScreen(),
      disableAnimations: true,
      deps: harness.dependencies,
    );
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.byType(MainNavScreen), findsNothing);

    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    expect(find.byType(MainNavScreen), findsOneWidget);
    gate.complete();
    await tester.pump();
  });

  testWidgets('a created account offers to save the password', (tester) async {
    await _pump(tester, const SignUpScreen());
    for (final (label, text) in [
      ('FULL NAME', 'Dara Sok'),
      ('EMAIL ADDRESS', 'dara@example.com'),
      ('PASSWORD', 'secret-123'),
      ('CONFIRM PASSWORD', 'secret-123'),
    ]) {
      await tester.enterText(find.widgetWithText(AppTextField, label), text);
    }
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.ensureVisible(find.text('CREATE ACCOUNT'));
    await tester.tap(find.text('CREATE ACCOUNT'));
    await tester.pump();

    expect(
      tester.testTextInput.log.where(
        (call) =>
            call.method == 'TextInput.finishAutofillContext' &&
            call.arguments == true,
      ),
      hasLength(1),
    );
  });

  testWidgets('taps and choices give a light vibration', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          calls.add('${call.arguments}');
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final harness = buildFakeAppHarness(signedIn: true, products: [_product]);
    await _pump(
      tester,
      Column(
        children: [
          ProductGalleryCarousel(product: _product, images: _product.images),
          ProductColorSelector(
            colors: [ProductColor(name: 'Ivory', hex: '#FFFFF0')],
            selectedColor: '',
            onColorSelected: (_) {},
          ),
        ],
      ),
      deps: harness.dependencies,
    );

    await tester.tap(find.bySemanticsLabel('Ivory'));
    expect(calls, ['HapticFeedbackType.selectionClick']);
    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pump();
    expect(calls, [
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.lightImpact',
    ]);
  });
}
