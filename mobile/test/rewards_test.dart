// Rewards, the charm, Sharp Ear, weak simulation kinds and the look back (Dec 2026): the rules, the data they keep and
// the backup code that carries them.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/backup.dart';
import 'package:xueci/app/native.dart';
import 'package:xueci/app/weak.dart';
import 'package:xueci/data/reward_data.dart';
import 'package:xueci/data/store.dart';
import 'package:xueci/engine/fsrs.dart' as fsrs;
import 'package:xueci/engine/js.dart';
import 'package:xueci/engine/learn.dart' show Ans;

// a Monday morning (7 Dec 2026), local time
final base = jsRound((DateTime.utc(2026, 12, 7, 2).millisecondsSinceEpoch - fsrs.epochMs) / 6e4);
var now = base;

Future<App> boot([Map<String, String>? saved]) async {
  Native.off = true;
  now = base;
  return App.boot(backend: MemoryBackend(Map.of(saved ?? {})), random: LcgRandom(3), clock: () => now, tzOffset: -420, sysLang: 'en');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every reward has its picture, its line and four languages', () {
    for (final d in [...rwDefs, ...rwPatron]) {
      expect(rwQuotes[d.quote], isNotNull, reason: d.id);
      expect(File('assets/badges/${d.id}.webp').existsSync(), isTrue, reason: d.id);
      for (final s in [d.name.$1, d.name.$2, d.name.$3, d.name.$4, d.cond.$1, d.cond.$2, d.cond.$3, d.cond.$4]) {
        expect(s.trim(), isNotEmpty, reason: d.id);
      }
    }
    expect(rwDefs.map((d) => d.id).toSet().length, rwDefs.length);
    expect(rwDefs.where((d) => d.kind == RwKind.relic).map((d) => d.need), [7, 30, 100, 180, 365]);
  });

  test('the first day of practice gives 启程, once, and it waits for its sheet', () async {
    app = await boot();
    expect(app.rw.check(), isEmpty);
    final d = app.by(1).first;
    app.lm.answer(d, Ans('m', true, ms: 3000));
    final f = app.rw.check();
    expect(f, contains('start'));
    expect(app.rw.pending, contains('start'));
    expect(app.rw.check(), isEmpty);
    app.rw.seen();
    expect(app.rw.pending, isEmpty);
    expect(app.rw.has('start'), isTrue);
  });

  test('a donation gives the 护法 badge and the four titles at once; they are not counted with the rest', () async {
    app = await boot();
    app.rw.check();
    expect(app.rw.has(rwPatronBadge), isFalse);
    app.donAdd(1);
    final f = app.rw.check();
    expect(f.toSet(), containsAll(rwPatron.map((d) => d.id)));
    expect(app.rw.count, 0);
    app.rw.wear('pZongmen');
    expect(app.rw.title, 'pZongmen');
    app.rw.wear(rwPatronBadge);
    expect(app.rw.title, isNull, reason: 'the badge is not a title');
    expect(app.rw.check(), isEmpty);
  });

  test('a BCT exam date: checked, kept in the backup code, and a pass gives 金榜', () async {
    app = await boot();
    app.setBctExam({'lv': 103, 'date': '2027-03-20'});
    expect(app.bctExam, isNull, reason: 'only (A) 101 and (B) 102');
    app.setBctExam({'lv': 102, 'date': '2027-03-20'});
    final code = makeCode(app);
    final other = await boot();
    app = other;
    expect(app.bctExam, isNull);
    final b = await readCode(other, code);
    expect(await applyCode(other, b!), isTrue);
    expect(app.bctExam?['lv'], 102);
    expect(app.examPassed, isFalse);
    app.setBctExam({...app.bctExam!, 'res': 1});
    expect(app.examPassed, isTrue);
    expect(app.rw.check(), contains('exam'));
  });

  test('30 days of streak give a charm; a missed day that would break the run takes it', () async {
    app = await boot();
    final lm = app.lm;
    final today = lm.today();
    // 30 days of practice up to yesterday: the run is alive, the charm is given
    lm.days0 = [for (var d = today - 30; d <= today - 1; d++) d];
    expect(lm.streak().days, 30);
    expect(app.rw.charmTick(), isNull);
    expect(app.rw.charm.h, 1);
    // two days pass with no practice: the free day covers one, the charm the other
    now += 2 * 1440;
    final kept = app.rw.charmTick();
    expect(kept, isNotNull);
    expect(app.rw.charm.h, 0);
    expect(lm.streak().days, greaterThanOrEqualTo(30));
    // a third day missed is not saved (no charm left)
    now += 1440;
    expect(app.rw.charmTick(), isNull);
  });

  test('a kind is weak only when under 60 % in 2 of its last 3 simulations, with 8 questions or more', () {
    List<dynamic> m(int l, Map<String, List<int>> k) => [base, l, 120, 200, [60, 60, null], 600, 0, k];
    expect(weakOf([m(2, {'dq': [2, 5]})]), isNull);
    final w = weakOf([
      m(2, {'dq': [2, 5], 'gap': [4, 5]}),
      m(2, {'dq': [3, 6], 'gap': [5, 5]}),
    ]);
    expect(w, isNotNull);
    expect(w!.q, 'l');
    expect(w.asked, 11);
    // the latest at 70 % or more ends it
    expect(
      weakOf([
        m(2, {'dq': [2, 5]}),
        m(2, {'dq': [2, 5]}),
        m(2, {'dq': [5, 6]}),
      ]),
      isNull,
    );
    // the BCT papers are practised in their own world, never through the HSK quiz
    expect(
      weakOf([
        m(101, {'dq': [2, 5]}),
        m(101, {'dq': [2, 5]}),
      ]),
      isNull,
    );
  });

  test('Sharp Ear: pairs load, a round asks them, 3 right days pass a pair', () async {
    app = await boot();
    final pairs = await app.ear.load(app.bundle);
    expect(pairs, isNotEmpty);
    expect(pairs.every((p) => p.a.l <= 6 && p.b.l <= 6), isTrue);
    final r = app.ear.round(1);
    expect(r, isNotEmpty);
    final q = r.first;
    for (var day = 0; day < 3; day++) {
      app.ear.answer(q, true, 900);
      now += 1440;
    }
    expect(app.ear.isPassed(q.pair.key), isTrue);
    expect(app.ear.passed, 1);
    // a sentence question holds the word heard and never the other one of the pair
    final r6 = app.ear.round(6);
    for (var day = 0; day < 2; day++) {
      for (final q in r6) {
        app.ear.answer(q, true, 900);
      }
      now += 1440;
    }
    var form3 = 0;
    for (var k = 0; k < 30; k++) {
      now += 1;
      for (final q in app.ear.round(6)) {
        if (q.form != 3) continue;
        final other = q.said.id == q.pair.a.id ? q.pair.b : q.pair.a;
        expect(q.said.z.contains(q.said.h), isTrue);
        expect(q.said.z.contains(other.h), isFalse, reason: '${q.said.z} ${other.h}');
        form3++;
      }
    }
    expect(form3, greaterThan(0));
  });

  test('the look back sums finished weeks and waits on Monday', () async {
    app = await boot();
    final lm = app.lm;
    final today = lm.today();
    lm.days0 = [today - 9, today - 8, today - 5, today - 3];
    app.wraps.keep();
    // 7 December: the month before comes first, then the week
    final m = app.wraps.due();
    expect(m, isNotNull);
    expect(m!.kind, 'month');
    app.wraps.markSeen(m);
    final w = app.wraps.due();
    expect(w, isNotNull);
    expect(w!.kind, 'week');
    expect(w.now['d'], 2);
    app.wraps.markSeen(w);
    expect(app.wraps.due(), isNull);
    expect(app.wraps.archive(), isNotEmpty);
  });

  test('rewards, the charm, Sharp Ear and the look backs travel in the backup code', () async {
    app = await boot();
    final d = app.by(1).first;
    app.lm.answer(d, Ans('m', true, ms: 3000));
    app.rw.check();
    app.rw.noteTribFail(1);
    await app.ear.load(app.bundle);
    final q = app.ear.round(1).first;
    app.ear.answer(q, true, 800);
    app.lm.days0 = [app.lm.today() - 8];
    app.wraps.keep();
    final code = makeCode(app);
    final other = await boot();
    app = other;
    final b = await readCode(other, code);
    expect(b, isNotNull);
    expect(await applyCode(other, b!), isTrue);
    expect(other.rw.has('start'), isTrue);
    expect(other.rw.pending, isEmpty);
    expect(other.ear.daysOf(q.pair.key), 1);
    expect(other.wraps.archive(), isNotEmpty);
  });
}
