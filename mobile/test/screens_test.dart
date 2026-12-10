import 'dart:math' as math;
// The screens drawn with the real fonts and data, at phone sizes, in each theme: screenshots for review
// (test/goldens/*.png, written with --update-goldens) and a check that nothing overflows.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/hskk.dart';
import 'package:xueci/ui/hskk.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/talk/dialog.dart' show lateDelivery;
import 'package:xueci/app/native.dart';
import 'package:xueci/app/speech.dart';
import 'package:xueci/ui/word_ui.dart';
import 'package:xueci/data/store.dart';
import 'package:xueci/engine/fsrs.dart' as fsrs;
import 'package:xueci/engine/js.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/home14.dart' show WorldSwitch;
import 'package:xueci/ui/backup_sheet.dart';
import 'package:xueci/ui/bct_study.dart' show StudyPick, bctStudySeed;
import 'package:xueci/ui/qi.dart' show qiOn, qiT;
import 'package:xueci/ui/settings.dart';
import 'package:xueci/ui/share.dart';
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/stage.dart' show stagePrepare;
import 'package:xueci/ui/splash.dart';
import 'package:xueci/ui/talk.dart' show talkScenarioOverride, talkSeed, talkListen;
import 'package:xueci/ui/tests.dart' show boltV, btJump, gateShow, ptJump;
import 'package:xueci/ui/run_view.dart' show OptBtn;
import 'package:xueci/ui/widgets.dart' show MainBtn;

Future<void> loadFonts() async {
  final fams = {
    'Hanken': ['hg-300', 'hg-400', 'hg-500', 'hg-600', 'hg-700', 'hg-800', 'hg-italic-500'],
    'NotoSansThai': ['thai-400', 'thai-600', 'thai-700'],
    'NotoSansSC': ['sans-sc-400', 'sans-sc-700'],
    'NotoSerifSC': ['serif-sc-700', 'serif-sc-900'],
    'Brush': ['brush'],
    'News': ['news-500'],
  };
  for (final e in fams.entries) {
    final l = FontLoader(e.key);
    for (final f in e.value) {
      l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
    }
    await l.load();
  }
}

int clockMin = jsRound((DateTime.utc(2026, 10, 19, 9).millisecondsSinceEpoch - fsrs.epochMs) / 6e4);

Future<void> bootApp(Map<String, String> saved, {String lang = 'en'}) async {
  Native.off = true;
  splashOn = false;
  // tests pump in large steps: a move starts at once (motion_steps_test and the films turn the waiting on again)
  stagePrepare = false;
  app = await App.boot(
    backend: MemoryBackend(Map.of(saved)),
    random: LcgRandom(3),
    clock: () => clockMin,
    tzOffset: -420,
    sysLang: lang,
  );
  app.note['nav14'] ??= 1; // the one-time "the tab bar changed" toast is not part of any screenshot
}

Future<void> shot(
  WidgetTester t,
  String name, {
  Size size = const Size(412, 892),
  double fs = 1,
  void Function()? before,
  void Function()? after,
  Future<void> Function()? act,
}) async {
  t.view.physicalSize = size * 2.625;
  t.view.devicePixelRatio = 2.625;
  t.platformDispatcher.textScaleFactorTestValue = fs;
  app.deviceCores = 8; // the look of a phone, not of this build machine (two cores = light effects)
  before?.call();
  await t.pumpWidget(const XueCiApp());
  await t.pump(const Duration(milliseconds: 600));
  if (act != null) await act();
  if (after != null) {
    after();
    await t.pump(const Duration(milliseconds: 100));
  }
  await t.pump(const Duration(milliseconds: 700));
  await expectLater(find.byType(XueCiApp), matchesGoldenFile('goldens/$name.png'));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 8));
}

void freezeBctBackground() {
  final effectsWereOn = qiOn;
  final previousTime = qiT.value;
  qiOn = false;
  qiT.value = 0;
  addTearDown(() {
    qiT.value = previousTime;
    qiOn = effectsWereOn;
  });
}

