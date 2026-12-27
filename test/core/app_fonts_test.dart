import 'package:ecormmerce_ma/helpers/app_typography.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every font the app uses ships with it', () async {
    final assets = (await AssetManifest.loadFromAssetBundle(
      rootBundle,
    )).listAssets();
    const names = {
      '500': 'Medium',
      '600': 'SemiBold',
      '700': 'Bold',
      'regular': 'Regular',
    };

    for (final style in AppTypography.all) {
      final [family, weight] = style.fontFamily!.split('_');
      expect(
        assets,
        contains('assets/google_fonts/$family-${names[weight]}.ttf'),
      );
    }
  });

  test('the app uses two font families and lines up its prices', () {
    final families = {
      for (final style in AppTypography.all) style.fontFamily!.split('_').first,
    };
    expect(families, {'PlayfairDisplay', 'Inter'});
    expect(
      AppTypography.price().fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });
}
