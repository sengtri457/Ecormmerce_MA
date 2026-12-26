import 'package:ecormmerce_ma/screens/product/size_guide_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the size guide shows inches and centimeters', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SizeGuideSheet())),
    );

    // Size S: chest and hips 36–38", waist 28–30".
    expect(find.text('36 - 38"'), findsWidgets);
    expect(find.text('91 - 97 cm'), findsNWidgets(2));
    expect(find.text('71 - 76 cm'), findsOneWidget);
    // Size XXL chest.
    expect(find.text('122 - 127 cm'), findsNWidgets(2));
  });
}
