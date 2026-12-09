/// Progress on the BCT words (`xc_bct`: word → [d, s, t, n, right], the same memory model as the grammar points).
/// Extra practice only: nothing here touches the realm, the plan or the word list's mastery.
library;

import 'dart:math' as math;

import '../data/store.dart';
import '../engine/fsrs.dart' as fsrs;
import '../engine/js.dart';
import '../engine/learn.dart';

class BProg {
  final Store ls;
  final LM lm;
  Map<String, List<num>> j = {};
  BProg(this.ls, this.lm) {
    restore(ls.get('xc_bct', null), save: false);
  }

  int n(String id) => (j[id]?[3] ?? 0).toInt();
  double stab(String id) => (j[id]?[1] ?? 0).toDouble();

  /// Records a BCT practice answer. Unchecked "I know it" claims use grade 3 (Good) with a slight stability cap
  /// rather than grade 2 (Hard) so learners are not penalized when the app skips a verification check.
  void answer(String id, bool ok, {bool verified = true}) {
    final t = lm.now();
    final cur = j[id];
    final st = cur == null ? null : [cur[0].toDouble(), cur[1].toDouble(), cur[2].toDouble()];
    final s = lm.step(st, ok ? 3 : 1, t);
    // Unverified claims grow stability slightly more conservatively than verified answers, but never shrink it.
    var s1 = s[1];
    if (ok && !verified && st != null && s1 > st[1]) {
      s1 = st[1] + (s1 - st[1]) * 0.7;
    }
    j[id] = [
      LM.r2(s[0]),
      LM.r3(s1),
      jsRound(s[2]),
      (cur?[3] ?? 0) + 1,
      (cur?[4] ?? 0) + (ok ? 1 : 0),
    ];
    ls.set('xc_bct', j);
  }

  /// Replaces the previous unchecked claim with a miss (undo for "I was wrong").
  void undoToMiss(String id, List<num>? prev) {
    if (prev == null) {
      j.remove(id);
    } else {
      j[id] = List<num>.of(prev);
    }
    answer(id, false, verified: true);
  }

  /// the chance of recalling the word now, 0 for a word never practised
  double recall(String id) {
    final v = j[id];
    if (v == null || v[1] <= 0) return 0;
    return fsrs.rt((lm.now() - v[2]) / 1440, v[1].toDouble(), lm.decay);
  }

  bool held(String id) => n(id) >= 3 && stab(id) >= 10;
  bool seen(String id) => j.containsKey(id);
  bool due(String id) => j.containsKey(id) && recall(id) < 0.85;

  double? reviewAt(String id) {
    final state = j[id];
    if (state == null || state[1] <= 0) return null;
    final minute = state[2] + fsrs.ivl(state[1].toDouble(), .85, lm.decay) * 1440;
    return minute.isFinite ? minute : null;
  }

  /// Predicted first review day by local study day. Index zero includes the backlog.
  List<int> reviewDays(Iterable<String> ids, {int days = 7}) {
    final counts = List.filled(days, 0);
    final today = lm.today();
    for (final id in ids.toSet()) {
      final minute = reviewAt(id);
      if (minute == null) continue;
      final day = math.max(0, lm.dayOf(minute) - today);
      if (day < days) counts[day]++;
    }
    return counts;
  }

  /// 0–20 like a word's level
  int level(String id) {
    final s = stab(id);
    return s <= 0 ? 0 : math.min(20, jsRound(20 * math.log(1 + s) / math.log(121)));
  }

  /// from a backup code or the store: entries checked one by one (validates d in [1,10], s > 0, non-negative counts)
  void restore(Object? o, {bool save = true}) {
    if (o is! Map) {
      if (save) {
        j = {};
        ls.set('xc_bct', j);
      }
      return;
    }
    final out = <String, List<num>>{};
    o.forEach((k, v) {
      if (k is String && v is List && v.length == 5 && v.every((x) => x is num && x.isFinite)) {
        final d = (v[0] as num).toDouble();
        final s = (v[1] as num).toDouble();
        final n = (v[3] as num).toInt();
        final r = (v[4] as num).toInt();
        if (d >= 1 && d <= 10 && s > 0 && n >= 0 && r >= 0 && r <= n) {
          out[k] = [LM.r2(d), LM.r3(s), jsRound(v[2] as num), n, r];
        }
      }
    });
    j = out;
    if (save) ls.set('xc_bct', j);
  }
}
