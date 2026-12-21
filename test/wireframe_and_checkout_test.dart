import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/screens/profile/user_profile_screen.dart';
import 'package:ecormmerce_ma/widgets/app_wireframe.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_app_dependencies.dart';

void main() {
  group('AuthController Auth Guard', () {
    test('signIn and signOut state transitions correctly', () async {
      final deps = buildFakeAppDependencies(signedIn: false);
      expect(deps.authController.isLoggedIn, isFalse);

      final ok = await deps.authController.signIn(
        email: 'customer@ma-atelier.test',
        password: 'password123',
      );
      expect(ok, isTrue);
      expect(deps.authController.isLoggedIn, isTrue);

      await deps.authController.signOut();
      expect(deps.authController.isLoggedIn, isFalse);
    });
  });

  group('UserProfileScreen Auth Guarding', () {
    testWidgets('shows simple login prompt when user is not logged in', (
      tester,
    ) async {
      final deps = buildFakeAppDependencies(signedIn: false);

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(home: UserProfileScreen()),
        ),
      );

      expect(find.text('SIGN IN REQUIRED'), findsOneWidget);
      expect(find.text('SIGN IN'), findsOneWidget);
      expect(find.text('Sign Up'), findsOneWidget);
      expect(find.text('PERSONAL INFORMATION'), findsNothing);
    });

    testWidgets('shows full profile when user is logged in', (tester) async {
      final deps = buildFakeAppDependencies(signedIn: true);
      await deps.authController.restoreSession();

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(home: UserProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SIGN IN REQUIRED'), findsNothing);
      expect(find.text('LOG OUT'), findsOneWidget);
      expect(find.text('Payment Methods'), findsNothing);
      expect(find.text('Notifications'), findsNothing);
    });
  });

  group('AppWireframe Widgets', () {
    testWidgets('AppWireframe components render without error', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  AppWireframe.box(width: 100, height: 100),
                  AppWireframe.circle(size: 50),
                  AppWireframe.text(width: 120),
                  AppWireframe.heroBanner(height: 150),
                  AppWireframe.categoryPills(count: 3),
                  AppWireframe.productCard(width: 140),
                  AppWireframe.listTile(),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byType(AppWireframe), findsWidgets);
    });
  });
}
