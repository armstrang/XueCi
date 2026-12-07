/// Telinga tajam / Sharp Ear (Dec 2026, the plan "Kilas balik, hadiah, dan latihan pintar"): listen to one word of a
/// pair that sounds alike and pick it. Pairs come from the learner's own mistakes (a listening answer that picked the
/// other word, twice or more) and from the level's list (assets/data/ear.json, mobile/tool/make_ear.py).
/// Three forms, harder in turn: one word → which of two hanzi; two words → same or different; a short sentence with
/// the word → which word was in it (HSK 3 and up). A pair is passed once it was answered right on 3 different days.
/// A wrong pick also counts as a listening answer for that word (LM.answer, q 'l'), so it comes back sooner.
/// Kept in `xc_ear` (in backup codes as `ear`): p {"idA|idB": [days right]}, w {"idA|idB": times confused}.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show AssetBundle;

import '../data/words.dart';
import '../engine/learn.dart' show Ans;
import 'app.dart';

class EarPair {
  final Word a, b;
  final String kind; // t tone, i initial, f final, own = from the learner's mistakes
  final int level;
  const EarPair(this.a, this.b, this.kind, this.level);
  String get key => keyOf(a.id, b.id);
  static String keyOf(String x, String y) => x.compareTo(y) < 0 ? '$x|$y' : '$y|$x';
}

/// one question: [form] 1 = which hanzi, 2 = same or different, 3 = which word in the sentence
class EarQ {
  final EarPair pair;
  final int form;
  final Word said; // the word heard (form 1, 3) or the first heard (form 2)
  final Word? second; // form 2: the second word heard
  bool? ok;
  EarQ(this.pair, this.form, this.said, {this.second});
  bool get same => second != null && second!.id == said.id;
}

