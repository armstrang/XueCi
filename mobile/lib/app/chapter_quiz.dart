/// The chapter quiz (step 7 验 of the guided lesson; docs/bab-hidup.md, the doc's 5.1C). Eight questions, only from
/// this chapter (its scene, words, pattern, dialogue) and a few old words that are due. Every part of the chapter
/// gets a question (sound or tone, a character, a word, the pattern), and at least two have no options to pick
/// from (pieces in order, a typed or spoken answer). Wrong options come from the chapter's traps, its `pair:` lines
/// and look-alike words (same sound, a shared character, the learner's own confusions), never from random words of
/// the level. Wrong answers come back at the end in another form to learn from; the score counts first tries only.
/// The revisit (回) uses a short quiz of five on the chapter's weakest words.
/// This is not the general quiz tile (Latihan/Simulasi), which stays as it is.
library;

import 'dart:math' as math;

import '../data/pinyin.dart';
import '../data/words.dart';
import 'app.dart';
import 'lesson.dart';

enum QKind {
  /// hear a word (or read its pinyin when there is no Chinese voice), pick its hanzi
  listen,

  /// a word with its pinyin in four tones, pick the right one
  tone,

  /// a word with one character missing, pick the character
  char,

  /// a meaning (or the scene's spot), pick the word
  word,

  /// a word, pick its meaning
  mean,

  /// the chapter's pattern: the right sentence of two, or the missing key
  pattern,

  /// pieces of a chapter sentence, put them in order (no options)
  order,

  /// a question on the chapter's reading, its story line or its dialogue
  story,

  /// answer a line of the dialogue, by speaking or typing (no options)
  reply,
}

class QItem {
  final QKind kind;
  final Word? w;

  /// what is asked: hanzi, a meaning, a sentence (shown big); [say] is played when there is a voice
  final String ask, sub, say;
  final List<String> opts;
  final int ans;
  final List<String> pieces;
  final OpenTask? task;

  /// the engine's question type used to grade [w] (m meaning, l listening, c form/order, f recall, s sound)
  final String q;

  /// the item it repeats (redo round), else -1
  final int of;
  const QItem(
    this.kind, {
    this.w,
    this.ask = '',
    this.sub = '',
    this.say = '',
    this.opts = const [],
    this.ans = 0,
    this.pieces = const [],
    this.task,
    this.q = 'm',
    this.of = -1,
  });

  /// no options: pieces to order or a free answer
  bool get open => opts.isEmpty;

  /// the sentence the pieces make
  String get whole => pieces.join();
}

class ChapterQuiz {
  final Lesson l;
  final App a;
  final math.Random _r;
  final List<QItem> items;
  final Map<int, bool> first = {}, redo = {};

  /// questions in a chapter quiz, in a revisit quiz; at least this many without options
  static const size = 8, revisitSize = 5, openMin = 2;

  /// options shown for a choice
  static const optsMost = 4, optsLeast = 2;

  /// a question right only on the redo round adds nothing to the score: the seal's 80 % is first-try answers only
  /// (audit, Dec 2026; was a half, which let an 8-question quiz pass with 3 wrong)
  static const redoWorth = 0.0;

  ChapterQuiz._(this.l, this.a, this._r, this.items);

  static ChapterQuiz build(App a, Lesson l, {int? seed, bool canHear = true}) {
    final q = ChapterQuiz._(l, a, math.Random(seed ?? a.lm.now()), []);
    if (l.revisit) {
      q._revisit(canHear);
    } else {
      q._full(canHear);
    }
    return q;
  }

  // ---------------------------------------------------------------- what the questions draw from
  int get _lv => l.ch.level;
  List<Word> get _words => {...l.newWords, ...l.core}.toList();

  /// the chapter's words, weakest (lowest level) first, then the order given
  List<Word> _weak(Iterable<Word> ws) {
    final s = ws.toList();
    final at = {for (var i = 0; i < s.length; i++) s[i].id: i};
    int lv(Word w) => a.lm.levelOf(a.lm.mem[w.id]);
    return s..sort((x, y) => lv(x) != lv(y) ? lv(x) - lv(y) : at[x.id]! - at[y.id]!);
  }

