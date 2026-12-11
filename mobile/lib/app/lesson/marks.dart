/// The guided lesson's progress (docs/bab-hidup.md), inside the existing `note` map (no new progress key):
/// - `note['sl']` = {chapterId: {st: step 0–8 (9 = finished), d: lesson day, rv: revisit day | null, sp: speaking
///   average, q: quiz %, rq: revisit quiz %, try: the try-first text, ok: 1 when sealed 好}}
/// - `note['sp']` = {grammarPointId: [day1, day2]}: days on which the chapter's pattern was used right
/// Days are the app's day numbers (`LM.today`). Both travel in backups next to `sy` (backup.dart) and merge on
/// restore: the furthest step, the best scores, the newest try.
library;

import 'dart:math' as math;

import '../app.dart';
import '../syllabus.dart' show SyllabusChapter, SyllabusEngine;

/// one chapter's lesson progress
class LessonMark {
  int st, d;
  int? rv;
  int sp, q, rq;
  String tryText;
  bool ok;
  LessonMark({this.st = 0, this.d = 0, this.rv, this.sp = 0, this.q = 0, this.rq = 0, this.tryText = '', this.ok = false});

  bool get finished => st >= LessonMarks.steps;

  Map<String, dynamic> toJson() => {
    'st': st,
    'd': d,
    'rv': rv,
    'sp': sp,
    'q': q,
    'rq': rq,
    if (tryText.isNotEmpty) 'try': tryText,
    if (ok) 'ok': 1,
  };

  static LessonMark? of(Object? o) {
    if (o is! Map) return null;
    int n(Object? v, int lo, int hi) => v is num && v.isFinite ? v.toInt().clamp(lo, hi) : lo;
    final rv = o['rv'];
    final t = o['try'];
    return LessonMark(
      st: n(o['st'], 0, LessonMarks.steps),
      d: n(o['d'], 0, LessonMarks.maxDay),
      rv: rv is num && rv.isFinite && rv > 0 ? rv.toInt().clamp(0, LessonMarks.maxDay) : null,
      sp: n(o['sp'], 0, 100),
      q: n(o['q'], 0, 100),
      rq: n(o['rq'], 0, 100),
      tryText: t is String ? (t.length > LessonMarks.maxTry ? t.substring(0, LessonMarks.maxTry) : t) : '',
      ok: o['ok'] == 1 || o['ok'] == true,
    );
  }
}

class LessonMarks {
  /// the nine steps 景 识 仿 法 演 写 用 验 结
  static const steps = 9;

  /// the revisit (回) comes this many days after the lesson (the doc: 2–4 days) PENDING-JOSH: 3 chosen
  static const revisitAfter = 3;

  /// a revisit that did not pass is offered again this many days later
  static const revisitRetry = 2;

  /// seal 好: quiz %, revisit quiz %, speaking average, share of the core words out of the red band
  static const sealQuiz = 80;
  static const sealSpeak = 70;
  static const sealWords = .8;

  /// the pattern must be used right on this many different days
  static const patternDays = 2;

  /// a word counts as known from this mastery level (out of the red band)
  static const knownLevel = 7;

  static const maxTry = 200;
  static const maxDay = 1 << 20;
  static final _chId = RegExp(r'^h[1-6]-\d\d$');
  static final _gId = RegExp(r'^[0-9a-z]{1,3}-\d{3}$');

  static Map<String, dynamic> _sl(App a) => a.note['sl'] is Map ? Map<String, dynamic>.from(a.note['sl'] as Map) : {};

  static LessonMark? of(App a, String chapterId) => LessonMark.of(_sl(a)[chapterId]);

  static void _put(App a, String chapterId, LessonMark m) {
    final sl = _sl(a)..[chapterId] = m.toJson();
    a.note['sl'] = sl;
    a.saveNote();
  }

  /// the step a lesson opens on: where it was left (0 for a new one)
  static int resumeStep(App a, String chapterId) {
    final m = of(a, chapterId);
    if (m == null || m.finished) return 0;
    return m.st;
  }

  static bool finished(App a, String chapterId) => of(a, chapterId)?.finished ?? false;
  static bool sealed(App a, String chapterId) => of(a, chapterId)?.ok ?? false;

