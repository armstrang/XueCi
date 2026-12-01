/// Words and vocabulary index: HSK 1–6 at start, the sealed levels added when the gate opens. Meanings and sentence
/// translations live per study language; only the active language is loaded at start, others load when chosen.
library;

import 'dart:math' as math;

import 'pinyin.dart';

class WordCols {
  final int l, n, u, h, p, s, z, zp, f, g, pm;
  WordCols(List<String> cols)
    : l = cols.indexOf('l'),
      n = cols.indexOf('n'),
      u = cols.indexOf('u'),
      h = cols.indexOf('h'),
      p = cols.indexOf('p'),
      s = cols.indexOf('s'),
      z = cols.indexOf('z'),
      zp = cols.indexOf('zp'),
      f = cols.indexOf('f'),
      g = cols.indexOf('g'),
      pm = cols.indexOf('pm');
}

class Word {
  final int l; // HSK level
  final int n; // number in the list
  final int u; // unit within the level
  final String h; // hanzi
  final String p; // pinyin
  final List<String> s; // pinyin per character
  final String z; // example sentence
  final String? zp; // sentence pinyin (the word in {})
  final double? f; // Zipf frequency
  final String? g; // part of speech (jieba)
  final int pm; // 1 = short first meaning (<=28 chars), usable for typed placement questions
  final String id; // "level:hanzi"
  final String pk; // plain(p), for search and homophone lookup

  /// meanings and sentence translations, keyed by language code ('id', 'en', 'th', 'vi')
  final Map<String, String> m = {};
  final Map<String, String> t = {};

  /// search text in the active study language: hanzi + plain pinyin + meaning (plus unmarked Vietnamese)
  String key = '';

  Word({
    required this.l,
    required this.n,
    required this.u,
    required this.h,
    required this.p,
    required this.s,
    required this.z,
    this.zp,
    this.f,
    this.g,
    this.pm = 0,
  }) : id = '$l:$h',
       pk = plain(p);

  factory Word.row(List<String> cols, List<dynamic> r) => Word.rowIndexed(WordCols(cols), r);

  factory Word.rowIndexed(WordCols c, List<dynamic> r) {
    Object? at(int i) => i >= 0 && i < r.length ? r[i] : null;
    return Word(
      l: (at(c.l) as num).toInt(),
      n: (at(c.n) as num).toInt(),
      u: (at(c.u) as num).toInt(),
      h: at(c.h) as String,
      p: at(c.p) as String,
      s: ((at(c.s) as List?) ?? const []).cast<String>(),
      z: (at(c.z) as String?) ?? '',
      zp: at(c.zp) as String?,
      f: (at(c.f) as num?)?.toDouble(),
      g: at(c.g) as String?,
      pm: (at(c.pm) as num?)?.toInt() ?? 0,
    );
  }
}

/// the four study languages, in the order Settings shows them
const langs = ['id', 'en', 'th', 'vi'];

class Vocab {
  final List<Word> data = [];
  final Map<String, Word> idx = {};
  final Map<int, List<Word>> by = {};
  final Map<int, int> units = {};
  final List<int> levels = [];
  String lang;
  bool band = false; // the sealed words are loaded (the gate is open)
  final Set<String> loaded = {}; // study languages whose meanings are loaded

  Vocab(List<Word> words, {this.lang = 'id'}) {
    add(words);
  }

  void add(List<Word> words) {
    _lv = null;
    _byH = null;
    for (final d in words) {
      data.add(d);
      idx[d.id] = d;
      final list = by[d.l] ??= [];
      list.add(d);
      final curU = units[d.l] ?? 0;
      if (d.u > curU) units[d.l] = d.u;
    }
    levels
      ..clear()
      ..addAll(by.keys.toList()..sort());
    buildKeys();
  }

  Map<String, int>? _lv;
  Map<String, Word>? _byH;

  /// Looks up the lowest-level [Word] matching [h], or null if not in the vocabulary.
  Word? wordOf(String h) {
    final m = _byH ??= () {
      final o = <String, Word>{};
      for (final d in data) {
        final cur = o[d.h];
        if (cur == null || d.l < cur.l) o[d.h] = d;
      }
      return o;
    }();
    return m[h];
  }

  /// the lowest level a word (hanzi) is listed at; null when it isn't a word of the list
  int? levelOf(String h) {
    final m = _lv ??= () {
      final o = <String, int>{};
      for (final d in data) {
        final l = o[d.h];
        if (l == null || d.l < l) o[d.h] = d.l;
      }
      return o;
    }();
    return m[h];
  }

  String mOf(Word d) => d.m[lang] ?? d.m['id'] ?? '';
  String trOf(Word d) => d.t[lang] ?? d.t['id'] ?? '';
  String m1(Word d) => mOf(d).split(';')[0].trim();

  /// All distinct lower-cased meaning senses (split on ';') for accurate synonym collision checks.
  List<String> senses(Word d) => [
    for (final part in mOf(d).split(';'))
      if (part.trim().isNotEmpty) part.trim().toLowerCase(),
  ];

  void buildKeys() {
    for (final d in data) {
      final m = mOf(d).toLowerCase();
      d.key = '${d.h} ${d.pk} $m${lang == 'vi' ? ' ${unmark(m)}' : ''}';
    }
  }

  void setLang(String l) {
    lang = l;
    buildKeys();
  }

  int maxUnit(int l) => math.max(1, units[l] ?? 1);
}