  /// the words a `pair:` line puts next to [w]
  List<String> _pairs(String h) => [
    for (final p in l.block.pairs)
      if (p.contains(h)) ...p.where((x) => x != h),
  ];

  /// wrong words for [w]: its pair lines, look-alikes up to the chapter's level, then other words of the chapter
  List<String> _wrongWords(Word w, Iterable<Word> pool) {
    final out = <String>[];
    void add(String h) {
      if (h != w.h && h.isNotEmpty && !out.contains(h)) out.add(h);
    }

    _pairs(w.h).forEach(add);
    for (final s in a.lm.similar(w)) {
      if (s.l <= _lv && s.h.runes.length == w.h.runes.length) add(s.h);
      if (out.length >= 2) break;
    }
    for (final o in pool) {
      add(o.h);
    }
    return out;
  }

  /// [right] among wrong ones (as many as there are, up to 3), shuffled; returns options and the right index
  (List<String>, int) _mix(String right, List<String> wrong) {
    final o = [right, ...wrong.where((x) => x != right).take(optsMost - 1)]..shuffle(_r);
    return (o, o.indexOf(right));
  }

  /// written options in a new order (the files keep the right answer mostly on B); returns options and the right index
  (List<String>, int) _shuffle(List<String> opts, int ans) => shuffleOpts(opts, ans, _r);

  static (List<String>, int) shuffleOpts(List<String> opts, int ans, math.Random r) {
    if (ans < 0 || ans >= opts.length) return (opts, ans);
    final right = opts[ans];
    final o = [...opts]..shuffle(r);
    return (o, o.indexOf(right));
  }

  QItem? _listen(Word w, bool canHear, {int of = -1}) {
    final (o, i) = _mix(w.h, _wrongWords(w, _words));
    if (o.length < optsLeast) return null;
    return QItem(QKind.listen, w: w, ask: canHear ? '' : w.p, say: w.h, opts: o, ans: i, q: 'l', of: of);
  }

  /// the four tones of the word's first syllable that has one
  QItem? _tone(Word w, {int of = -1}) {
    final syl = w.p.split(' ');
    for (var k = 0; k < syl.length; k++) {
      final t = tone(syl[k]);
      if (t < 1 || t > 4) continue;
      final bare = bareSyl(syl[k]);
      final o = [for (var n = 1; n <= 4; n++) ([...syl]..[k] = markTone(bare, n)).join(' ')];
      if (o.toSet().length < 4) continue;
      return QItem(QKind.tone, w: w, ask: w.h, say: w.h, opts: o, ans: t - 1, q: 'l', of: of);
    }
    return null;
  }

  /// a word of two or more characters with one missing: options are characters from its look-alikes
  QItem? _char(Word w, {int of = -1}) {
    final cs = w.h.runes.map(String.fromCharCode).toList();
    if (cs.length < 2) return null;
    for (var k = cs.length - 1; k >= 0; k--) {
      final right = cs[k];
      final wrong = <String>[];
      void add(String h) {
        final xs = h.runes.map(String.fromCharCode).toList();
        if (xs.length == cs.length && xs[k] != right && !wrong.contains(xs[k])) wrong.add(xs[k]);
      }

      _pairs(w.h).forEach(add);
      for (final s in a.lm.similar(w)) {
        if (s.l <= _lv) add(s.h);
      }
      if (wrong.length < optsLeast - 1) continue;
      final (o, i) = _mix(right, wrong);
      final shown = [for (var j = 0; j < cs.length; j++) j == k ? '＿' : cs[j]].join();
      return QItem(QKind.char, w: w, ask: shown, sub: w.p, say: w.h, opts: o, ans: i, q: 'c', of: of);
    }
    return null;
  }

