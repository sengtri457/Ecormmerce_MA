import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/splash/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_app_dependencies.dart';

void main() {
  testWidgets('SplashScreen renders logo, progress bar, and transitions to MainNavScreen offline', (
    WidgetTester tester,
  ) async {
    final deps = buildFakeAppDependencies();

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: SplashScreen()),
      ),
    );

    expect(find.text('MA ATELIER'), findsOneWidget);
    expect(find.text('CURATED FASHION & LIFESTYLE'), findsOneWidget);
    expect(find.text('LOADING COLLECTION'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(FractionallySizedBox), findsWidgets);

    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();
    expect(find.byType(MainNavScreen), findsOneWidget);
  });
}
