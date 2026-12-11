/// Josh's content review (v2.1, plan 5.5): a hidden mode (seven taps on About's heading) where a Mandarin translator
/// goes through one chapter at a time: its core words with their meanings in the four languages and the example, both
/// dialogues line by line with their translations, its grammar points, and its lesson block and story when the app
/// has them. Each row gets ✓ benar, ✎ perbaiki (with a note) or ✗ buang. Marks live in `note['rv']` (no new
/// progress key) and leave the phone as one plain text that `mobile/tool/apply_review.py` reads.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show AssetManifest;

import 'app.dart';
import 'daily_talk.dart';
import 'syllabus.dart';

/// a row's verdict, stored as its index
enum ReviewMark { none, ok, fix, drop }

/// the words a verdict has in the export and in content/review/status.tsv
const reviewWord = {ReviewMark.ok: 'ok', ReviewMark.fix: 'ubah', ReviewMark.drop: 'buang'};

/// one line to check: [kind] w (word), d (dialogue line), g (grammar point), l (lesson block line), s (story line)
class ReviewRow {
  final String kind, id, zh, py;
  final Map<String, String> tr; // meaning or translation per language ('id', 'en', 'th', 'vi')
  final String extra, extraTr; // a word's example and its translation in the study language; a point's formula
  const ReviewRow(this.kind, this.id, this.zh, {this.py = '', this.tr = const {}, this.extra = '', this.extraTr = ''});
  String get key => '$kind:$id';
}

/// a chapter's rows, in groups shown under their own headings
class ReviewChapter {
  final SyllabusChapter ch;
  final List<ReviewRow> words, grammar, lesson, story;
  final List<(DailyScenario, List<ReviewRow>)> talks;
  const ReviewChapter(this.ch, this.words, this.talks, this.grammar, this.lesson, this.story);
  Iterable<ReviewRow> get all sync* {
    yield* words;
    for (final t in talks) {
      yield* t.$2;
    }
    yield* grammar;
    yield* lesson;
    yield* story;
  }
}

class Review {
  static const langs = ['id', 'en', 'th', 'vi'];
  static const noteKey = 'rv';
  static const lessonAsset = 'assets/data/lesson.json';
  static const storyAsset = 'assets/data/story.json';
  static const firstLevel = 1, lastLevel = 6;

  /// word meanings in all four languages ("level:hanzi" → lang → meaning, example translation), loaded once
  static final Map<String, Map<String, (String, String)>> _mean = {};
  static Map<String, dynamic>? _lesson, _story;
  static bool _loaded = false;
  static bool get loaded => _loaded;

  /// for tests
  static void reset() {
    _mean.clear();
    _lesson = _story = null;
    _loaded = false;
  }

  /// loads what the review shows that the app keeps out of memory: the other languages' meanings, the dialogues and
  /// (when the app has them) the lesson blocks and stories
  static Future<void> load(App a) async {
    if (_loaded) return;
    await a.ensureDailyTalk();
    final words = a.vocab.data.where((d) => d.l <= lastLevel).toList();
    for (final l in langs) {
      try {
        final rows = (json.decode(await a.bundle.loadString('assets/data/$l.json')) as Map)['rows'] as List;
        if (rows.length != words.length) continue;
        for (var i = 0; i < rows.length; i++) {
          final r = rows[i] as List;
          (_mean[words[i].id] ??= {})[l] = ('${r[0]}', '${r[1]}');
        }
      } catch (_) {}
    }
    Set<String> have = const {};
    try {
      have = (await AssetManifest.loadFromAssetBundle(a.bundle)).listAssets().toSet();
    } catch (_) {}
    _lesson = have.contains(lessonAsset) ? await _json(a, lessonAsset) : null;
    _story = have.contains(storyAsset) ? await _json(a, storyAsset) : null;
    _loaded = true;
  }

  static Future<Map<String, dynamic>?> _json(App a, String path) async {
    try {
      final j = json.decode(await a.bundle.loadString(path));
      return j is Map ? j.cast<String, dynamic>() : null;
    } catch (_) {
      return null; // not in this build yet
    }
  }

  static ReviewChapter chapter(App a, SyllabusChapter ch) {
    final words = [
      for (final w in ch.words.take(ch.core))
        ReviewRow(
          'w',
          w.id,
          w.h,
          py: w.p,
          tr: {for (final l in langs) l: _mean[w.id]?[l]?.$1 ?? w.m[l] ?? ''},
          extra: w.z.replaceAll(RegExp(r'[{}]'), ''),
          extraTr: _mean[w.id]?[a.lang]?.$2 ?? w.t[a.lang] ?? '',
        ),
    ];
    final talks = <(DailyScenario, List<ReviewRow>)>[];
    for (final id in [ch.dailyId, ?ch.talk2]) {
      final s = a.dailyTalk?.all.where((e) => e.id == id).firstOrNull;
      if (s != null) talks.add((s, talkRows(s)));
    }
    final grammar = [
      for (final g in ch.grammar)
        ReviewRow('g', g.id, g.zh, tr: {for (final l in langs) l: g.text(l)}, extra: g.formula),
    ];
    return ReviewChapter(
      ch,
      words,
      talks,
      grammar,
      blockRows('l', ch.id, _block(_lesson, ch.id)),
      blockRows('s', ch.id, _block(_story, ch.id)),
    );
  }

