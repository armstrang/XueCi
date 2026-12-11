/// Pasangan nada / Tone Pairs (Phase 3 of "Bab Hidup", plan 5.8): the 20 tone combinations of two-syllable words
/// (first tone 1–4 × second tone 1–4 or neutral), each heard in real HSK 1–4 words up to the learner's level. Hear a
/// word, pick its pair of four, then say it (scored offline, skipped without a recognizer).
/// The tones are the words' citation tones (content/vocab.json, field `s`): 3+3 is written 3+3 though it is said
/// 2+3; words with 一 or 不 are left out (their tone moves with the next syllable).
/// Kept in `note['tp']` = {"14": [right, asked], …}, a compact tally per pair that halves past [tallyCap] so it
/// follows the learner's recent answers; in backups as `tp` (merged by the larger count). No new progress key.
library;

import 'dart:math' as math;

import '../data/pinyin.dart';
import '../data/words.dart';
import 'app.dart';
import 'practice_grade.dart';

/// the 20 pairs: first tone 1–4, second tone 1–4 or 5 (neutral), as "14", "35"…
final tonePairKeys = List<String>.unmodifiable([
  for (var a = 1; a <= 4; a++)
    for (var b = 1; b <= 5; b++) '$a$b',
]);

/// Tone Pairs use HSK 1–4 words only (the plan: real HSK 1–4 words)
const tpTopLevel = 4;

/// the tally halves once a pair was asked more often than this (old answers fade)
const tallyCap = 24;

/// a pair is weak after at least [weakMinAsked] answers with fewer than [weakShare] of them right
const weakMinAsked = 3;
const weakShare = .7; // PENDING-JOSH: weak = under 70% right after 3+ tries

/// a round's length
const tpRoundN = 10; // PENDING-JOSH: 10 questions a round

/// the pair of a word ("14"), or null when it is no clean two-syllable word of HSK 1–4
String? tonePairOf(Word w) {
  if (w.l < 1 || w.l > tpTopLevel || w.s.length != 2) return null;
  final hs = w.h.runes.map(String.fromCharCode).toList();
  if (hs.length != 2 || hs.contains('一') || hs.contains('不')) return null;
  final a = tone(w.s[0]), b = tone(w.s[1]);
  if (a > 4 || bareSyl(w.s[0]).isEmpty || bareSyl(w.s[1]).isEmpty) return null;
  return '$a$b';
}

/// the words of each pair, up to [upTo] (HSK level, capped at 4)
Map<String, List<Word>> tonePairGroups(Iterable<Word> words, int upTo) {
  final top = math.min(upTo, tpTopLevel);
  final out = {for (final k in tonePairKeys) k: <Word>[]};
  for (final w in words) {
    if (w.l > top) continue;
    final k = tonePairOf(w);
    if (k != null) out[k]!.add(w);
  }
  return out;
}

/// one question: the word heard, its pair, the four pairs offered
class TpQ {
  final Word word;
  final String key;
  final List<String> opts;
  String? picked;
  int? spoke; // the first spoken score, 0–100
  TpQ(this.word, this.key, this.opts);
  bool get ok => picked == key;
}

class TonePairs {
  final App a;
  TonePairs(this.a);

  Map<String, List<Word>>? _groups;
  int _groupsUpTo = -1;

  Map<String, List<Word>> groups(int upTo) {
    if (_groups == null || _groupsUpTo != upTo) {
      _groups = tonePairGroups(a.vocab.data, upTo);
      _groupsUpTo = upTo;
    }
    return _groups!;
  }

  /// the tally, checked: {key: [right, asked]}
  Map<String, List<int>> get tally => cleanTonePairs(a.note['tp']) ?? {};

  int asked(String k) => tally[k]?[1] ?? 0;
  double? share(String k) {
    final t = tally[k];
    return t == null || t[1] == 0 ? null : t[0] / t[1];
  }

  bool isWeak(String k) {
    final t = tally[k];
    return t != null && t[1] >= weakMinAsked && t[0] / t[1] < weakShare;
  }

  /// the weak pairs, weakest first
  List<String> weak() {
    final w = tonePairKeys.where(isWeak).toList();
    w.sort((x, y) => share(x)!.compareTo(share(y)!));
    return w;
  }

  /// the pairs that have words up to [upTo]
  List<String> available(int upTo) => [
    for (final k in tonePairKeys)
      if (groups(upTo)[k]!.isNotEmpty) k,
  ];

