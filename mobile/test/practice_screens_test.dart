// Tone Pairs and Dictation inside Sharp Ear in screenshots (test/goldens/pr-*.png, not committed: look at them), light,
// dark and a small phone, and their text readable in every theme (the contrast check of contrast_test.dart).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/dikte.dart';
import 'package:xueci/app/native.dart';
import 'package:xueci/engine/js.dart';
import 'package:xueci/ui/dikte_view.dart' show dikteSeed;
import 'package:xueci/ui/ear_screen.dart' show earMode;
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/qi.dart';
import 'package:xueci/ui/shell.dart' show XueCiApp;
import 'package:xueci/ui/tone_pairs_view.dart' show pairLabel;

import 'contrast_test.dart' show Finding, check;
import 'screens_test.dart' show bootApp, loadFonts, sample, shot;

const phone = Size(412, 892), small = Size(360, 740);

Map<String, String> saved(String theme) => {
  ...sample(),
  'hsk16_theme': '"$theme"',
  'xc_onb': '1',
  'xc_note': jsJson({
    'tp': {
      '11': [6, 6],
      '12': [5, 6],
      '23': [1, 5],
      '32': [2, 6],
      '44': [4, 4],
    },
  }),
};

Future<void> boot(WidgetTester t, String theme, int mode) async {
  await t.runAsync(() async {
    await bootApp(saved(theme), lang: 'id');
    await Dikte.load(app.bundle);
    await app.ensureDailyTalk();
  });
  app.ttsTest = true; // the phone has a Mandarin voice
  Native.I.ttsTest = 'ready';
  earMode = mode;
}

