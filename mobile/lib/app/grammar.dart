/// The grammar book (v1.6, Josh: a page and practice for the grammar of every level, in step with the tests).
/// The points follow the official HSK 3.0 grammar syllabus (content/grammar, made into assets/data/grammar.json by
/// tool/make_grammar.py); the advanced band's points are sealed in s0.bin and join when the gate opens.
/// Progress per point is an FSRS state kept in `xc_gram` {id: [d, s, t, n, right]}; a point is "held" once its
/// stability reaches 10 days after 3+ spaced answers.
library;

import 'dart:convert';
import 'dart:io' show ZLibDecoder;
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/services.dart' show AssetBundle;

import '../data/store.dart';
import '../data/words.dart';
import '../engine/fsrs.dart' as fsrs;
import '../engine/js.dart';
import '../engine/learn.dart';
import '../engine/model.dart';

/// categories, in the order the page shows them (v1.6.1: the everyday ones first)
const gramCats = ['S', 'U', 'P', 'N', 'A', 'R', 'C', 'V', 'K', 'F', 'W', 'E'];

/// the books (v1.8, Josh: one button each): HSK 3.0, HSK 2.0, BCT (A, B), YCT
const gramBooks = ['h3', 'h2', 'bct', 'yct'];

String gramBookLv(String b, int l) => switch (b) {
  'bct' => 'BCT ${l == 1 ? 'A' : 'B'}',
  'yct' => 'YCT $l',
  _ => l >= 7 ? 'HSK $l–${l + 2}' : 'HSK $l',
};

String gramBookName(String b) => const {'h3': 'HSK 3.0', 'h2': 'HSK 2.0', 'bct': 'BCT', 'yct': 'YCT'}[b] ?? b;

Map<String, String>? _m(Object? o) => o is Map ? o.map((k, v) => MapEntry('$k', '$v')) : null;

class GPart {
  final String t, py;
  final Map<String, String>? g;
  final bool key;
  GPart(this.t, this.py, this.g, this.key);
}

class GTok {
  final String h, py;
  final int slot;
  final Map<String, String>? g;
  GTok(this.h, this.py, this.slot, this.g);
  bool get punct => py.isEmpty && g == null;
}

class GEx {
  final String z, py;
  final Map<String, String> tr;
  final List<GTok> w;
  String c = '';
  GEx(this.z, this.py, this.tr, this.w);
}

class GOwn {
  final String zh, py;
  final Map<String, String> tr;
  GOwn(this.zh, this.py, this.tr);
}

class GPoint {
  final String id, cat, zh, formula;
  final int l;
  final List<String> keys;
  final List<String> blk; // longer compound words containing a key that should NOT match this point
  final RegExp? m;
  final Map<String, String> x;
  final List<Word> ex, pool;
  final List<GOwn> own;
  late final List<String> _sortedKeys = [...keys]..sort((a, b) => b.length - a.length);
  late final List<String> _multiKeys = _sortedKeys.where((k) => k.length > 1).toList();

  GPoint(
    this.id,
    this.l,
    this.cat,
    this.zh,
    this.formula,
    this.keys,
    this.m,
    this.x,
    this.ex,
    this.pool,
    this.own, [
    this.blk = const [],
  ]);

  Map<String, String> n = const {};
  String npy = '';
  int t = 10;
  Map<String, int> v = const {};
  bool nh = false;
  int ord = 0;

  int? lvIn(String b) => b == 'h3' ? (nh ? null : l) : v[b];
  List<GPart> parts = const [];
  List<String> seps = const [];
  Map<String, String>? warn;
  Map<String, String>? use;
  List<GEx> eg = const [];

  String text(String lang) => x[lang] ?? x['en'] ?? '';
  String title(String lang) => n[lang] ?? n['en'] ?? zh;

  List<GEx> egFor(String book) {
    const first = {'bct': 'w', 'yct': 'y'};
    final f = first[book];
    if (f == null) return eg;
    if (book == 'bct') {
      final w = eg.where((e) => e.c == 'w').toList();
      return w.isEmpty ? eg : w;
    }
    return [...eg.where((e) => e.c == f), ...eg.where((e) => e.c != f)];
  }

  bool get practisable => pool.isNotEmpty || own.isNotEmpty;

  /// Masks blocking compound words in [z] without splitting any multi-char key of this point.
  String _masked(String z) {
    if (blk.isEmpty) return z;
    final units = z.codeUnits;
    final out = List<int>.of(units);
    final len = z.length;
    var i = 0;
    while (i < len) {
      String? hitKey;
      for (final k in _multiKeys) {
        if (z.startsWith(k, i)) {
          hitKey = k;
          break;
        }
      }
      if (hitKey != null) {
        i += hitKey.length;
        continue;
      }
      String? hitBlk;
      for (final w in blk) {
        if (z.startsWith(w, i)) {
          hitBlk = w;
          break;
        }
      }
      if (hitBlk != null) {
        for (var j = i; j < i + hitBlk.length; j++) {
          out[j] = 0x25A1; // '□'
        }
        i += hitBlk.length;
        continue;
      }
      i++;
    }
    return String.fromCharCodes(out);
  }