  /// the meaning (and the scene's spot, when the word has one) → the word
  QItem? _word(Word w, {int of = -1}) {
    final (o, i) = _mix(w.h, _wrongWords(w, _words));
    if (o.length < optsLeast) return null;
    return QItem(QKind.word, w: w, ask: a.m1(w), say: w.h, opts: o, ans: i, q: 'm', of: of);
  }

  /// the word → its meaning (wrong meanings from the same wrong words)
  QItem? _mean(Word w, {int of = -1}) {
    final wrong = [
      for (final h in _wrongWords(w, _words))
        if (_words.where((x) => x.h == h).firstOrNull ?? LessonLex.of(a).byHan[h] case final x?) a.m1(x),
    ].where((m) => m.isNotEmpty && m != a.m1(w)).toSet().toList();
    final (o, i) = _mix(a.m1(w), wrong);
    if (o.length < optsLeast) return null;
    return QItem(QKind.mean, w: w, ask: w.h, sub: w.p, say: w.h, opts: o, ans: i, q: 'm', of: of);
  }

  /// the pattern: the chapter's trap (right vs wrong sentence), else its line with the key missing
  QItem? _pattern({int of = -1}) {
    final p = l.pattern;
    if (p == null) return null;
    final t = l.trap;
    if (t != null) {
      final (o, i) = _mix(t.right, [t.wrong]);
      return QItem(QKind.pattern, ask: l.make.firstOrNull?.prompt ?? '', opts: o, ans: i, q: 'p', of: of);
    }
    // the dialogue's line with the pattern, else its examples: the first where its key (or its match) shows
    String line = '', key = '';
    for (final z in [?l.patternLine?.zh, for (final e in p.eg) e.z]) {
      final k = p.keyIn(z) ?? p.m?.firstMatch(z)?.group(0);
      if (k != null && k.isNotEmpty) {
        (line, key) = (z, k);
        break;
      }
    }
    if (key.isEmpty) {
      // a pattern with no key to point at (a pattern of whole clauses): one of its examples in order
      final ex = p.eg.firstOrNull?.z;
      final ps = ex == null ? const <String>[] : LessonLex.of(a).pieces(ex);
      if (ps.length < 3) return null;
      return QItem(QKind.pattern, ask: p.formula, pieces: ps, q: 'p', of: of);
    }
    final wrong = {
      for (final g in l.ch.grammar)
        if (g.id != p.id) ...g.keys.where((k) => k.runes.length == key.runes.length && k != key),
    }.toList();
    if (wrong.isNotEmpty) {
      final (o, i) = _mix(key, wrong);
      return QItem(QKind.pattern, ask: line.replaceFirst(key, '＿' * key.runes.length), opts: o, ans: i, q: 'p', of: of);
    }
    // no other key of the same length in the chapter: the line against itself without the key (an omission trap)
    // and with the key one place later (an order trap)
    final at = line.indexOf(key);
    final rest = line.replaceFirst(key, '');
    final moved = at + key.length < line.length
        ? rest.substring(0, at + 1) + key + rest.substring(at + 1)
        : key + rest;
    final (o, i) = _mix(line, {rest, moved}.where((x) => x != line).toList());
    if (o.length < optsLeast) return null;
    return QItem(QKind.pattern, opts: o, ans: i, q: 'p', of: of);
  }

  /// pieces of a sentence: the pattern's line first, then the learner's lines of the dialogue
  QItem? _order({String? text, int of = -1}) {
    final lex = LessonLex.of(a);
    final pool = [
      ?text,
      ?l.patternLine?.zh,
      for (final d in l.dialogue)
        if (d.learner) d.zh,
    ];
    for (final s in pool) {
      final ps = lex.pieces(s);
      if (ps.length < 3) continue;
      final w = l.wordsIn(s).firstOrNull;
      return QItem(QKind.order, w: w, ask: _trOf(s), pieces: ps, q: 'c', of: of);
    }
    return null;
  }

  String _trOf(String zh) => l.dialogue.where((d) => d.zh == zh).firstOrNull?.tr ?? '';

