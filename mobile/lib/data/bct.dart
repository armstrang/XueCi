/// The BCT-style practice bank (assets/data/bct.json, made by content/tools/bct_build.py from content/bct/*.txt):
/// work sentences with a gap, three wrong words for it, pinyin, the pieces for sentence building and four
/// translations. Used only by the BCT practice papers; nothing here is a learned word, so the answers never touch
/// the learner's memory states.
library;

import 'dart:convert';
import 'dart:io' show ZLibDecoder;
import 'dart:isolate';
import 'package:flutter/services.dart';

import 'words.dart';

/// the "levels" the BCT papers use in the history (xc_mock) and in [Word.l]
const bctA = 101, bctB = 102;

int bctLevel(String book) => book == 'b' ? bctB : bctA;
String bctBook(int l) => l == bctB ? 'b' : 'a';
bool isBct(int l) => l >= 100;

class BctS {
  final String id, z, g, s;
  final List<String> d; // the three wrong words
  final String? zp;
  final List<String>? w; // pieces for sentence building (null: too short to build)
  final Map<String, String> t;
  late final Word word;
  late final List<Word> wrong;

  BctS(int lv, {required this.id, required this.z, required this.g, required this.s, required this.d, this.zp, this.w, required this.t}) {
    Word mk(String h, String zz, String? zzp) => Word(l: lv, n: 0, u: 1, h: h, p: '', s: const [], z: zz, zp: zzp);
    word = mk(g, z, zp)..t.addAll(t);
    wrong = [for (final x in d) mk(x, '', null)];
  }
}

/// a business word of the BCT list (assets/data/bct_words.bin): hanzi, pinyin, topic, four meanings
class BctW {
  final String h, p, s;
  final String b; // the book it belongs to: 'a' or 'b'
  final Map<String, String> t;
  final String? z, zp; // an example sentence (the word stands in it) and its pinyin (the word in {})
  final Map<String, String>? x; // its four translations
  const BctW(this.h, this.p, this.s, this.t, [this.b = 'b', this.z, this.zp, this.x]);
}

Future<Object?> _loadBinOrJson(AssetBundle b, String binPath, String jsonPath) async {
  try {
    final bytes = (await b.load(binPath)).buffer.asUint8List();
    return await Isolate.run(() => json.decode(utf8.decode(ZLibDecoder().convert(bytes))) as Object);
  } catch (_) {
    try {
      final raw = await b.loadString(jsonPath);
      return await Isolate.run(() => json.decode(raw) as Object);
    } catch (_) {
      return null;
    }
  }
}

class BctBank {
  final Map<String, List<BctS>> by;
  final List<BctW> words;
  late final Map<String, List<BctW>> _wordsByBook = () {
    final out = <String, List<BctW>>{'a': [], 'b': []};
    for (final w in words) {
      (out[w.b] ??= []).add(w);
    }
    return out;
  }();
  late final Map<String, BctW> wordByHanzi = {for (final w in words) w.h: w};
  late final Map<String, List<String>> _topicsByBook = {
    for (final entry in _wordsByBook.entries)
      entry.key: ({for (final w in entry.value) if (w.s.isNotEmpty) w.s}.toList()..sort()),
  };
  final Map<String, List<String>> _searchCache = {};

  BctBank(this.by, [this.words = const []]);

  List<BctS> of(String book) => by[book] ?? const [];
  List<BctW> wordsOf(String book) => _wordsByBook[book] ?? const [];
  List<String> topicsOf(String book) => _topicsByBook[book] ?? const [];

  /// Pre-indexed zero-allocation search across a BCT book's words.
  List<BctW> filterWords(String book, String topic, String query, String lang) {
    final all = wordsOf(book);
    final q = query.trim().toLowerCase();
    if (topic.isEmpty && q.isEmpty) return all;
    final key = '$book|$lang';
    final hay = _searchCache[key] ??= [
      for (final w in all) '${w.h}\x00${w.p.toLowerCase()}\x00${(w.t[lang] ?? w.t['en'] ?? w.t['id'] ?? '').toLowerCase()}',
    ];
    final out = <BctW>[];
    for (var i = 0; i < all.length; i++) {
      final w = all[i];
      if (topic.isNotEmpty && w.s != topic) continue;
      if (q.isNotEmpty && !hay[i].contains(q)) continue;
      out.add(w);
    }
    return out;
  }

  static Future<BctBank> load(AssetBundle b) async {
    final results = await Future.wait([
      _loadBinOrJson(b, 'assets/data/bct.bin', 'assets/data/bct.json'),
      _loadBinOrJson(b, 'assets/data/bct_words.bin', 'assets/data/bct_words.json'),
    ]);
    final raw = results[0] as Map? ?? const {};
    final out = <String, List<BctS>>{};
    raw.forEach((k, v) {
      final lv = bctLevel(k as String);
      out[k] = [
        for (final r in v as List)
          BctS(
            lv,
            id: r['id'] as String,
            z: r['z'] as String,
            g: r['g'] as String,
            s: (r['s'] as String?) ?? '',
            d: (r['d'] as List).cast<String>(),
            zp: r['zp'] as String?,
            w: (r['w'] as List?)?.cast<String>(),
            t: (r['t'] as Map).cast<String, String>(),
          ),
      ];
    });
    final wList = results[1] as List?;
    final words = wList == null
        ? const <BctW>[]
        : [
            for (final r in wList)
              BctW(
                r['h'] as String,
                r['p'] as String,
                (r['s'] as String?) ?? '',
                (r['t'] as Map).cast<String, String>(),
                (r['b'] as String?) ?? 'b',
                r['z'] as String?,
                r['zp'] as String?,
                (r['x'] as Map?)?.cast<String, String>(),
              ),
          ];
    return BctBank(out, words);
  }
}