  /// True when [z] genuinely exhibits this grammar point outside blocking compound words.
  bool fits(String z) {
    if (keys.isEmpty && m == null) return false;
    final masked = _masked(z);
    if (keys.isNotEmpty && !keys.any(masked.contains)) return false;
    return m == null || m!.hasMatch(masked);
  }

  /// Finds the exact standalone `(key, startIndex)` to blank in [z], never blanking inside compounds like 现在/今天/这个.
  (String, int)? keySpanIn(String z) {
    final masked = _masked(z);
    for (final k in _sortedKeys) {
      final idx = masked.indexOf(k);
      if (idx >= 0) return (k, idx);
    }
    // Fallback to unmasked if an own-example uses an affix or edge case.
    for (final k in _sortedKeys) {
      final idx = z.indexOf(k);
      if (idx >= 0) return (k, idx);
    }
    return null;
  }

  String? keyIn(String z) => keySpanIn(z)?.$1;
}

class GBook {
  final List<GPoint> pts = [];
  final Map<String, GPoint> byId = {};
  final Map<int, List<GPoint>> _levelCache = {};
  final Map<String, List<GPoint>> _bookCache = {};
  List<int>? _levelsCache;

  void _clearCaches() {
    _levelCache.clear();
    _bookCache.clear();
    _levelsCache = null;
  }

  /// the HSK 3.0 book's points of a level (cached)
  List<GPoint> level(int l) => _levelCache.putIfAbsent(l, () => pts.where((p) => p.l == l && !p.nh).toList());

  List<int> get levels => _levelsCache ??= (pts.where((p) => !p.nh).map((p) => p.l).toSet().toList()..sort());

  /// a book's points of a level, in learning order (cached)
  List<GPoint> inBook(String b, int l) => _bookCache.putIfAbsent('$b:$l', () {
    final out = pts.where((p) => p.lvIn(b) == l).toList();
    jsSort(out, (a, c) => a.t != c.t ? a.t - c.t : a.ord - c.ord);
    return out;
  });

  List<int> levelsOf(String b) =>
      b == 'h3' ? levels : (pts.map((p) => p.v[b]).whereType<int>().toSet().toList()..sort());

