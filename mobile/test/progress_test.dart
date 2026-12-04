// v14 · hidup: the numbers behind the Tests tab's progress card (solid words by week, accuracy by day, readiness per
// skill) come straight from the stored states and the answer log, nothing new is kept.
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/hskk.dart';

import 'screens_test.dart' show bootApp, sample;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('solid words by week: never falling, ending at the words solid now', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'id'));
    final lm = app.lm;
    for (var l = 1; l <= 6; l++) {
      final tr = lm.solidTrend(l);
      expect(tr.length, 9);
      for (var i = 1; i < tr.length; i++) {
        expect(tr[i], greaterThanOrEqualTo(tr[i - 1]));
      }
      final now = app.by(l).where((d) => lm.solid(lm.mem[d.id])).length;
      expect(tr.last, now);
    }
    // a word that became solid long ago counts in every week; one that became solid today only in the last
    final solid = [
      for (final d in app.by(lm.progressLevel()))
        if (lm.solid(lm.mem[d.id])) d,
    ];
    if (solid.length >= 2) {
      final l = lm.progressLevel();
      final before = lm.solidTrend(l);
      lm.mem[solid[0].id]!.k = 0;
      lm.mem[solid[1].id]!.k = lm.now();
      final after = lm.solidTrend(l);
      expect(after.last, before.last);
      expect(after.first, lessThanOrEqualTo(after.last - 1));
    }
  });

  testWidgets('accuracy by day and readiness per skill stay in range', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'id'));
    final lm = app.lm;
    final acc = lm.dailyAcc();
    expect(acc.length, 14);
    for (final (ok, all) in acc) {
      expect(ok, inInclusiveRange(0, all));
    }
    final r = lm.skillReady(2);
    expect(r.keys.toSet(), {'m', 'f', 's'});
    for (final v in r.values) {
      expect(v, inInclusiveRange(0, 100));
    }
    expect(lm.skillReady(1)['m'], greaterThan(0));
  });

  test('speaking by day: answers and mean score, 30 days kept, survives a backup clean', () {
    final log = SpkLog(null);
    log.spoke(100, 80);
    log.spoke(100, 60);
    log.spoke(98, 150); // a score is never more than 100
    expect(log.days(100, n: 3), [(1, 100), (0, 0), (2, 70)]);
    for (var d = 0; d < 40; d++) {
      log.spoke(200 + d, 50);
    }
    expect((log.j['d'] as Map).length, 30);
    final clean = SpkLog(
      SpkLog.clean({
        ...log.j,
        'd': {
          ...(log.j['d'] as Map),
          'x': [1, 2],
          '5': 'bad',
        },
      }),
    );
    expect((clean.j['d'] as Map).length, 30);
    expect(clean.days(239, n: 1), [(1, 50)]);
  });
}
