/// Dikte / Dictation (Phase 3 of "Bab Hidup", plan 5.8): hear a line of a chapter dialogue (chapters up to the
/// learner's level), then type its pinyin (tone numbers or marks, ü as v, spaces optional) or put its hanzi pieces in
/// order (`LM.pieces`). Feedback per syllable or per piece; the line's words the learner has met are graded through
/// `LM.answer`: typed pinyin on skill s (q 'l', the ear), the order on skill f (q 'c').
/// Lines: assets/data/dikte.json from mobile/tool/make_dikte.py (one syllable per hanzi, the line cut into words).
/// Nothing new is stored: a round is free practice apart from the words' grades.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show AssetBundle;

import '../data/pinyin.dart';
import '../data/words.dart';
import '../engine/learn.dart' show LM;
import 'app.dart';
import 'daily_talk.dart';
import 'practice_grade.dart';
import 'speech.dart' show isHan;

/// how a line is answered
enum DkMode { pinyin, order }

/// a syllable's mark: right, the letters right but not the tone, wrong (or missing)
enum SylMark { right, tone, wrong }

/// a round's length
const dkRoundN = 5; // PENDING-JOSH: 5 lines a round

/// how many of a round's lines come from the learner's own level (the rest from the levels below)
const dkOwnLevelShare = .6;

final _slotRe = RegExp(r'\{(\w+)\}');
final _endPunctRe = RegExp(r'[。！？!?.]+$');
final _typedPunctRe = RegExp(r'[，。？！、；：,.?!;:"“”…]');

class DikteLine {
  final String talkId;
  final int turn; // -1 = the closing line
  final int level;
  final String zh;
  final List<String> syl; // one per hanzi of [zh]
  final List<(int, String)> words; // (syllables, "level:hanzi" or "")
  final bool voice; // the recorded voice may say it (no slot filled in)
  final bool part; // one sentence of a longer line (its translation is the whole line's, so it is not shown)
  const DikteLine(this.talkId, this.turn, this.level, this.zh, this.syl, this.words, this.voice, {this.part = false});

  static DikteLine? fromJson(Object? x) {
    if (x is! List || x.length < 7) return null;
    final syl = '${x[4]}'.split(' ').where((s) => s.isNotEmpty).toList();
    final ws = <(int, String)>[
      for (final w in (x[5] as List? ?? const []))
        if (w is List && w.length == 2 && w[0] is num) ((w[0] as num).toInt(), '${w[1]}'),
    ];
    final line = DikteLine('${x[0]}', (x[1] as num).toInt(), (x[2] as num).toInt(), '${x[3]}', syl, ws, x[6] == 1);
    return line.hanzi.length == syl.length && ws.fold<int>(0, (s, w) => s + w.$1) == syl.length ? line : null;
  }

  /// the hanzi of the line, in order (each has its syllable in [syl])
  List<String> get hanzi => [
    for (final r in zh.runes)
      if (isHan(String.fromCharCode(r))) String.fromCharCode(r),
  ];

  /// the line without its end punctuation, commas as ，(what the pieces join to)
  String get body => zh.trim().replaceAll(',', '，').replaceAll(_endPunctRe, '');

  /// the words as pinyin, one token per word (the form `LM.pieces` reads)
  String get zp {
    final out = <String>[];
    var i = 0;
    for (final (n, _) in words) {
      out.add(syl.sublist(i, i + n).join());
      i += n;
    }
    return out.join(' ');
  }

  /// the line's pieces for ordering, or null when it does not cut well (commas are fine: they stay with the piece
  /// before them)
  List<String>? pieces(LM lm) {
    final b = body;
    final w = Word(l: level, n: 0, u: 0, h: b, p: '', s: const [], z: zh, zp: zp);
    return lm.pieces(w, LM.piecesMax(level), commas: true);
  }

  /// a line of several sentences cut into them (each with its own syllables and words); the recorded voice says
  /// whole lines only, so a part is said by the phone's voice
  List<DikteLine> parts() {
    final cs = zh.runes.map(String.fromCharCode).toList();
    final out = <DikteLine>[];
    var from = 0, han = 0, word = 0;
    for (var i = 0; i < cs.length; i++) {
      final end = i == cs.length - 1 || (_sentEnd.contains(cs[i]) && !_sentEnd.contains(cs[i + 1]));
      if (!end) continue;
      final part = cs.sublist(from, i + 1).join();
      final n = part.runes.where((r) => isHan(String.fromCharCode(r))).length;
      final ws = <(int, String)>[];
      var got = 0;
      while (got < n && word < words.length) {
        ws.add(words[word]);
        got += words[word++].$1;
      }
      if (got != n) return const []; // a word across a sentence end: keep the line whole
      out.add(DikteLine(talkId, turn, level, part.trim(), syl.sublist(han, han + n), ws, false, part: true));
      han += n;
      from = i + 1;
    }
    return out.length > 1 ? out : const [];
  }
}

