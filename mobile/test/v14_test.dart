// v14 "Kabut Hidup": the painted themes on the main screens (screenshots for review into test/v14/, written with
// --update-goldens; not committed) and the motion foundation (springs, the sky's state).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/laoshi_i18n.dart';
import 'package:xueci/app/native.dart';
import 'package:xueci/ui/flight.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/kit.dart' show SegPill;
import 'package:xueci/ui/motion.dart';
import 'package:xueci/ui/qi.dart' show qiOn;
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/orb.dart';
import 'package:xueci/ui/sky.dart';
import 'package:xueci/ui/splash.dart' show splashReplay, splashPlaying;
import 'package:xueci/ui/theme.dart';
import 'package:xueci/ui/bct_tower.dart';
import 'package:xueci/ui/niaga.dart';
import 'package:xueci/data/bct_topics.dart';
import 'package:xueci/ui/hskk.dart' show hskkHubMode;
import 'package:xueci/ui/talk.dart' show talkHubMode;
import 'package:xueci/ui/tune.dart' show ScopeChip;
import 'package:xueci/ui/word_city.dart';
import 'package:xueci/app/bct_engine.dart' show BctEngine;

import 'screens_test.dart' show bootApp, loadFonts, sample;

Future<void> v14shot(WidgetTester t, String name, {Size size = const Size(412, 892), void Function()? before}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  app.deviceCores = 8;
  before?.call();
  await t.pumpWidget(const XueCiApp());
  await t.pump(const Duration(milliseconds: 600));
  await t.pump(const Duration(milliseconds: 900));
  await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/$name.png'));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 8));
}

