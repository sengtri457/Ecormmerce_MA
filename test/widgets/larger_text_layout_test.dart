import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/screens/category/widgets/category_pillar_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child, double textScale) =>
      tester.pumpWidget(
        MaterialApp(
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: app!,
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 328, child: child),
            ),
          ),
        ),
      );

  testWidgets('a two-line category title stays inside its photo at 1.6x', (
    tester,
  ) async {
    await pump(
      tester,
      CategoryPillarCard(
        category: const CategoryItem(
          id: 'c1',
          name: 'Bags & Leather',
          itemCount: 12,
          subcategories: [],
        ),
        onTap: () {},
        onSubcategoryTap: (_) {},
      ),
      1.6,
    );

    // Positioned content that is too tall is clipped without an overflow error.
    expect(
      tester.getRect(find.text('BAGS & LEATHER')).top,
      greaterThanOrEqualTo(tester.getRect(find.byType(InkWell).first).top),
    );
  });
}
