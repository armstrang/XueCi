// v14 · sutra (Josh: "sometimes it vibrates twice where it is not needed"): one action = one haptic word.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/haptics.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/icons.dart';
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
  setUp(() => Hx.record = true);
  tearDown(() {
    Hx.record = false;
    Hx.fresh();
  });

  testWidgets('the rules', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'id'));
    // a press whose action says nothing: one tap, after the frame
    Hx.fresh();
    Hx.touch(() {});
    expect(Hx.played, isEmpty);
    await t.pump();
    expect(Hx.played, [Hx.tap]);
    // a press that opens something: only its own word
    Hx.fresh();
    Hx.touch(() => Hx.open());
    await t.pump();
    expect(Hx.played, [Hx.open]);
    // two words in one moment: the first stands, unless an answer or a result outranks it
    Hx.fresh();
    Hx.sheet();
    Hx.tick();
    Hx.close();
    expect(Hx.played, [Hx.sheet]);
    Hx.fresh();
    Hx.tap();
    Hx.ok();
    expect(Hx.played, [Hx.tap, Hx.ok]);
    // off: nothing
    Hx.fresh();
    app.hx = 'off';
    Hx.win();
    expect(Hx.played, isEmpty);
    app.hx = 'full';
  });

  testWidgets('pages and sheets buzz once', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1'}, lang: 'id'));
    t.view.physicalSize = const Size(412, 892) * 2;
    t.view.devicePixelRatio = 2;
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(seconds: 2));

    Hx.fresh();
    await t.tap(find.text(app.t.quiz).first);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(app.screen, 'quiz');
    expect(Hx.played, [Hx.open], reason: 'a tile opening its page');

    Hx.fresh();
    app.go(app.backTarget());
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(Hx.played, [Hx.close], reason: 'a page going back');

    Hx.fresh();
    await t.tap(
      find.byWidgetPredicate((w) => w is Icon2 && w.icon == I.gear).first,
    );
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(Hx.played, [Hx.sheet], reason: 'a sheet opening');

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 100));
  });
}