  /// a question on the chapter's reading (HSK 4–6), the block's story line, or which answer fits the dialogue
  QItem? _story({int skip = 0}) {
    final st = l.story;
    if (st != null && st.qs.length > skip) {
      final k = st.qs[skip];
      final (o, i) = _shuffle(k.opts, k.ans);
      return QItem(QKind.story, ask: k.q.zh, sub: k.q.trIn(a.lang), opts: o, ans: i, q: 'm');
    }
    final b = l.block.story;
    if (b != null && skip == 0) {
      final (o, i) = _shuffle(b.opts, b.ans);
      return QItem(QKind.story, ask: b.q.zh, sub: b.q.trIn(a.lang), opts: o, ans: i, q: 'm');
    }
    final qs = [for (final d in l.dialogue) if (!d.learner && d.part == 'zh') d];
    if (qs.isEmpty) return null;
    final q = qs[skip % qs.length];
    final right = l.dialogue.firstWhere((d) => d.learner && d.turn == q.turn).zh;
    final wrong = [for (final d in l.dialogue) if (d.learner && d.turn != q.turn) d.zh];
    final (o, i) = _mix(right, wrong);
    if (o.length < optsLeast) return null;
    return QItem(QKind.story, ask: q.zh, sub: q.tr, say: q.zh, opts: o, ans: i, q: 'm');
  }

  /// a due old word (not of this chapter): its meaning, wrong ones from the other due words and its look-alikes
  QItem? _due(Word w) {
    final wrong = <String>[
      for (final s in a.lm.similar(w))
        if (s.l <= _lv) a.m1(s),
      for (final d in l.due)
        if (d.id != w.id) a.m1(d),
    ].where((m) => m.isNotEmpty && m != a.m1(w)).toSet().toList();
    final (o, i) = _mix(a.m1(w), wrong);
    if (o.length < optsLeast) return null;
    return QItem(QKind.mean, w: w, ask: w.h, sub: w.p, say: w.h, opts: o, ans: i, q: 'm');
  }

  /// the answer to one of the dialogue's lines (typed or spoken)
  QItem _reply(OpenTask t, {int of = -1}) =>
      QItem(QKind.reply, ask: t.prompt.zh, sub: t.prompt.trIn(a.lang), say: t.prompt.zh, task: t, q: 'f', of: of);

  // ---------------------------------------------------------------- the two quizzes
  void _full(bool canHear) {
    final ws = _weak(_words);
    final used = <String>{};

    QItem? withWord(QItem? Function(Word) f) {
      for (final w in ws) {
        if (used.contains(w.id)) continue;
        final q = f(w);
        if (q != null) {
          used.add(w.id);
          return q;
        }
      }
      return null;
    }

    final out = <QItem?>[
      withWord((w) => _listen(w, canHear)), // sound
      withWord(_tone), // tone
      withWord(_char), // character
      withWord(_word), // word
      _pattern() ?? withWord(_mean), // pattern
      _order(), // no options
      (l.due.isNotEmpty ? _due(l.due.first) : null) ?? _story(), // story or a due word
      _reply(l.reply), // no options
    ];
    items.addAll(out.whereType<QItem>());
    // fill what a short chapter could not give, from its words and its dialogue
    for (var k = 1; items.length < size && k <= size; k++) {
      final q = withWord(_mean) ?? _story(skip: k);
      if (q == null) break;
      items.add(q);
    }
  }

  void _revisit(bool canHear) {
    final ws = _weak(_words);
    final forms = <QItem? Function(Word)>[(w) => _listen(w, canHear), _mean, _word, _char];
    var f = 0;
    for (final w in ws) {
      if (items.length >= revisitSize - openMin) break;
      for (var n = 0; n < forms.length; n++) {
        final q = forms[(f + n) % forms.length](w);
        if (q != null) {
          items.add(q);
          f++;
          break;
        }
      }
    }
    items.add(_order() ?? _reply(l.situation));
    items.add(_reply(l.reply));
  }

