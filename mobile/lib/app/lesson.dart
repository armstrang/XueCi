/// The guided lesson per chapter (Pelajaran Berpandu, 2.1 "Bab Hidup"; docs/bab-hidup.md, the doc's 5.1–5.1C):
/// nine steps 景 识 仿 法 演 写 用 验 结 and a revisit 回, built from what a chapter already has (its dialogues in
/// daily_talk, its core words, the grammar book) and its hand-written block when there is one (lesson.json).
/// Progress: `lesson/marks.dart`; grades: `lesson/grade.dart`; the chapter quiz: `chapter_quiz.dart`; screens:
/// `ui/lesson.dart`.
library;

import 'dart:math' as math;

import '../data/words.dart';
import 'app.dart';
import 'daily_talk.dart';
import 'grammar.dart';
import 'lesson/data.dart';
import 'lesson/marks.dart';
import 'me.dart';
import 'syllabus.dart';
import 'syllabus_content.dart';

export 'lesson/data.dart';
export 'lesson/grade.dart';
export 'lesson/marks.dart';

/// the steps' seals, in order (step 9 = the lesson is finished)
const lessonSeals = ['景', '识', '仿', '法', '演', '写', '用', '验', '结'];

/// the revisit's steps: a scene without help, one role, one reply, the short quiz, the result
const revisitSeals = ['景', '演', '写', '验', '回'];

enum LStep { scene, words, shadow, pattern, role, reply, use, quiz, close }

/// the fixed cast (docs/bab-hidup.md; names by Josh): id → name. PENDING-JOSH: roles. 'ni' (你) is the learner,
/// the main character (`app/me.dart`): its label comes from the profile, see [castLabel]
const castNames = {
  'ni': '你',
  'huhu': '虎虎',
  'wangdan': '王丹',
  'liuxiaolu': '刘晓露',
  'suhaimi': '苏海蜜',
  'zhengximo': '郑西莫',
  'aina': '艾娜',
  'shiyou': '室友', // 你's flatmate, unnamed, the same gender as 你
};

/// a cast member's name as shown: 你 (or 你：Name) for the learner, else the fixed name
String castLabel(App a, String id) =>
    id == 'ni' ? (Me.of(a)?.label ?? '你') : (roleName(id) ?? castNames[id] ?? id);

/// an unnamed stranger's speaker id `role:<hanzi>:<m|f>` (content/story/voices.tsv): the role's hanzi, e.g. 医生;
/// null for a cast member
String? roleName(String id) {
  if (!id.startsWith('role:')) return null;
  final parts = id.split(':');
  return parts.length > 1 && parts[1].isNotEmpty ? parts[1] : null;
}

/// which lesson the screen opens (set just before `app.go('lesson')`)
class LessonNav {
  static String? chapterId;
  static bool revisit = false;
  static void open(App a, String chapterId, {bool revisit = false}) {
    LessonNav.chapterId = chapterId;
    LessonNav.revisit = revisit;
    a.go('lesson');
  }
}

/// a line of a chapter dialogue: what the other person says (`zh`), the learner's model answer (`ex`) or the close
class DLine {
  final String talkId, part;
  final int turn;
  final bool learner;
  final String zh, py, tr;
  final RegExp? accept;
  final List<String> kw;
  const DLine({
    required this.talkId,
    required this.turn,
    required this.part,
    required this.learner,
    required this.zh,
    this.py = '',
    this.tr = '',
    this.accept,
    this.kw = const [],
  });
}

/// one answer the learner may pick in the role-play, and the other person's answer to it (null: the dialogue
/// goes on as written)
class RoleChoice {
  final DLine line;
  final DLine? back;
  const RoleChoice(this.line, {this.back});
}

/// a free answer to check: keywords, and the dialogue's accepted words when there are some
class OpenTask {
  final LLine prompt;
  final LLine model;
  final List<String> kw;
  final RegExp? accept;

  /// who says [prompt] (a cast id or an unnamed `role:` speaker); null = the lesson's other person
  final String? who;
  const OpenTask(this.prompt, this.model, this.kw, {this.accept, this.who});

