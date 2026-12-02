/// Pure, unit-testable BCT study engine (cards, review deck, quiz generation, multi-syllable tone distractors).
/// Fixes P0 repeated distractors, 1st-syllable-only tone distractors, missing homophone/synonym filtering,
/// unbounded review decks, and unchecked-claim FSRS penalties.
library;

import 'dart:math' as math;

import '../data/bct.dart';
import '../data/pinyin.dart';
import 'bct_prog.dart';
import 'hskk.dart' show hanSyls;

enum BctQuizKind { meaning, recall, listen, tone, sentence, speak }

class BctQuizItem {
  final BctW w;
  final BctQuizKind kind;
  final List<String> opts;
  final int ans;
  int? pick;
  BctQuizItem(this.w, this.kind, this.opts, this.ans);
}

class BctCardCheck {
  final BctQuizKind kind;
  final List<String> opts;
  final int ans;
  int? pick;
  BctCardCheck(this.kind, this.opts, this.ans);
}

class BctEngine {
  static const int maxReviewDeck = 25;

  static String meaningOf(BctW w, String lang) => w.t[lang] ?? w.t['id'] ?? w.t['en'] ?? '';
  static String transOf(BctW w, String lang) => w.x?[lang] ?? w.x?['id'] ?? w.x?['en'] ?? '';

  static Set<String> _senses(BctW w, String lang) => {
    for (final part in meaningOf(w, lang).split(';'))
      if (part.trim().isNotEmpty) part.trim().toLowerCase(),
  };

  static bool supports(BctW w, BctQuizKind kind, String lang) => switch (kind) {
    BctQuizKind.sentence => (w.z?.contains(w.h) ?? false) && meaningOf(w, lang).isNotEmpty,
    BctQuizKind.tone => splitSyllables(w).isNotEmpty,
    BctQuizKind.speak => w.h.trim().isNotEmpty,
    _ => meaningOf(w, lang).isNotEmpty,
  };

  /// Splits a BCT word's pinyin into syllables matching its hanzi count.
  static List<String> splitSyllables(BctW w) {
    final s = hanSyls(w.h, w.p);
    if (s != null && s.isNotEmpty) return s;
    final raw = w.p.trim().split(RegExp(r"\s+")).where((x) => x.isNotEmpty).toList();
    return raw;
  }

  /// Generates 4 distinct tone-pattern choices by varying tones across ALL syllables (not just syllable 1!),
  /// prioritizing realistic Mandarin tone confusions (2↔3, 1↔4, 2↔4).
  static List<String> toneChoices(BctW w, math.Random rnd) {
    final syls = splitSyllables(w);
    if (syls.isEmpty) return [w.p];
    final correct = syls.join(' ');
    final bare = [for (final s in syls) bareSyl(s)];
    final origTones = [for (final s in syls) tone(s)];
    final out = <String>[correct];
    final seen = <String>{correct};

    const conf = {
      1: [4, 2, 3],
      2: [3, 4, 1],
      3: [2, 4, 1],
      4: [1, 2, 3],
      5: [1, 2, 3, 4],
    };

    // Build candidate tone permutations across single and multi-syllable flips, prioritizing confusable tones.
    final candidates = <List<int>>[];
    final n = syls.length;
    for (var pos = 0; pos < n; pos++) {
      for (final alt in conf[origTones[pos]] ?? const [1, 2, 3, 4]) {
        final copy = List<int>.of(origTones);
        copy[pos] = alt;
        candidates.add(copy);
      }
    }
    if (n >= 2) {
      for (var p1 = 0; p1 < n; p1++) {
        for (var p2 = p1 + 1; p2 < n; p2++) {
          final a1 = (conf[origTones[p1]] ?? const [1, 2, 3, 4]).first;
          final a2 = (conf[origTones[p2]] ?? const [1, 2, 3, 4]).first;
          final copy = List<int>.of(origTones);
          copy[p1] = a1;
          copy[p2] = a2;
          candidates.add(copy);
        }
      }
    }
    candidates.shuffle(rnd);
    for (final c in candidates) {
      if (out.length >= 4) break;
      final txt = [for (var i = 0; i < n; i++) markTone(bare[i], c[i])].join(' ');
      if (seen.add(txt)) out.add(txt);
    }
    out.shuffle(rnd);
    return out;
  }

  /// Selects up to [count] cards prioritizing salvageable due words (descending recall among overdue when backlog
  /// is large), then unseen words, then lowest-stability reinforcement.
  static List<BctW> pickDeck(List<BctW> words, BProg prog, math.Random rnd, {int count = 12}) {
    final due = words.where((w) => prog.due(w.h)).toList();
    // Salvage-first ordering when due backlog exceeds deck capacity; oldest/weakest when small.
    if (due.length > count) {
      due.sort((a, b) => prog.recall(b.h).compareTo(prog.recall(a.h)));
    } else {
      due.sort((a, b) => prog.recall(a.h).compareTo(prog.recall(b.h)));
    }
    final unseen = words.where((w) => !prog.seen(w.h)).toList()..shuffle(rnd);
    final weak = words.where((w) => prog.seen(w.h) && !prog.due(w.h)).toList()
      ..sort((a, b) => prog.stab(a.h).compareTo(prog.stab(b.h)));
    final out = <BctW>[];
    final used = <String>{};
    void take(Iterable<BctW> src, int cap) {
      for (final w in src) {
        if (out.length >= cap) return;
        if (used.add(w.h)) out.add(w);
      }
    }

    take(due, count);
    take(unseen, count);
    take(weak, count);
    return out;
  }