void main() {
  setUpAll(() async {
    noBlur = true;
    qiOn = false;
    await loadFonts();
  });

  group('springs', () {
    test('response and damping make the stiffness of a SwiftUI spring', () {
      final d = Spr.glide.desc;
      expect(d.mass, 1);
      expect(d.stiffness, closeTo(273.4, .5)); // (2π / .38)²
    });

    test('rubber band: never past the dimension, monotonic', () {
      var last = 0.0;
      for (var x = 0.0; x < 2000; x += 50) {
        final r = rubber(x, 50);
        expect(r, greaterThanOrEqualTo(last));
        expect(r, lessThan(50));
        last = r;
      }
      expect(rubber(-30, 50), lessThan(0));
    });

    test('the auto theme follows the time of day', () {
      expect(autoThemeAt(DateTime(2026, 12, 3, 9)), 'light');
      expect(autoThemeAt(DateTime(2026, 12, 3, 16)), 'sore');
      expect(autoThemeAt(DateTime(2026, 12, 3, 21)), 'dark');
      expect(autoThemeAt(DateTime(2026, 12, 3, 3)), 'dark');
      expect(Pal.byKey('giok').sky.key, 'giok');
      expect(Pal.byKey('black').black, isTrue);
    });

    test('the sky asks for a tall painting on Home and a low one elsewhere', () {
      expect(SkyCtl.modeOf('home'), 0);
      expect(SkyCtl.modeOf('quiz'), 1);
      expect(SkyCtl.modeOf('soul'), greaterThan(0));
    });
  });

  group('gestures', () {
    // springs run frame by frame: pump many short frames, not one long one
    Future<void> settle(WidgetTester t, [int ms = 1500]) async {
      for (var i = 0; i < ms ~/ 50; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> boot(WidgetTester t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'}, lang: 'id'));
      t.view.physicalSize = const Size(412, 892) * 2;
      t.view.devicePixelRatio = 2;
      app.deviceCores = 8;
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(milliseconds: 600));
    }

    testWidgets('a slow short swipe springs back, a fling moves to the next tab', (t) async {
      await boot(t);
      expect(app.screen, 'home');
      await t.timedDragFrom(const Offset(300, 700), const Offset(-60, 0), const Duration(milliseconds: 600));
      await settle(t);
      expect(app.screen, 'home');
      await t.flingFrom(const Offset(320, 700), const Offset(-160, 0), 1400);
      await settle(t);
      expect(app.screen, 'hskk');
      await t.flingFrom(const Offset(80, 600), const Offset(200, 0), 1400);
      await settle(t);
      expect(app.screen, 'home');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });

    testWidgets('a page grows out of its tile and goes home by its left edge', (t) async {
      await boot(t);
      await t.tap(find.bySemanticsLabel(RegExp('^Kuis')).first);
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(seconds: 2));
      expect(app.screen, 'quiz');
      // a short slow pull from the edge comes back
      await t.timedDragFrom(const Offset(8, 450), const Offset(60, 0), const Duration(milliseconds: 700));
      await t.pump(const Duration(seconds: 2));
      expect(app.screen, 'quiz');
      // a fling from the edge closes it
      await t.flingFrom(const Offset(8, 450), const Offset(180, 0), 1200);
      await t.pump(const Duration(seconds: 2));
      expect(app.screen, 'home');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });

    testWidgets('a tab two away: only the two screens, it lands', (t) async {
      await boot(t);
      app.go('exam');
      await t.pump(const Duration(milliseconds: 120));
      await t.pump(const Duration(seconds: 2));
      expect(app.screen, 'exam');
      expect(find.byType(XueCiApp), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });

    testWidgets('HSK → BCT: the mist wall covers, the world changes, the city rises', (t) async {
      await boot(t);
      await t.tap(find.bySemanticsLabel('BCT').first);
      var shots = 0;
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 50));
        if (i == 5 || i == 9 || i == 16) {
          await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/world-${shots++}.png'));
        }
      }
      expect(app.bctMode, isTrue);
      expect(app.screen, 'home');
      expect(sky.world.value, greaterThan(.9));
      await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/world-${shots++}.png'));
      app.setStudy('hsk');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });

    testWidgets('the Home orb flies into Laoshi Huhu and lands on its orb', (t) async {
      await boot(t);
      expect(Flight.t.value, isNull);
      await t.tap(find.bySemanticsLabel(RegExp('^${RegExp.escape(LaoshiCopy(app.lang).brand)}, ')).first);
      var shots = 0;
      var mid = false;
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 33));
        final v = Flight.t.value;
        if (v != null && v > .3 && v < .7) mid = true;
        if (i == 4 || i == 9 || i == 14) {
          await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/flight-${shots++}.png'));
        }
      }
      expect(mid, isTrue);
      await settle(t);
      expect(app.screen, 'laoshi');
      expect(Flight.t.value, isNull);
      await t.tap(find.byType(SoulOrbButton));
      await settle(t);
      expect(app.screen, 'soul');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });

    testWidgets('a large title folds away as its page scrolls, the small one comes in', (t) async {
      await boot(t);
      app.go('soul');
      await t.pump(const Duration(milliseconds: 50));
      await settle(t);
      final pos = t.state<ScrollableState>(find.byType(Scrollable).first).position;
      pos.jumpTo(34);
      await t.pump(const Duration(milliseconds: 16));
      await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/fold-1.png'));
      pos.jumpTo(80);
      await t.pump(const Duration(milliseconds: 16));
      await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/fold-2.png'));
      pos.jumpTo(0);
      await settle(t);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });

    testWidgets('Settings plays the opening again, and the Soul Sea tip sticks to its word', (t) async {
      await boot(t);
      // the tip: tap a word on the Soul Sea orb
      app.go('soul');
      await settle(t);
      final orb = find.byWidgetPredicate((w) => w is WordOrb && !w.home);
      final st = t.state<WordOrbState>(orb);
      final box = t.getRect(orb);
      var i = -1;
      for (var k = 0; k < st.lights.length; k++) {
        if (st.pz[k] > .3 && st.lights[k].d != null) {
          i = k;
          break;
        }
      }
      expect(i, greaterThanOrEqualTo(0));
      await t.tapAt(box.topLeft + Offset(st.px[i], st.py[i]));
      await t.pump(const Duration(milliseconds: 100));
      expect(st.tipI, i);
      expect(find.text(app.m1(st.lights[i].d!)), findsWidgets);
      await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/orb-tip.png'));
      // the opening again from Settings
      app.go('home');
      await settle(t);
      splashReplay.value = 'short';
      await t.pump(const Duration(milliseconds: 50));
      expect(splashPlaying.value, isTrue);
      for (var i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(splashPlaying.value, isFalse);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });

    testWidgets('pulling the painting down shows the proverb and springs back', (t) async {
      await boot(t);
      final g = await t.startGesture(const Offset(200, 200));
      for (var i = 0; i < 12; i++) {
        await g.moveBy(const Offset(0, 12));
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(sky.pull.value, greaterThan(40));
      expect(find.text('学而时习之 不亦说乎'), findsOneWidget);
      await g.up();
      await settle(t);
      expect(sky.pull.value, closeTo(0, .5));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  });

  // 商海: the BCT soul's word city, every word a window (seeded: solid, solid but due, growing, met, new)
  void seedCity() {
    final now = app.lm.now();
    final a = app.lm.bct!.wordsOf('a');
    for (var i = 0; i < a.length; i++) {
      final h = a[i].h;
      switch (i % 7) {
        case 0 || 1:
          app.bprog.j[h] = [1, 30.0, now, 5, 5];
        case 2:
          app.bprog.j[h] = [1, 12.0, now - 1440 * 30, 4, 4];
        case 3 || 4:
          app.bprog.j[h] = [5, 4.0, now, 2, 1];
        case 5:
          app.bprog.j[h] = [6, 1.0, now, 1, 0];
      }
    }
  }

  testWidgets('商海: windows, sliding between buildings, the abacus, practice on a building', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"dark"', 'xc_onb': '1'}, lang: 'id'));
    seedCity();
    app.setStudy('bct');
    t.view.physicalSize = const Size(412, 892) * 2;
    t.view.devicePixelRatio = 2;
    app.deviceCores = 8;
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(milliseconds: 600));
    app.go('bctstats');
    app.toastV.value = null;
    await t.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    final city = find.byType(WordCity);
    expect(city, findsOneWidget);
    final lay = CityLayout.of('a');
    final first = lay.b.first;
    String nm(CityB b) => bctTopicName(b.topic, 'id');
    expect(find.text(nm(first)), findsOneWidget);
    // a tap on a window shows its word
    final box = t.getRect(find.byKey(const ValueKey('city-paint')));
    final w0 = lay.win(first, 0);
    final off = first.r.center.dx - box.width / 2;
    await t.tapAt(box.topLeft + Offset(w0.center.dx - off, w0.center.dy));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(BctEngine.meaningOf(first.words[0], 'id')), findsWidgets);
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/city-pick.png'));
    // a fling glides to the next building and stops there; the page does not turn
    await t.flingFrom(box.center, const Offset(-90, 0), 900);
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(app.screen, 'bctstats');
    expect(find.text(nm(first)), findsNothing);
    expect(lay.b.skip(1).any((k) => find.text(nm(k)).evaluate().isNotEmpty), isTrue);
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/city-slide.png'));
    // the other book: a city of 75 buildings
    await t.tap(find.descendant(of: city, matching: find.text(app.t.bsBook('B'))));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    final cb = CityLayout.of('b').b.first;
    expect(find.text(nm(cb)), findsOneWidget);
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/city-b.png'));
    // the abacus: a tap on a rod explains it
    await t.scrollUntilVisible(find.byType(NiagaAbacus), 300, scrollable: find.byType(Scrollable).first);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.bySemanticsLabel(RegExp('^本 ')).first);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text(app.t.abD0), findsOneWidget);
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/niaga.png'));
    // practise a building: back on the BCT home, cards on its words
    final prac = find.text(app.t.cityPractice2(bctTopicSeal(cb.topic), nm(cb)));
    Scrollable.ensureVisible(t.element(prac), alignment: .5);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(prac);
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(app.screen, 'home');
    expect(find.text(app.t.card), findsWidgets);
    app.setStudy('hsk');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });

  testWidgets('the tower becomes the city, a gain rises from it, the band opens the path of trade', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"sore"', 'xc_onb': '1'}, lang: 'id'));
    seedCity();
    app.setStudy('bct');
    t.view.physicalSize = const Size(412, 892) * 2;
    t.view.devicePixelRatio = 2;
    app.deviceCores = 8;
    app.toastV.value = null;
    await t.pumpWidget(const XueCiApp());
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    // the band opens the path of trade
    await t.tap(find.bySemanticsLabel(RegExp('^${app.t.jnT}')).last);
    for (var i = 0; i < 16; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text(app.t.jnHere), findsOneWidget);
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/rankpath.png'));
    Navigator.of(navKey.currentContext!).pop();
    for (var i = 0; i < 16; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    // a practice that made words solid: the chip rises from the tower
    BctGain.mark();
    final b = app.lm.bct!.wordsOf('b');
    for (final w in b.take(9)) {
      app.bprog.j[w.h] = [1, 30.0, app.lm.now(), 5, 5];
    }
    app.bprog.ls.set('xc_bct', app.bprog.j); // as an answer would: the store's version moves on
    app.changed();
    await t.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text(app.t.gainChip('9')), findsOneWidget);
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/gain.png'));
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    // the tower turns into the city
    await t.tap(find.bySemanticsLabel(RegExp('^${app.t.brTitle}')).first);
    var shots = 0;
    var mid = false;
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 33));
      final m = CityHooks.morph.value;
      if (m != null && m > .3 && m < .8) mid = true;
      if (i == 3 || i == 8 || i == 14) {
        await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/morph-${shots++}.png'));
      }
    }
    expect(mid, isTrue);
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(app.screen, 'bctstats');
    expect(CityHooks.morph.value, isNull);
    app.setStudy('hsk');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });

  testWidgets('护法: three drawn tiles, one named button, the seal after paying', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'}, lang: 'id'));
    Native.callTest = (m, a) async => switch (m) {
      'donProducts' => '{"ok":true,"done":0,"items":[{"id":"dukung_teh","price":"Rp15.000"},{"id":"dukung_makan","price":"Rp35.000"},{"id":"dukung_traktir","price":"Rp99.000"}]}',
      'donBuy' => 'ok',
      _ => null,
    };
    addTearDown(() => Native.callTest = null);
    t.view.physicalSize = const Size(412, 892) * 2;
    t.view.devicePixelRatio = 2;
    app.deviceCores = 8;
    app.toastV.value = null;
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(milliseconds: 600));
    app.openDonate!(navKey.currentContext!);
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text(app.t.dnWith('一碗面')), findsOneWidget);
    await t.tap(find.text('一桌宴'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(app.t.dnWith('一桌宴')), findsOneWidget);
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/donate.png'));
    await t.tap(find.text(app.t.dnWith('一桌宴')));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('谢谢'), findsOneWidget);
    expect(app.patron, isTrue);
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/donate-thanks.png'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });

  for (final th in ['light', 'sore', 'dark', 'giok', 'giokm', 'black']) {
    testWidgets('v14 $th city', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$th"', 'xc_onb': '1'}, lang: 'id'));
      seedCity();
      app.setStudy('bct');
      await v14shot(t, 'city-$th', before: () => app.go('bctstats'));
    });
    testWidgets('v14 $th bctexam', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$th"', 'xc_onb': '1'}, lang: 'id'));
      seedCity();
      app.lm.mocks = [
        [1, 101, 48, 100, [], 600],
        [2, 101, 57, 100, [], 600],
      ];
      app.setStudy('bct');
      await v14shot(t, 'bctexam-$th', before: () => app.go('exam'));
    });
    testWidgets('v14 $th bct exam', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$th"', 'xc_onb': '1'}, lang: 'id'));
      seedCity();
      app.setStudy('bct');
      await v14shot(t, 'bctexam0-$th', before: () => app.go('exam'));
    });
    testWidgets('v14 $th tower', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$th"', 'xc_onb': '1'}, lang: 'id'));
      seedCity();
      app.setStudy('bct');
      await v14shot(t, 'tower-$th', before: () => app.go('home'));
    });
  }

  // v14 · hidup: with every unit in the list, the floating title says which unit is under it
  testWidgets('list: the floating title names the unit in view', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1'}, lang: 'id'));
    t.view.physicalSize = const Size(412, 892) * 2;
    t.view.devicePixelRatio = 2;
    app.deviceCores = 8;
    app.unitBy[app.level] = 0;
    app.go('list');
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 900));
    final head = '${app.t.list} · ${app.t.unit} ';
    expect(find.textContaining(head), findsNothing);
    // a thumb scrolls in steps, each one a frame
    for (var i = 0; i < 8; i++) {
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -420));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/list-unit.png'));
    expect(find.textContaining(head), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });

  // v14 · hidup: the BCT world's progress card on the Tests tab: rank pillars, the practice papers, the ledger
  for (final th in ['light', 'dark']) {
    testWidgets('v14 $th bct progress', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$th"', 'xc_onb': '1'}, lang: 'id'));
      seedCity();
      app.lm.mocks = [
        [1, 101, 48, 100, [], 600],
        [2, 101, 57, 100, [], 600],
        [3, 101, 66, 100, [], 600],
      ];
      app.setStudy('bct');
      t.view.physicalSize = const Size(412, 892) * 2;
      t.view.devicePixelRatio = 2;
      app.deviceCores = 8;
      app.go('exam');
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 900));
      final title = find.text(app.t.prgT);
      expect(title, findsOneWidget);
      await t.ensureVisible(title);
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 900));
      for (final (i, tab) in [(0, app.t.prgRank), (1, app.t.prgMock), (2, app.t.prgLedger)]) {
        await t.tap(find.descendant(of: find.byType(SegPill), matching: find.text(tab)).last);
        await t.pump(const Duration(milliseconds: 300));
        await t.pump(const Duration(milliseconds: 1200));
        await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/bctprg$i-$th.png'));
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  }

  for (final th in ['light', 'sore', 'dark', 'giok', 'giokm', 'black']) {
    for (final (name, screen) in [
      ('home', 'home'),
      ('quiz', 'quiz'),
      ('card', 'card'),
      ('grammar', 'grammar'),
      ('list', 'list'),
      ('soul', 'soul'),
      ('hskk', 'hskk'),
      ('exam', 'exam'),
    ]) {
      testWidgets('v14 $th $name', (t) async {
        await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$th"', 'xc_onb': '1'}, lang: 'id'));
        await v14shot(t, '$name-$th', before: () => app.go(screen));
      });
    }
  }
  // v14 · hidup: the end of a quiz round: the ring sweeps, 好 lands, the words that grew fly into the seal
  testWidgets('v14 round end in motion', (t) async {
    await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'}, lang: 'id'));
    t.view.physicalSize = const Size(412, 892) * 2;
    t.view.devicePixelRatio = 2;
    app.deviceCores = 8;
    app.toastV.value = null;
    app.go('quiz');
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(milliseconds: 600));
    final r = app.runner.run!;
    while (r.cur != null) {
      final c = r.cur!;
      app.runner.qPrepare(c);
      if (c.typed) {
        app.runner.qTyped(c, 'x');
      } else {
        app.runner.qAnswer(c, c.ans);
      }
      app.runner.next();
    }
    app.toastV.value = null;
    app.changed();
    for (var i = 0; i < 24; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/round-1.png'));
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/round-2.png'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });

  // v14 · hidup: the Atur sheet of the quiz (and with large text)
  for (final fs in [1.0, 1.5]) {
    testWidgets('v14 tune sheet $fs', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'}, lang: 'id'));
      t.view.physicalSize = const Size(412, 892) * 2;
      t.view.devicePixelRatio = 2;
      t.platformDispatcher.textScaleFactorTestValue = fs;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      app.deviceCores = 8;
      app.toastV.value = null;
      app.go('quiz');
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.byType(ScopeChip));
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.text(app.t.tuneGo), findsOneWidget);
      await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/tune-${fs == 1 ? 'n' : 'big'}.png'));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  }

  // v14 · hidup: the HSKK hub's three modes and the BCT talk hub's shadowing, in light and dark
  for (final th in ['light', 'dark']) {
    for (final mode in [1, 2]) {
      testWidgets('v14 $th hub $mode', (t) async {
        await t.runAsync(() async {
          await bootApp({...sample(), 'hsk16_theme': '"$th"', 'xc_onb': '1'}, lang: 'id');
          await app.ensureDailyTalk();
        });
        hskkHubMode = mode;
        addTearDown(() => hskkHubMode = 0);
        await v14shot(t, 'hub$mode-$th', before: () => app.go('hskk'));
      });
    }
    // v14 · mulus: HSKK like the real paper, Dasar (heard parts show no text) and Menengah
    for (final lv in [1, 2]) {
      testWidgets('v14 $th hub hskk $lv', (t) async {
        await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$th"', 'xc_onb': '1'}, lang: 'id'));
        hskkHubMode = 0;
        app.hkLv = lv;
        await v14shot(t, 'hubhskk$lv-$th', before: () => app.go('hskk'));
      });
    }
    testWidgets('v14 $th talk hub shadow', (t) async {
      await t.runAsync(() async {
        await bootApp({...sample(), 'hsk16_theme': '"$th"', 'xc_onb': '1'}, lang: 'id');
        await app.ensureBct();
      });
      talkHubMode = 1;
      addTearDown(() => talkHubMode = 0);
      await v14shot(
        t,
        'talkhub-$th',
        before: () {
          app.setStudy('bct');
          app.go('talk');
        },
      );
    });
  }
  // the quiz after an answer: the wrong pick stamped 错, the right one shown, the feedback card
  for (final th in ['light', 'dark']) {
    for (final right in [false, true]) {
      testWidgets('v14 $th quiz answered ${right ? 'right' : 'wrong'}', (t) async {
        await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$th"', 'xc_onb': '1'}, lang: 'id'));
        t.view.physicalSize = const Size(412, 892) * 2;
        t.view.devicePixelRatio = 2;
        app.deviceCores = 8;
        app.go('quiz');
        await t.pumpWidget(const XueCiApp());
        await t.pump(const Duration(milliseconds: 600));
        await t.pump(const Duration(milliseconds: 900));
        final it = app.runner.run!.cur!;
        final n = it.words?.length ?? it.tones!.length;
        app.runner.qAnswer(it, right ? it.ans : (it.ans + 1) % n);
        app.changed();
        for (var i = 0; i < 14; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
        await expectLater(find.byType(XueCiApp), matchesGoldenFile('v14/quiz-${right ? 'right' : 'wrong'}-$th.png'));
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 8));
      });
    }
  }
  for (final th in ['light', 'dark']) {
    for (final (name, size) in [('tall', Size(800, 1280)), ('wide', Size(1280, 800))]) {
      testWidgets('v14 tablet $name $th', (t) async {
        await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$th"', 'xc_onb': '1'}, lang: 'id'));
        await v14shot(t, 'tablet-$name-$th', size: size);
      });
    }
  }
}
