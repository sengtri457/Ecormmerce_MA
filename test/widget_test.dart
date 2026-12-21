import 'package:ecormmerce_ma/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_app_dependencies.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    final deps = buildFakeAppDependencies();
    await tester.pumpWidget(EcormmerceApp(dependencies: deps));
    expect(find.byType(EcormmerceApp), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2100));
    await tester.pumpAndSettle();
  });
}