  /// the keywords found in [text] (a hit counts also when the recognizer wrote another character of the same sound
  /// is not checked here: speaking goes through the recognizer's own text)
  List<String> hits(String text) => [for (final k in kw) if (text.contains(k)) k];

  bool accepts(String text) {
    final t = text.trim();
    if (!RegExp(r'[\u4E00-\u9FFF]').hasMatch(t)) return false;
    if (accept != null && accept!.hasMatch(t)) return true;
    return kw.isEmpty ? t.length >= 2 : hits(t).isNotEmpty;
  }
}

/// step 3's own sentence: a situation, the accepted answers; [pieces] set = built by tapping pieces in order
class MakeTask {
  final String prompt;
  final List<String> ok;
  final List<String> pieces;
  const MakeTask(this.prompt, this.ok, this.pieces);
}

/// what the learner did in this lesson (feeds the quiz and the close; not stored)
class LessonEvidence {
  final tapped = <String>{}, helped = <String>{}, failed = <String>{}, used = <String>{};
  final speak = <int>[];
  bool avoided = false;
  bool patternUsed = false;
  String lastAnswer = '';
  int get speakAvg => speak.isEmpty ? 0 : (speak.reduce((a, b) => a + b) / speak.length).round();
}

class Lesson {
  final SyllabusChapter ch;
  final LessonBlock block;
  final LStory? story;
  final String sceneId;
  final Scene place;
  final List<String> cast;
  final String narr, task, title;
  final OpenTask tryTask;
  final List<Word> newWords;
  final Map<String, LSpot> spots;
  final List<DLine> dialogue, role;
  final GPoint? pattern;
  final DLine? patternLine;
  final List<MakeTask> make;
  final LTrap? trap;
  final OpenTask reply, situation;
  final List<Word> core, due;
  final Map<String, int> startLevel;
  final bool revisit;
  final evidence = LessonEvidence();

  Lesson({
    required this.ch,
    required this.block,
    required this.story,
    required this.sceneId,
    required this.place,
    required this.cast,
    required this.narr,
    required this.task,
    required this.title,
    required this.tryTask,
    required this.newWords,
    required this.spots,
    required this.dialogue,
    required this.role,
    required this.pattern,
    required this.patternLine,
    required this.make,
    required this.trap,
    required this.reply,
    required this.situation,
    required this.core,
    required this.due,
    required this.startLevel,
    this.revisit = false,
  });

  /// 你 always plays the learner's part; the other person is the block's first other cast member (王丹 by default)
  String get learner => 'ni';
  String get other => cast.firstWhere((c) => c != 'ni', orElse: () => 'wangdan');

  /// who speaks the other part of the dialogue (the voice pack's voice), for the role-play and shadowing
  String get talkWho => block.talk ?? other;

  /// who speaks the other part of the dialogue [talkId]: a stranger such as a doctor is an unnamed role, not a fixed
  /// character, so the picture and name match the voice heard
  String talkWhoFor(String talkId) => block.talks[talkId] ?? talkWho;

  /// the role-play's choices for the learner's line [d]: the dialogue's own answer and the block's other right
  /// answers (with how the other person answers each); one choice = nothing to pick
  List<RoleChoice> choicesFor(DLine d) {
    if (!d.learner || role.isEmpty || d.talkId != role.first.talkId) return [RoleChoice(d)];
    final lang = app.lang;
    final picks = block.picks.where((p) => p.turn == d.turn).take(2).toList();
    return [
      RoleChoice(d),
      for (var k = 0; k < picks.length; k++)
        RoleChoice(
          DLine(talkId: d.talkId, turn: d.turn, part: 'ex', learner: true, zh: picks[k].say.zh, py: picks[k].say.py,
              tr: picks[k].say.trIn(lang), kw: d.kw),
          back: DLine(talkId: d.talkId, turn: d.turn, part: 're$k', learner: false, zh: picks[k].back.zh,
              py: picks[k].back.py, tr: picks[k].back.trIn(lang)),
        ),
    ];
  }

