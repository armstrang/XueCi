import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/ui/widget_sky.dart';

import 'screens_test.dart' show loadFonts;

/// the home-screen widget's skies: painted by the app, each under 1 MB (written into test/v14/ to look at)
void main() {
  setUpAll(loadFonts);
  for (final th in ['light', 'sore', 'dark']) {
    testWidgets('widget sky $th', (t) async {
      final png = await t.runAsync(() => paintWidgetSky(th));
      expect(png, isNotNull);
      expect(png!.length, lessThan(1024 * 1024));
      Directory('test/v14').createSync(recursive: true);
      File('test/v14/widget-sky-$th.png').writeAsBytesSync(png);
    });
  }
}