class EarBook {
  final App a;
  Map<String, dynamic> j;
  List<EarPair>? _list;
  bool loading = false, failed = false;
  EarBook(this.a, Object? raw) : j = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};

  Map<String, List<int>> get _p => {
    for (final e in ((j['p'] as Map?) ?? const {}).entries)
      '${e.key}': [
        for (final x in (e.value as List? ?? const []))
          if (x is num) x.toInt(),
      ],
  };
  Map<String, int> get _w => {
    for (final e in ((j['w'] as Map?) ?? const {}).entries)
      if (e.value is num) '${e.key}': (e.value as num).toInt(),
  };

  void save() => a.store.set('xc_ear', j);

  /// pairs answered right on 3 different days
  int get passed => _p.values.where((d) => d.toSet().length >= 3).length;
  bool isPassed(String key) => (_p[key]?.toSet().length ?? 0) >= 3;
  int daysOf(String key) => _p[key]?.toSet().length ?? 0;

  Future<List<EarPair>> load(AssetBundle bundle) async {
    if (_list != null) return _list!;
    loading = true;
    try {
      final o = json.decode(await bundle.loadString('assets/data/ear.json')) as Map;
      final out = <EarPair>[];
      for (final x in (o['pairs'] as List)) {
        if (x is! List || x.length < 4) continue;
        final da = a.vocab.idx[x[0]], db = a.vocab.idx[x[1]];
        if (da == null || db == null) continue;
        out.add(EarPair(da, db, '${x[2]}', (x[3] as num).toInt()));
      }
      _list = out;
      failed = false;
    } catch (_) {
      failed = true;
      _list = const [];
    }
    loading = false;
    return _list!;
  }

  /// the learner's own confusions: a listening answer that picked the other word (from the answer log), at least twice
  List<EarPair> own() {
    final lm = a.lm;
    final n = <String, int>{..._w};
    for (final e in [...lm.logR, ...lm.logA]) {
      if (e.q != 'l' || e.g > 1 || e.x == null || e.f & 16 != 0) continue;
      if (a.vocab.idx[e.x!] == null || e.x == e.id) continue;
      final k = EarPair.keyOf(e.id, e.x!);
      n[k] = (n[k] ?? 0) + 1;
    }
    final out = <EarPair>[];
    n.forEach((k, c) {
      if (c < 2) return;
      final ids = k.split('|');
      final da = a.vocab.idx[ids[0]], db = a.vocab.idx[ids[1]];
      if (da == null || db == null || da.l > 6 || db.l > 6) return;
      out.add(EarPair(da, db, 'own', math.max(da.l, db.l)));
    });
    return out;
  }

  /// the pairs to practise: own confusions first, then the list's pairs up to the learner's level, not yet passed
  List<EarPair> due(int upTo) {
    final all = _list ?? const <EarPair>[];
    final mine = own().where((p) => !isPassed(p.key)).toList();
    final keys = {for (final p in mine) p.key};
    final rest = all.where((p) => p.level <= upTo && !isPassed(p.key) && !keys.contains(p.key)).toList();
    // pairs already met come back first; never more than half new pairs
    rest.sort((x, y) => daysOf(y.key).compareTo(daysOf(x.key)));
    return [...mine, ...rest];
  }

  int total(int upTo) => (_list ?? const <EarPair>[]).where((p) => p.level <= upTo).length;
  int passedUpTo(int upTo) => (_list ?? const <EarPair>[]).where((p) => p.level <= upTo && isPassed(p.key)).length;

  /// a round of [n] questions; the forms rise with how often the pair was answered right
  List<EarQ> round(int upTo, {int n = 10}) {
    final pairs = due(upTo).take(math.max(4, n ~/ 2 + 1)).toList();
    if (pairs.isEmpty) return const [];
    final r = math.Random(a.lm.now());
    final out = <EarQ>[];
    for (var i = 0; out.length < n && i < n * 3; i++) {
      final p = pairs[i % pairs.length];
      final d = daysOf(p.key);
      final pick = r.nextBool() ? p.a : p.b;
      final other = pick == p.a ? p.b : p.a;
      var form = d == 0 ? 1 : (d == 1 ? 2 : 3);
      // the sentence must hold the word heard and not the other one (both in it would leave two right answers)
      if (form == 3 && (upTo < 3 || !pick.z.contains(pick.h) || pick.z.contains(other.h))) form = 1 + r.nextInt(2);
      if (form == 2) {
        out.add(EarQ(p, 2, pick, second: r.nextBool() ? pick : other));
      } else {
        out.add(EarQ(p, form, pick));
      }
    }
    return out;
  }

  /// a question answered: the pair keeps the day when right; a word's listening answer counts in its schedule
  void answer(EarQ q, bool ok, int ms) {
    q.ok = ok;
    final lm = a.lm;
    if (q.form != 2) lm.answer(q.said, Ans('l', ok, ms: ms));
    final p = _p;
    final k = q.pair.key;
    if (ok) {
      final day = lm.today();
      final d = p[k] ?? <int>[];
      if (!d.contains(day)) p[k] = [...d, day].length > 3 ? [...d, day].sublist(1) : [...d, day];
    } else {
      final w = _w;
      if (q.pair.kind == 'own') w[k] = (w[k] ?? 0) + 1;
      j['w'] = w;
    }
    j['p'] = p;
    save();
    a.changed();
  }

  /// a restored copy, checked
  void restore(Object? raw) {
    if (raw is! Map) return;
    bool okKey(String k) {
      final ids = k.split('|');
      return ids.length == 2 && a.vocab.idx.containsKey(ids[0]) && a.vocab.idx.containsKey(ids[1]);
    }

    j = {
      'p': {
        for (final e in ((raw['p'] as Map?) ?? const {}).entries)
          if (okKey('${e.key}') && e.value is List)
            '${e.key}': [
              for (final x in e.value as List)
                if (x is num) x.toInt(),
            ],
      },
      'w': {
        for (final e in ((raw['w'] as Map?) ?? const {}).entries)
          if (okKey('${e.key}') && e.value is num) '${e.key}': e.value,
      },
    };
    save();
  }
}
