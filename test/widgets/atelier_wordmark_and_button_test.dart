import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/screens/auth/sign_in_screen.dart';
import 'package:ecormmerce_ma/screens/auth/sign_up_screen.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:ecormmerce_ma/widgets/app_wireframe.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

void main() {
  for (final screen in const [SignInScreen(), SignUpScreen()]) {
    testWidgets('${screen.runtimeType} shows the logo beside the store name', (
      tester,
    ) async {
      await tester.pumpWidget(
        AppScope(
          dependencies: buildFakeAppDependencies(),
          child: MaterialApp(home: screen),
        ),
      );

      expect(find.text('ClothesDev'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });
  }

  testWidgets('a button confirms in green and cannot be pressed again', (
    tester,
  ) async {
    var presses = 0;
    Widget button({required bool isSuccess}) => MaterialApp(
      home: AppButton(
        text: 'Add to bag',
        isSuccess: isSuccess,
        onPressed: () => presses++,
      ),
    );

    await tester.pumpWidget(button(isSuccess: false));
    await tester.pumpWidget(button(isSuccess: true));
    await tester.pumpAndSettle();

    expect(find.text('Added to bag'), findsOneWidget);
    expect(find.text('Add to bag'), findsNothing);
    final background = tester
        .widget<ElevatedButton>(find.byType(ElevatedButton))
        .style!
        .backgroundColor!
        .resolve({WidgetState.disabled});
    expect(background, AppColors.success);

    await tester.tap(find.byType(AppButton));
    expect(presses, 0);
  });

  testWidgets('loading shapes hold still with reduced motion', (tester) async {
    Widget shape({required bool reduceMotion}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: AppWireframe.box(width: 80, height: 80),
      ),
    );

    await tester.pumpWidget(shape(reduceMotion: false));
    expect(find.byType(ShaderMask), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isTrue);

    await tester.pumpWidget(shape(reduceMotion: true));
    await tester.pumpAndSettle();
    expect(find.byType(ShaderMask), findsNothing);
  });
}
