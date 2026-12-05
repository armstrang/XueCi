// v14 · sutra (Josh on alpha-62: "scroll is not smooth", at 60 and 120 Hz): while a page scrolls, the blur behind the
// floating glass, the mist and the orb's turn rest (nothing but the page is drawn again), and they come back once the
// scroll has stopped.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/qi.dart' show qiOn;
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/splash.dart' show splashOn;

import 'screens_test.dart' show bootApp, loadFonts, sample;

void main() {
  setUpAll(() async {
    noBlur = true;
    qiOn = false;
    splashOn = false;
    await loadFonts();
  });

  testWidgets(
    'a scroll rests the blur and the background, and gives them back after',
    (t) async {
      await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1'}, lang: 'id'));
      t.view.physicalSize = const Size(412, 892) * 2;
      t.view.devicePixelRatio = 2;
      app.go('list');
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(seconds: 1));
      expect(scrolling.value, isFalse);
      expect(blurOn.value, isTrue);

      final g = await t.startGesture(const Offset(206, 600));
      for (var i = 0; i < 8; i++) {
        await g.moveBy(const Offset(0, -30));
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(scrolling.value, isTrue, reason: 'a finger scrolls the list');
      expect(blurOn.value, isFalse, reason: 'blur rests while it scrolls');
      await g.up();
      // the fling runs out, then 120 ms of calm
      for (var i = 0; i < 120; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(scrolling.value, isFalse);
      expect(blurOn.value, isTrue, reason: 'blur comes back after the scroll');

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    },
  );
}
