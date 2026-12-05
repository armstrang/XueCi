// The HSK simulation as the real paper (Josh, Dec 2026: "like the real HSK 3.0", his screen recording of one):
// the bank's checks, a paper's structure and scoring, and screenshots of every part into test/goldens/paper-*.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/paper.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/qi.dart' show qiOn;
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/splash.dart' show splashOn;

import 'screens_test.dart' show bootApp, loadFonts, sample;

MockBank bankFromDisk() => MockBank.parse(File('assets/data/mock.json').readAsStringSync());

void main() {
  setUpAll(() async {
    noBlur = true;
    qiOn = false;
    splashOn = false;
    await loadFonts();
  });

  test('the bank: every page whole, answers among the options, pictures there', () {
    final b = bankFromDisk();
    for (final l in paperPlan.keys) {
      expect(b.has(l), isTrue, reason: 'HSK $l has a plan but no bank');
      for (final u in b.by[l]!) {
        switch (u.k) {
          case 'pic' || 'pair' || 'gap':
            expect(u.qs.length, 5, reason: u.id);
            final letters = (u.k == 'pic' ? u.img : u.opt).map((o) => o.a).toSet();
            final ans = u.qs.map((q) => q.ans).toList();
            expect(ans.toSet().length, ans.length, reason: '${u.id}: an option answers two items');
            expect(letters.containsAll(ans), isTrue, reason: u.id);
          case 'dq':
            expect(u.opt.map((o) => o.a), contains(u.ans), reason: u.id);
            expect(u.opt.length, l <= 3 ? 3 : 4, reason: u.id);
          case 'mq' || 'rq':
            for (final q in u.qs) {
              expect(q.opt.map((o) => o.a), contains(q.ans), reason: u.id);
              expect(q.opt.length, l <= 3 ? 3 : 4, reason: u.id);
            }
          case 'py':
            for (final q in u.qs) {
              expect(q.hz, isNotEmpty, reason: u.id);
              expect(q.z, contains('{}'), reason: u.id);
            }
          case 'mk':
            expect(u.ex, isNotEmpty, reason: u.id);
            for (final x in u.ex) {
              expect(x, contains(u.word), reason: '${u.id}: an example without the word');
            }
        }
        for (final o in u.img) {
          expect(File('assets/scenes/${o.z}.png').existsSync(), isTrue, reason: '${u.id}: ${o.z}');
        }
      }
    }
  });

  testWidgets('a paper: the real parts, counts and minutes; all right = full marks', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'id'));
    final b = bankFromDisk();
    for (var k = 0; k < 20; k++) {
      final r = buildPaper(b, 3);
      expect([for (final s in r.secs) s.k], ['listen', 'read', 'write']);
      expect([for (final s in r.secs) s.n], [30, 30, 10]);
      expect([for (final s in r.secs) s.sec ~/ 60], [23, 30, 20]);
      final parts = <String, int>{};
      for (final s in r.secs) {
        for (final p in s.pages) {
          parts[p.part.k] = (parts[p.part.k] ?? 0) + p.n;
        }
      }
      expect(parts, {'pic': 10, 'dq': 10, 'mq': 10, 'pair': 10, 'gap': 10, 'rq': 10, 'py': 5, 'mk': 5});
      // numbering runs 1–70 without a gap
      var no = 1;
      for (final s in r.secs) {
        for (final p in s.pages) {
          expect(p.first, no);
          no += p.n;
        }
      }
      for (final s in r.secs) {
        for (final p in s.pages) {
          for (final i in p.qi) {
            r.ans[p.key(i)] = p.u.k == 'mk' ? p.u.ex.first : paperAnswer(p, i);
          }
        }
      }
      final sc = paperScore(r);
      expect(sc.total, 300);
      expect(sc.pass, isTrue);
      final short = buildPaper(b, 3, short: true);
      expect(short.total, lessThan(40));
      expect(short.total, greaterThan(20));
    }
    // a sentence without the word, or too short, is not counted
    final r = buildPaper(b, 3);
    final mk = r.secs.last.pages.last;
    r.ans[mk.key(0)] = '我很好。';
    expect(paperRight(r, mk, 0), isFalse);
  });

  for (final theme in ['light', 'dark']) {
    testWidgets('screens $theme', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$theme"', 'xc_onb': '1'}, lang: 'id'));
      app.lm.ttsReady = () => true;
      app.note['back'] = app.lm.today();
      MockBank.testBank = bankFromDisk();
      t.view.physicalSize = const Size(412, 892) * 2.625;
      t.view.devicePixelRatio = 2.625;
      app.deviceCores = 8;
      app.startPaper(3);
      await t.pumpWidget(const XueCiApp());
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      Future<void> snap(String n) async {
        // pictures decode outside the fake clock
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 120)));
        for (var i = 0; i < 4; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
        await expectLater(find.byType(XueCiApp), matchesGoldenFile('goldens/paper-$n-$theme.png'));
      }

      Future<void> tapText(String s) async {
        await t.tap(find.text(s).last, warnIfMissed: false);
        for (var i = 0; i < 4; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
      }

      await snap('intro');
      await tapText(app.t.mkStart);
      await snap('sec1');
      await tapText(app.t.mkPartGo);
      await snap('pic');
      // page 1–5: answer two by tapping pictures
      await t.tap(find.text('A').last, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text('C').last, warnIfMissed: false);
      await snap('pic-answered');
      final names = <String>[];
      // walk the paper: next, next … (a section's end asks once more)
      for (var k = 0; k < 80 && app.screen == 'paper'; k++) {
        final end = find.text(app.t.ppEndAll);
        final endSec = find.text(app.t.ppEndSec);
        final next = find.text(app.t.ppNext);
        final go = find.text(app.t.mkPartGo);
        if (go.evaluate().isNotEmpty) {
          await tapText(app.t.mkPartGo);
          continue;
        }
        if (find.text(app.t.mkRevT).evaluate().isNotEmpty) break;
        // one shot of each kind of page
        final kind = _kindOnScreen();
        if (kind != null && !names.contains(kind)) {
          names.add(kind);
          await snap(kind);
        }
        final f = next.evaluate().isNotEmpty ? next : (endSec.evaluate().isNotEmpty ? endSec : end);
        if (f.evaluate().isEmpty) break;
        await t.tap(f.last, warnIfMissed: false);
        for (var i = 0; i < 3; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
      }
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await snap('result');
      expect(find.text(app.t.mkRevT), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  }
}

/// which part is on screen, from its printed instruction
String? _kindOnScreen() {
  for (final e in paperPlan[3]!) {
    if (find.text(e.zh).evaluate().isNotEmpty) return e.k;
  }
  return null;
}
