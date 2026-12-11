/// The guided lesson's content (2.1 "Bab Hidup", docs/bab-hidup.md): the hand-written block of a chapter
/// (`content/lesson/<level>.txt` → assets/data/lesson.json, tool/make_lesson.py) and the HSK 4–6 graded readings
/// (content/story → assets/data/story.json, tool/make_story.py). Both are optional: a missing or broken file means
/// no blocks, and the lesson is built from the dialogues, words and grammar the app already has.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle;

Map<String, String> _tr(Object? o) =>
    o is Map ? {for (final e in o.entries) if (e.value is String) '${e.key}': e.value as String} : const {};

List<String> _strs(Object? o) => o is List ? [for (final x in o) if (x is String && x.isNotEmpty) x] : const [];

String _in(Map<String, String> m, String lang) => m[lang] ?? m['en'] ?? m['id'] ?? '';

/// a Chinese line with its pinyin and translations
class LLine {
  final String zh, py;
  final Map<String, String> tr;

  /// who says it (a cast id), when known
  final String? who;
  const LLine(this.zh, this.py, this.tr, {this.who});

  static LLine? of(Object? o) {
    if (o is! Map || o['zh'] is! String || (o['zh'] as String).isEmpty) return null;
    return LLine(o['zh'] as String, o['py'] is String ? o['py'] as String : '', _tr(o['tr']),
        who: o['who'] is String ? o['who'] as String : null);
  }

  String trIn(String lang) => _in(tr, lang);
}

/// a word at a point of the scene (step 1): x, y in 0..1 of the picture
class LSpot {
  final String h;
  final double x, y;
  const LSpot(this.h, this.x, this.y);
}

/// step 3's own sentence: a situation (in the learner's language) and the accepted answers
class LMake {
  final Map<String, String> tr;
  final List<String> ok;
  const LMake(this.tr, this.ok);
  String trIn(String lang) => _in(tr, lang);
}

/// a learner's trap of the chapter's pattern (kind: avoid order overgen omit choice)
class LTrap {
  final String kind, wrong, right;
  final Map<String, String> why;
  const LTrap(this.kind, this.wrong, this.right, this.why);
  String whyIn(String lang) => _in(why, lang);
}

/// a comprehension question: the question, three short options and the right one (0–2)
class LAsk {
  final LLine q;
  final List<String> opts;
  final int ans;
  const LAsk(this.q, this.opts, this.ans);

  static LAsk? of(Object? o, {String optKey = 'opts', String ansKey = 'ans'}) {
    final q = LLine.of(o);
    if (q == null || o is! Map) return null;
    final opts = _strs(o[optKey]);
    final a = o[ansKey];
    if (opts.length < 2 || a is! num || a < 0 || a >= opts.length) return null;
    return LAsk(q, opts, a.toInt());
  }
}

/// another right answer for the learner's turn [turn] of the chapter's first dialogue, and how the other person
/// answers it (voiced as `<talkId>-<turn>-re<k>`, k = its place among the turn's picks)
class LPick {
  final int turn;
  final LLine say, back;
  const LPick(this.turn, this.say, this.back);

  static LPick? of(Object? o) {
    if (o is! Map || o['t'] is! num) return null;
    final say = LLine.of(o['say']), back = LLine.of(o['back']);
    if (say == null || back == null) return null;
    return LPick((o['t'] as num).toInt(), say, back);
  }
}

/// one chapter's hand-written block (every field optional)
class LessonBlock {
  final String? scene;

  /// who speaks the other part of the chapter dialogue (content/story/voices.tsv): the role-play and shadowing show
  /// them, so the picture matches the voice
  final String? talk;

  /// who speaks the other part of each of the chapter's dialogues, by dialogue id: a cast member, or an unnamed
  /// stranger `role:<hanzi>:<m|f>` (a doctor, a clerk, a landlord) whose voice is outside the cast
  final Map<String, String> talks;
  final List<String> cast;
  final Map<String, String> narr, task;
  final LLine? tryLine;
  final List<String> kw;
  final List<LSpot> spots;
  final String? pat;
  final List<LMake> make;
  final List<LTrap> traps;
  final LLine? msg, reply, newLine;
  final List<String> rkw, nkw, allow;
  final List<List<String>> pairs;
  final LAsk? story;
  final List<LPick> picks;

  const LessonBlock({
    this.scene,
    this.talk,
    this.talks = const {},
    this.cast = const [],
    this.narr = const {},
    this.task = const {},
    this.tryLine,
    this.kw = const [],
    this.spots = const [],
    this.pat,
    this.make = const [],
    this.traps = const [],
    this.msg,
    this.reply,
    this.newLine,
    this.rkw = const [],
    this.nkw = const [],
    this.allow = const [],
    this.pairs = const [],
    this.story,
    this.picks = const [],
  });

  static const empty = LessonBlock();