Future<void> settle(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  for (var k = 0; k < 16; k++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

/// presses the button that holds [f] (its own onTap: the stage of a test window can leave a moved page's hit area
/// behind, so a pointer tap may miss after the page changed under it)
Future<void> press(WidgetTester t, Finder f) async {
  final p = find.ancestor(of: f, matching: find.byType(Press)).first;
  t.widget<Press>(p).onTap!();
  await t.pump();
}

/// Tone Pairs: start a round, pick the first option offered
Future<void> tpPick(WidgetTester t) async {
  await settle(t);
  await t.tap(find.text(app.t.earGo));
  await settle(t);
  await press(t, find.textContaining(' + ').first);
  await settle(t);
}

/// Dictation: start a round; in pinyin mode type the line with the second syllable's tone left out and the last
/// syllable missing; in order mode place two pieces
Future<void> dkAnswer(WidgetTester t, {required bool order, bool checkIt = true}) async {
  await settle(t);
  // the mode picked last is kept while the app runs: pick the one wanted
  await t.tap(find.text(order ? app.t.dkModeHz : app.t.dkModePy));
  await settle(t);
  await t.tap(find.text(app.t.dkGo(dkRoundN)));
  await settle(t);
  final up = app.lm.realm() >= 1 ? app.lm.baseLevel() : app.level;
  final line = Dikte(app).round(up.clamp(1, 6), order ? DkMode.order : DkMode.pinyin).first;
  if (!order) {
    final s = [...line.syl];
    s[1] = s[1].replaceAll(RegExp('[āáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜ]'), 'a');
    await t.enterText(find.byType(TextField), s.sublist(0, s.length - 1).join(' '));
    await settle(t);
    if (checkIt) await press(t, find.text(app.t.dkCheck));
  } else {
    final p = line.pieces(app.lm)!;
    await press(t, find.text(p[0]).last);
    await settle(t);
    await press(t, find.text(p[1]).last);
    if (checkIt) {
      for (final x in p.skip(2)) {
        await settle(t);
        await press(t, find.text(x).last);
      }
      await settle(t);
      await press(t, find.text(app.t.dkCheck));
    }
  }
  await settle(t);
  FocusManager.instance.primaryFocus?.unfocus();
  await settle(t);
}

void main() {
  setUpAll(() async {
    noBlur = true;
    // the dictation pieces always stand in the same order, so a screenshot is the same on every run
    dikteSeed = 3;
    await loadFonts();
  });
  tearDownAll(() => Native.I.ttsTest = 'missing');

  group('screenshots', () {
    for (final th in ['light', 'dark']) {
      testWidgets('tone pairs intro, $th', (t) async {
        await boot(t, th, 1);
        await shot(t, 'pr-tp-intro-$th', size: const Size(412, 1100), before: () => app.go('ear'), act: () => settle(t));
      });
      testWidgets('tone pairs answered, $th', (t) async {
        await boot(t, th, 1);
        app.canListen = th == 'light'; // the say-it step shows only where the phone can listen
        await shot(t, 'pr-tp-q-$th', size: const Size(412, 1500), before: () => app.go('ear'), act: () => tpPick(t));
      });
      testWidgets('dictation intro, $th', (t) async {
        await boot(t, th, 2);
        await shot(t, 'pr-dk-intro-$th', before: () => app.go('ear'), act: () => settle(t));
      });
      testWidgets('dictation pinyin checked, $th', (t) async {
        await boot(t, th, 2);
        await shot(t, 'pr-dk-py-$th', size: const Size(412, 1200), before: () => app.go('ear'), act: () => dkAnswer(t, order: false));
      });
      testWidgets('dictation order checked, $th', (t) async {
        await boot(t, th, 2);
        await shot(t, 'pr-dk-hz-$th', size: const Size(412, 1200), before: () => app.go('ear'), act: () => dkAnswer(t, order: true));
      });
    }
    testWidgets('tone pairs question, small phone', (t) async {
      await boot(t, 'light', 1);
      await shot(t, 'pr-tp-q-small', size: small, before: () => app.go('ear'), act: () async {
        await settle(t);
        await t.tap(find.text(app.t.earGo));
        await settle(t);
      });
    });
    testWidgets('dictation order, placing, small phone', (t) async {
      await boot(t, 'dark', 2);
      await shot(t, 'pr-dk-hz-small', size: small, before: () => app.go('ear'), act: () => dkAnswer(t, order: true, checkIt: false));
    });
    testWidgets('dictation pinyin typing, small phone', (t) async {
      await boot(t, 'light', 2);
      await shot(t, 'pr-dk-py-small', size: small, before: () => app.go('ear'), act: () => dkAnswer(t, order: false, checkIt: false));
    });
  });

  test('pair labels read as tones', () async {
    app = await (() async {
      await bootApp(saved('light'), lang: 'id');
      return app;
    })();
    expect(pairLabel('24'), '2 + 4');
    expect(pairLabel('35'), '3 + ${app.t.tpNeu}');
  });

  // every text readable in every theme: the intro and an answered question of each practice
  final all = <Finding>[];
  for (final theme in ['light', 'sore', 'dark', 'giok', 'giokm', 'black']) {
    for (final (name, mode, act) in <(String, int, Future<void> Function(WidgetTester))>[
      ('tp-intro', 1, settle),
      ('tp-q', 1, tpPick),
      ('dk-py', 2, (t) => dkAnswer(t, order: false)),
      ('dk-hz', 2, (t) => dkAnswer(t, order: true)),
    ]) {
      testWidgets('contrast $theme $name', (t) async {
        await boot(t, theme, mode);
        qiOn = false;
        t.view.physicalSize = const Size(412, 1400);
        t.view.devicePixelRatio = 1;
        app.go('ear');
        final key = GlobalKey();
        await t.pumpWidget(RepaintBoundary(key: key, child: const XueCiApp()));
        await t.pump(const Duration(milliseconds: 700));
        await act(t);
        await t.pump(const Duration(milliseconds: 700));
        final f = await check(t, key, '$theme/$name');
        all.addAll(f);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 8));
        expect(f, isEmpty, reason: f.join('\n'));
      });
    }
  }
}
