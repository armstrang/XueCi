/// A weak kind of question in the simulations becomes a little of each day's practice (Dec 2026, the plan "Kilas balik,
/// hadiah, dan latihan pintar"). The simulation only measures; the practice that mends comes from the quiz engine (all
/// the words and their sentences), so it never repeats a paper's questions and cannot be learnt by heart.
/// A kind is weak only when it was under 60 % in 2 of the last 3 simulations that had it, with at least 8 of its
/// questions in those; one bad paper is not a verdict. It stops once the latest simulation has it at 70 % or more.
/// The practice: at most 6 questions a day, put into the day's session (Runner.make), not in a quick 2′.
library;

import 'app.dart';

/// the quiz question that practises a kind of the written paper (null: none, an essay)
String? weakQ(String kind) => switch (kind) {
  'pq' || 'pq2' || 'pic' || 'dq' || 'dq2' || 'dq4' || 'mq' || 'ml' || 'tf' => 'l',
  'picr' => 'm',
  'pair' || 'gap' || 'gapw' || 'cz' || 'ins' || 'form' || 'po' || 'ord' || 'mk' => 'c',
  'py' => 'f',
  'rq' || 'mt' => 't',
  _ => null,
};

class Weak {
  final String q; // the quiz type that practises it
  final int level; // the simulations' level
  final int sims, asked, pct; // the evidence: how many simulations, questions, the share right
  const Weak(this.q, this.level, this.sims, this.asked, this.pct);
}

/// the weakest practisable kind in the learner's recent HSK simulations, or null (the BCT papers practise in their
/// own world, whose words the HSK quiz does not hold)
Weak? weakOf(List<List<dynamic>> mocks) {
  final withKinds = [
    for (final m in mocks)
      if (m.length > 7 && m[7] is Map && m[1] is num && (m[1] as num) >= 1 && (m[1] as num) <= 9) m,
  ];
  if (withKinds.isEmpty) return null;
  // by practice type: [[right, asked] per simulation that had it], newest last
  final by = <String, List<(int, int, int)>>{};
  for (final m in withKinds) {
    final per = <String, (int, int)>{};
    (m[7] as Map).forEach((k, v) {
      final q = weakQ('$k');
      if (q == null || v is! List || v.length < 2 || v[0] is! num || v[1] is! num) return;
      final o = per[q] ?? (0, 0);
      per[q] = (o.$1 + (v[0] as num).toInt(), o.$2 + (v[1] as num).toInt());
    });
    per.forEach((q, r) {
      if (r.$2 > 0) (by[q] ??= []).add((r.$1, r.$2, (m[1] as num).toInt()));
    });
  }
  Weak? best;
  by.forEach((q, list) {
    final last = list.length > 3 ? list.sublist(list.length - 3) : list;
    if (last.isEmpty) return;
    final low = last.where((r) => r.$1 / r.$2 < .6).length;
    final asked = last.fold<int>(0, (a, r) => a + r.$2), right = last.fold<int>(0, (a, r) => a + r.$1);
    final latest = last.last;
    if (low < 2 || asked < 8 || latest.$1 / latest.$2 >= .7) return;
    final pct = (right / asked * 100).round();
    if (best == null || pct < best!.pct) best = Weak(q, latest.$3, last.length, asked, pct);
  });
  return best;
}

extension WeakApp on App {
  Weak? get simWeak => memo('weak', () => weakOf(lm.mocks));
}