  factory LessonBlock.fromJson(Map j) => LessonBlock(
    scene: j['scene'] is String ? j['scene'] as String : null,
    talk: j['talk'] is String ? j['talk'] as String : null,
    talks: {
      if (j['talks'] case final Map m)
        for (final e in m.entries)
          if (e.key is String && e.value is String) e.key as String: e.value as String,
    },
    cast: _strs(j['cast']),
    narr: _tr(j['narr']),
    task: _tr(j['task']),
    tryLine: LLine.of(j['try']),
    kw: _strs(j['kw']),
    spots: [
      for (final s in (j['spot'] is List ? j['spot'] as List : const []))
        if (s is List && s.length == 3 && s[0] is String && s[1] is num && s[2] is num)
          LSpot(s[0] as String, (s[1] as num).toDouble().clamp(0, 1), (s[2] as num).toDouble().clamp(0, 1)),
    ],
    pat: j['pat'] is String ? j['pat'] as String : null,
    make: [
      for (final m in (j['make'] is List ? j['make'] as List : const []))
        if (m is Map && _strs(m['ok']).isNotEmpty) LMake(_tr(m['tr']), _strs(m['ok'])),
    ],
    traps: [
      for (final t in (j['trap'] is List ? j['trap'] as List : const []))
        if (t is Map && t['wrong'] is String && t['right'] is String)
          LTrap('${t['k'] ?? 'choice'}', t['wrong'] as String, t['right'] as String, _tr(t['why'])),
    ],
    picks: [for (final p in (j['pick'] is List ? j['pick'] as List : const [])) ?LPick.of(p)],
    msg: LLine.of(j['msg']),
    reply: LLine.of(j['reply']),
    newLine: LLine.of(j['new']),
    rkw: _strs(j['rkw']),
    nkw: _strs(j['nkw']),
    allow: _strs(j['allow']),
    pairs: [
      for (final p in (j['pair'] is List ? j['pair'] as List : const []))
        if (_strs(p).length >= 2) _strs(p),
    ],
    story: LAsk.of(j['story']),
  );

  String narrIn(String lang) => _in(narr, lang);
  String taskIn(String lang) => _in(task, lang);
}

/// a HSK 4–6 chapter's short reading (step 6 reads it before the new situation)
class LStory {
  final List<String> cast;
  final LLine text;
  final List<String> words;
  final List<LAsk> qs;
  const LStory(this.cast, this.text, this.words, this.qs);

  static LStory? of(Object? o) {
    final text = LLine.of(o);
    if (text == null || o is! Map) return null;
    final qs = [
      for (final q in (o['q'] is List ? o['q'] as List : const [])) ?LAsk.of(q, optKey: 'o', ansKey: 'a'),
    ];
    return LStory(_strs(o['cast']), text, _strs(o['words']), qs);
  }
}

/// the blocks and readings, loaded once (both files optional)
class LessonBook {
  final Map<String, LessonBlock> blocks;
  final Map<String, LStory> stories;
  LessonBook(this.blocks, this.stories);

  static LessonBook? cur;
  static Future<LessonBook>? _loading;

  LessonBlock block(String chapterId) => blocks[chapterId] ?? LessonBlock.empty;
  LStory? story(String chapterId) => stories[chapterId];

  /// reads lesson.json and story.json once; a missing or broken file gives nothing, never an error
  /// [fill] fills 你's tokens (`Me.fillTree`) before the blocks are read
  static Future<LessonBook> ensure(AssetBundle bundle, {Object? Function(Object?)? fill}) {
    final c = cur;
    if (c != null) return Future.value(c);
    return _loading ??= () async {
      Object? f(Object? o) => fill == null ? o : fill(o);
      final b = LessonBook(parseBlocks(f(await _read(bundle, 'assets/data/lesson.json'))),
          parseStories(f(await _read(bundle, 'assets/data/story.json'))));
      cur = b;
      _loading = null;
      return b;
    }();
  }

  /// tests: forget what was loaded
  static void reset() {
    cur = null;
    _loading = null;
  }

  static Future<Object?> _read(AssetBundle bundle, String path) async {
    try {
      return json.decode(await bundle.loadString(path, cache: false));
    } catch (_) {
      return null;
    }
  }

  static Map<String, LessonBlock> parseBlocks(Object? raw) {
    final ch = raw is Map ? raw['ch'] : null;
    if (ch is! Map) return const {};
    final out = <String, LessonBlock>{};
    for (final e in ch.entries) {
      if (e.value is! Map) continue;
      try {
        out['${e.key}'] = LessonBlock.fromJson(e.value as Map);
      } catch (_) {
        // a broken block: that chapter falls back to what the app has
      }
    }
    return out;
  }

  static Map<String, LStory> parseStories(Object? raw) {
    if (raw is! Map) return const {};
    final out = <String, LStory>{};
    for (final e in raw.entries) {
      final s = LStory.of(e.value);
      if (s != null) out['${e.key}'] = s;
    }
    return out;
  }
}