  // ---------------------------------------------------------------- answering
  int get openCount => items.where((q) => q.open).length;

  bool isRight(QItem q, {int pick = -1, String text = ''}) => switch (q.kind) {
    _ when q.pieces.isNotEmpty => text == q.whole,
    QKind.reply => q.task?.accepts(text) ?? false,
    _ => pick == q.ans,
  };

  /// one answer to item [i] (in [items]); grades the item's word (and the pattern) and returns right or wrong
  bool answer(int i, {int pick = -1, String text = '', bool spoken = false}) {
    final q = items[i];
    final ok = isRight(q, pick: pick, text: text);
    final g = LessonGrader(a);
    if (q.kind == QKind.reply) {
      final ws = l.wordsIn(text);
      if (ok) g.used(ws, spoken: spoken);
      if (ok && l.pattern != null && l.pattern!.fits(text)) LessonMarks.patternUsed(a, l.pattern!.id);
    } else if (q.w != null) {
      g.quiz(q.w!, ok: ok, q: q.kind == QKind.order && spoken ? 's' : q.q);
    }
    if (q.kind == QKind.pattern && l.pattern != null) a.gprog.answer(l.pattern!.id, ok);
    final root = q.of < 0 ? i : q.of;
    (q.of < 0 ? first : redo)[root] = ok;
    return ok;
  }

  /// the redo round: each wrong question once more, in another form
  List<QItem> redoRound({bool canHear = true}) {
    final out = <QItem>[];
    for (final e in first.entries.where((e) => !e.value)) {
      final q = items[e.key];
      final w = q.w;
      final other = switch (q.kind) {
        QKind.listen => w == null ? null : _mean(w, of: e.key),
        QKind.tone => w == null ? null : (canHear ? _listen(w, true, of: e.key) : _mean(w, of: e.key)),
        QKind.char || QKind.mean => w == null ? null : _word(w, of: e.key),
        QKind.word => w == null ? null : _mean(w, of: e.key),
        QKind.pattern => _order(text: l.trap?.right, of: e.key),
        QKind.order => _reply(l.situation, of: e.key),
        QKind.story => _order(of: e.key),
        QKind.reply => _order(text: q.task?.model.zh, of: e.key),
      };
      out.add(other ?? QItem(q.kind, w: q.w, ask: q.ask, sub: q.sub, say: q.say, opts: q.opts, ans: q.ans,
          pieces: q.pieces, task: q.task, q: q.q, of: e.key));
    }
    items.addAll(out);
    return out;
  }

  /// the score, 0–100: right the first time counts 1; the redo round only teaches (see [redoWorth])
  int get score {
    final n = first.length;
    if (n == 0) return 0;
    var s = 0.0;
    first.forEach((i, ok) => s += ok ? 1 : (redo[i] == true ? redoWorth : 0));
    return (s * 100 / n).round();
  }

  /// the part of the chapter a question checks: 0 sound, 1 character, 2 word, 3 pattern (and sentence order),
  /// 4 the story and own answers
  static int partOf(QKind k) => switch (k) {
    QKind.listen || QKind.tone => 0,
    QKind.char => 1,
    QKind.word || QKind.mean => 2,
    QKind.pattern || QKind.order => 3,
    QKind.story || QKind.reply => 4,
  };

  static const parts = 5;

  /// per part (see [partOf]): questions right in the end (first try or the redo) and questions asked
  List<(int, int)> get byPart {
    final ok = List.filled(parts, 0), n = List.filled(parts, 0);
    first.forEach((i, right) {
      final k = partOf(items[i].kind);
      n[k]++;
      if (right || redo[i] == true) ok[k]++;
    });
    return [for (var k = 0; k < parts; k++) (ok[k], n[k])];
  }

  /// the words answered wrong (both tries), for the close
  List<Word> get missed => [
    for (final e in first.entries)
      if (!e.value && redo[e.key] != true && items[e.key].w != null) items[e.key].w!,
  ];
}