  /// who sent the step-5 message
  String get msgWho => block.msg?.who ?? other;

  /// a step with nothing to do is passed over (no new words, no pattern)
  bool skips(int step) => switch (LStep.values[step]) {
    LStep.words => newWords.isEmpty,
    LStep.pattern => pattern == null,
    _ => false,
  };

  int nextStep(int from) {
    var s = from + 1;
    while (s < LessonMarks.steps && skips(s)) {
      s++;
    }
    return s;
  }

  /// minutes the lesson takes, about (the doc: 8–12) PENDING-JOSH: measured on 5 chapters before the release
  int get minutes => revisit ? revisitMinutes : baseMinutes + math.min(ch.level, levelMinutesCap);
  static const baseMinutes = 8, levelMinutesCap = 4, revisitMinutes = 4;

  /// the chapter words found in [text], each once, longest first
  List<Word> wordsIn(String text, {Iterable<Word>? among}) {
    final pool = among ?? [...core, ...newWords];
    final out = <Word>[];
    for (final w in pool.toSet().toList()..sort((x, y) => y.h.length - x.h.length)) {
      if (text.contains(w.h) && !out.any((o) => o.h.contains(w.h))) out.add(w);
    }
    return out;
  }
}

// ---------------------------------------------------------------- the words of a line
class LessonLex {
  final Map<String, Word> byHan;
  final int maxLen;
  LessonLex._(this.byHan, this.maxLen);
  static LessonLex? _cur;
  static int _sig = -1;

  /// hanzi → the word of the lowest level written so (HSK 1–6)
  static LessonLex of(App a) {
    final sig = a.vocab.data.length;
    if (_cur != null && _sig == sig) return _cur!;
    final m = <String, Word>{};
    var mx = 1;
    for (final w in a.vocab.data) {
      if (w.l > 6) continue;
      final had = m[w.h];
      if (had == null || w.l < had.l) m[w.h] = w;
      mx = math.max(mx, w.h.length);
    }
    _sig = sig;
    return _cur = LessonLex._(m, mx);
  }

  static final _han = RegExp(r'[\u4E00-\u9FFF]');
  static final _word = RegExp(r'[A-Za-z0-9]');

  /// longest-match pieces of [s]: (text, its word or null)
  List<(String, Word?)> cut(String s) {
    final out = <(String, Word?)>[];
    var i = 0;
    while (i < s.length) {
      if (!_han.hasMatch(s[i])) {
        out.add((s[i], null));
        i++;
        continue;
      }
      var n = math.min(maxLen, s.length - i);
      for (; n > 1; n--) {
        if (byHan.containsKey(s.substring(i, i + n))) break;
      }
      final t = s.substring(i, i + n);
      out.add((t, byHan[t]));
      i += n;
    }
    return out;
  }

  /// a reading of [s] from the word list (names and unknown characters stay as they are)
  String pinyinOf(String s) {
    final b = StringBuffer();
    for (final (t, w) in cut(s)) {
      if (w != null) {
        if (b.isNotEmpty && !b.toString().endsWith(' ')) b.write(' ');
        b.write(w.p);
      } else if (_han.hasMatch(t)) {
        if (b.isNotEmpty && !b.toString().endsWith(' ')) b.write(' ');
        b.write(t);
      } else {
        b.write(_punct[t] ?? t);
        if (_punct.containsKey(t)) b.write(' ');
      }
    }
    // a sentence starts with a capital, as the dialogues' own pinyin does
    final out = b.toString().trim();
    return out.isEmpty ? out : out[0].toUpperCase() + out.substring(1);
  }

  static const _punct = {'，': ',', '。': '.', '？': '?', '！': '!', '、': ',', '：': ':', '；': ';'};