  /// the learner reached [step] (0–8): kept as the place to come back to. A finished lesson played again keeps its
  /// marks and only remembers the day.
  static void reach(App a, String chapterId, int step) {
    final m = of(a, chapterId) ?? LessonMark(d: a.lm.today());
    if (m.finished) return;
    if (step == 0 && m.st == 0) m.d = a.lm.today();
    m.st = step.clamp(0, steps - 1);
    _put(a, chapterId, m);
  }

  static void saveTry(App a, String chapterId, String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    final m = of(a, chapterId) ?? LessonMark(d: a.lm.today());
    m.tryText = t.length > maxTry ? t.substring(0, maxTry) : t;
    _put(a, chapterId, m);
  }

  /// step 8 done: the lesson counts (the next chapter opens), the revisit is planned
  static void finish(App a, String chapterId, {required int quizPct, required int speakAvg}) {
    final m = of(a, chapterId) ?? LessonMark(d: a.lm.today());
    final today = a.lm.today();
    final again = m.finished;
    m.st = steps;
    m.q = math.max(m.q, quizPct.clamp(0, 100));
    m.sp = math.max(m.sp, speakAvg.clamp(0, 100));
    if (!m.ok && (!again || m.rv == null)) m.rv = today + revisitAfter;
    _put(a, chapterId, m);
    SyllabusEngine.clearCache();
    a.changed();
  }

  /// whether the revisit of this chapter is due today
  static bool revisitDue(App a, String chapterId) {
    final m = of(a, chapterId);
    return m != null && m.finished && !m.ok && m.rv != null && m.rv! <= a.lm.today();
  }

  /// the chapter whose revisit is due (the one waiting longest), or null
  static String? dueRevisit(App a) {
    String? best;
    var bestDay = maxDay;
    _sl(a).forEach((id, v) {
      final m = LessonMark.of(v);
      if (m == null || !m.finished || m.ok || m.rv == null || m.rv! > a.lm.today()) return;
      if (m.rv! < bestDay) {
        bestDay = m.rv!;
        best = id;
      }
    });
    return best;
  }

  /// the revisit ended: its quiz and its unaided role are kept; sealed 好 when every rule of the doc's 5.1A holds,
  /// else it comes back [revisitRetry] days later (the chapter is never locked)
  static bool revisitDone(App a, SyllabusChapter ch, {required int quizPct, required int speakAvg, String? patternId}) {
    final m = of(a, ch.id) ?? LessonMark(st: steps, d: a.lm.today());
    m.rq = math.max(m.rq, quizPct.clamp(0, 100));
    // the role played without help at the revisit is the speaking that counts for the seal
    m.sp = math.max(m.sp, speakAvg.clamp(0, 100));
    m.ok = m.ok || canSeal(a, ch, m, patternId: patternId, revisitQuiz: quizPct, revisitSpeak: speakAvg);
    m.rv = m.ok ? null : a.lm.today() + revisitRetry;
    _put(a, ch.id, m);
    a.changed();
    return m.ok;
  }

  /// seal 好 (docs/bab-hidup.md, the doc's 5.1A §4): lesson quiz ≥ 80 %, this revisit's quiz ≥ 80 %, the unaided role
  /// ≥ 70, ≥ 80 % of the core words known (level ≥ 7), each word met new in this lesson passed recall and sound on a
  /// later day, and the pattern used right on two days
  static bool canSeal(App a, SyllabusChapter ch, LessonMark m,
      {String? patternId, required int revisitQuiz, required int revisitSpeak}) {
    if (m.q < sealQuiz || revisitQuiz < sealQuiz || revisitSpeak < sealSpeak) return false;
    if (patternId != null && !patternDone(a, patternId)) return false;
    return wordsReady(a, ch, m.d);
  }

  /// the word rule of the seal
  static bool wordsReady(App a, SyllabusChapter ch, int lessonDay) {
    final lm = a.lm;
    final core = ch.pillarWords;
    if (core.isEmpty) return true;
    var known = 0;
    for (final w in core) {
      final e = lm.mem[w.id];
      if (lm.levelOf(e) >= knownLevel) known++;
      // met new in (or after) the lesson: recall and sound must have passed on a later day
      if (e != null && lm.dayOf(e.i) >= lessonDay) {
        bool later(List<double>? se) => se != null && se.length > 3 && lm.dayOf(se[2]) > lessonDay && se[3] > 1;
        if (!later(e.f) || !later(e.s)) return false;
      }
    }
    return known / core.length >= sealWords;
  }

