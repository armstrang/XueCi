/// The engine's records: a word's memory states (xc_mem), the answer log (xc_log/xc_logA) and the items of a run.
library;

import '../data/words.dart';
import 'js.dart';

/// xc_mem entry: {w:[d,s,t], m|f|s:[d,s,t,lastGrade,timesRight], i:firstSeen, L:1 legacy unconfirmed|2 confirmed,
/// p:1 first seen in exam practice, k: first time solid}
class Mem {
  List<double> w; // empty only while a first answer is being recorded
  int i;
  int? L;
  int? p;
  int? k;
  List<double>? m, f, s;

  Mem({List<double>? w, required this.i, this.L, this.p, this.k, this.m, this.f, this.s}) : w = w ?? [];

  List<double>? sk(String key) => key == 'm' ? m : (key == 'f' ? f : (key == 's' ? s : null));
  void setSk(String key, List<double> v) {
    if (key == 'm') {
      m = v;
    } else if (key == 'f') {
      f = v;
    } else if (key == 's') {
      s = v;
    }
  }

  Mem clone() => Mem(
    w: List.of(w),
    i: i,
    L: L,
    p: p,
    k: k,
    m: m == null ? null : List.of(m!),
    f: f == null ? null : List.of(f!),
    s: s == null ? null : List.of(s!),
  );

  Map<String, Object?> toJson() => {
    'w': w,
    'i': i,
    'm': ?m,
    'f': ?f,
    's': ?s,
    'L': ?L,
    'p': ?p,
    'k': ?k,
  };
}

/// one answer: [t, id, type, grade 1–4, tenths of a second, wrong pick id|0, flags]
/// flags: 1 unchecked claim, 2 said "I know", 4 sure but wrong, 8 exam practice or breakthrough, 16 placement test,
/// 32 translation shown before answering
class LogE {
  final int t;
  final String id;
  final String q;
  final int g;
  final int ms;
  final String? x;
  final int f;
  const LogE(this.t, this.id, this.q, this.g, this.ms, this.x, this.f);

  static LogE? fromJson(Object? a) {
    if (a is! List || a.length < 5) return null;
    final t = a[0], id = a[1], q = a[2];
    if (t is! num || id is! String || q is! String) return null;
    final x = a.length > 5 ? a[5] : null;
    return LogE(
      t.toInt(),
      id,
      q,
      i32(a[3]),
      i32(a[4]),
      x is String && x.isNotEmpty ? x : null,
      a.length > 6 ? i32(a[6]) : 0,
    );
  }

  List<Object> toJson() => [t, id, q, g, ms, x ?? 0, f];
}

/// the material of one question: options (words, or tone variants of the pinyin) and the right one
class QMat {
  final List<Word>? words;
  final List<List<String>>? tones;
  final int ans;
  final bool typed;
  final List<String>? parts; // sentence building: the pieces, shuffled
  const QMat({this.words, this.tones, this.ans = -1, this.typed = false, this.parts});
}

/// One step of a run (Cards, Quiz, today's session, a test). The engine fills in what it chooses; the screens keep
/// their own state of the item in the fields after the divider.
class Item {
  final String k; // 'card' or 'q'
  final Word d;
  String? q; // m f s l c p t (cm cs for card checks); HSK simulation only: ls lt lj wh wo
  bool isNew;
  String? part; // HSK simulation part: listen / read / write
  String? strike; // tribulation strike
  int? limit; // seconds (timed strike)
  int? l; // level the question tests (placement, tribulation)
  List<Word>? words;
  List<List<String>>? tones;
  List<String>? parts;
  int ans = -1;
  bool typed = false;
  String? r; // test answer: ok / ng / idk
  bool? ok;

  // ---- screen state ----
  String? st; // card: front / check / back
  String? res; // card result
  bool done = false;
  bool hint = false;
  int? pick;
  int t0 = 0;
  int ms = 0;
  String? typedText;
  Object? extra;
  QMat? check; // card quick check
  String? checkQ;
  bool again = false;
  bool heard = false;
  bool timedOut = false;
  Object? alt;
  int plays = 0; // the simulation's listening: times the sentence was played

  Item.card(this.d, {this.isNew = false}) : k = 'card';
  Item.q(this.d, String this.q, {this.part, this.strike, this.l, this.limit}) : k = 'q', isNew = false;

