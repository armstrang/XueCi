/// HSKK, speaking practice and mock tests (v1.4): the bank (assets/data/speak.json, made by tool/make_speak.py from
/// content/speak/), the levels, the limits, how an answer is marked and what is kept (xc_spk).
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

import '../data/pinyin.dart' show tone;
import '../data/words.dart';
import 'speech.dart';

/// the levels: 1 Dasar, 2 Menengah, 3 Lanjutan
const hkLevels = [1, 2, 3];

/// the parts of each level, in the paper's order (v14 · mulus, Josh: "like the real exam"): 初级 听后重复 · 听后回答 ·
/// 回答问题; 中级 听后重复 · 看图说话 (read aloud here: the app has no pictures, and says so) · 回答问题; 高级 听后复述 ·
/// 朗读 · 回答问题. Listening parts show no text until answered; read-aloud Dasar texts stay as free practice
List<String> hkKinds(int lv) => switch (lv) {
  1 => const ['r', 'p', 'a', 'q', 't'],
  2 => const ['s', 'g', 'x', 't', 'q'],
  _ => const ['s', 'g', 't', 'q', 'x'],
};

/// the mock test: how many of each part. From 13 Dec 2026 the speaking test is part of HSK 3–6 (CLEC samples, as
/// reported by SayMei / Mandarin Zone; not yet checked against the official paper): HSK 3 repeat 8 × 10 s · a sentence
/// per photo 5 × 15 s · two printed questions (3 min to prepare, 1.5 min each); HSK 5 retell 2 × 1.5 min · a story from
/// 3 photos · two questions × 2.5 min; HSK 4 retell 2 × 40 s · a story from 3 photos (2 min) · two questions × 2 min.
/// The photos are the app's own ink drawings
List<(String, int)> hkPaper(int lv) => switch (lv) {
  1 => const [('r', 8), ('p', 5), ('q', 2)],
  2 => const [('s', 2), ('g', 1), ('q', 2)],
  _ => const [('s', 2), ('g', 1), ('q', 2)],
};

/// a part heard, not read: no text until it is answered
bool hkHeard(String k) => k == 'r' || k == 'x' || k == 's' || k == 'a';

/// the HSK band each level follows (what the learner's realm opens)
String hkBand(int lv) => const ['', 'HSK 3', 'HSK 4', 'HSK 5–6'][lv];

/// a learner at HSK 1–3 opens Dasar; HSK 4 adds Menengah; HSK 5 and up, Lanjutan
int hkOpen(int hskLevel) => hskLevel <= 3 ? 1 : (hskLevel == 4 ? 2 : 3);

/// seconds to answer one item (a text read aloud: by its length, about 1.6 characters a second plus a margin)
int hkAnswerSec(String k, int lv, {int chars = 0}) => switch (k) {
  'r' => 10,
  'p' => 15,
  'g' => lv == 2 ? 120 : 150,
  'x' => 15,
  'a' => 15,
  's' => lv == 2 ? 45 : 90,
  't' => math.max(45, (chars / 1.6).round() + 20),
  _ => const [0, 90, 120, 150][lv],
};

/// seconds to get ready before answering a question (the paper's); a retell plays its text first instead
int hkPrepSec(String k, int lv) => k == 'q' ? (lv == 1 ? 180 : 210) : (k == 't' ? 30 : (k == 'g' ? 60 : 0));

/// one item of the bank
class SpkItem {
  final int lv;
  final String k; // r repeat, s retell, t read aloud, q question, x extra repeat practice, p a sentence about a picture
  final int i;
  final String zh;
  final String py;
  final List<String> kw;
  final Map<String, String> tr;
  final Word? w;
  final String img; // the picture of a 'p' item, or a 'g' story's pictures (space between), in assets/scenes
  const SpkItem(this.lv, this.k, this.i, this.zh, this.py, this.kw, this.tr, this.w, [this.img = '']);
  String get id => '$lv$k$i';
  int get chars => zh.runes.map(String.fromCharCode).where(isHan).length;
  String trIn(String lang) => w != null ? (w!.t[lang] ?? w!.t['id'] ?? '') : (tr[lang] ?? tr['en'] ?? '');
}