void main() {
  setUpAll(() async {
    noBlur = true;
    await loadFonts();
  });
  tearDown(() {});

  testWidgets('home: new learner, light', (t) async {
    await t.runAsync(() => bootApp({'hsk16_theme': '"light"', 'xc_onb': '1'}));
    await shot(t, 'home-new-light');
  });

  testWidgets('home: progress, light', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'}, lang: 'id'));
    await shot(t, 'home-progress-light');
  });

  testWidgets('soul sea, light', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"'}));
    await shot(t, 'soul-light', size: const Size(412, 1400), before: () => app.go('soul'));
  });

  testWidgets('home: progress, dark', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'id'));
    await shot(t, 'home-progress-dark');
  });

  testWidgets('home: small phone, black, Thai', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"black"'}, lang: 'th'));
    await shot(t, 'home-small-black', size: const Size(360, 680));
  });

  // the opening (v14, Huhu Chinese): the name, MANDARIN, the 学词 seal lands, its ink flies into the orb, Home
  for (final (th, bct) in [('dark', false), ('light', false), ('dark', true)]) {
    final name = bct ? '$th-bct' : th;
    testWidgets('splash, $name', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$th"'}, lang: 'id'));
      if (bct) app.study = 'bct';
      t.view.physicalSize = const Size(412, 892) * 2.625;
      t.view.devicePixelRatio = 2.625;
      t.platformDispatcher.textScaleFactorTestValue = 1;
      splashOn = true;
      await t.pumpWidget(const XueCiApp());
      var at = 0;
      for (final ms in th == 'dark' ? [300, 560, 700, 1000, 1400, 2100] : [400, 700, 1400]) {
        await t.pump(Duration(milliseconds: ms - at));
        at = ms;
        expect(splashPlaying.value, ms < 1820);
        expect(
          find.byWidgetPredicate((w) => w is WorldSwitch || w is StudyPick).hitTestable(),
          ms < 1820 ? findsNothing : findsOneWidget,
        );
        await expectLater(find.byType(XueCiApp), matchesGoldenFile('goldens/splash-$name-$ms.png'));
      }
      splashOn = false;
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  }

  runs();
  gateShots();

  testWidgets('home: large text, Vietnamese', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"'}, lang: 'vi'));
    await shot(t, 'home-bigtext', size: const Size(360, 760), fs: 1.6);
  });
}

