// v14 · sutra (Josh on alpha-62): "the orb is hard to spin, a swipe on it scrolls" and "yellow lines" under the word
// peek. A swipe on the ball turns the ball (Home is not pulled down); around it Home still pulls; the peek's text has
// a proper style (an overlay without one gets Flutter's yellow double underline).
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/kit.dart';
import 'package:xueci/ui/orb.dart';
import 'package:xueci/ui/qi.dart' show qiOn;
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/sky.dart';
import 'package:xueci/ui/splash.dart' show splashOn;

import 'screens_test.dart' show bootApp, loadFonts, sample;

bool _yellow(InlineSpan s) {
  var found = false;
  s.visitChildren((c) {
    if (c is TextSpan && c.style?.decorationColor == const Color(0xFFFFFF00)) {
      found = true;
    }
    return !found;
  });
  return found;
}

void main() {
  setUpAll(() async {
    noBlur = true;
    qiOn = false;
    splashOn = false;
    await loadFonts();
  });

  testWidgets(
    'a swipe on the orb turns it; the word peek has no yellow lines',
    (t) async {
      await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1'}, lang: 'id'));
      t.view.physicalSize = const Size(412, 892) * 2;
      t.view.devicePixelRatio = 2;
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(seconds: 2));

      final orb = find.byType(WordOrb).first;
      final st = t.state<WordOrbState>(orb);
      final before = List<double>.of(st.m);
      final c = t.getCenter(orb);
      // straight down over the ball: the ball turns, Home is not pulled
      final g = await t.startGesture(c);
      for (var i = 0; i < 8; i++) {
        await g.moveBy(const Offset(0, 12));
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(
        sky.pull.value,
        lessThan(.5),
        reason: 'Home was pulled by a swipe on the orb',
      );
      await g.up();
      await t.pump(const Duration(milliseconds: 100));
      var moved = 0.0;
      for (var i = 0; i < 9; i++) {
        moved += (st.m[i] - before[i]).abs();
      }
      expect(moved, greaterThan(.05), reason: 'the orb did not turn');
      await t.pump(const Duration(seconds: 2));

      // the word peek (tap a word chip). Home's curriculum card shows no word chips any more (PR #14), so
      // one chip stands on a plain page over the app: the peek card still opens in the app's own overlay
      app.toastV.value = null;
      navKey.currentState!.push(
        PageRouteBuilder<void>(
          pageBuilder: (c, a, b) => DefaultTextStyle(
            style: const TextStyle(fontFamily: 'Hanken', fontSize: 14, color: Color(0xFF222222)),
            child: Center(child: WordChip(w: app.by(1).first)),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byType(WordChip).first);
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 600));
      expect(
        find.text(app.t.peekTap),
        findsOneWidget,
        reason: 'the peek did not open',
      );
      final yellow = [
        for (final e in find.byType(RichText).evaluate())
          if (_yellow((e.renderObject! as RenderParagraph).text))
            (e.widget as RichText).text.toPlainText(),
      ];
      expect(
        yellow,
        isEmpty,
        reason: 'text with the yellow underline: $yellow',
      );

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 100));
    },
  );
}