class SpkBank {
  final Map<int, Map<String, List<SpkItem>>> by;
  SpkBank(this.by);

  List<SpkItem> of(int lv, String k) => by[lv]?[k] ?? const [];

  static Future<SpkBank> load(AssetBundle bundle, Vocab v) async =>
      parse(json.decode(await bundle.loadString('assets/data/speak.json')) as Map, v);

  static SpkBank parse(Map j, Vocab v) {
    final out = <int, Map<String, List<SpkItem>>>{};
    final L = j['L'] as List;
    for (var li = 0; li < L.length; li++) {
      final lv = li + 1;
      final m = <String, List<SpkItem>>{};
      (L[li] as Map).forEach((k, items) {
        final list = <SpkItem>[];
        for (final raw in items as List) {
          final o = raw as Map;
          final i = list.length;
          if (o['w'] != null) {
            final w = v.idx[o['w']];
            if (w == null || w.z.isEmpty) continue;
            final py = (w.zp ?? '').replaceAll(RegExp(r'[{}]'), '');
            list.add(SpkItem(lv, k as String, i, w.z, py, const [], const {}, w));
          } else {
            list.add(SpkItem(
              lv,
              k as String,
              i,
              o['zh'] as String,
              (o['py'] as String?) ?? '',
              [for (final x in (o['kw'] as List?) ?? const []) '$x'],
              {for (final e in ((o['tr'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
              null,
              '${o['img'] ?? ''}',
            ));
          }
        }
        m[k as String] = list;
      });
      out[lv] = m;
    }
    return SpkBank(out);
  }
}

final _pyWordSplitRe = RegExp(r"[\s,.?!:;\u0022…—()'-]+");

/// Splits a sentence's pinyin string into one syllable per hanzi; null if misaligned.
List<String>? hanSyls(String zh, String py) {
  if (py.trim().isEmpty) return null;
  final words = py.split(_pyWordSplitRe).where((w) => w.isNotEmpty);
  final syls = [for (final w in words) ..._splitWord(w)];
  final han = zh.runes.map(String.fromCharCode).where(isHan).length;
  if (syls.length != han) return null;
  return syls;
}

/// the written tone of each hanzi of [zh], from its pinyin (1–4, 5 neutral); null when they don't line up.
@visibleForTesting
List<int>? hanTones(String zh, String py) {
  final syls = hanSyls(zh, py);
  if (syls == null) return null;
  return [for (final s in syls) tone(s)];
}

const _vowels = 'aeiouüāáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜAEIOUĀÁǍÀĒÉĚÈĪÍǏÌŌÓǑÒŪÚǓÙ';
const _initials = [
  'zh', 'ch', 'sh', 'b', 'p', 'm', 'f', 'd', 't', 'n', 'l', 'g', 'k', 'h', 'j', 'q', 'x', 'r', 'z', 'c', 's', 'y', 'w',
];

List<String> _splitWord(String w) {
  final s = w.toLowerCase();
  final out = <String>[];
  var i = 0;
  while (i < s.length) {
    var j = i;
    for (final ini in _initials) {
      if (s.startsWith(ini, i)) {
        j = i + ini.length;
        break;
      }
    }
    var k = j;
    while (k < s.length && _vowels.contains(s[k])) {
      k++;
    }
    if (k == j) {
      if (s.substring(i) == 'r' && out.isNotEmpty) {
        out.add('r');
        break;
      }
      if (out.isNotEmpty) {
        out[out.length - 1] += s.substring(i, k + 1);
      } else {
        out.add(s.substring(i, k + 1));
      }
      i = k + 1;
      continue;
    }
    var e = k;
    if (j == i && k == j + 1 && 'eēéěè'.contains(s[j]) && e < s.length && s[e] == 'r' && (e + 1 >= s.length || !_vowels.contains(s[e + 1]))) {
      out.add(w.substring(i, e + 1));
      i = e + 1;
      continue;
    }
    if (s.startsWith('ng', e) && (e + 2 >= s.length || !_vowels.contains(s[e + 2]))) {
      e += 2;
    } else if (e < s.length && s[e] == 'n' && (e + 1 >= s.length || !_vowels.contains(s[e + 1]))) {
      e += 1;
    }
    out.add(w.substring(i, e));
    i = e;
  }
  return out;
}

// ------------------------------------------------------------------ marking an answer
class TalkScore {
  final int score; // 0–100
  final List<String> hit, miss;
  final int chars; // hanzi heard
  final int cpm; // hanzi a minute
  final int band; // different words of the level's band (or above) heard
  final String heard; // best hypothesis text used
  const TalkScore(this.score, this.hit, this.miss, this.chars, this.cpm, this.band, [this.heard = '']);
}

/// Does [heard] contain [word], allowing toned homophones (exact match preferred for 1-char keywords to reduce
/// false hits like 其实 → 骑).
bool saysWord(String heard, String word, CharSounds cs) {
  final h = hanDigits(heard).runes.map(String.fromCharCode).where(isHan).map(normHan).toList();
  final w = word.runes.map(String.fromCharCode).map(normHan).toList();
  if (w.isEmpty) return false;
  if (w.length == 1) {
    // For single-character keywords, accept exact match first; only accept homophone if not inside a common compound.
    if (h.contains(w[0])) return true;
  }
  for (var i = 0; i + w.length <= h.length; i++) {
    var ok = true;
    for (var j = 0; j < w.length; j++) {
      if (!cs.same(w[j], h[i + j], 'n')) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}

/// Counts distinct vocabulary words at or above the level's band (`l >= lo`) so using higher-HSK words is rewarded
/// rather than penalized.
int bandWords(String heard, int lv, Vocab v) {
  final lo = lv == 1 ? 3 : (lv == 2 ? 4 : 5);
  final h = hanDigits(heard).runes.map(String.fromCharCode).where(isHan).map(normHan).join();
  final found = <String>{};
  var i = 0;
  while (i < h.length) {
    var step = 1;
    for (var k = math.min(4, h.length - i); k >= 1; k--) {
      final w = h.substring(i, i + k);
      final l = v.levelOf(w);
      if (l != null) {
        if (l >= lo) found.add(w);
        step = k;
        break;
      }
    }
    i += step;
  }
  return found.length;
}

/// Computes effective non-repetitive character count so looping "我觉得很好" 15× cannot game the length score.
double _effectiveChars(List<String> han) {
  if (han.length <= 8) return han.length.toDouble();
  final bigrams = <String>{};
  for (var i = 0; i < han.length - 1; i++) {
    bigrams.add('${han[i]}${han[i + 1]}');
  }
  final diversity = (bigrams.length / (han.length - 1)).clamp(0.25, 1.0);
  // Natural Mandarin speech has bigram diversity ~0.75-0.98; spammy repetition drops below 0.55.
  final factor = diversity >= 0.65 ? 1.0 : (diversity / 0.65);
  return han.length * factor;
}

/// Marks a retell or an answer: keywords, effective length, and band+ vocabulary.
TalkScore scoreTalk(String heard0, SpkItem it, int secs, CharSounds cs, Vocab v) {
  final heard = hanDigits(heard0);
  final han = heard.runes.map(String.fromCharCode).where(isHan).map(normHan).toList();
  final chars = han.length;
  final hit = [for (final k in it.kw) if (saysWord(heard, k, cs)) k];
  final miss = [for (final k in it.kw) if (!hit.contains(k)) k];
  final band = bandWords(heard, it.lv, v);
  // For retells (#S), scale want to the actual source text length (Lanjutan #S texts are 87-113 hanzi, not 120+).
  final baseWant = it.k == 'a' || it.k == 'p'
      ? 8
      : (it.k == 's' ? (it.lv == 2 ? 60 : 120) : (it.k == 'g' ? (it.lv == 2 ? 90 : 140) : const [0, 50, 100, 160][it.lv]));
  final want = it.k == 's' && it.chars > 0 ? math.min(baseWant, math.max(15, (it.chars * 0.85).round())) : baseWant;
  final effChars = _effectiveChars(han);
  final len = math.min(1.0, effChars / want);
  final rich = math.min(1.0, band / const [0, 3, 4, 6][it.lv]);
  final kw = it.kw.isEmpty
      ? len
      : it.k == 'q' || it.k == 'g'
      ? math.min(1.0, hit.length / math.min(it.kw.length, it.k == 'g' ? 4 : 3).clamp(1, 4))
      : it.k == 'a' || it.k == 'p'
      ? math.min(1.0, hit.length / math.min(it.kw.length, 2).clamp(1, 2))
      : hit.length / it.kw.length;
  // a short answer to a heard question: answering it (its words) counts most, a whole short sentence next
  final s = it.k == 'a' || it.k == 'p'
      ? .6 * kw + .3 * len + .1 * rich
      : it.k == 's'
      ? .5 * kw + .35 * len + .15 * rich
      : .4 * len + .35 * kw + .25 * rich;
  final cpm = secs <= 0 ? 0 : (chars * 60 / secs).round();
  return TalkScore((s * 100).round().clamp(0, 100), hit, miss, chars, cpm, band, heard0);
}

/// Evaluates all N-best ASR hypotheses and picks the highest-scoring reading.
TalkScore scoreTalkBest(List<String> guesses, SpkItem it, int secs, CharSounds cs, Vocab v) {
  if (guesses.isEmpty) return scoreTalk('', it, secs, cs, v);
  TalkScore? best;
  for (final g in guesses) {
    final s = scoreTalk(g, it, secs, cs, v);
    if (best == null || s.score > best.score || (s.score == best.score && s.hit.length > best.hit.length)) {
      best = s;
    }
  }
  return best!;
}

// ------------------------------------------------------------------ the mock test
class HkTask {
  final SpkItem it;
  String heard = '';
  int score = 0;
  int secs = 0;
  SpeakResult? said;
  TalkScore? talk;
  bool done = false;
  HkTask(this.it);
}

class HkMock {
  final int lv;
  final List<HkTask> tasks;
  int i = 0;
  final int startedAt;
  HkMock(this.lv, this.tasks, this.startedAt);

  Map<String, int> partScores() {
    final out = <String, int>{};
    for (final (k, _) in hkPaper(lv)) {
      final ts = tasks.where((t) => t.it.k == k).toList();
      if (ts.isEmpty) continue;
      out[k] = (ts.fold<int>(0, (a, t) => a + t.score) / ts.length).round();
    }
    return out;
  }

  int total() {
    final p = partScores();
    return p.isEmpty ? 0 : (p.values.fold<int>(0, (a, b) => a + b) / p.length).round();
  }
}

class SpkLog {
  Map<String, dynamic> j;
  SpkLog(Object? raw) : j = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};

  List<List<dynamic>> get mocks => [for (final x in (j['m'] as List?) ?? const []) if (x is List) x];
  Map<String, dynamic> get _n => j['n'] is Map ? Map<String, dynamic>.from(j['n'] as Map) : <String, dynamic>{};
  Map<String, dynamic> get _c => j['c'] is Map ? Map<String, dynamic>.from(j['c'] as Map) : <String, dynamic>{};

  int count(int lv, String k) => ((_c['$lv$k'] as num?) ?? 0).toInt();
  int countLevel(int lv) => [for (final k in const ['r', 's', 't', 'q', 'x', 'a', 'p', 'g']) count(lv, k)].fold(0, (a, b) => a + b);

  void counted(int lv, String k) {
    final c = _c;
    c['$lv$k'] = count(lv, k) + 1;
    j['c'] = c;
  }

  /// the item a practice of [list] would start with now (without moving the walk on)
  SpkItem? peek(List<SpkItem> list) {
    if (list.isEmpty) return null;
    final key = 'p${list.first.lv}${list.first.k}';
    final order = [for (var i = 0; i < list.length; i++) i]..shuffle(math.Random(list.length * 31 + list.first.lv));
    final at = ((_n[key] as num?) ?? 0).toInt();
    return list[order[at % list.length]];
  }

  List<SpkItem> take(List<SpkItem> list, int n, {bool mock = false}) {
    if (list.isEmpty) return const [];
    final key = '${mock ? 'm' : 'p'}${list.first.lv}${list.first.k}';
    final order = [for (var i = 0; i < list.length; i++) i]..shuffle(math.Random(list.length * 31 + list.first.lv));
    if (mock) order.setAll(0, order.reversed.toList());
    final nn = _n;
    var at = ((nn[key] as num?) ?? 0).toInt();
    final out = <SpkItem>[];
    for (var k = 0; k < math.min(n, list.length); k++) {
      out.add(list[order[at % list.length]]);
      at++;
    }
    nn[key] = at % list.length;
    j['n'] = nn;
    return out;
  }

  /// v14 · hidup: one spoken answer of [day] (any speaking practice: HSKK, shadowing, a conversation) with its score
  /// 0–100; kept as d: {day: [answers, sum of scores]} for the last 30 days
  void spoke(int day, int score) {
    final d = j['d'] is Map ? Map<String, dynamic>.from(j['d'] as Map) : <String, dynamic>{};
    final cur = d['$day'] is List ? d['$day'] as List : const [0, 0];
    d['$day'] = [(cur[0] as num).toInt() + 1, (cur[1] as num).toInt() + score.clamp(0, 100)];
    final keep = d.keys.map(int.tryParse).whereType<int>().toList()..sort();
    for (final k in keep.take(math.max(0, keep.length - 30))) {
      d.remove('$k');
    }
    j['d'] = d;
  }

  /// answers and their mean score per day, the last [n] days up to [today] (oldest first)
  List<(int, int)> days(int today, {int n = 7}) {
    final d = j['d'] is Map ? j['d'] as Map : const {};
    return [
      for (var i = n - 1; i >= 0; i--)
        if (d['${today - i}'] case [final num c, final num sum] when c > 0) (c.toInt(), (sum / c).round()) else (0, 0),
    ];
  }

  void saveMock(HkMock m, int now) {
    final list = [
      ...mocks,
      [now, m.lv, m.total(), m.partScores()],
    ];
    j['m'] = list.length > 50 ? list.sublist(list.length - 50) : list;
  }

  static Map<String, dynamic>? clean(Object? raw) {
    if (raw is! Map) return null;
    final out = <String, dynamic>{};
    final m = raw['m'];
    if (m is List) {
      out['m'] = [
        for (final x in m)
          if (x is List && x.length >= 4 && x[0] is num && x[1] is num && hkLevels.contains(x[1]) && x[2] is num && x[3] is Map)
            [x[0], x[1], x[2], {for (final e in (x[3] as Map).entries) if (e.value is num) '${e.key}': e.value}],
      ];
    }
    for (final key in const ['n', 'c']) {
      final v = raw[key];
      if (v is Map) {
        out[key] = {
          for (final e in v.entries)
            if (e.value is num) '${e.key}': (e.value as num).toInt(),
        };
      }
    }
    final d = raw['d'];
    if (d is Map) {
      out['d'] = {
        for (final e in d.entries)
          if (int.tryParse('${e.key}') != null &&
              e.value is List &&
              (e.value as List).length == 2 &&
              (e.value as List).every((x) => x is num))
            '${e.key}': [((e.value as List)[0] as num).toInt(), ((e.value as List)[1] as num).toInt()],
      };
    }
    return out;
  }
}
