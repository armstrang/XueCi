// The HSK simulation as the real paper (Josh, Dec 2026: "like the real HSK 3.0", his screen recording of one):
// the bank's checks, a paper's structure and scoring, and screenshots of every part into test/goldens/paper-*.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/native.dart';
import 'package:xueci/app/paper.dart';
import 'package:xueci/engine/learn.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/paper.dart' show PaperScreen, paperNow, paperSeed;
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
    paperSeed = 7;
    // the section clocks stand still, so a screenshot never depends on the machine's speed
    paperNow = () => 0;
    await loadFonts();
  });

  test('replays: the full paper keeps the official rule, the short one is more forgiving', () {
    // HSK papers: 每题听两次 at HSK 1–3, 每题听一次 at HSK 4–6; BCT（A） twice, BCT（B） once
    expect([for (final l in [1, 2, 3, 4, 5, 6, 101, 102]) paperPlays(l)], [2, 2, 2, 1, 1, 1, 2, 1]);
    expect([for (final l in [1, 2, 3, 4, 5, 6, 101, 102]) paperPlays(l, short: true)], [
      paperPlaysFree, paperPlaysFree, paperPlaysFree, 3, 2, 1, 2, 1, //
    ]);
  });

  testWidgets('the man\'s voice: as good as the main one, or the learner\'s pick, never a worse one', (t) async {
    await t.runAsync(() => bootApp({'hsk16_theme': '"light"', 'xc_onb': '1'}));
    TtsVoiceInfo v(String n, int q, {bool on = false, bool off = true}) =>
        TtsVoiceInfo(name: n, locale: 'zh-CN', quality: q, offline: off, active: on);
    app.ttsVoices = [v('cmn-cn-x-cce-local', 400, on: true), v('cmn-cn-x-ccd-local', 300), v('cmn-cn-x-ccc-network', 400, off: false)];
    app.ttsVoiceM = 'auto';
    expect(app.otherVoice, isNull, reason: 'a worse offline voice and an online one are not used');
    app.ttsVoices = [...app.ttsVoices, v('cmn-cn-x-ssa-local', 400)];
    expect(app.otherVoice, 'cmn-cn-x-ssa-local');
    app.ttsVoiceM = 'same';
    expect(app.otherVoice, isNull);
    app.ttsVoiceM = 'cmn-cn-x-ccd-local';
    expect(app.otherVoice, 'cmn-cn-x-ccd-local', reason: 'the learner may pick any offline voice');
    app.ttsVoiceM = 'cmn-cn-x-ccc-network';
    expect(app.otherVoice, isNull, reason: 'never an online voice');
    app.ttsVoiceM = 'auto';
    app.ttsVoices = const [];
  });

  testWidgets('a recording: a late event of another one does not end it', (t) async {
    await t.runAsync(() => bootApp({'hsk16_theme': '"light"', 'xc_onb': '1'}));
    Native.I.ttsTest = 'ready';
    app.ttsTest = true;
    // off the phone a recording ends at once
    await t.runAsync(() => app.sayScript([const TtsLine('你好。', gapMs: 600)], id: 'a'));
    expect(app.activeTts.value, isNull);
    // the highlight ends only with an event of its own utterance (a late "done" of an earlier one cut lines off)
    app.activeTts.value = 'b';
    Native.I.ttsEv!({'t': 'done', 'sid': 'old'});
    Native.I.ttsEv!({'t': 'stop', 'sid': 'old'});
    expect(app.activeTts.value, 'b');
    Native.I.ttsEv!({'t': 'done', 'sid': 'b'});
    expect(app.activeTts.value, isNull);
    app.ttsTest = false;
    Native.I.ttsTest = 'missing';
  });

  test('the bank: every page whole, answers among the options, pictures there', () {
    final b = bankFromDisk();
    for (final l in paperPlan.keys) {
      expect(b.has(l), isTrue, reason: 'HSK $l has a plan but no bank');
      // three options up to HSK 3 and in BCT（A）, four from HSK 4 and in BCT（B）
      final three = l <= 3 || l == 101;
      for (final u in b.by[l]!) {
        switch (u.k) {
          case 'pic' || 'picr' || 'pair' || 'gap' || 'gapw' || 'ins' || 'po' || 'form':
            expect(u.qs.length, 5, reason: u.id);
            final letters = (u.img.isNotEmpty ? u.img : u.opt).map((o) => o.a).toSet();
            final ans = u.qs.map((q) => q.ans).toList();
            expect(ans.toSet().length, ans.length, reason: '${u.id}: an option answers two items');
            expect(letters.containsAll(ans), isTrue, reason: u.id);
          case 'pq' || 'pq2':
            expect(u.img.length, 3, reason: u.id);
            expect(u.img.map((o) => o.a), contains(u.ans), reason: u.id);
            expect(u.say, isNotEmpty, reason: u.id);
          case 'dq' || 'dq2' || 'dq4':
            expect(u.opt.map((o) => o.a), contains(u.ans), reason: u.id);
            expect(u.opt.length, three ? 3 : 4, reason: u.id);
            if (u.k == 'dq2') expect(u.say.where((x) => x.w != '问').length, 2, reason: '${u.id}: two lines');
            if (u.k == 'dq4') expect(u.say.where((x) => x.w != '问').length, 4, reason: '${u.id}: four lines');
          case 'mq' || 'ml' || 'rq':
            for (final q in u.qs) {
              expect(q.opt.map((o) => o.a), contains(q.ans), reason: u.id);
              expect(q.opt.length, three ? 3 : 4, reason: u.id);
            }
          case 'tf':
            for (final q in u.qs) {
              expect(['√', '×'], contains(q.ans), reason: u.id);
              expect(File('assets/scenes/${q.img}.webp').existsSync(), isTrue, reason: '${u.id}: ${q.img}');
            }
          case 'mt':
            // four texts; a text may answer twice, each answers at least once
            expect(u.opt.length, 4, reason: u.id);
            expect(u.qs.map((q) => q.ans).toSet(), u.opt.map((o) => o.a).toSet(), reason: u.id);
          case 'cz':
            for (final q in u.qs) {
              expect(q.opt.map((o) => o.a), contains(q.ans), reason: u.id);
              expect(q.opt.length, greaterThanOrEqualTo(3), reason: u.id);
              expect(u.text, contains(q.ask), reason: '${u.id}: a gap not in the text');
            }
          case 'ord':
            for (final q in u.qs) {
              expect(q.z.split('·').length, greaterThanOrEqualTo(3), reason: u.id);
              expect(q.ans, isNotEmpty, reason: u.id);
            }
          case 'es' || 'el':
            expect(u.words.isNotEmpty || u.need.isNotEmpty, isTrue, reason: u.id);
            expect(u.min, greaterThan(0), reason: u.id);
            for (final w in u.words) {
              expect(u.ex.first, contains(w), reason: '${u.id}: the model essay does not use $w');
            }
            for (final g in u.need) {
              expect(g.split('|').any(u.ex.first.contains), isTrue, reason: '${u.id}: the model misses $g');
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
          expect(File('assets/scenes/${o.z}.webp').existsSync(), isTrue, reason: '${u.id}: ${o.z}');
        }
        if (l <= 2) {
          for (final x in u.say) {
            expect(x.p, isNotEmpty, reason: '${u.id}: a line without pinyin');
          }
          for (final q in u.qs) {
            if (q.z.isNotEmpty && u.k != 'py') expect(q.zp, isNotEmpty, reason: '${u.id}: an item without pinyin');
            for (final o in q.opt) {
              expect(o.p, isNotEmpty, reason: '${u.id}: an option without pinyin');
            }
          }
          if (u.text.isNotEmpty) expect(u.tp, isNotEmpty, reason: u.id);
        }
      }
    }
  });

  testWidgets('a paper: the real parts, counts and minutes; all right = full marks', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'id'));
    final b = bankFromDisk();
    for (final L in paperPlan.keys) {
      final plan = paperPlan[L]!;
      final secs = [for (final k in LM.mockSections) if (plan.any((p) => p.sec == k)) k];
      final want = {for (final p in plan) p.k: p.n};
      for (var k = 0; k < 20; k++) {
        final r = buildPaper(b, L);
        expect([for (final s in r.secs) s.k], secs, reason: 'HSK $L');
        expect([for (final s in r.secs) s.n], [for (final k in secs) plan.where((p) => p.sec == k).fold(0, (a, p) => a + p.n)]);
        expect([for (final s in r.secs) s.sec ~/ 60], [for (final k in secs) paperMinutes(L)[LM.mockSections.indexOf(k)]]);
        final parts = <String, int>{};
        for (final s in r.secs) {
          for (final p in s.pages) {
            parts[p.part.k] = (parts[p.part.k] ?? 0) + p.n;
          }
        }
        expect(parts, want, reason: 'HSK $L');
        // numbering runs from 1 without a gap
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
              r.ans[p.key(i)] = paperAnswer(p, i);
            }
          }
        }
        final sc = paperScore(r);
        expect(sc.total, secs.length * 100, reason: 'HSK $L');
        expect(sc.pass, isTrue);
        final short = buildPaper(b, L, short: true);
        expect(short.total, lessThan(r.total * 0.5), reason: 'HSK $L short');
        expect(short.total, greaterThan(r.total * 0.25), reason: 'HSK $L short');
      }
    }
    // a sentence without the word, or too short, is not counted
    final r = buildPaper(b, 3);
    final mk = r.secs.last.pages.last;
    r.ans[mk.key(0)] = '我很好。';
    expect(paperRight(r, mk, 0), isFalse);
  });

  for (final (L, theme) in [(3, 'light'), (3, 'dark'), (1, 'light'), (2, 'light'), (4, 'light'), (5, 'light'), (6, 'light'), (101, 'light'), (102, 'light'), (102, 'dark')]) {
    testWidgets('screens HSK $L $theme', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$theme"', 'xc_onb': '1'}, lang: 'id'));
      app.lm.ttsReady = () => true;
      app.note['back'] = app.lm.today();
      MockBank.testBank = bankFromDisk();
      t.view.physicalSize = const Size(412, 892) * 2.625;
      t.view.devicePixelRatio = 2.625;
      app.deviceCores = 8;
      app.startPaper(L);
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
        await expectLater(find.byType(XueCiApp), matchesGoldenFile('goldens/paper${L == 3 ? '' : L}-$n-$theme.png'));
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
      await snap('first');
      // the first page: answer by tapping pictures
      // (BCT（A） opens on true/false items: √ and ×)
      for (final x in L == 101 ? const ['√', '×'] : const ['A', 'C']) {
        await t.tap(find.text(x).last, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 300));
      }
      await snap('first-answered');
      if (L == 3) {
        // a picture answers one number only: given to the next number, it leaves the first (A, C, then A again)
        await t.tap(find.text('A').last, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 300));
        final r = (t.state(find.byType(PaperScreen)) as dynamic).run as PaperRun;
        final pg = r.page;
        final got = [for (var i = 0; i < pg.n; i++) r.ans[pg.key(pg.qi[i])]];
        expect(got.where((a) => a == 'A').length, 1, reason: '$got');
        expect(got[0], isNull, reason: '$got');
        expect(got[1], 'C', reason: '$got');
      }
      final names = <String>[];
      // walk the paper: next, next … (a section's end asks once more)
      for (var k = 0; k < 90 && app.screen == 'paper'; k++) {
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
        final kind = _kindOnScreen(L);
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
String? _kindOnScreen(int L) {
  for (final e in paperPlan[L]!) {
    if (find.text(e.zh).evaluate().isNotEmpty) return '${e.sec}${e.no}-${e.k}';
  }
  return null;
}
