// v14 · tinta: a short film of the motion for Josh to judge before a build (PREVIEW=1; frames into test/preview/,
// not committed; joined into a video with ffmpeg).
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/icons.dart';
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/stage.dart' show stagePrepare;
import 'package:xueci/ui/splash.dart' show splashOn;

import 'screens_test.dart' show bootApp, loadFonts, sample;

void main() {
  setUpAll(() async {
    noBlur = true;
    splashOn = false;
    await loadFonts();
  });

  testWidgets('motion preview', skip: Platform.environment['PREVIEW'] == null, (t) async {
    await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1', 'hsk16_theme': '"${Platform.environment['PREVIEW_THEME'] ?? 'giok'}"'}, lang: 'id'));
    stagePrepare = true; // what the phone does
    t.view.physicalSize = const Size(412, 892) * 2;
    t.view.devicePixelRatio = 2;
    app.deviceCores = 8;
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(seconds: 2));
    app.toastV.value = null; // (the welcome-back note would lie over the tiles)
    await t.pump(const Duration(milliseconds: 400));
    var n = 0;
    // PREVIEW_FPS=60 or 120 films at the phone's own rate (the same moments, more frames)
    final fps = int.tryParse(Platform.environment['PREVIEW_FPS'] ?? '') ?? 30;
    final step = Duration(microseconds: (1e6 / fps).round());
    Future<void> film(int frames) async {
      for (var i = 0; i < frames * fps ~/ 30; i++) {
        await t.pump(step);
        await expectLater(find.byType(XueCiApp), matchesGoldenFile('preview/f${(n++).toString().padLeft(4, '0')}.png'));
      }
    }

    await film(12);
    for (final label in [app.t.card, app.t.quiz, app.t.list]) {
      await t.tap(find.text(label).first);
      await film(22);
      app.go(app.backTarget());
      await film(18);
    }
    // the tabs
    for (final s in ['hskk', 'exam', 'soul', 'home']) {
      app.go(s);
      await film(16);
    }
    // the BCT world, through the mist wall as a finger does it: a tile opens its practice in place
    await t.runAsync(() => app.ensureBct());
    await t.tap(find.text('BCT').first);
    await film(40);
    await t.tap(find.text(app.t.card).first);
    await film(20);
    // and back into its tile
    await t.tap(find.bySemanticsLabel(app.t.back).first);
    await film(20);
    // a sheet: Settings rises over the picture of the screen, and is pulled back down
    await t.tap(find.byWidgetPredicate((w) => w is Icon2 && w.icon == I.gear).first);
    await film(20);
    await t.binding.handlePopRoute();
    await film(16);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 100));
  });
}