  /// a round: weak pairs first, then pairs not tried yet, then the rest (lowest share first); a pair's word is one the
  /// learner has met when there is one, never twice in a round
  List<TpQ> round(int upTo, {int n = tpRoundN, int? seed}) {
    final g = groups(upTo);
    final av = available(upTo);
    if (av.isEmpty) return const [];
    final r = math.Random(seed ?? a.lm.now());
    final weakOnes = weak().where(av.contains).toList();
    final fresh = av.where((k) => asked(k) == 0).toList()..shuffle(r);
    final rest = av.where((k) => !weakOnes.contains(k) && asked(k) > 0).toList()
      ..shuffle(r)
      ..sort((x, y) => share(x)!.compareTo(share(y)!));
    final order = [...weakOnes, ...fresh, ...rest];
    final used = <String>{};
    final out = <TpQ>[];
    for (var i = 0; out.length < n && i < n * 3; i++) {
      final k = order[i % order.length];
      final pool = g[k]!.where((w) => !used.contains(w.id)).toList();
      if (pool.isEmpty) continue;
      final met = pool.where((w) => a.lm.mem.containsKey(w.id)).toList();
      final w = (met.isNotEmpty ? met : pool)[r.nextInt((met.isNotEmpty ? met : pool).length)];
      used.add(w.id);
      out.add(TpQ(w, k, options(k, r)));
    }
    return out;
  }

  /// the right pair and three others, the others sharing a tone with it first (those are the ones mixed up)
  static List<String> options(String key, math.Random r) {
    final near = tonePairKeys.where((k) => k != key && (k[0] == key[0] || k[1] == key[1])).toList()..shuffle(r);
    final far = tonePairKeys.where((k) => k != key && k[0] != key[0] && k[1] != key[1]).toList()..shuffle(r);
    final picks = <String>[...near.take(2), far.first];
    return [key, ...picks]..shuffle(r);
  }

  /// the pair picked: the tally grows, the word's listening answer counts (skill s)
  void answer(TpQ q, String pick, int ms) {
    if (q.picked != null) return;
    q.picked = pick;
    _count(q.key, q.ok);
    gradeWord(a.lm, q.word, 'l', q.ok ? Grade.good : Grade.again, ms: ms);
    a.changed();
  }

  /// the word said: only the first try counts (skill s); later tries only show their score
  void spoken(TpQ q, int score) {
    if (q.spoke != null) return;
    q.spoke = score;
    gradeWord(a.lm, q.word, 's', speakGrade(score));
    a.changed();
  }

  void _count(String k, bool ok) {
    final t = tally;
    final c = t[k] ?? [0, 0];
    var right = c[0] + (ok ? 1 : 0), n = c[1] + 1;
    if (n > tallyCap) {
      right = (right / 2).round();
      n = (n / 2).round();
    }
    t[k] = [right, n];
    a.note['tp'] = t;
    a.saveNote();
  }
}

/// the tally as kept: known pairs only, 0 ≤ right ≤ asked; null when there is nothing
Map<String, List<int>>? cleanTonePairs(Object? raw) {
  if (raw is! Map) return null;
  final out = <String, List<int>>{};
  raw.forEach((k, v) {
    if (!tonePairKeys.contains(k) || v is! List || v.length != 2) return;
    final r = v[0], n = v[1];
    if (r is! num || n is! num || !r.isFinite || !n.isFinite) return;
    final ri = r.toInt(), ni = math.min(n.toInt(), tallyCap);
    if (ni <= 0 || ri < 0) return;
    out['$k'] = [math.min(ri, ni), ni];
  });
  return out.isEmpty ? null : out;
}

/// two phones' tallies: per pair the one with more answers
Map<String, List<int>>? mergeTonePairs(Object? cur, Object? inc) {
  final x = cleanTonePairs(cur), y = cleanTonePairs(inc);
  if (x == null) return y;
  if (y == null) return x;
  final out = {...x};
  y.forEach((k, v) {
    final c = out[k];
    if (c == null || v[1] > c[1]) out[k] = v;
  });
  return out;
}

/// sets the tally a restore brings (null or empty: none)
void setTonePairs(App a, Map<String, List<int>>? t) {
  if (t == null || t.isEmpty) {
    if (a.note.remove('tp') == null) return;
  } else {
    a.note['tp'] = t;
  }
  a.saveNote();
}