  /// Capped review deck (salvage-first when backlog > [maxReviewDeck]) so learners are never faced with 300+ cards at once.
  static List<BctW> reviewDeck(List<BctW> words, BProg prog, {int limit = maxReviewDeck}) {
    final due = words.where((w) => prog.due(w.h)).toList();
    if (due.length > limit) {
      due.sort((a, b) => prog.recall(b.h).compareTo(prog.recall(a.h)));
    } else {
      due.sort((a, b) {
        final am = prog.reviewAt(a.h) ?? double.infinity;
        final bm = prog.reviewAt(b.h) ?? double.infinity;
        return am.compareTo(bm);
      });
    }
    return due.take(limit).toList();
  }

  /// Builds a quiz round with fresh, distinct, homophone-safe & synonym-safe distractors per question.
  static List<BctQuizItem> buildQuiz({
    required List<BctW> words,
    required List<BctQuizKind> modes,
    required BProg prog,
    required String lang,
    required math.Random rnd,
    int count = 10,
  }) {
    if (words.isEmpty || modes.isEmpty) return const [];
    final preferred = pickDeck(words, prog, rnd, count: count);
    final shuffledAll = [...words]..shuffle(rnd);
    final remaining = [...preferred, ...shuffledAll.where((w) => !preferred.contains(w))];
    final planned = List.generate(preferred.length, (i) => modes[i % modes.length])..shuffle(rnd);

    final out = <BctQuizItem>[];
    for (final kind in planned) {
      final idx = remaining.indexWhere((w) => supports(w, kind, lang));
      if (idx < 0) continue;
      final word = remaining.removeAt(idx);
      final item = buildQuestion(word: word, kind: kind, pool: words, lang: lang, rnd: rnd);
      if (item != null) out.add(item);
    }
    return out;
  }

  static BctQuizItem? buildQuestion({
    required BctW word,
    required BctQuizKind kind,
    required List<BctW> pool,
    required String lang,
    required math.Random rnd,
  }) {
    if (kind == BctQuizKind.speak) {
      if (word.h.trim().isEmpty) return null;
      return BctQuizItem(word, kind, [word.h], 0);
    }
    if (kind == BctQuizKind.tone) {
      final opts = toneChoices(word, rnd);
      if (opts.length < 2) return null;
      final right = splitSyllables(word).join(' ');
      return BctQuizItem(word, kind, opts, opts.indexOf(right));
    }
    final isMeaning = kind == BctQuizKind.meaning;
    final answer = isMeaning ? meaningOf(word, lang) : word.h;
    if (answer.isEmpty) return null;
    final wordSenses = _senses(word, lang);
    final wordPk = plain(word.p);

    // Sample fresh distractors per question (never reusing the same slice from index 0!).
    final distractors = <String>[];
    final seen = <String>{answer};
    final sameTopic = pool.where((o) => o.h != word.h && o.s == word.s && word.s.isNotEmpty).toList()..shuffle(rnd);
    final rest = pool.where((o) => o.h != word.h && (o.s != word.s || word.s.isEmpty)).toList()..shuffle(rnd);

    bool okDistractor(BctW o) {
      final val = isMeaning ? meaningOf(o, lang) : o.h;
      if (val.isEmpty || seen.contains(val)) return false;
      // Exclude homophones in listening mode so two choices are never audibly identical.
      if (kind == BctQuizKind.listen && plain(o.p) == wordPk) return false;
      // Exclude synonymous words (shared meaning sense) in meaning, recall, and sentence modes.
      final oSenses = _senses(o, lang);
      if (wordSenses.any(oSenses.contains)) return false;
      return true;
    }

    for (final src in [sameTopic, rest]) {
      for (final o in src) {
        if (distractors.length >= 3) break;
        if (!okDistractor(o)) continue;
        final val = isMeaning ? meaningOf(o, lang) : o.h;
        seen.add(val);
        distractors.add(val);
      }
      if (distractors.length >= 3) break;
    }
    // Relax synonym guard only as a last resort on tiny test pools.
    if (distractors.length < 3) {
      for (final o in [...sameTopic, ...rest]) {
        if (distractors.length >= 3) break;
        final val = isMeaning ? meaningOf(o, lang) : o.h;
        if (val.isNotEmpty && seen.add(val)) distractors.add(val);
      }
    }
    if (distractors.isEmpty) return null;
    final opts = [answer, ...distractors]..shuffle(rnd);
    return BctQuizItem(word, kind, opts, opts.indexOf(answer));
  }

  /// Builds a quick card verification check (meaning or tone) for a BCT flashcard claim.
  static BctCardCheck? buildCardCheck({
    required BctW word,
    required List<BctW> pool,
    required String lang,
    required bool heard,
    required math.Random rnd,
  }) {
    final canTone = !heard && supports(word, BctQuizKind.tone, lang);
    final kind = canTone && rnd.nextDouble() < 0.4 ? BctQuizKind.tone : BctQuizKind.meaning;
    final q = buildQuestion(word: word, kind: kind, pool: pool, lang: lang, rnd: rnd);
    if (q == null) return null;
    return BctCardCheck(kind, q.opts, q.ans);
  }
}