void runs() {
  testWidgets('list', (t) async {
    await t.runAsync(() => bootApp(sample()));
    await shot(t, 'list', before: () => app.go('list'));
  });
  testWidgets('card front', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"'}));
    await shot(t, 'card-front', before: () => app.go('card'));
  });
  testWidgets('card back', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"'}));
    await shot(t, 'card-back', before: () => app.go('card'), after: () {
      final it = app.runner.run!.cur!;
      app.runner.cardDont(it);
    });
  });
  for (final q in ['m', 's', 'c', 't', 'f']) {
    testWidgets('quiz $q', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_ui': '{"level":2,"qt":"$q"}'}, lang: 'id'));
      await shot(t, 'quiz-$q', before: () => app.go('quiz'));
    });
  }
  testWidgets('quiz speak', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"', 'hsk16_ui': '{"level":2,"qt":"u"}'}, lang: 'id'));
    await shot(t, 'quiz-u', before: () {
      app.canListen = true;
      app.go('quiz');
    });
  });
  testWidgets('quiz speak, tried', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_ui': '{"level":2,"qt":"u"}'}, lang: 'id'));
    await shot(t, 'quiz-u-done', before: () {
      app.canListen = true;
      app.go('quiz');
    }, after: () {
      final it = app.runner.run!.cur!;
      app.runner.qPrepare(it);
      final n = it.d.h.runes.length;
      app.runner.qSpoken(it, SpeakResult([for (var i = 0; i < n; i++) i != n - 1], '${it.d.h.substring(0, n - 1)}了'));
    });
  });
  testWidgets('quiz feedback', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"', 'hsk16_ui': '{"level":1,"qt":"m"}'}));
    await shot(t, 'quiz-feedback', before: () => app.go('quiz'), after: () {
      final it = app.runner.run!.cur!;
      app.runner.qAnswer(it, (it.ans + 1) % 4);
    });
  });
  testWidgets('session summary', (t) async {
    await t.runAsync(() => bootApp(sample()));
    await shot(t, 'summary', before: () => app.go('quiz'), after: () {
      final r = app.runner.run!;
      for (final it in r.items.toList()) {
        if (r.cur == null) break;
        app.runner.qPrepare(r.cur!);
        final c = r.cur!;
        if (c.typed) {
          app.runner.qTyped(c, 'x');
        } else {
          app.runner.qAnswer(c, c.ans);
        }
        app.runner.next();
        it.hashCode;
      }
    });
  });
  testWidgets('hskk tab, tests tab, a practice and a mock', (t) async {
    await t.runAsync(() async {
      await bootApp({...sample(), 'hsk16_theme': '"dark"'}, lang: 'id');
      await app.loadSpk();
    });
    await shot(t, 'hskk', before: () => app.go('hskk'));
    await shot(t, 'exam', before: () => app.go('exam'));
    await shot(t, 'hskk-small', size: const Size(360, 680), before: () => app.go('hskk'));
    await shot(t, 'hk-practice-q', before: () => app.startHk(1, k: 'q'));
    await shot(t, 'hk-practice-t', before: () => app.startHk(2, k: 't'));
    await shot(t, 'hk-mock-intro', before: () => app.startHk(2, mock: true));
    final b = app.spkBank!;
    final m = HkMock(2, [
      for (final (k, n) in hkPaper(2))
        for (final x in b.of(2, k).take(n))
          HkTask(x)
            ..score = k == 'q' ? 64 : (k == 's' ? 82 : 75)
            ..heard = x.zh.substring(0, x.zh.length ~/ 2),
    ], 0);
    hkTestMock = m;
    await shot(t, 'hk-mock-result', size: const Size(412, 1500), before: () => app.startHk(2, mock: true));
    hkTestMock = null;
  });
  testWidgets('BCT practice: intro, a question', (t) async {
    await t.runAsync(() async {
      await bootApp({...sample(), 'hsk16_theme': '"dark"'}, lang: 'id');
    });
    await shot(t, 'bct-intro', before: () {
      app.mockBook = 'a';
      app.mockMode = true;
      app.go('quiz');
    });
    await shot(t, 'bct-q', before: () => app.runner.mockStart());
    await shot(t, 'bct-result', size: const Size(412, 1700), before: () {
      final r = app.runner.run!;
      for (var k = 0; k < r.items.length; k++) {
        r.items[k].ok = k % 3 != 0;
        r.items[k].st = 'done';
      }
      r.i = r.items.length;
      app.changed();
    });
  });
  testWidgets('simulation pickers: HSK level and BCT paper', (t) async {
    await t.runAsync(() async {
      await bootApp({...sample(), 'hsk16_theme': '"dark"'}, lang: 'id');
    });
    await shot(t, 'pick-hsk', before: () {
      app.mockMode = true;
      app.mockPick = 'hsk';
      app.go('quiz');
    });
    await shot(t, 'pick-bct', before: () {
      app.go('exam');
      app.mockMode = true;
      app.mockPick = 'bct';
      app.go('quiz');
    });
    await shot(t, 'exam-tab', before: () => app.go('exam'));
  });
  testWidgets('BCT study: home, cards, quiz', (t) async {
    freezeBctBackground();
    bctStudySeed = 3;
    addTearDown(() => bctStudySeed = null);
    await t.runAsync(() async {
      await bootApp({...sample(), 'hsk16_theme': '"dark"'}, lang: 'id');
    });
    await shot(
      t,
      'bct-study',
      before: () => app.setStudy('bct'),
      act: () async {
        // v14 · 100 %: today's work on paper, then the four tiles (the review schedule left with the prototype)
        expect(find.text(app.t.bctTodayT), findsOneWidget);
        expect(find.text(app.t.bctWordsT), findsOneWidget);
      },
    );
    await shot(
      t,
      'bct-study-cards',
      before: () => app.setStudy('bct'),
      act: () async {
        await t.tap(find.text('Kartu'));
        await t.pump(const Duration(milliseconds: 300));
      },
    );
    await shot(
      t,
      'bct-study-card-retry',
      before: () => app.setStudy('bct'),
      act: () async {
        await t.tap(find.text(app.t.card));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400)); // (v14 · sutra: touches wait until the view has arrived)
        await t.pump();
        expect(find.text(app.t.fcHint), findsOneWidget);
        expect(find.text('1/12'), findsOneWidget);
        await t.ensureVisible(find.text(app.t.fcDont));
        await t.tap(find.text(app.t.fcDont));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text('1/13'), findsOneWidget);
        expect(find.text(app.t.next), findsOneWidget);
        expect(find.text(app.t.fcDont), findsNothing);
      },
    );
    await shot(
      t,
      'bct-study-quiz',
      before: () => app.setStudy('bct'),
      act: () async {
        await t.tap(find.text('Kuis'));
        await t.pump(const Duration(milliseconds: 300));
      },
    );
  });
  testWidgets('Bicara BCT: level cards on a small phone', (t) async {
    freezeBctBackground();
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"dark"'}, lang: 'id'));
    await shot(
      t,
      'talk-level-small',
      size: const Size(360, 680),
      fs: 1.2,
      before: () {
        app.setStudy('bct');
        app.go('talk');
      },
      act: () async {
        expect(find.text(app.t.talkLevelPick), findsOneWidget);
        final a = t.getCenter(find.text('BCT A'));
        final b = t.getCenter(find.text('BCT B'));
        expect((a.dy - b.dy).abs(), lessThan(1));
        expect(a.dy, inInclusiveRange(200, 450));
      },
    );
  });
  testWidgets('Bicara BCT: entry, thread, report', (t) async {
    freezeBctBackground();
    talkSeed = 5;
    talkScenarioOverride = lateDelivery;
    addTearDown(() {
      talkSeed = null;
      talkScenarioOverride = null;
      talkListen = null;
    });
    await t.runAsync(() async {
      await bootApp({...sample(), 'hsk16_theme': '"light"'}, lang: 'id');
    });
    await shot(t, 'talk-entry', size: const Size(412, 1000), before: () => app.setStudy('bct'));
    // the phone's recognizer is replaced by what the learner "says": a partial text first, then the final one
    Future<void> say(String text) async {
      talkListen = ({onEvent, limitMs = 0}) async {
        onEvent?.call({'t': 'partial', 'v': text.substring(0, text.length ~/ 2)});
        return [text];
      };
      await t.tap(find.byType(BigMic));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text(app.t.talkSend));
      await t.pump(const Duration(milliseconds: 400));
    }

    await shot(
      t,
      'talk-nomic',
      before: () {
        app.canListen = false;
        app.go('talk');
      },
      after: () => expect(find.byType(BigMic), findsNothing),
    );
    await shot(
      t,
      'talk-start',
      before: () {
        app.canListen = true;
        app.go('talk');
      },
    );
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await shot(t, 'talk-thread', size: const Size(412, 1100), before: () {
      app.canListen = true;
      app.go('talk');
    }, act: () async {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await say('真的非常抱歉，给您添麻烦了。');
      await say('因为海关查验，所以晚了三天。');
      await say('我们今天重新发货，星期四之前送到。');
      expect(find.text('4/10'), findsOneWidget);
      expect(find.text('8/10'), findsNWidgets(2));
      expect(find.text('Janji hari tiba'), findsNothing);
    });
    await shot(t, 'talk-report', size: const Size(412, 1500), before: () {
      app.canListen = true;
      app.go('talk');
    }, act: () async {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await say('真的非常抱歉，给您添麻烦了。');
      await say('因为海关查验，所以晚了三天。');
      await say('我们今天重新发货，星期四之前送到。');
      await say('这次给您打九折，作为补偿。');
      await say('谢谢您的理解，期待我们继续合作。');
    });
  });
  testWidgets('home light with the new tab bar', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'}, lang: 'en'));
    await shot(t, 'home-tabs-light');
  });
  testWidgets('stats', (t) async {
    await t.runAsync(() => bootApp(sample()));
    await shot(t, 'stats', before: () => app.go('stats'));
  });
  testWidgets('soul sea', (t) async {
    await t.runAsync(() => bootApp(sample()));
    await shot(t, 'soul', size: const Size(412, 2700), before: () => app.go('soul'));
  });
  testWidgets('realm sheet', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'id'));
    await shot(t, 'realm-sheet', after: () => app.openRealm!(navKey.currentContext!));
  });
  testWidgets('share card', (t) async {
    await t.runAsync(() => bootApp(sample()));
    final png = (await t.runAsync(drawCard))!;
    Directory('test/goldens').createSync(recursive: true);
    File('test/goldens/share-card.png').writeAsBytesSync(png);
    expect(png.length, greaterThan(10000));
  });
  for (final (name, open) in <(String, void Function(BuildContext))>[
    ('settings', (c) => app.openSettings!(c)),
    ('donate', (c) => app.openDonate!(c)),
    ('streak', (c) => app.openStreak!(c)),
    ('goal', (c) => app.openGoal!(c, false)),
    ('backup', (c) => openBackup(c)),
    ('info', (c) => app.openInfo!(c, 'realm')),
    ('tour', (c) => openTour(c, false)),
    ('speak', (c) {
      app.canListen = true;
      openSpeak(c, app.by(2)[1]);
    }),
    ('ttsguide', (c) => openTtsGuide(c)),
    ('ttsask', (c) => askTts(c)),
  ]) {
    testWidgets('sheet $name', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1'}));
      await shot(t, 'sheet-$name', size: const Size(412, 1400), after: () => open(navKey.currentContext!));
    });
  }
  testWidgets('sheet settings: the man\'s voice for the simulations', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1'}, lang: 'id'));
    Native.I.ttsTest = 'ready';
    Native.callTest = (m, a) async => m == 'ttsVoices'
        ? '[{"name":"cmn-cn-x-cce-local","locale":"zh-CN","quality":400,"offline":true,"active":true},'
              '{"name":"cmn-cn-x-ccd-local","locale":"zh-CN","quality":400,"offline":true,"active":false},'
              '{"name":"cmn-cn-x-ssa-local","locale":"zh-CN","quality":300,"offline":true,"active":false}]'
        : null;
    await t.runAsync(app.loadTtsVoices);
    t.view.physicalSize = const Size(412, 1400) * 2.625;
    t.view.devicePixelRatio = 2.625;
    app.deviceCores = 8;
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(milliseconds: 600));
    app.openSettings!(navKey.currentContext!);
    await t.pump(const Duration(milliseconds: 800));
    expect(find.text(app.t.ttsManT), findsOneWidget);
    await t.ensureVisible(find.text(app.t.ttsManT));
    await t.pump(const Duration(milliseconds: 300));
    t.widget<SRow>(find.ancestor(of: find.text(app.t.ttsManT), matching: find.byType(SRow)).first).onTap!();
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text(app.t.ttsManSame), findsOneWidget);
    expect(find.text('ccd'), findsWidgets);
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('goldens/sheet-settings-voices.png'));
    Native.callTest = null;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });
  testWidgets('placement intro', (t) async {
    await t.runAsync(() => bootApp({'xc_onb': '1'}));
    await shot(t, 'placement-intro', before: () => app.go('placement'));
  });
  testWidgets('placement question', (t) async {
    await t.runAsync(() => bootApp({'xc_onb': '1'}));
    await shot(
      t,
      'placement-q',
      before: () => app.go('placement'),
      act: () async {
        await t.tap(find.text(app.t.ptBegin));
        await t.pump(const Duration(milliseconds: 300));
        for (var i = 0; i < 4; i++) {
          await t.tap(find.text(app.t.idk));
          await t.pump(const Duration(milliseconds: 300));
        }
      },
    );
  });
  for (final (name, q) in [('pm', 'pm'), ('order', 'wo'), ('listen', 'lm'), ('typed', 'p')]) {
    testWidgets('placement $name', (t) async {
      await t.runAsync(() => bootApp({'xc_onb': '1'}));
      Native.I.ttsTest = 'ready';
      app.ttsTest = true;
      await shot(t, 'placement-$name', before: () {
        app.go('placement');
        ptJump((it) => it.q == q, right: (it) => it.l! <= 4);
      });
    });
  }
  testWidgets('placement highlights the actual third choice', (t) async {
    await t.runAsync(() => bootApp({'xc_onb': '1'}));
    await shot(t, 'placement-third-choice', before: () {
      app.go('placement');
      ptJump((it) => it.q == 'm' && (it.words?.length ?? 0) >= 3);
    }, act: () async {
      final options = find.byType(OptBtn);
      expect(options, findsAtLeastNWidgets(3));
      await t.ensureVisible(options.at(2));
      await t.tap(options.at(2));
      await t.pump();
      expect(t.widgetList<OptBtn>(options).where((option) => option.selected).map((option) => option.n), [3]);
      await t.pump(const Duration(milliseconds: 180));
      expect(t.widgetList<OptBtn>(find.byType(OptBtn)).any((option) => option.selected), isFalse);
    });
  });
  testWidgets('placement result', (t) async {
    await t.runAsync(() => bootApp({'xc_onb': '1'}));
    await shot(t, 'placement-result', size: const Size(412, 1300), before: () {
      app.go('placement');
      final rnd = math.Random(3);
      ptJump(null, right: (it) => rnd.nextDouble() < const [0, .98, .97, .95, .9, .5, .2][it.l!]);
    });
  });
  testWidgets('tribulation intro', (t) async {
    await t.runAsync(() => bootApp(sample(strong: true)));
    expect(app.lm.btOpen(), isTrue);
    await shot(t, 'bt-intro', size: const Size(412, 1100), before: () => app.go('bt'));
  });
  testWidgets('tribulation strike', (t) async {
    await t.runAsync(() => bootApp(sample(strong: true)));
    await shot(
      t,
      'bt-strike',
      before: () => app.go('bt'),
      act: () async {
        await t.tap(find.text(app.t.btBegin));
        await t.pump(const Duration(milliseconds: 100));
      },
    );
  });
  testWidgets('tribulation grammar strike', (t) async {
    await t.runAsync(() => bootApp(sample(strong: true), lang: 'id'));
    await shot(
      t,
      'bt-yu',
      before: () => app.go('bt'),
      act: () async {
        final effectBefore = boltV.value;
        await t.tap(find.text(app.t.btBegin));
        await t.pump(const Duration(milliseconds: 100));
        btJump('yu');
        await t.pump(const Duration(milliseconds: 100));
        expect(boltV.value, same(effectBefore));
      },
    );
  });
  for (final dark in [false, true]) {
    final th = dark ? 'dark' : 'light';
    testWidgets('grammar list, $th', (t) async {
      await t.runAsync(() => bootApp({...sample(), if (!dark) 'hsk16_theme': '"light"'}, lang: 'id'));
      app.gprog.answer('2-001', true);
      app.gprog.answer('2-002', false);
      await shot(t, 'grammar-list-$th', size: const Size(412, 1600), before: () {
        app.gramLevel = 2;
        app.go('grammar');
      });
    });
  }
  // v1.8: the other books (HSK 2.0, BCT, YCT), a book's own point with its levels in each book
  for (final (book, lv) in [('h2', 5), ('bct', 2), ('yct', 3)]) {
    testWidgets('grammar book $book', (t) async {
      await t.runAsync(() => bootApp(sample(), lang: 'id'));
      await shot(t, 'grammar-$book', size: const Size(412, 1300), before: () {
        app.gramBook = book;
        app.gramLvBy[book] = lv;
        app.go('grammar');
      });
    });
  }
  testWidgets('grammar point of two books', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'en'));
    await shot(t, 'grammar-point-books', size: const Size(412, 1300), before: () {
      app.gramPoint = '4-055';
      app.go('grammar');
    });
  });
  for (final (name, id, lang) in [('grammar-point', '1-037', 'id'), ('grammar-point-en', '1-047', 'en'), ('grammar-point-th', '1-015', 'th')]) {
    testWidgets('grammar point $id $lang', (t) async {
      await t.runAsync(() => bootApp(sample(), lang: lang));
      await shot(t, name, size: const Size(412, 1300), before: () {
        app.gramLevel = 1;
        app.gramPoint = id;
        app.go('grammar');
      });
    });
  }
  for (final kind in ['gap', 'order']) {
    testWidgets('grammar practice $kind', (t) async {
      await t.runAsync(() => bootApp(sample(), lang: 'id'));
      final p = app.gram!.level(2).firstWhere((p) => p.practisable && app.gpr.run(p).any((x) => x.kind == kind));
      await shot(
        t,
        'grammar-$kind',
        before: () {
          app.gramLevel = 2;
          app.gramPoint = p.id;
          app.go('grammar');
        },
        act: () async {
          await t.tap(find.text(app.t.gramPractice));
          await t.pump(const Duration(milliseconds: 300));
          // up to the first question of this kind
          for (var i = 0; i < 8 && find.text(kind == 'gap' ? app.t.gramGap : app.t.gramOrder).evaluate().isEmpty; i++) {
            if (find.text(app.t.gramGap).evaluate().isNotEmpty) {
              await t.tap(find.byType(OptBtn).first);
            } else {
              await t.tap(find.byType(OptBtn).first, warnIfMissed: false);
            }
            await t.pump(const Duration(milliseconds: 300));
            await t.tap(find.text(app.t.ptNext));
            await t.pump(const Duration(milliseconds: 300));
          }
          if (kind == 'gap') {
            await t.tap(find.byType(OptBtn).at(1));
            await t.pump(const Duration(milliseconds: 400));
          }
        },
      );
    });
  }
  testWidgets('tribulation failed', (t) async {
    await t.runAsync(() => bootApp(sample(strong: true)));
    await shot(
      t,
      'bt-fail',
      size: const Size(412, 1500),
      before: () => app.go('bt'),
      act: () async {
        await t.tap(find.text(app.t.btBegin));
        await t.pump(const Duration(milliseconds: 100));
        for (var i = 0; i < 40 && find.text(app.t.idk).evaluate().isNotEmpty; i++) {
          await t.tap(find.text(app.t.idk), warnIfMissed: false);
          await t.pump(const Duration(milliseconds: 300));
        }
        await t.pump(const Duration(seconds: 2));
      },
    );
  });
  testWidgets('mock intro', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_ui': '{"level":3,"qt":"mock"}'}));
    await shot(t, 'mock-intro', before: () => app.go('quiz'));
  });
}