  /// [s] in 3–5 pieces to put in order (each piece whole words; punctuation dropped)
  List<String> pieces(String s, {int most = 5}) {
    final toks = <String>[];
    var latin = false;
    for (final (t, _) in cut(s)) {
      if (_han.hasMatch(t)) {
        toks.add(t);
        latin = false;
      } else if (_word.hasMatch(t)) {
        // letters and digits (HSK, 4G) stay one piece
        latin ? toks.last += t : toks.add(t);
        latin = true;
      } else {
        latin = false;
      }
    }
    if (toks.length < 2) return const [];
    final n = math.min(most, toks.length);
    final out = <String>[];
    final per = toks.length / n;
    for (var k = 0; k < n; k++) {
      out.add(toks.sublist((k * per).round(), ((k + 1) * per).round()).join());
    }
    return [for (final p in out) if (p.isNotEmpty) p];
  }
}

// ---------------------------------------------------------------- building a lesson
class LessonBuilder {
  /// "new for you" words per lesson (the doc: 5–7), and when the last week's recall is under [weakRecall]
  static const newMost = 6, newWeak = 4;
  static const weakRecall = .8;

  /// last week's answers counted for the recall (fewer = not enough to judge)
  static const recallMinAnswers = 20;
  static const recallDays = 7;

  /// old words due, slipped into the quiz (the doc: at most 6)
  static const dueMost = 6;

  /// the place's cast when a chapter has no block (PENDING-JOSH: roles of the cast). 刘晓露 and 艾娜 are left out
  /// until the font subset has 刘 and 娜 (tool/make_fonts.py); a block may still name them
  static List<String> defaultCast(int level, Scene place) => [
    'ni',
    switch (place) {
      Scene.hall || Scene.bank || Scene.mill when level >= 4 => 'zhengximo',
      _ => 'wangdan',
    },
  ];

  /// the chapter's lesson (null when its dialogue is missing: the screen offers the old pillars then)
  static Lesson? build(App a, SyllabusChapter ch, {LessonBook? book, DailyBank? bank, bool revisit = false}) {
    final lang = a.lang;
    bank ??= a.dailyTalk;
    final s1 = _scenario(bank, ch.dailyId);
    if (s1 == null || s1.turns.isEmpty) return null;
    final s2 = ch.talk2 == null ? null : _scenario(bank, ch.talk2!);
    final blk = book?.block(ch.id) ?? LessonBlock.empty;
    final lex = LessonLex.of(a);
    final place = sceneFor(ch.zhTag);
    // 你 first, then the block's people (or the place's default other person)
    final others = [for (final c in blk.cast) if (c != 'ni' && c != 'huhu') c];
    final cast = ['ni', ...(others.isNotEmpty ? others : defaultCast(ch.level, place).skip(1))];
    // who speaks the other part of dialogue [tid]: the same rule as [Lesson.talkWhoFor]
    String whoIn(String tid) => blk.talks[tid] ?? blk.talk ?? cast.firstWhere((c) => c != 'ni', orElse: () => 'wangdan');
    final d1 = _lines(s1, lang, lex);
    final d2 = s2 == null ? const <DLine>[] : _lines(s2, lang, lex);
    final core = ch.pillarWords;

    // step 0: the block's task, or the dialogue's first question
    final first = d1.first, firstEx = d1[1];
    final tryTask = blk.tryLine != null
        ? OpenTask(LLine(first.zh, first.py, {lang: first.tr}), blk.tryLine!, blk.kw.isNotEmpty ? blk.kw : firstEx.kw,
            accept: firstEx.accept)
        : OpenTask(LLine(first.zh, first.py, {lang: first.tr}), LLine(firstEx.zh, firstEx.py, {lang: firstEx.tr}),
            firstEx.kw, accept: firstEx.accept);

    final pat = _pattern(a, ch, blk, [...d1, ...d2]);
    final patLine = pat == null ? null : [...d1, ...d2].where((l) => pat.fits(l.zh)).firstOrNull;

    // step 5: the block's message, or the second question of the second dialogue (the first when there is one)
    final src = d2.isNotEmpty ? d2 : d1;
    final npcs = [for (final l in src) if (!l.learner && l.part == 'zh') l];
    OpenTask fromTurn(DLine q) {
      final ans = src.firstWhere((l) => l.learner && l.turn == q.turn && l.talkId == q.talkId);
      return OpenTask(LLine(q.zh, q.py, {lang: q.tr}), LLine(ans.zh, ans.py, {lang: ans.tr}), ans.kw,
          accept: ans.accept, who: whoIn(q.talkId));
    }

    final replyQ = npcs[math.min(1, npcs.length - 1)];
    final reply = blk.msg != null && blk.reply != null
        ? OpenTask(blk.msg!, blk.reply!, blk.rkw, who: blk.msg!.who)
        : fromTurn(replyQ);
    // step 6: another moment at the place: the block's new line, or a later question of the same dialogue
    final sitQ = npcs[math.min(npcs.length - 1, d2.isNotEmpty ? 2 : 3)];
    final situation = blk.newLine != null
        ? OpenTask(blk.newLine!, LLine('', '', const {}), blk.nkw, who: blk.newLine!.who)
        : fromTurn(sitQ);

    final newWords = revisit ? const <Word>[] : newFor(a, core, blk, d1);
    final spots = <String, LSpot>{for (final s in blk.spots) s.h: s};
    final learnerLines = [for (final l in (revisit && d2.isNotEmpty ? d2 : d1)) if (l.learner || l.part == 'zh') l];
    return Lesson(
      ch: ch,
      block: blk,
      story: ch.level >= 4 ? book?.story(ch.id) : null,
      sceneId: blk.scene ?? ch.id,
      place: place,
      cast: cast,
      narr: blk.narrIn(lang),
      task: blk.taskIn(lang),
      title: s1.titleIn(lang),
      tryTask: tryTask,
      newWords: newWords,
      spots: spots,
      dialogue: d1,
      role: learnerLines,
      pattern: pat,
      patternLine: patLine,
      make: pat == null ? const [] : _make(a, ch, blk, pat, patLine, lex, lang),
      trap: blk.traps.firstOrNull,
      reply: reply,
      situation: situation,
      core: core,
      due: dueWords(a, ch),
      startLevel: {for (final w in {...core, ...newWords}) w.id: a.lm.levelOf(a.lm.mem[w.id])},
      revisit: revisit,
    );
  }

