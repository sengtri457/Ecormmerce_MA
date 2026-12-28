import 'package:ecormmerce_ma/helpers/app_dimensions.dart';
import 'package:ecormmerce_ma/widgets/atelier_glass_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppRadius exposes the Soft Luxury radius ladder and aliases', () {
    expect(AppRadius.none, 0.0);
    expect(AppRadius.micro, 6.0);
    expect(AppRadius.control, 12.0);
    expect(AppRadius.card, 16.0);
    expect(AppRadius.sheet, 24.0);
    expect(AppRadius.capsule, 32.0);
    expect(AppRadius.circular, 999.0);

    expect(AppRadius.sm, AppRadius.control);
    expect(AppRadius.md, AppRadius.card);
    expect(AppRadius.xl, AppRadius.sheet);
    expect(AppRadius.xs, AppRadius.micro);
    expect(AppRadius.lg, AppRadius.card);
    expect(AppRadius.pill, AppRadius.capsule);
  });

  testWidgets('AtelierGlassSurface renders BackdropFilter when blurEnabled is true', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AtelierGlassSurface(
            borderRadius: AppRadius.capsule,
            child: Text('Glass'),
          ),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.byType(ClipRRect), findsOneWidget);
    expect(find.text('Glass'), findsOneWidget);
  });

  testWidgets(
    'AtelierGlassSurface.lightweight omits BackdropFilter for scrolling grids',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AtelierGlassSurface.lightweight(
              borderRadius: AppRadius.circular,
              child: Icon(Icons.favorite_border),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    },
  );

  testWidgets(
    'AtelierGlassSurface omits BackdropFilter when blurSigma is 0 or blurEnabled is false',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AtelierGlassSurface(blurSigma: 0, child: Text('ZeroSigma')),
                AtelierGlassSurface(blurEnabled: false, child: Text('NoBlur')),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('ZeroSigma'), findsOneWidget);
      expect(find.text('NoBlur'), findsOneWidget);
    },
  );

  testWidgets(
    'AtelierGlassSurface respects customBorderRadius, dimensions, and showShadow: false',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AtelierGlassSurface(
              customBorderRadius: BorderRadius.vertical(
                top: Radius.circular(AppRadius.sheet),
              ),
              width: 200,
              height: 64,
              showShadow: false,
              child: Text('Sheet'),
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(AtelierGlassSurface)),
        const Size(200, 64),
      );
      expect(find.text('Sheet'), findsOneWidget);
    },
  );
}
