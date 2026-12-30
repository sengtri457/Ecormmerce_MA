import 'dart:async';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/screens/auth/sign_in_screen.dart';
import 'package:ecormmerce_ma/screens/auth/sign_up_screen.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/screens/profile/widgets/profile_login_prompt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

Future<void> _pump(
  WidgetTester tester,
  FakeAppHarness harness,
  Widget home,
) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: MaterialApp(home: home),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

/// Guest on product 101 adds a size to the bag, then taps Sign Up on the auth gate.
Future<FakeAppHarness> _openSignUpFromGate(WidgetTester tester) async {
  final harness = buildFakeAppHarness();
  await _pump(
    tester,
    harness,
    ProductDetailScreen(product: harness.catalogRepo.products.first),
  );
  await _tapText(tester, r'Add to bag · $120.00');
  await _tapText(tester, 'Add to bag');
  await _tapText(tester, 'Sign up');
  return harness;
}

Future<void> _fillSignUpForm(WidgetTester tester) async {
  const values = ['Dara Sok', 'dara@example.com', 'Password123', 'Password123'];
  for (var i = 0; i < values.length; i++) {
    await tester.enterText(find.byType(TextFormField).at(i), values[i]);
  }
}

Future<void> _acceptTerms(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(Checkbox));
  await tester.tap(find.byType(Checkbox));
  await tester.pump();
}

void main() {
  testWidgets(
    'sign-up from an auth gate returns to the product and finishes the add',
    (tester) async {
      final harness = await _openSignUpFromGate(tester);

      await _fillSignUpForm(tester);
      await _acceptTerms(tester);
      await _tapText(tester, 'Create account');

      expect(find.byType(ProductDetailScreen), findsOneWidget);
      expect(find.byType(MainNavScreen), findsNothing);
      expect(harness.dependencies.cartController.totalQuantity, 1);
    },
  );

  testWidgets('email confirmation returns to Sign In, which resumes the add', (
    tester,
  ) async {
    final harness = await _openSignUpFromGate(tester);
    harness.authRepo.requireEmailConfirmation = true;

    await _fillSignUpForm(tester);
    await _acceptTerms(tester);
    await _tapText(tester, 'Create account');
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(SignUpScreen), findsNothing);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'dara@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'Password123');
    await _tapText(tester, 'Sign in');

    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(harness.dependencies.cartController.totalQuantity, 1);
  });

  testWidgets('policy links are inert while signing up', (tester) async {
    final harness = await _openSignUpFromGate(tester);
    harness.authRepo.signUpGate = Completer<void>();

    await _fillSignUpForm(tester);
    await _acceptTerms(tester);
    await tester.ensureVisible(find.text('Create account').last);
    await tester.tap(find.text('Create account').last);
    await tester.pump();
    await tester.tap(find.text('Terms of Service'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Terms of service'), findsNothing);

    harness.authRepo.signUpGate!.complete();
    await tester.pumpAndSettle();

    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(find.byType(SignUpScreen), findsNothing);
    expect(harness.dependencies.cartController.totalQuantity, 1);
  });

  testWidgets('leaving sign-up with Back stays on Sign In', (tester) async {
    await _openSignUpFromGate(tester);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();

    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('sign-up from the profile prompt returns to it', (tester) async {
    final harness = buildFakeAppHarness();
    await _pump(tester, harness, const Scaffold(body: ProfileLoginPrompt()));
    await _tapText(tester, 'Sign up');

    await _fillSignUpForm(tester);
    await _acceptTerms(tester);
    await _tapText(tester, 'Create account');

    expect(find.byType(ProfileLoginPrompt), findsOneWidget);
    expect(find.byType(MainNavScreen), findsNothing);
  });

  testWidgets('terms start unticked and submitting explains why', (
    tester,
  ) async {
    final harness = buildFakeAppHarness();
    await _pump(tester, harness, const SignUpScreen());
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);

    await _fillSignUpForm(tester);
    await _tapText(tester, 'Create account');

    expect(
      find.text('You must accept the terms and conditions'),
      findsOneWidget,
    );
    expect(harness.dependencies.authController.isLoggedIn, isFalse);
  });

  testWidgets('sign-up shows the password rule and opens both policies', (
    tester,
  ) async {
    await _pump(tester, buildFakeAppHarness(), const SignUpScreen());
    expect(find.text('At least 8 characters, no spaces'), findsOneWidget);

    await _tapText(tester, 'Terms of Service');
    expect(find.text('Terms of service'), findsOneWidget);
    await _tapText(tester, 'Close');

    await _tapText(tester, 'Privacy policy');
    expect(find.text('Privacy & security'), findsOneWidget);
  });

  testWidgets('Forgot? opens a prefilled dialog and validates inline', (
    tester,
  ) async {
    final harness = buildFakeAppHarness();
    await _pump(tester, harness, const SignInScreen());
    await tester.enterText(find.byType(TextFormField).at(0), 'bad');
    await _tapText(tester, 'Forgot?');

    final dialogField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    expect(find.text('Reset password'), findsOneWidget);
    expect(tester.widget<TextFormField>(dialogField).controller!.text, 'bad');

    await _tapText(tester, 'Send link');
    expect(find.text('Please enter a valid email address'), findsOneWidget);
    expect(harness.authRepo.lastResetEmail, isNull);

    await tester.enterText(dialogField, ' a@b.com ');
    await _tapText(tester, 'Send link');
    expect(harness.authRepo.lastResetEmail, 'a@b.com');
    expect(find.byType(AlertDialog), findsNothing);
  });
}