  void apply(QMat m) {
    words = m.words;
    tones = m.tones;
    ans = m.ans;
    typed = m.typed;
    parts = m.parts;
  }

  /// a fresh copy for asking the same word again later in the run
  Item copy() {
    final c = k == 'card' ? Item.card(d, isNew: isNew) : Item.q(d, q!, part: part, strike: strike, l: l, limit: limit);
    c.again = true;
    return c;
  }
}

// ---------------------------------------------------------------- saving without re-encoding (v2.0.7)
// Every answer saves xc_log and, a moment later, xc_mem. Encoding the whole log and every word's memory again each
// time took tens of milliseconds for long-time learners, right while the next card moves in. These helpers keep each
// entry's JSON and encode only entries that are new or changed. The text is exactly what jsJson of the whole value
// gives (model_enc_test checks it), so the saved files do not change.

final _logEnc = Expando<String>('logEnc');

/// jsJson(log.map((e) => e.toJson()).toList()), reusing each entry's text (a LogE never changes)
String encodeLog(List<LogE> log) {
  if (log.isEmpty) return '[]';
  final b = StringBuffer('[');
  for (var i = 0; i < log.length; i++) {
    if (i > 0) b.write(',');
    final e = log[i];
    b.write(_logEnc[e] ??= jsJson(e.toJson()));
  }
  b.write(']');
  return b.toString();
}

/// what a Mem held when its text was made: the text is reused while every field is still the same
class _MemEnc {
  final List<double> w;
  final int i;
  final int? L, p, k;
  final List<double>? m, f, s;
  final String text;
  _MemEnc(Mem e, this.text)
    : w = List.of(e.w),
      i = e.i,
      L = e.L,
      p = e.p,
      k = e.k,
      m = e.m == null ? null : List.of(e.m!),
      f = e.f == null ? null : List.of(e.f!),
      s = e.s == null ? null : List.of(e.s!);

  static bool _eq(List<double>? a, List<double>? b) {
    if (a == null || b == null) return a == null && b == null;
    if (a.length != b.length) return false;
    for (var j = 0; j < a.length; j++) {
      if (a[j] != b[j]) return false; // NaN never equals: such an entry is simply encoded again
    }
    return true;
  }

  bool same(Mem e) =>
      i == e.i && L == e.L && p == e.p && k == e.k && _eq(w, e.w) && _eq(m, e.m) && _eq(f, e.f) && _eq(s, e.s);
}

final _memEnc = Expando<_MemEnc>('memEnc');

/// jsJson(mem.map((k, v) => MapEntry(k, v.toJson()))), encoding again only the words whose memory changed
String encodeMem(Map<String, Mem> mem) {
  if (mem.isEmpty) return '{}';
  final b = StringBuffer('{');
  var first = true;
  mem.forEach((id, e) {
    if (!first) b.write(',');
    first = false;
    var c = _memEnc[e];
    if (c == null || !c.same(e)) {
      c = _MemEnc(e, jsJson(e.toJson()));
      _memEnc[e] = c;
    }
    b
      ..write(jsJson(id))
      ..write(':')
      ..write(c.text);
  });
  b.write('}');
  return b.toString();
}

class _NumsEnc {
  final List<num> v;
  final String text;
  _NumsEnc(List<num> src, this.text) : v = List.of(src);
  bool same(List<num> e) {
    if (e.length != v.length) return false;
    for (var j = 0; j < v.length; j++) {
      final a = v[j], b = e[j];
      if (a != b || (a is int) != (b is int)) return false; // 1 and 1.0 can print differently
    }
    return true;
  }
}

final _numsEnc = Expando<_NumsEnc>('numsEnc');

/// jsJson(stats) for mm_stats (word id → a short list of numbers), encoding again only the rows that changed
String encodeNumRows(Map<String, List<num>> rows) {
  if (rows.isEmpty) return '{}';
  final b = StringBuffer('{');
  var first = true;
  rows.forEach((id, e) {
    if (!first) b.write(',');
    first = false;
    var c = _numsEnc[e];
    if (c == null || !c.same(e)) {
      c = _NumsEnc(e, jsJson(e));
      _numsEnc[e] = c;
    }
    b
      ..write(jsJson(id))
      ..write(':')
      ..write(c.text);
  });
  b.write('}');
  return b.toString();
}
