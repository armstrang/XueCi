// Play listing screenshots (v1.13.1): eight screens per language on a Galaxy S26 (1080×2160), light theme,
// written to store/device/s26-<lang>/ by
//   STORE=1 flutter test --no-pub --update-goldens test/store_listing_test.dart
// then art/make_device_bars.py draws the status bar. Order = the order on the Play page:
// 1 home, 2 soul sea, 3 quiz, 4 grammar book, 5 exams, 6 BCT study, 7 HSKK, 8 Speak BCT (the angry client).
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/talk/dialog.dart' show lateDelivery;
import 'package:xueci/ui/bct_study.dart' show bctStudySeed;
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/word_ui.dart' show BigMic;
import 'package:xueci/ui/talk.dart'
    show talkListen, talkScenarioOverride, talkSeed;

import 'screens_test.dart' show bootApp, freezeBctBackground, loadFonts, sample;

class Dev {
  final String name;
  final Size px;
  final double dpr, top, bottom; // status bar and gesture bar, in dp
  const Dev(this.name, this.px, this.dpr, this.top, this.bottom);
}

// phone, 10-inch tablet, 8-inch tablet (the dpr/top values match art/make_device_bars.py)
const devices = [
  Dev('s26', Size(1080, 2160), 2.5, 36, 19),
  Dev('galaxytab', Size(1600, 2560), 2.0, 28, 18),
  Dev('oppopadmini', Size(1680, 2520), 2.1, 28, 18),
];

// no "welcome back" toast in the pictures (the sample learner was away for two weeks)
Future<void> _boot(Map<String, String> saved, {String lang = 'en'}) async {
  await bootApp(saved, lang: lang);
  app.note['back'] = app.lm.today();
}

Future<void> _shot(
  WidgetTester t,
  Dev d,
  String path, {
  void Function()? before,
  Future<void> Function()? act,
  void Function()? after,
}) async {
  t.view.physicalSize = d.px;
  t.view.devicePixelRatio = d.dpr;
  t.view.padding = FakeViewPadding(
    top: d.top * d.dpr,
    bottom: d.bottom * d.dpr,
  );
  t.view.viewPadding = FakeViewPadding(
    top: d.top * d.dpr,
    bottom: d.bottom * d.dpr,
  );
  t.platformDispatcher.textScaleFactorTestValue = 1;
  app.deviceCores = 8;
  before?.call();
  await t.pumpWidget(const XueCiApp());
  await t.pump(const Duration(milliseconds: 600));
  if (act != null) await act();
  if (after != null) {
    after();
    await t.pump(const Duration(milliseconds: 100));
  }
  await t.pump(const Duration(milliseconds: 1500));
  await expectLater(
    find.byType(XueCiApp),
    matchesGoldenFile('../../store/device/$path.png'),
  );
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 8));
  t.view.reset();
}

void main() {
  final on = Platform.environment['STORE'] == '1';
  setUpAll(() async {
    noBlur = false;
    await loadFonts();
  });
  for (final (d, lang) in [
    for (final d in devices)
      for (final l in ['id', 'en', 'th', 'vi']) (d, l),
  ]) {
    final dir = '${d.name}-$lang';
    Map<String, String> s([Map<String, String> more = const {}]) => {
      ...sample(),
      'hsk16_theme': '"light"',
      'xc_onb': '1',
      ...more,
    };
    testWidgets('$dir home', skip: !on, (t) async {
      await t.runAsync(() => _boot(s(), lang: lang));
      await _shot(t, d, '$dir/1-home');
    });
    testWidgets('$dir soul', skip: !on, (t) async {
      await t.runAsync(() => _boot(s(), lang: lang));
      await _shot(t, d, '$dir/2-soul', before: () => app.go('soul'));
    });
    testWidgets('$dir quiz', skip: !on, (t) async {
      await t.runAsync(
        () => _boot(s({'hsk16_ui': '{"level":2,"qt":"c"}'}), lang: lang),
      );
      await _shot(t, d, '$dir/3-quiz', before: () => app.go('quiz'));
    });
    testWidgets('$dir grammar', skip: !on, (t) async {
      await t.runAsync(() => _boot(s(), lang: lang));
      app.gprog.answer('2-001', true);
      app.gprog.answer('2-002', false);
      await _shot(
        t,
        d,
        '$dir/4-grammar',
        before: () {
          app.gramLevel = 2;
          app.go('grammar');
        },
      );
    });
    testWidgets('$dir exam', skip: !on, (t) async {
      await t.runAsync(() => _boot(s(), lang: lang));
      await _shot(t, d, '$dir/5-exam', before: () => app.go('exam'));
    });
    testWidgets('$dir bct', skip: !on, (t) async {
      bctStudySeed = 3;
      addTearDown(() => bctStudySeed = null);
      await t.runAsync(() => _boot(s(), lang: lang));
      await _shot(t, d, '$dir/6-bct', before: () => app.setStudy('bct'));
    });
    testWidgets('$dir hskk', skip: !on, (t) async {
      await t.runAsync(() => _boot(s(), lang: lang));
      await _shot(t, d, '$dir/7-hskk', before: () {
        app.canListen = true;
        app.go('hskk');
      });
    });
    testWidgets('$dir talk', skip: !on, (t) async {
      freezeBctBackground();
      talkSeed = 5;
      talkScenarioOverride = lateDelivery;
      addTearDown(() {
        talkSeed = null;
        talkScenarioOverride = null;
        talkListen = null;
      });
      await t.runAsync(() => _boot(s(), lang: lang));
      Future<void> say(String text) async {
        talkListen = ({onEvent, limitMs = 0}) async {
          onEvent?.call({
            't': 'partial',
            'v': text.substring(0, text.length ~/ 2),
          });
          return [text];
        };
        await t.tap(find.byType(BigMic));
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text(app.t.talkSend));
        await t.pump(const Duration(milliseconds: 400));
      }

      await _shot(
        t,
        d,
        '$dir/8-talk',
        before: () {
          app.canListen = true;
          app.go('talk');
        },
        act: () async {
          await t.runAsync(
            () => Future.delayed(const Duration(milliseconds: 300)),
          );
          await t.pump(const Duration(milliseconds: 300));
          await say('真的非常抱歉，给您添麻烦了。');
          await say('因为海关查验，所以晚了三天。');
        },
      );
    });
  }
}