const _sentEnd = {'。', '！', '？', '!', '?'};

/// the fewest hanzi a line (or a part of one) needs to be worth writing down
const dkMinHan = 4;

/// the most hanzi a learner types as pinyin at [level] (a longer line is cut into its sentences)
int dkMaxTyped(int level) => dkTypedBase + dkTypedPerLevel * level;
const dkTypedBase = 10, dkTypedPerLevel = 2; // PENDING-JOSH: 12 hanzi to type at HSK 1, 22 at HSK 6

/// the translation of a dialogue line, its slot filled from the first variant (as make_dikte.py fills the hanzi)
String dikteTr(DailyScenario? sc, int turn, String lang) {
  if (sc == null) return '';
  final raw = turn < 0
      ? sc.closeTrIn(lang)
      : (turn < sc.turns.length ? sc.turns[turn].trIn(lang) : '');
  final v = sc.variants.isEmpty ? const <String, DailyVariantVal>{} : sc.variants.first;
  final tr = raw.replaceAllMapped(_slotRe, (m) => v[m.group(1)]?.trIn(lang) ?? '').trim();
  // a slot at the start leaves a small first letter
  return tr.isEmpty ? tr : tr[0].toUpperCase() + tr.substring(1);
}

/// Marks each syllable of [line] for the typed [text]. The letters are lined up with the line's letters (so spaces
/// are optional and one slip costs one syllable); a tone is given by a mark or by a number after the syllable (0 or 5
/// = neutral). A neutral syllable takes any tone; 一 and 不 also take the tones they change to.
List<SylMark> markPinyin(DikteLine line, String text) {
  final n = line.syl.length;
  final inp = LM.pyParse(text.replaceAll(_typedPunctRe, ' '));
  if (inp == null || inp.letters.isEmpty) return List.filled(n, SylMark.wrong);
  final tl = inp.letters;
  // the target's letters and, for each letter, its syllable
  final sl = StringBuffer();
  final owner = <int>[];
  final start = <int>[];
  for (var k = 0; k < n; k++) {
    final p = LM.pyParse(line.syl[k])?.letters ?? '';
    start.add(sl.length);
    sl.write(p);
    for (var c = 0; c < p.length; c++) {
      owner.add(k);
    }
  }
  final s = sl.toString();
  // edit distance with a trace back: which typed letter stands for which target letter
  final rows = tl.length + 1, cols = s.length + 1;
  final d = List.generate(rows, (i) => List<int>.filled(cols, 0));
  for (var i = 0; i < rows; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j < cols; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i < rows; i++) {
    for (var j = 1; j < cols; j++) {
      final sub = d[i - 1][j - 1] + (tl[i - 1] == s[j - 1] ? 0 : 1);
      d[i][j] = math.min(sub, math.min(d[i - 1][j] + 1, d[i][j - 1] + 1));
    }
  }
  final bad = List<bool>.filled(n, false);
  final given = List<int>.filled(n, 0);
  var i = tl.length, j = s.length;
  // a typed letter with no target letter spoils the syllable before it (or the first one)
  void extra(int jj) => bad[jj > 0 ? owner[jj - 1] : 0] = true;
  while (i > 0 || j > 0) {
    if (i > 0 && j > 0 && d[i][j] == d[i - 1][j - 1] + (tl[i - 1] == s[j - 1] ? 0 : 1)) {
      if (tl[i - 1] != s[j - 1]) bad[owner[j - 1]] = true;
      final t = inp.tones[i - 1];
      if (t != null && t != 0) given[owner[j - 1]] = t;
      i--;
      j--;
    } else if (j > 0 && d[i][j] == d[i][j - 1] + 1) {
      bad[owner[j - 1]] = true;
      j--;
    } else {
      extra(j);
      i--;
    }
  }
  // erhua: a tone typed after the r (nar3) belongs to the syllable before it
  for (var k = 1; k < n; k++) {
    if (line.syl[k].toLowerCase() == 'r' && given[k] != 0 && given[k - 1] == 0) given[k - 1] = given[k];
  }
  final hz = line.hanzi;
  return [
    for (var k = 0; k < n; k++)
      if (bad[k])
        SylMark.wrong
      else if (_toneFine(tone(line.syl[k]), given[k] == 0 ? 5 : given[k], hz[k]))
        SylMark.right
      else
        SylMark.tone,
  ];
}

bool _toneFine(int want, int got, String hanzi) =>
    got == want ||
    want == 5 ||
    (hanzi == '一' && const [1, 2, 4].contains(got)) ||
    (hanzi == '不' && const [2, 4].contains(got));

/// for each word of [line]: whether all its syllables were right
List<bool> wordsRight(DikteLine line, List<SylMark> marks) {
  final out = <bool>[];
  var i = 0;
  for (final (n, _) in line.words) {
    out.add(marks.sublist(i, i + n).every((m) => m == SylMark.right));
    i += n;
  }
  return out;
}