  static DailyScenario? _scenario(DailyBank? bank, String id) => bank?.all.where((s) => s.id == id).firstOrNull;

  /// a dialogue as lines (the first set of slot values): question, model answer, …, close
  static List<DLine> _lines(DailyScenario s, String lang, LessonLex lex) {
    final ses = DailySession(s, lang: lang, seed: 0);
    final out = <DLine>[];
    for (var i = 0; i < s.turns.length; i++) {
      final t = s.turns[i];
      out.add(DLine(talkId: s.id, turn: i, part: 'zh', learner: false, zh: ses.fillZh(t.zh), py: ses.fillPy(t.py),
          tr: ses.fillTr(t.trIn(lang))));
      final ex = ses.fillZh(t.sampleZh);
      out.add(DLine(talkId: s.id, turn: i, part: 'ex', learner: true, zh: ex, py: lex.pinyinOf(ex),
          tr: ses.fillTr(t.sampleTrIn(lang)), accept: t.accept, kw: t.keywords));
    }
    out.add(DLine(talkId: s.id, turn: s.turns.length, part: 'close', learner: false, zh: ses.fillZh(s.closeZh),
        py: ses.fillPy(s.closePy), tr: ses.fillTr(s.closeTrIn(lang))));
    return out;
  }

  /// the chapter's one pattern: the block's, or the first of its grammar the dialogues show
  static GPoint? _pattern(App a, SyllabusChapter ch, LessonBlock blk, List<DLine> lines) {
    final g = a.gram;
    final byBlock = blk.pat == null ? null : g?.byId[blk.pat!];
    if (byBlock != null) return byBlock;
    bool shown(GPoint p) => lines.any((l) => p.fits(l.zh));
    // a pattern the app can check in a sentence (by its key words or its regex) comes first
    bool checks(GPoint p) => p.keys.isNotEmpty || p.m != null;
    return ch.grammar.where((p) => checks(p) && shown(p) && p.eg.isNotEmpty).firstOrNull ??
        ch.grammar.where((p) => checks(p) && p.eg.isNotEmpty).firstOrNull ??
        ch.grammar.where((p) => shown(p) && p.eg.isNotEmpty).firstOrNull ??
        ch.grammar.where(shown).firstOrNull ??
        ch.grammar.where((p) => p.eg.isNotEmpty).firstOrNull;
  }