  /// a chapter's block in lesson.json / story.json, kept either at the top or under 'chapters'
  static Object? _block(Map<String, dynamic>? j, String chId) {
    if (j == null) return null;
    final inner = j['chapters'];
    return j[chId] ?? (inner is Map ? inner[chId] : null);
  }

  /// a dialogue's title, then each turn: the other person's line (a) and the learner's model line (b), then the close
  static List<ReviewRow> talkRows(DailyScenario s) => [
    ReviewRow('d', '${s.id}:t', '', tr: s.title),
    for (var i = 0; i < s.turns.length; i++) ...[
      ReviewRow('d', '${s.id}:$i:a', s.turns[i].zh, py: s.turns[i].py, tr: s.turns[i].tr),
      ReviewRow('d', '${s.id}:$i:b', s.turns[i].sampleZh, tr: s.turns[i].sampleTr),
    ],
    ReviewRow('d', '${s.id}:c', s.closeZh, py: s.closePy, tr: s.closeTr),
  ];

  /// a lesson or story block (its format is the lesson's own): one row per field, shown as written; the id is
  /// `chapter:field`, so the same field of two chapters stays two rows
  static List<ReviewRow> blockRows(String kind, String chId, Object? block) {
    if (block is! Map) return const [];
    return [
      for (final e in block.entries)
        if (e.value != null)
          ReviewRow(kind, '$chId:${e.key}', e.value is String ? e.value as String : json.encode(e.value)),
    ];
  }

  // --- marks ---

  static Map<String, dynamic> _marks(App a) {
    final m = a.note[noteKey];
    if (m is Map<String, dynamic>) return m;
    final fresh = m is Map ? m.cast<String, dynamic>() : <String, dynamic>{};
    a.note[noteKey] = fresh;
    return fresh;
  }

  /// a row's mark: stored compactly as [verdict index, yyyymmdd] or [verdict index, yyyymmdd, note]
  static (ReviewMark, String) markOf(App a, String key) {
    final v = _marks(a)[key];
    if (v is! List || v.isEmpty || v[0] is! num) return (ReviewMark.none, '');
    final i = (v[0] as num).toInt();
    final mark = i > 0 && i < ReviewMark.values.length ? ReviewMark.values[i] : ReviewMark.none;
    return (mark, v.length > 2 ? '${v[2]}' : '');
  }

  static void setMark(App a, String key, ReviewMark mark, {String note = '', DateTime? now}) {
    final m = _marks(a);
    if (mark == ReviewMark.none) {
      m.remove(key);
    } else {
      m[key] = [mark.index, dateNum(now ?? DateTime.now()), if (note.trim().isNotEmpty) note.trim()];
    }
    a.saveNote();
  }

  static int dateNum(DateTime d) => d.year * 10000 + d.month * 100 + d.day;
  static String dateText(int n) =>
      '${n ~/ 10000}-${(n ~/ 100 % 100).toString().padLeft(2, '0')}-${(n % 100).toString().padLeft(2, '0')}';

  /// how many of [rows] have a verdict
  static int marked(App a, Iterable<ReviewRow> rows) =>
      rows.where((r) => markOf(a, r.key).$1 != ReviewMark.none).length;

  /// every row of every chapter of HSK [lv] has a verdict: then (and only then) the level may say it was checked by a
  /// Mandarin translator (plan 5.5; not shown anywhere yet). Needs [load] first.
  static bool levelReviewed(App a, int lv) {
    final chs = SyllabusEngine.chaptersFor(a, lv);
    if (chs.isEmpty) return false;
    for (final ch in chs) {
      final rows = chapter(a, ch).all.toList();
      if (rows.isEmpty || marked(a, rows) < rows.length) return false;
    }
    return true;
  }

  /// the label for a fully checked level, or null
  static String? reviewedLabel(App a, int lv) => levelReviewed(a, lv) ? a.t.rvBadge : null;

  /// every mark as one plain text: a header line, then one line per row
  /// `verdict<TAB>kind<TAB>id<TAB>yyyy-mm-dd<TAB>note<TAB>text`, sorted by row
  static String export(App a) {
    final m = _marks(a);
    final b = StringBuffer('$exportHead\n');
    final texts = _texts(a);
    for (final k in m.keys.toList()..sort()) {
      final (mark, note) = markOf(a, k);
      if (mark == ReviewMark.none) continue;
      final v = m[k] as List;
      final cut = k.indexOf(':');
      if (cut < 0) continue; // not a row key (a restored backup from elsewhere)
      final day = v.length > 1 && v[1] is num ? dateText((v[1] as num).toInt()) : '';
      final cells = [
        reviewWord[mark],
        k.substring(0, cut),
        k.substring(cut + 1),
        day,
        _clean(note),
        _clean(texts[k] ?? ''),
      ];
      b.writeln(cells.join('\t'));
    }
    return b.toString();
  }

  static const exportHead = '# huhu-review 1';

  static String _clean(String s) => s.replaceAll(RegExp(r'[\t\r\n]+'), ' ');

  /// every row's own text by its key (hanzi, or the Indonesian line when a row has none), so the export can be read
  /// without the app; built from all chapters at export time
  static Map<String, String> _texts(App a) => {
    for (var lv = firstLevel; lv <= lastLevel; lv++)
      for (final ch in SyllabusEngine.chaptersFor(a, lv))
        for (final r in chapter(a, ch).all) r.key: r.zh.isNotEmpty ? r.zh : (r.tr['id'] ?? ''),
  };
}
