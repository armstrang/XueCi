// v14 · cepat (Josh's screen recording: Home stayed empty for about a second while a page closed): every page that
// opens out of a Home tile and closes back into it keeps the full screen, so Home is drawn under it the whole time.
// FILM=1 writes the frames into test/film/ (not committed) to look at.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/home14.dart';
import 'package:xueci/ui/qi.dart' show qiOn;
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/splash.dart' show splashOn;

import 'screens_test.dart' show bootApp, loadFonts, sample;

final film = Platform.environment['FILM'] != null;

void main() {
  setUpAll(() async {
    noBlur = true;
    qiOn = false;
    splashOn = false;
    await loadFonts();
  });

  for (final (name, label) in [
    ('card', () => app.t.card),
    ('quiz', () => app.t.quiz),
    ('list', () => app.t.list),
    ('grammar', () => app.t.gram),
  ]) {
    testWidgets('Home stays whole while $name opens and closes', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1', 'hsk16_theme': '"giok"'}, lang: 'id'));
      const size = Size(412, 892);
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(seconds: 2));
      void homeWhole(String when) {
        final f = find.byType(Home14, skipOffstage: false);
        if (f.evaluate().isEmpty) return;
        final b = f.evaluate().first.renderObject as RenderBox;
        expect(b.size, size, reason: '$name $when');
      }

      await t.tap(find.text(label()).first);
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 70));
        homeWhole('opening $i');
        if (film) await expectLater(find.byType(XueCiApp), matchesGoldenFile('film/$name-open-$i.png'));
      }
      await t.pump(const Duration(seconds: 1));
      expect(app.screen, name);
      app.go(app.backTarget());
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 70));
        homeWhole('closing $i');
        if (film) await expectLater(find.byType(XueCiApp), matchesGoldenFile('film/$name-close-$i.png'));
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 100));
    });
  }
}
