import 'dart:async';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/screens/auth/new_password_screen.dart';
import 'package:ecormmerce_ma/screens/auth/sign_in_screen.dart';
import 'package:ecormmerce_ma/screens/auth/sign_up_screen.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/profile/edit_profile_screen.dart';
import 'package:ecormmerce_ma/screens/profile/user_profile_screen.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:ecormmerce_ma/widgets/app_image.dart';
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
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: MaterialApp(home: home),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'SignInScreen and SignUpScreen hide Google button when unconfigured',
    (tester) async {
      final harness = buildFakeAppHarness(googleSignInEnabled: false);

      await _pump(tester, harness, const SignInScreen());
      expect(find.text('Continue with Google'), findsNothing);

      await _pump(tester, harness, const SignUpScreen());
      expect(find.text('Continue with Google'), findsNothing);
    },
  );

  testWidgets(
    'SignInScreen Google sign-in succeeds and navigates to MainNavScreen',
    (tester) async {
      final harness = buildFakeAppHarness(googleSignInEnabled: true);
      await _pump(tester, harness, const SignInScreen());

      expect(find.text('Continue with Google'), findsOneWidget);
      await _tapText(tester, 'Continue with Google');

      expect(harness.authRepo.googleSignInCalls, 1);
      expect(harness.dependencies.authController.isLoggedIn, isTrue);
      expect(find.byType(MainNavScreen), findsOneWidget);
    },
  );

  testWidgets(
    'SignInScreen Google sign-in pops true when returnOnSuccess is true',
    (tester) async {
      final harness = buildFakeAppHarness(googleSignInEnabled: true);
      bool? result;
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        AppScope(
          dependencies: harness.dependencies,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    result = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const SignInScreen(returnOnSuccess: true),
                      ),
                    );
                  },
                  child: const Text('OPEN SIGN IN'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'OPEN SIGN IN');
      await _tapText(tester, 'Continue with Google');

      expect(result, isTrue);
      expect(find.text('OPEN SIGN IN'), findsOneWidget);
      expect(find.byType(SignInScreen), findsNothing);
    },
  );

  testWidgets(
    'SignInScreen Google cancellation is silent and stays on SignInScreen',
    (tester) async {
      final harness = buildFakeAppHarness(googleSignInEnabled: true);
      harness.authRepo.cancelGoogleSignIn = true;
      await _pump(tester, harness, const SignInScreen());

      await _tapText(tester, 'Continue with Google');

      expect(harness.authRepo.googleSignInCalls, 1);
      expect(harness.dependencies.authController.isLoggedIn, isFalse);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets('SignInScreen Google error shows error SnackBar', (tester) async {
    final harness = buildFakeAppHarness(googleSignInEnabled: true);
    harness.authRepo.googleSignInError = StateError(
      'Unable to sign in with Google right now.',
    );
    await _pump(tester, harness, const SignInScreen());

    await _tapText(tester, 'Continue with Google');

    expect(
      find.text('Unable to sign in with Google right now.'),
      findsOneWidget,
    );
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets(
    'SignInScreen disables both buttons and shows spinner only on Google button while loading',
    (tester) async {
      final harness = buildFakeAppHarness(googleSignInEnabled: true);
      final gate = harness.authRepo.googleSignInGate = Completer<void>();
      await _pump(tester, harness, const SignInScreen());

      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.tap(find.text('Continue with Google'));
      await tester.pump();

      final buttons = tester
          .widgetList<AppButton>(find.byType(AppButton))
          .toList();
      expect(buttons, hasLength(2));
      expect(buttons[0].onPressed, isNull);
      expect(buttons[0].isLoading, isFalse);
      expect(buttons[1].onPressed, isNull);
      expect(buttons[1].isLoading, isTrue);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(MainNavScreen), findsOneWidget);
    },
  );

  testWidgets(
    'SignUpScreen Google sign-in succeeds without filling email form and pops true',
    (tester) async {
      final harness = buildFakeAppHarness(googleSignInEnabled: true);
      bool? result;
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        AppScope(
          dependencies: harness.dependencies,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    result = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const SignUpScreen(returnOnSuccess: true),
                      ),
                    );
                  },
                  child: const Text('OPEN SIGN UP'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapText(tester, 'OPEN SIGN UP');
      await _tapText(tester, 'Continue with Google');

      expect(result, isTrue);
      expect(harness.dependencies.authController.isLoggedIn, isTrue);
      expect(find.byType(SignUpScreen), findsNothing);
    },
  );

  testWidgets(
    'Google-only profile hides Change Password, shows Google avatar, and labels Sign-in Method as Google',
    (tester) async {
      const avatarUrl = 'https://lh3.googleusercontent.com/a/avatar-test';
      final harness = buildFakeAppHarness(
        signedIn: true,
        userProfile: UserProfile(
          id: 'u-google',
          fullName: 'Google Shopper',
          email: 'google@clothesdev.test',
          avatarUrl: avatarUrl,
          tier: 'MEMBER',
          authProvider: 'GOOGLE',
          linkedProviders: const ['GOOGLE'],
          ordersCount: 0,
          wishlistCount: 0,
        ),
      );
      await harness.dependencies.authController.restoreSession();

      await _pump(tester, harness, const UserProfileScreen());
      expect(find.text('Change Password'), findsNothing);
      final avatarImage = tester.widget<AppImage>(find.byType(AppImage));
      expect(avatarImage.imagePath, avatarUrl);

      await _tapText(tester, 'Personal Information');
      expect(find.byType(EditProfileScreen), findsOneWidget);
      expect(find.text('Sign-in Method'), findsOneWidget);
      expect(find.text('Google'), findsOneWidget);
    },
  );

  testWidgets(
    'Email-only profile shows Change Password and opens NewPasswordScreen in change mode',
    (tester) async {
      final harness = buildFakeAppHarness(
        signedIn: true,
        userProfile: UserProfile(
          id: 'u-email',
          fullName: 'Email Shopper',
          email: 'email@clothesdev.test',
          avatarUrl: '',
          tier: 'MEMBER',
          authProvider: 'EMAIL',
          linkedProviders: const ['EMAIL'],
          ordersCount: 0,
          wishlistCount: 0,
        ),
      );
      await harness.dependencies.authController.restoreSession();

      await _pump(tester, harness, const UserProfileScreen());
      expect(find.text('Change Password'), findsOneWidget);

      await _tapText(tester, 'Personal Information');
      expect(find.text('Sign-in Method'), findsOneWidget);
      // Both the Email row label and the Sign-in Method value display "Email".
      expect(find.text('Email'), findsNWidgets(2));
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      await tester.pumpAndSettle();

      await _tapText(tester, 'Change Password');
      expect(find.byType(NewPasswordScreen), findsOneWidget);
      expect(find.text('Change password'), findsOneWidget);
      final screen = tester.widget<NewPasswordScreen>(
        find.byType(NewPasswordScreen),
      );
      expect(screen.isChangePassword, isTrue);
    },
  );

  testWidgets(
    'Linked Email + Google profile shows Change Password and labels Sign-in Method as Email & Google',
    (tester) async {
      final harness = buildFakeAppHarness(
        signedIn: true,
        userProfile: UserProfile(
          id: 'u-linked',
          fullName: 'Linked Shopper',
          email: 'linked@clothesdev.test',
          avatarUrl: '',
          tier: 'MEMBER',
          authProvider: 'EMAIL',
          linkedProviders: const ['EMAIL', 'GOOGLE'],
          ordersCount: 0,
          wishlistCount: 0,
        ),
      );
      await harness.dependencies.authController.restoreSession();

      await _pump(tester, harness, const UserProfileScreen());
      expect(find.text('Change Password'), findsOneWidget);

      await _tapText(tester, 'Personal Information');
      expect(find.text('Sign-in Method'), findsOneWidget);
      expect(find.text('Email & Google'), findsOneWidget);
    },
  );
}