  void _add(List raw, Vocab v) {
    for (final o in raw.cast<Map>()) {
      Word? w(Object? id) => v.idx[id as String];
      final p = GPoint(
        o['id'] as String,
        (o['l'] as num).toInt(),
        o['c'] as String,
        o['zh'] as String,
        o['f'] as String,
        (o['k'] as List).cast<String>(),
        o['m'] == null ? null : RegExp(o['m'] as String),
        (o['x'] as Map).cast<String, String>(),
        [for (final id in o['ex'] as List) ?w(id)],
        [for (final id in o['pool'] as List) ?w(id)],
        [
          for (final e in (o['own'] as List?) ?? const [])
            GOwn(
              (e as List)[0] as String,
              e[1] as String,
              {'id': e[2] as String, 'en': e[3] as String, 'th': e[4] as String, 'vi': e[5] as String},
            ),
        ],
        ((o['blk'] as List?) ?? const []).cast<String>(),
      );
      final nm = _m(o['n']);
      if (nm != null) {
        p.npy = nm.remove('py') ?? '';
        p.n = nm;
      }
      p.parts = [
        for (final q in (o['fp'] as List?) ?? const [])
          GPart('${(q as Map)['t']}', '${q['py'] ?? ''}', _m(q['g']), q['k'] == true),
      ];
      p.seps = ((o['fx'] as List?) ?? const []).cast<String>();
      p.warn = _m(o['w']);
      p.use = _m(o['u']);
      p.t = (o['t'] as num?)?.toInt() ?? 10;
      p.v = {for (final e in ((o['v'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()};
      p.nh = o['nh'] == 1;
      p.eg = [
        for (final e in (o['eg'] as List?) ?? const [])
          GEx('${(e as Map)['z']}', '${e['py']}', _m(e['tr']) ?? const {}, [
            for (final w in e['w'] as List) GTok('${(w as List)[0]}', '${w[1]}', (w[2] as num).toInt(), _m(w[3])),
          ])..c = '${e['c'] ?? ''}',
      ];
      if (byId.containsKey(p.id)) continue;
      p.ord = pts.length;
      pts.add(p);
      byId[p.id] = p;
    }
    _clearCaches();
  }

  static Future<GBook> load(AssetBundle bundle, Vocab v) async {
    final b = GBook();
    Map decoded;
    try {
      final bytes = (await bundle.load('assets/data/grammar.bin')).buffer.asUint8List();
      decoded = await Isolate.run(() => json.decode(utf8.decode(ZLibDecoder().convert(bytes))) as Map);
    } catch (_) {
      final raw = await bundle.loadString('assets/data/grammar.json');
      decoded = await Isolate.run(() => json.decode(raw) as Map);
    }
    b._add(decoded['pts'] as List, v);
    return b;
  }

  void addBand(List? raw, Vocab v) {
    if (raw != null) _add(raw, v);
  }

  List<GPoint> pointsIn(String z, int l) => [
    for (final p in level(l))
      if (p.fits(z)) p,
  ];
}

/// progress per point (xc_gram)
class GProg {
  final Store ls;
  final LM lm;
  Map<String, List<num>> j = {};
  final Map<String, (int day, double baseS)> _dayBase = {};

  int now() => lm.now();
  GProg(this.ls, this.lm) {
    restore(ls.get('xc_gram', null), save: false);
  }

  void answer(String id, bool ok) {
    final t = now();
    final day = lm.dayOf(t);
    final cur = j[id];
    final st = cur == null ? null : [cur[0].toDouble(), cur[1].toDouble(), cur[2].toDouble()];
    final s = lm.step(st, ok ? 3 : 1, t);
    var s1 = s[1];
    // Prevent same-day cramming (8-question runs on one point) from pushing stability arbitrarily past 10d ("held"):
    // allow at most +0.5d total stability gain within a single study day.
    if (ok && st != null && lm.sameDay(t, st[2])) {
      final rec = _dayBase[id];
      final base = (rec != null && rec.$1 == day) ? rec.$2 : st[1];
      _dayBase[id] = (day, base);
      s1 = math.min(s1, base + 0.5);
    } else if (ok) {
      _dayBase[id] = (day, s1);
    } else {
      _dayBase.remove(id);
    }
    j[id] = [LM.r2(s[0]), LM.r3(s1), jsRound(s[2]), (cur?[3] ?? 0) + 1, (cur?[4] ?? 0) + (ok ? 1 : 0)];
    ls.set('xc_gram', j);
  }

  int n(String id) => (j[id]?[3] ?? 0).toInt();
  double stab(String id) => (j[id]?[1] ?? 0).toDouble();

  double recall(String id) {
    final v = j[id];
    if (v == null || v[1] <= 0) return 0;
    return fsrs.rt((now() - v[2]) / 1440, v[1].toDouble(), lm.decay);
  }

  int level(String id) {
    final s = stab(id);
    return s <= 0 ? 0 : math.min(20, jsRound(20 * math.log(1 + s) / math.log(121)));
  }

  bool held(String id) => n(id) >= 3 && stab(id) >= 10;
  bool due(String id) => j.containsKey(id) && recall(id) < 0.85;

  /// restore from a backup code: validates d in [1,10], s > 0, and non-negative counts
  void restore(Object? o, {bool save = true}) {
    if (o is! Map) {
      if (save) {
        j = {};
        ls.set('xc_gram', j);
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
    if (save) ls.set('xc_gram', j);
  }
}

class GItem {
  final GPoint p;
  final String kind; // 'gap' or 'order'
  final Word d;
  final List<String> opts;
  final int ans;
  final String gapText;
  final List<String> right;
  int? pick;
  bool? ok;
  GItem(this.p, this.kind, this.d, this.opts, this.ans, this.gapText, this.right);

  late final Item item = Item.q(d, 'wo')..apply(QMat(parts: opts));
}

Word gOwnWord(GPoint p, GOwn e) {
  final k = p.keyIn(e.zh) ?? (e.zh.isNotEmpty ? e.zh.substring(0, 1) : '');
  final w = Word(l: p.l, n: 0, u: 0, h: k, p: '', s: const [], z: e.zh, zp: e.py);
  w.t.addAll(e.tr);
  return w;
}

class GPractice {
  final LM lm;
  final GBook book;
  GPractice(this.lm, this.book);

  List<Word> sentences(GPoint p) => [...p.pool, for (final e in p.own) gOwnWord(p, e)];

  /// A gap: the point's standalone word blanked at its verified span (never inside a compound word).
  GItem? gap(GPoint p, Word d, {String? activeBook}) {
    final span = p.keySpanIn(d.z);
    if (span == null) return null;
    final (k, at) = span;
    final gapText = '${d.z.substring(0, at)}＿＿${d.z.substring(at + k.length)}';
    final others = <String>[];
    void take(Iterable<GPoint> src) {
      for (final q in lm.shuf(src.toList())) {
        if (q.id == p.id) continue;
        for (final x in lm.shuf(q.keys)) {
          if (others.length >= 3) return;
          if (x == k || others.contains(x) || p.keys.contains(x)) continue;
          if (x.length != k.length && others.length < 2 && k.length > 1) continue;
          if (gapText.replaceFirst('＿＿', x) == d.z) continue;
          others.add(x);
        }
      }
    }

    final bookPts = (activeBook != null && p.lvIn(activeBook) != null)
        ? book.inBook(activeBook, p.lvIn(activeBook)!)
        : book.level(p.l);
    take(bookPts.where((q) => q.cat == p.cat));
    take(bookPts);
    take(book.pts.where((q) => (q.l - p.l).abs() <= 1));
    if (others.length < 3) return null;
    final opts = lm.shuf([k, ...others]);
    return GItem(p, 'gap', d, opts, opts.indexOf(k), gapText, const []);
  }

  /// An order question: prefers unambiguous ptPieces() before falling back to pieces().
  GItem? order(GPoint p, Word d) {
    final pc = lm.ptPieces(d) ?? lm.pieces(d, d.l <= 3 ? 4 : (d.l == 4 ? 5 : 6), commas: true);
    if (pc == null || pc.length < 3) return null;
    var sh = lm.shuf(pc);
    for (var i = 0; i < 6 && sh.join() == pc.join(); i++) {
      sh = lm.shuf(pc);
    }
    return GItem(p, 'order', d, sh, -1, d.z, pc);
  }

  List<GItem> run(GPoint p, {int n = 8, String? activeBook}) {
    final src = _fresh(p);
    final out = <GItem>[];
    final second = <GItem>[];
    var i = 0;
    for (final d in src) {
      if (out.length >= n) break;
      final g = gap(p, d, activeBook: activeBook), o = order(p, d);
      final it = i.isEven ? (g ?? o) : (o ?? g);
      if (it != null) {
        _used(d);
        out.add(it);
        i++;
        final other = identical(it, g) ? o : g;
        if (other != null) second.add(other);
      }
    }
    for (final it in second) {
      if (out.length >= math.min(n, 6)) break;
      out.add(it);
    }
    return out;
  }

  final List<String> _recent = [];
  void _used(Word d) {
    _recent.remove(d.z);
    _recent.add(d.z);
    if (_recent.length > 80) _recent.removeAt(0);
  }

  List<Word> _fresh(GPoint p) {
    final ss = lm.shuf(sentences(p));
    return [...ss.where((d) => !_recent.contains(d.z)), ...ss.where((d) => _recent.contains(d.z))];
  }

  List<GItem> review(String book, int l, GProg prog, {int n = 10}) {
    final pts = this.book.inBook(book, l).where((p) => p.practisable).toList();
    final weak = pts.where((p) => prog.j.containsKey(p.id) && !prog.held(p.id) || prog.due(p.id)).toList();
    jsSort(weak, (a, b) => prog.recall(a.id) - prog.recall(b.id));
    final fresh = pts.where((p) => !prog.j.containsKey(p.id)).toList();
    final strong = pts.where((p) => !weak.contains(p) && !fresh.contains(p)).toList();
    final pick = <GPoint>[];
    void take(List<GPoint> src, int k) {
      for (final p in src) {
        if (k <= 0 || pick.length >= n) return;
        if (pick.contains(p)) continue;
        pick.add(p);
        k--;
      }
    }

    take(lm.shuf(weak.take(12).toList()), (n * .6).round());
    take(lm.shuf(fresh.take(6).toList()), (n * .3).round());
    take(lm.shuf(strong), 2);
    take(lm.shuf(pts), n);
    final out = <GItem>[];
    for (final p in pick) {
      for (final d in _fresh(p)) {
        final it = lm.R() < .5 ? (gap(p, d, activeBook: book) ?? order(p, d)) : (order(p, d) ?? gap(p, d, activeBook: book));
        if (it != null) {
          _used(d);
          out.add(it);
          break;
        }
      }
    }
    return lm.shuf(out);
  }
}

bool gOrderOk(GItem it, List<String> o) => o.join() == it.right.join();

final _gramFitsCache = Expando<Map<int, Map<String, bool>>>('gramFits');

List<Word> gramFirst(GBook? book, List<Word> pool, int l) {
  if (book == null || pool.isEmpty) return pool;
  final pts = book.level(l);
  if (pts.isEmpty) return pool;
  final byLevel = _gramFitsCache[book] ??= {};
  final cache = byLevel[(l << 12) | pts.length] ??= {};
  final yes = <Word>[], no = <Word>[];
  for (final d in pool) {
    final hit = cache[d.z] ??= pts.any((p) => p.fits(d.z));
    (hit ? yes : no).add(d);
  }
  return [...yes, ...no];
}