/// for each piece of the right order: whether it was put in its place
List<bool> marksOrder(List<String> right, List<String> picked) => [
  for (var k = 0; k < right.length; k++) k < picked.length && picked[k] == right[k],
];

/// for each word of [line]: whether every piece it lies in was put in its place
List<bool> wordsInOrder(DikteLine line, List<String> right, List<bool> placed) {
  // the piece of each hanzi
  final pieceOf = <int>[];
  for (var k = 0; k < right.length; k++) {
    for (final r in right[k].runes) {
      if (isHan(String.fromCharCode(r))) pieceOf.add(k);
    }
  }
  final out = <bool>[];
  var i = 0;
  for (final (n, _) in line.words) {
    var ok = true;
    for (var c = i; c < i + n; c++) {
      if (c >= pieceOf.length || !placed[pieceOf[c]]) ok = false;
    }
    out.add(ok);
    i += n;
  }
  return out;
}

class Dikte {
  final App a;
  Dikte(this.a);

  static List<DikteLine>? _lines;
  static bool failed = false;

  /// the lines (read once from the assets)
  static Future<List<DikteLine>> load(AssetBundle bundle) async {
    if (_lines != null) return _lines!;
    try {
      final o = json.decode(await bundle.loadString('assets/data/dikte.json')) as Map;
      _lines = [
        for (final x in (o['l'] as List))
          ?DikteLine.fromJson(x),
      ];
      failed = false;
    } catch (_) {
      failed = true;
      return const [];
    }
    return _lines!;
  }

  static List<DikteLine> get lines => _lines ?? const [];

  /// a round of [n] lines of levels up to [upTo]: about [dkOwnLevelShare] of them from [upTo] itself; in [DkMode.order]
  /// only lines that cut into pieces
  List<DikteLine> round(int upTo, DkMode mode, {int n = dkRoundN, int? seed}) {
    final r = math.Random(seed ?? a.lm.now());
    final pool = candidates(upTo, mode);
    final own = pool.where((x) => x.level == upTo).toList()..shuffle(r);
    final below = pool.where((x) => x.level < upTo).toList()..shuffle(r);
    final nOwn = below.isEmpty ? n : (n * dkOwnLevelShare).round();
    final out = [...own.take(nOwn), ...below.take(n - math.min(nOwn, own.length))];
    if (out.length < n) out.addAll(own.skip(nOwn).take(n - out.length));
    return out..shuffle(r);
  }

  /// the lines (or their sentences) that suit [mode] up to [upTo]: short enough to type, or cut into pieces
  List<DikteLine> candidates(int upTo, DkMode mode) => _pools['$upTo${mode.name}'] ??= _candidates(upTo, mode);
  static final _pools = <String, List<DikteLine>>{};

  List<DikteLine> _candidates(int upTo, DkMode mode) {
    bool fits(DikteLine x) =>
        x.hanzi.length >= dkMinHan &&
        (mode == DkMode.pinyin ? x.hanzi.length <= dkMaxTyped(x.level) : x.pieces(a.lm) != null);
    return [
      for (final x in lines)
        if (x.level <= upTo)
          if (fits(x)) x else ...x.parts().where(fits),
    ];
  }

  /// the words of [line] that can be graded: HSK words up to [upTo], each once, at most [maxGradedPerLine]
  List<(int, Word)> _gradable(DikteLine line, int upTo) {
    final out = <(int, Word)>[];
    final seen = <String>{};
    for (var k = 0; k < line.words.length && out.length < maxGradedPerLine; k++) {
      final id = line.words[k].$2;
      final w = id.isEmpty ? null : a.vocab.idx[id];
      if (w == null || w.l > upTo || !seen.add(id) || !a.lm.mem.containsKey(id)) continue;
      out.add((k, w));
    }
    return out;
  }

  /// typed pinyin checked: the words' grades on skill s; returns the marks
  List<SylMark> answerPinyin(DikteLine line, String text, int upTo) {
    final m = markPinyin(line, text);
    final ok = wordsRight(line, m);
    final g = _gradable(line, upTo);
    for (final (k, w) in g) {
      gradeWord(a.lm, w, 'l', ok[k] ? Grade.good : Grade.again);
    }
    a.changed();
    return m;
  }

  /// the pieces put in order: the words' grades on skill f; returns which pieces are in their place
  List<bool> answerOrder(DikteLine line, List<String> right, List<String> picked, int upTo) {
    final placed = marksOrder(right, picked);
    final ok = wordsInOrder(line, right, placed);
    for (final (k, w) in _gradable(line, upTo)) {
      gradeWord(a.lm, w, 'c', ok[k] ? Grade.good : Grade.again);
    }
    a.changed();
    return placed;
  }
}