  // ---------------------------------------------------------------- the pattern's days (note['sp'])
  static Map<String, dynamic> _sp(App a) => a.note['sp'] is Map ? Map<String, dynamic>.from(a.note['sp'] as Map) : {};

  static List<int> patternDaysOf(App a, String gid) {
    final v = _sp(a)[gid];
    return v is List ? [for (final x in v) if (x is num) x.toInt()] : const [];
  }

  /// the pattern was used right today (kept: the last two different days)
  static void patternUsed(App a, String gid) {
    final today = a.lm.today();
    final days = {...patternDaysOf(a, gid), today}.toList()..sort();
    final sp = _sp(a)..[gid] = days.length > patternDays ? days.sublist(days.length - patternDays) : days;
    a.note['sp'] = sp;
    a.saveNote();
  }

  static bool patternDone(App a, String gid) => patternDaysOf(a, gid).toSet().length >= patternDays;

  // ---------------------------------------------------------------- backups (backup.dart)
  /// only known chapters with checked values; null when nothing is left
  static Map<String, dynamic>? clean(Object? raw) {
    if (raw is! Map) return null;
    final out = <String, dynamic>{};
    for (final e in raw.entries) {
      final id = '${e.key}';
      if (!_chId.hasMatch(id)) continue;
      final m = LessonMark.of(e.value);
      if (m != null) out[id] = m.toJson();
    }
    return out.isEmpty ? null : out;
  }

  /// two phones' lessons: the furthest step, the best scores, sealed on either, the newest try (by lesson day)
  static Map<String, dynamic>? merge(Object? cur, Object? inc) {
    final a = clean(cur), b = clean(inc);
    if (a == null) return b;
    if (b == null) return a;
    final out = <String, dynamic>{...a};
    b.forEach((id, v) {
      final y = LessonMark.of(v)!;
      final x = LessonMark.of(a[id]);
      if (x == null) {
        out[id] = y.toJson();
        return;
      }
      final newer = y.d > x.d ? y : x;
      final ok = x.ok || y.ok;
      out[id] = LessonMark(
        st: math.max(x.st, y.st),
        d: math.max(x.d, y.d),
        rv: ok ? null : (x.rv == null ? y.rv : (y.rv == null ? x.rv : math.max(x.rv!, y.rv!))),
        sp: math.max(x.sp, y.sp),
        q: math.max(x.q, y.q),
        rq: math.max(x.rq, y.rq),
        tryText: newer.tryText.isNotEmpty ? newer.tryText : (x.tryText.isNotEmpty ? x.tryText : y.tryText),
        ok: ok,
      ).toJson();
    });
    return out;
  }

  /// the pattern days: known ids, at most the last two days each
  static Map<String, dynamic>? cleanPatterns(Object? raw) {
    if (raw is! Map) return null;
    final out = <String, dynamic>{};
    for (final e in raw.entries) {
      final id = '${e.key}';
      if (!_gId.hasMatch(id) || e.value is! List) continue;
      final days = {
        for (final x in e.value as List)
          if (x is num && x.isFinite && x >= 0 && x < maxDay) x.toInt(),
      }.toList()
        ..sort();
      if (days.isNotEmpty) out[id] = days.length > patternDays ? days.sublist(days.length - patternDays) : days;
    }
    return out.isEmpty ? null : out;
  }

  static Map<String, dynamic>? mergePatterns(Object? cur, Object? inc) {
    final a = cleanPatterns(cur), b = cleanPatterns(inc);
    if (a == null) return b;
    if (b == null) return a;
    final out = <String, dynamic>{...a};
    b.forEach((id, v) => out[id] = [...?(a[id] as List?), ...v as List]);
    return cleanPatterns(out);
  }

  /// sets what a restore brings (null = the backup said nothing: this phone's stay)
  static void restore(App a, Object? sl, Object? sp, {bool merge = false}) {
    if (sl != null) {
      final v = merge ? LessonMarks.merge(a.note['sl'], sl) : clean(sl);
      if (v == null) {
        a.note.remove('sl');
      } else {
        a.note['sl'] = v;
      }
    }
    if (sp != null) {
      final v = merge ? mergePatterns(a.note['sp'], sp) : cleanPatterns(sp);
      if (v == null) {
        a.note.remove('sp');
      } else {
        a.note['sp'] = v;
      }
    }
    if (sl != null || sp != null) a.saveNote();
  }
}