  /// two own sentences: the block's situations, else two of the point's examples to build from pieces
  static List<MakeTask> _make(App a, SyllabusChapter ch, LessonBlock blk, GPoint p, DLine? shown, LessonLex lex,
      String lang) {
    final typed = ch.level >= 3;
    if (blk.make.isNotEmpty) {
      return [
        for (final m in blk.make.take(2)) MakeTask(m.trIn(lang), m.ok, typed ? const [] : lex.pieces(m.ok.first)),
      ];
    }
    final out = <MakeTask>[];
    for (final e in p.egFor('h3')) {
      if (e.z == shown?.zh) continue;
      final toks = [for (final t in e.w) if (!t.punct) t.h];
      if (toks.length < 2) continue;
      out.add(MakeTask(e.tr[lang] ?? e.tr['en'] ?? '', [e.z], _group(toks)));
      if (out.length == 2) break;
    }
    return out;
  }

  /// tokens joined into at most five pieces
  static List<String> _group(List<String> toks) {
    const most = 5;
    if (toks.length <= most) return toks;
    final per = toks.length / most;
    return [for (var k = 0; k < most; k++) toks.sublist((k * per).round(), ((k + 1) * per).round()).join()];
  }

  /// "new for you" (the doc's 5.1A §1): core words not yet out of the red band (level < 7) or never seen; the
  /// scene's spots and the words the first dialogue says first; 4 when last week's recall was weak
  static List<Word> newFor(App a, List<Word> core, LessonBlock blk, List<DLine> d1) {
    final lm = a.lm;
    final fresh = [for (final w in core) if (lm.levelOf(lm.mem[w.id]) < LessonMarks.knownLevel) w];
    if (fresh.isEmpty) return const [];
    final said = d1.map((l) => l.zh).join();
    int rank(Word w) => blk.spots.any((s) => s.h == w.h) ? 0 : (said.contains(w.h) ? 1 : 2);
    final at = {for (var i = 0; i < fresh.length; i++) fresh[i].id: i};
    final order = [...fresh]..sort((x, y) => rank(x) != rank(y) ? rank(x) - rank(y) : at[x.id]! - at[y.id]!);
    final r = recallWeek(a);
    return order.take(r != null && r < weakRecall ? newWeak : newMost).toList();
  }

  /// the share of answers right in the last 7 days (null when too few to judge)
  static double? recallWeek(App a) {
    final lm = a.lm;
    final from = lm.now() - recallDays * 1440;
    var n = 0, ok = 0;
    for (final e in lm.allLog().reversed) {
      if (e.t < from) break;
      if (e.f & 16 != 0) continue; // placement answers say nothing about memory
      n++;
      if (e.g > 1) ok++;
    }
    return n < recallMinAnswers ? null : ok / n;
  }

  /// old words due now (lowest chance of recall first, at most 6), from levels up to the chapter's, outside it
  static List<Word> dueWords(App a, SyllabusChapter ch) {
    final lm = a.lm;
    final t = lm.now(), r = lm.dr();
    final mine = {for (final w in ch.words) w.id};
    final out = <(Word, double)>[];
    lm.mem.forEach((id, e) {
      final w = lm.idx[id];
      if (w == null || w.l > ch.level || mine.contains(id) || e.w.isEmpty) return;
      final p = lm.rEff(id, e, t);
      if (p < r) out.add((w, p));
    });
    out.sort((x, y) => x.$2.compareTo(y.$2));
    return [for (final x in out.take(dueMost)) x.$1];
  }
}