/// a learner at 筑基 (HSK 2) with progress on HSK 1–2
Map<String, String> sample({bool strong = false}) {
  final t = clockMin;
  final mem = <String, Object>{};
  final stats = <String, Object>{};
  final words = File('../content/vocab.json').readAsStringSync();
  final re = RegExp(r'"l":\s*([12]),\s*"n":\s*(\d+),.*?"h":\s*"([^"]+)"');
  var i = 0;
  for (final m in re.allMatches(words)) {
    final l = int.parse(m.group(1)!), n = int.parse(m.group(2)!);
    if (l == 2 && n > 120 && !strong) continue;
    final s = l == 1 || strong ? 20.0 + i % 40 : 2.0 + i % 9;
    final at = t - 1440 * (1 + i % 6);
    final sk = [4.0, s, at.toDouble(), 3.0, 2.0];
    mem['$l:${m.group(3)}'] = {'w': [4.0, s, at], 'm': sk, 'f': sk, 's': sk, 'i': at - 1440 * 20, 'k': at};
    stats['$l:${m.group(3)}'] = [5, 1, 0];
    i++;
  }
  final log = [
    for (var d = 0; d < 15; d++)
      for (var k = 0; k < 6; k++) [t - 1440 * d - k, '1:爱', 'm', 3, 40, 0, 0],
  ];
  return {
    'xc_mem': jsJson(mem),
    'mm_stats': jsJson(stats),
    'xc_log': jsJson(log),
    'xc_lvl': jsJson({'r': 2, 'lv': 2, 'src': 'test', 'at': t - 1440 * 30, 'm': 1, 'pt': [t - 1440 * 30], 'hist': [[2, t - 1440 * 30, 'test']]}),
    'xc_goal': jsJson({'t': 'exam', 'lv': 3, 'date': '2027-03-01', 'pace': 'auto'}),
    'hsk16_theme': '"dark"',
    'hsk16_ui': jsJson({'level': 2}),
  };
}

// the gate ceremony (GATE=1 only: its pictures name what lies past the gate, and CI's screenshots are public)
void gateShots() {
  testWidgets('gate ceremony', skip: Platform.environment['GATE'] != '1', (t) async {
    await t.runAsync(() => bootApp(sample(strong: true), lang: 'id'));
    await t.runAsync(() => app.openBand());
    t.view.physicalSize = const Size(412, 892) * 2.625;
    t.view.devicePixelRatio = 2.625;
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(milliseconds: 600));
    gateShow(navKey.currentContext!);
    var at = 0;
    // v14: the rite, about 5.6 s to the card
    for (final ms in [400, 1150, 2000, 2900, 3800, 4500, 6200]) {
      while (at < ms) {
        final step = math.min(50, ms - at);
        await t.pump(Duration(milliseconds: step));
        at += step;
      }
      await expectLater(find.byType(XueCiApp), matchesGoldenFile('gate/gate-$ms.png'));
    }
    // in: the new sky behind Home and the Soul Sea with its shell
    await t.tap(find.widgetWithText(MainBtn, app.t.gateIn).first);
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('gate/after-home.png'));
    app.go('soul');
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('gate/after-soul.png'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });
}
