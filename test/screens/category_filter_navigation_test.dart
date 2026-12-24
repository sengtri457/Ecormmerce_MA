import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/category/category_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

void main() {
  testWidgets(
    'applying filters from Category opens the catalog and closes the sheet',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final harness = buildFakeAppHarness();
      await harness.dependencies.storefrontController.bootstrap();

      await tester.pumpWidget(
        AppScope(
          dependencies: harness.dependencies,
          child: const MaterialApp(home: CategoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Filter'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('APPLY FILTERS'));
      await tester.tap(find.text('APPLY FILTERS'));
      await tester.pumpAndSettle();

      expect(find.byType(ProductListScreen), findsOneWidget);
      expect(find.text('FILTER & SORT'), findsNothing);
    },
  );
}
