// alpha-64 (Josh): Ujian HSK picks its test with one pill (Simulasi HSK · Simulasi HSKK · Terobosan), each with a hero
// like the HSK simulation's; Ujian BCT keeps no Speak BCT or HSK simulation card. Screenshots in test/goldens/ujian-*.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/qi.dart' show qiOn;
import 'package:xueci/ui/splash.dart' show splashOn;

import 'screens_test.dart' show bootApp, loadFonts, sample, shot;

void main() {
  setUpAll(() async {
    noBlur = true;
    qiOn = false;
    splashOn = false;
    await loadFonts();
  });

  for (final theme in ['light', 'dark']) {
    for (final (size, tag) in [(const Size(360, 680), 'small'), (const Size(412, 892), 'large')]) {
      testWidgets('ujian pill $theme $tag', (t) async {
        await t.runAsync(() async {
          await bootApp({...sample(), 'hsk16_theme': '"$theme"', 'xc_onb': '1'}, lang: 'id');
          await app.loadSpk();
        });
        for (final (i, name) in [(0, 'hsk'), (1, 'hskk'), (2, 'break')]) {
          await shot(
            t,
            'ujian-$name-$theme-$tag',
            size: size,
            before: () => app.go('exam'),
            act: () async {
              final label = [app.t.exHsk, app.t.exHskk, app.t.btT][i];
              await t.tap(find.text(label).first, warnIfMissed: false);
              await t.pump(const Duration(milliseconds: 400));
              expect(find.text(app.t.exBct), findsNothing);
            },
          );
        }
      });
    }
  }

  testWidgets('ujian BCT has no speak or HSK card', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'}, lang: 'id'));
    await shot(
      t,
      'ujian-bct',
      before: () {
        app.setStudy('bct');
        app.go('exam');
      },
      act: () async {
        expect(find.text(app.t.talkTitle), findsNothing);
        expect(find.text(app.t.exHsk), findsNothing);
      },
    );
  });
}
