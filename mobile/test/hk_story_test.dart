// The HSKK picture parts (Dec 2026): a story told from three pictures at Menengah and Lanjutan, screenshots into
// test/goldens/hk-story-* (look at them).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/hskk.dart';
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

  test('every level 2–3 story has three or four pictures and a model', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await bootApp(sample(), lang: 'id');
    final b = await app.loadSpk();
    for (final lv in [2, 3]) {
      final g = b.of(lv, 'g');
      expect(g.length, greaterThanOrEqualTo(10));
      for (final it in g) {
        expect(it.img.split(' ').length, inInclusiveRange(3, 4), reason: it.zh);
        expect(it.kw, isNotEmpty);
      }
      expect(hkPaper(lv).map((e) => e.$1), contains('g'));
    }
  });

  for (final lv in [2, 3]) {
    testWidgets('a story run, level $lv', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1'}, lang: 'id'));
      await t.runAsync(() => app.loadSpk());
      t.view.physicalSize = const Size(412, 892) * 2.625;
      t.view.devicePixelRatio = 2.625;
      app.startHk(lv, k: 'g');
      await t.pumpWidget(const XueCiApp());
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      for (var n = 0; n < 3; n++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 150)));
        for (var i = 0; i < 4; i++) {
          await t.pump(const Duration(milliseconds: 250));
        }
        await expectLater(find.byType(XueCiApp), matchesGoldenFile('goldens/hk-story-$lv-$n.png'));
        await t.pump(const Duration(seconds: 2));
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  }
}
