/// XueCi Structured Curriculum & Syllabus Engine.
/// Synthesizes CLEC competence tiers, BLCU thematic exam-integrated chapters, PKU spiral grammar &
/// morpheme clustering, BNU cognitive sequencing (recognize-first / root-stroke writing), and BFSU
/// L1-contrastive tips + real dialogue missions — all behind the scenes with zero UI jargon.
///
/// Compact persistence lives in `app.note['sy']` (< 1 KB) so all `xc_*` keys & cloud backups stay compatible.
library;

import 'dart:math' as math;

import '../data/bct.dart';
import '../data/words.dart';
import '../engine/learn.dart';
import 'app.dart';
import 'grammar.dart';
import 'lesson/marks.dart' show LessonMarks;
import 'syllabus_core.g.dart';
import 'syllabus_core_v1.g.dart';
import 'syllabus_core_v2.g.dart';
import 'syllabus_story.g.dart';
import 'syllabus_talk2.g.dart';
import 'syllabus_tips.dart';
import 'syllabus_i18n.dart';

/// Current unlock/mastery status of a syllabus chapter or BCT module.
enum ChapterState {
  credited, // Passed via Placement / Realm Breakthrough (unlocked for review anytime)
  done,     // All 3 core pillars mastered (or passed Chapter Test-Out)
  active,   // Current chapter on the strict-lock path
  testOut,  // First locked chapter right after active (shows cracked 破 Test-Out stone)
  locked,   // Future strictly locked chapter
}

/// Which next pillar a 1-click Home/Laoshi CTA should launch directly.
enum NextPillarKind {
  stage0,
  words,
  grammar,
  mission,
  nextChapter,
  realmExam,
}

/// A single thematic HSK chapter (replacing alphabetical A-Z chunks on the main path).
class SyllabusChapter {
  final String id;        // e.g. 'h1-01' .. 'h6-20'
  final int level;        // 1..6
  final int index;        // 1-based within level
  final int phase;        // 0: 初期, 1: 中期, 2: 后期, 3: 圆满
  final String zhTag;     // 2–5 char Chinese thematic tag
  final Map<String, String> title; // id/en/th/vi
  final String dailyId;   // matching daily_talk.bin scenario ID
  /// the chapter's second dialogue (HSK 3–6, syllabus_talk2.g.dart by content/speak/talk2.py): another person and
  /// moment of the same topic; the mission pillar wants both played to the end
  final String? talk2;
  final List<Word> words; // the chapter's words from core.json: its [core] first, then the level's general words
  final int core; // how many of [words] its dialogue says or its topic covers (the word pillar asks for these)
  /// HSK 4–6: the level's words its graded reading brings (syllabus_story.g.dart, tool/make_story.py); kept apart
  /// from [words] so the word pillar asks finished chapters for nothing new
  final List<Word> storyWords;
  final List<GPoint> grammar; // spiral grammar points from grammar.bin
  final List<String> rootChars; // 4–6 high-yield root characters for optional stroke boost
  final Map<String, String> l1Tip; // L1 contrastive pitfall note (id/en/th/vi)

  const SyllabusChapter({
    required this.id,
    required this.level,
    required this.index,
    required this.phase,
    required this.zhTag,
    required this.title,
    required this.dailyId,
    this.talk2,
    required this.words,
    this.core = 0,
    this.storyWords = const [],
    required this.grammar,
    required this.rootChars,
    required this.l1Tip,
  });

  /// the words the word pillar asks for: the core, at least the first 12 words of the chapter
  List<Word> get pillarWords => words.take(math.max(core, math.min(12, words.length))).toList();

  /// the chapter's dialogues in the order they are played
  List<String> get talks => [dailyId, ?talk2];

  String titleOf(String lang) => title[lang] ?? title['id'] ?? id;
  String tipOf(String lang) => l1Tip[lang] ?? l1Tip['id'] ?? '';
}

/// Live computed progress for a single HSK chapter.
class ChapterProgress {
  final SyllabusChapter ch;
  final ChapterState state;
  final int wordsSeen;
  final int wordsTotal;
  final double wordRatio;
  final bool wordsDone;
  final bool grammarDone;
  final bool missionDone;
  final bool strokeBonusDone;
  final bool passedTestOut;

  /// the chapter's dialogues played to the end, of [talksTotal] (one, or two from HSK 3)
  final int talksDone;
  final int talksTotal;

  const ChapterProgress({
    required this.ch,
    required this.state,
    required this.wordsSeen,
    required this.wordsTotal,
    required this.wordRatio,
    required this.wordsDone,
    required this.grammarDone,
    required this.missionDone,
    required this.strokeBonusDone,
    required this.passedTestOut,
    this.talksDone = 0,
    this.talksTotal = 1,
  });

  int get pillarsDone => (wordsDone ? 1 : 0) + (grammarDone ? 1 : 0) + (missionDone ? 1 : 0);
  bool get mastered => state == ChapterState.done || state == ChapterState.credited;
}

/// A structured BCT career module (Book A or B, 8 progressive modules across 4 phases).
class BctModule {
  final String id;        // e.g. 'ba-01' .. 'bb-08'
  final String book;      // 'a' | 'b'
  final int index;        // 1..8
  final int phase;        // 0..3
  final String sealZh;    // 2-char Chinese stamp
  final Map<String, String> title;
  final List<String> topics;
  final List<BctW> words;

  /// the words the word pillar asks for: those its business dialogue says (syllabusBctCore), then the module's own
  /// words in the book's order, at least 12
  final List<BctW> core;

  /// the BCT grammar book's points this module teaches (the book's order, spread over the 8 modules)
  final List<GPoint> grammar;

  const BctModule({
    required this.id,
    required this.book,
    required this.index,
    required this.phase,
    required this.sealZh,
    required this.title,
    required this.topics,
    required this.words,
    this.core = const [],
    this.grammar = const [],
  });

  String titleOf(String lang) => title[lang] ?? title['id'] ?? id;
}

class BctModuleProgress {
  final BctModule mod;
  final ChapterState state;
  final int wordsHeld;
  final int wordsTotal;
  final bool wordsDone;
  final bool grammarDone;
  final bool missionDone;

  const BctModuleProgress({
    required this.mod,
    required this.state,
    required this.wordsHeld,
    required this.wordsTotal,
    required this.wordsDone,
    required this.grammarDone,
    required this.missionDone,
  });

  int get pillarsDone => (wordsDone ? 1 : 0) + (grammarDone ? 1 : 0) + (missionDone ? 1 : 0);
  bool get mastered => state == ChapterState.done || state == ChapterState.credited;
}

/// One Test-Out question (8–10 per chapter test-out; >= 80% unlocks the chapter).
class TestOutQuestion {
  final String prompt;
  final String sub;
  final List<String> options;
  final int answerIndex;
  final Word? word;
  final bool isPinyin;

  const TestOutQuestion({
    required this.prompt,
    required this.sub,
    required this.options,
    required this.answerIndex,
    this.word,
    this.isPinyin = false,
  });
}

/// 5-skill competence snapshot (Listen, Speak, Read, Write, Grammar: 0–100).
class FiveSkills {
  final int listen;
  final int speak;
  final int read;
  final int write;
  final int grammar;
  const FiveSkills({
    required this.listen,
    required this.speak,
    required this.read,
    required this.write,
    required this.grammar,
  });

  List<int> get asList => [listen, speak, read, write, grammar];
  int get avg => ((listen + speak + read + write + grammar) / 5).round();
}

/// Summary snapshot used by Home's Unified Card, Laoshi Huhu, and Soul Sea.
class ActivePathSnapshot {
  final bool isBct;
  final bool inStage0;
  final int stage0Done;
  final int level; // 1..6 (HSK) or 1/2 (BCT A/B)
  final String levelTag;
  final String chapterTag; // e.g. 'Bab 2' / 'Modul 2'
  final String chapterTitle;
  final String chapterId;
  final int phase; // 0..3
  final int pillarsDone; // 0..3 (or 0..4 in Stage 0)
  final int pillarsTotal; // 3 (or 4 in Stage 0)
  final int chaptersDone;
  final int chaptersTotal;
  final NextPillarKind nextKind;
  final SyllabusChapter? hskChapter;
  final BctModule? bctModule;

  const ActivePathSnapshot({
    required this.isBct,
    required this.inStage0,
    required this.stage0Done,
    required this.level,
    required this.levelTag,
    required this.chapterTag,
    required this.chapterTitle,
    required this.chapterId,
    required this.phase,
    required this.pillarsDone,
    required this.pillarsTotal,
    required this.chaptersDone,
    required this.chaptersTotal,
    required this.nextKind,
    this.hskChapter,
    this.bctModule,
  });
}

class SyllabusEngine {
  static const int stage0Total = 4;
  static const int realmJumpCooldownDays = 14;
  static const int realmJumpCooldownMinutes = realmJumpCooldownDays * 1440;

  // In-memory cache keyed by vocab length + grammar length so rebuilds are instant.
  static int _cacheSig = -1;
  static final Map<int, List<SyllabusChapter>> _hskCache = {};
  static int _bctCacheSig = -1;
  static final Map<String, List<BctModule>> _bctCache = {};

  /// Clears cached chapter partitions (primarily for unit tests).
  static void clearCache() {
    _cacheSig = -1;
    _hskCache.clear();
    _bctCacheSig = -1;
    _bctCache.clear();
  }

  // ---- Compact persistence inside app.note['sy'] ----
  static Map<String, dynamic> _sy(App a) {
    final raw = a.note['sy'];
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return <String, dynamic>{};
  }

  static void _saveSy(App a, Map<String, dynamic> m) {
    a.note['sy'] = m;
    a.saveNote();
    a.changed();
  }

  static Set<String> _strSet(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v is List) return v.map((e) => '$e').toSet();
    return <String>{};
  }

  // ---- Stage 0 Foundation ----
  static List<bool> stage0Flags(App a) {
    final sy = _sy(a);
    final done = _strSet(sy, 's0');
    return [for (var i = 0; i < stage0Total; i++) done.contains('$i')];
  }

  static bool isStage0Skipped(App a) => _sy(a)['s0s'] == true;

  /// Stage 0 is automatically credited if the learner already passed placement or has active FSRS memory (>= 15 words).
  static bool isStage0Credited(App a) => a.lm.realm() >= 1 || a.lm.mem.length >= 15;

  static bool isStage0Done(App a) {
    if (isStage0Credited(a) || isStage0Skipped(a)) return true;
    return stage0Flags(a).every((x) => x);
  }

  static int stage0DoneCount(App a) {
    if (isStage0Credited(a) || isStage0Skipped(a)) return stage0Total;
    return stage0Flags(a).where((x) => x).length;
  }

  static void completeStage0Lesson(App a, int index) {
    if (index < 0 || index >= stage0Total) return;
    final sy = _sy(a);
    final set = _strSet(sy, 's0')..add('$index');
    sy['s0'] = set.toList()..sort();
    _saveSy(a, sy);
  }

  static void skipStage0(App a) {
    final sy = _sy(a);
    sy['s0s'] = true;
    _saveSy(a, sy);
  }

  // ---- Pillar & Milestone mutations ----
  static void markGrammarDone(App a, String chapterId) {
    final sy = _sy(a);
    final set = _strSet(sy, 'g')..add(chapterId);
    sy['g'] = set.toList()..sort();
    _saveSy(a, sy);
  }

  static void markMissionDone(App a, String chapterId) {
    _keepOldSeals(a); // before a new mark, so it is not read as one made before the second dialogues
    final sy = _sy(a);
    final set = _strSet(sy, 'm')..add(chapterId);
    sy['m'] = set.toList()..sort();
    _saveSy(a, sy);
  }

  /// every practisable point practised at least once (a list with nothing to practise never fills the pillar by
  /// itself: the chapter's mark does)
  static bool grammarPractised(App a, List<GPoint> pts) {
    final practisable = [for (final p in pts) if (p.practisable) p];
    return practisable.isNotEmpty && practisable.every((p) => a.gprog.j.containsKey(p.id));
  }

  static void markMissionDoneByDailyId(App a, String dailyId) {
    if (dailyId.startsWith('ba-') || dailyId.startsWith('bb-')) {
      markMissionDone(a, dailyId); // a BCT module's id is its dialogue's id
      return;
    }
    for (var lv = 1; lv <= 6; lv++) {
      for (final ch in chaptersFor(a, lv)) {
        if (ch.dailyId == dailyId) {
          markMissionDone(a, ch.id);
          return;
        }
        if (ch.talk2 == dailyId) {
          markMissionDone(a, talk2Mark(ch.id));
          return;
        }
      }
    }
  }

  /// the mission mark of a chapter's second dialogue (a chapter id and a dialogue id can be the same text, h3-12)
  static String talk2Mark(String chapterId) => 't2:$chapterId';

  /// the dialogue the chapter's mission opens next: the first one not played to the end, else the first
  static String nextTalk(App a, SyllabusChapter ch) {
    final m = _strSet(_sy(a), 'm');
    if (!m.contains(ch.id)) return ch.dailyId;
    final t2 = ch.talk2;
    if (t2 != null && !m.contains(talk2Mark(ch.id))) return t2;
    return ch.dailyId;
  }

  static void markStrokeBonusDone(App a, String chapterId) {
    final sy = _sy(a);
    final set = _strSet(sy, 'st')..add(chapterId);
    sy['st'] = set.toList()..sort();
    _saveSy(a, sy);
  }

  static bool isChestOpened(App a, String chestKey) => _strSet(_sy(a), 'ch').contains(chestKey);

  static void openChest(App a, String chestKey) {
    final sy = _sy(a);
    final set = _strSet(sy, 'ch')..add(chestKey);
    sy['ch'] = set.toList()..sort();
    _saveSy(a, sy);
  }

  /// Records a passed Chapter Test-Out (>= 80%): marks the chapter unlocked/done and lightly seeds
  /// unseen words from the chapter into FSRS-6 so they enter normal spaced review smoothly.
  static void passChapterTestOut(App a, SyllabusChapter ch) {
    final sy = _sy(a);
    final set = _strSet(sy, 'to')..add(ch.id);
    sy['to'] = set.toList()..sort();
    final g = _strSet(sy, 'g')..add(ch.id);
    sy['g'] = g.toList()..sort();
    final m = _strSet(sy, 'm')..add(ch.id);
    if (ch.talk2 != null) m.add(talk2Mark(ch.id));
    sy['m'] = m.toList()..sort();
    // Seed up to 12 unseen chapter words with a light 'ok' answer so FSRS-6 tracks them cleanly.
    var seeded = 0;
    for (final w in ch.words) {
      if (!a.lm.mem.containsKey(w.id) && seeded < 12) {
        a.lm.answer(w, Ans('m', true, ms: 1800, placement: true));
        seeded++;
      }
    }
    _saveSy(a, sy);
  }

  static void passBctModuleTestOut(App a, BctModule mod) {
    final sy = _sy(a);
    final set = _strSet(sy, 'to')..add(mod.id);
    sy['to'] = set.toList()..sort();
    final g = _strSet(sy, 'g')..add(mod.id);
    sy['g'] = g.toList()..sort();
    final m = _strSet(sy, 'm')..add(mod.id);
    sy['m'] = m.toList()..sort();
    var seeded = 0;
    for (final w in mod.words) {
      if (!a.bprog.seen(w.h) && seeded < 12) {
        a.bprog.answer(w.h, true);
        seeded++;
      }
    }
    _saveSy(a, sy);
  }

  // ---- 14-Day Realm Jump Cooldown ----
  static int realmJumpDaysLeft(App a) {
    final last = (_sy(a)['rj'] as num?)?.toDouble();
    if (last == null || last <= 0) return 0;
    final diff = a.lm.now() - last;
    if (diff >= realmJumpCooldownMinutes) return 0;
    return ((realmJumpCooldownMinutes - diff) / 1440).ceil().clamp(1, realmJumpCooldownDays);
  }

  static bool canRealmJump(App a) => realmJumpDaysLeft(a) == 0;

  static void recordRealmJump(App a) {
    final sy = _sy(a);
    sy['rj'] = a.lm.now();
    _saveSy(a, sy);
  }

  /// a word counts for the word pillar from this mastery level (0–20; 7 = out of the red band)
  static const strongLevel = 7;

  // ---- Thematic HSK 1–6 Chapter Partitioning (100% lossless, zero dropped words) ----
  static List<SyllabusChapter> chaptersFor(App a, int level) {
    final lv = level.clamp(1, 6);
    final sig = a.vocab.data.length * 31 + (a.gram?.pts.length ?? 0);
    if (sig != _cacheSig) {
      _cacheSig = sig;
      _hskCache.clear();
    }
    return _hskCache.putIfAbsent(lv, () => _buildHskLevel(a, lv));
  }

  /// [frozen] 1: the chapters as they were before HSK 3–6 got a second dialogue (syllabus_core_v1.g.dart); 2: as they
  /// were before a chapter's patterns had to be used in its own dialogues (v2.1, syllabus_core_v2.g.dart); only to find
  /// the chapters finished under those rules once ([_keepOldSeals])
  static List<SyllabusChapter> _buildHskLevel(App a, int lv, {int frozen = 0}) {
    final legacy = frozen == 1;
    final coreOf = switch (frozen) { 1 => syllabusDialogCoreV1, 2 => syllabusDialogCoreV2, _ => syllabusDialogCore };
    final gramOf = switch (frozen) { 1 => syllabusGrammarV1, 2 => syllabusGrammarV2, _ => syllabusGrammar };
    final specs = _hskSpecs(lv);
    final allWords = a.by(lv);
    final count = specs.length;
    if (count == 0) return const [];

    // 1. Words to chapters (each word of the level in exactly one chapter, nothing dropped):
    //    core = the words the chapter's own dialogue says or whose meaning fits its topic
    //    (syllabus_core.g.dart, made by tool/make_syllabus_core.py), then for HSK 1–2 the curated seed
    //    characters; extra = the level's general words, spread so the chapters stay even. The core comes
    //    first in a chapter and is what its word pillar asks for (Josh, Dec 2026: titles and words must match).
    final core = List.generate(count, (_) => <Word>[]);
    final extra = List.generate(count, (_) => <Word>[]);
    final assigned = <String>{};
    final targetCap = (allWords.length / count).ceil();
    final byHan = <String, List<Word>>{};
    for (final w in allWords) {
      byHan.putIfAbsent(w.h, () => []).add(w);
    }

    // Pass A: the chapter's dialogue and topic
    for (var i = 0; i < count; i++) {
      for (final h in coreOf[specs[i].dailyId] ?? const <String>[]) {
        for (final w in byHan[h] ?? const <Word>[]) {
          if (assigned.add(w.id)) core[i].add(w);
        }
      }
    }

    // Pass B (HSK 1–2): curated seed characters, for short beginner words the dialogues did not say
    if (lv <= 2) {
      for (var i = 0; i < count; i++) {
        final seeds = specs[i].seeds;
        if (seeds.isEmpty) continue;
        for (final w in allWords) {
          if (core[i].length >= targetCap) break;
          if (!assigned.contains(w.id) && _matchesSeed(w.h, seeds)) {
            core[i].add(w);
            assigned.add(w.id);
          }
        }
      }
    }

    // Pass C: the general words of the level, most frequent first, each to the smallest chapter
    final remaining = [for (final w in allWords) if (!assigned.contains(w.id)) w];
    remaining.sort((x, y) => (y.f ?? 0).compareTo(x.f ?? 0));
    for (final w in remaining) {
      var pick = 0;
      for (var i = 1; i < count; i++) {
        if (core[i].length + extra[i].length < core[pick].length + extra[pick].length) pick = i;
      }
      extra[pick].add(w);
      assigned.add(w.id);
    }

    // Most useful first inside each part; the core leads
    int byFreq(Word x, Word y) => (y.f ?? 0).compareTo(x.f ?? 0);
    final buckets = [
      for (var i = 0; i < count; i++) [...(core[i]..sort(byFreq)), ...(extra[i]..sort(byFreq))],
    ];

    // 2. Grammar points: each in a chapter whose own dialogues use it (syllabusGrammar, made by
    //    tool/make_syllabus_core.py; v2.1); a point no dialogue uses stays in the grammar book only. The frozen maps
    //    put a point they lack at its place in the book's order (GBook.inBook is ordered by stage), as before
    final gPts = a.gram?.inBook('h3', lv) ?? const <GPoint>[];
    final gBuckets = List.generate(count, (_) => <GPoint>[]);
    final byId = {for (final g in gPts) g.id: g};
    final placedG = <String>{};
    for (var i = 0; i < count; i++) {
      for (final id in gramOf[specs[i].dailyId] ?? const <String>[]) {
        final g = byId[id];
        if (g != null && placedG.add(id)) gBuckets[i].add(g);
      }
    }
    for (var i = 0; i < gPts.length; i++) {
      if (frozen == 0 || placedG.contains(gPts[i].id)) continue;
      gBuckets[(i * count ~/ gPts.length).clamp(0, count - 1)].add(gPts[i]);
    }
    for (final b in gBuckets) {
      b.sort((x, y) => gPts.indexOf(x).compareTo(gPts.indexOf(y)));
    }

    // 3. Build SyllabusChapter instances with 4–6 high-yield root characters per chapter (认写分流)
    return [
      for (var i = 0; i < count; i++)
        SyllabusChapter(
          id: 'h$lv-${(i + 1).toString().padLeft(2, '0')}',
          level: lv,
          index: i + 1,
          phase: _phaseForIndex(i, count),
          zhTag: specs[i].zhTag,
          title: specs[i].title,
          dailyId: specs[i].dailyId,
          talk2: legacy ? null : syllabusTalk2[specs[i].dailyId],
          words: List.unmodifiable(buckets[i]),
          core: core[i].length,
          storyWords: legacy
              ? const []
              : List.unmodifiable([
                  for (final h in syllabusStoryWords[specs[i].dailyId] ?? const <String>[]) ...?byHan[h]?.take(1),
                ]),
          grammar: List.unmodifiable(gBuckets[i]),
          rootChars: _pickRootChars(buckets[i].take(math.max(core[i].length, math.min(12, buckets[i].length))).toList()),
          l1Tip: switch (syllabusTips[specs[i].dailyId]) {
            final t? => {'id': t[0], 'en': t[1], 'th': t[2], 'vi': t[3]},
            _ => specs[i].l1Tip,
          },
        ),
    ];
  }

  static bool _matchesSeed(String hanzi, Set<String> seeds) {
    if (seeds.contains(hanzi)) return true;
    for (final r in hanzi.runes) {
      if (seeds.contains(String.fromCharCode(r))) return true;
    }
    return false;
  }

  static int _phaseForIndex(int idx, int total) {
    final share = idx / math.max(1, total);
    if (share < 0.25) return 0; // 初期
    if (share < 0.50) return 1; // 中期
    if (share < 0.80) return 2; // 后期
    return 3; // 圆满
  }

  /// Picks 4–5 most frequent single characters inside the chapter as high-yield stroke targets (认写分流).
  static List<String> _pickRootChars(List<Word> words) {
    final freq = <String, int>{};
    for (final w in words) {
      for (final r in w.h.runes) {
        if (r >= 0x4E00 && r <= 0x9FFF) {
          final ch = String.fromCharCode(r);
          freq[ch] = (freq[ch] ?? 0) + (w.h.length == 1 ? 3 : 1);
        }
      }
    }
    final ranked = freq.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in ranked.take(4)) e.key];
  }

  // ---- Progress Computation (Strict Lock + Migration + 3-Pillar Gate) ----
  static List<ChapterProgress> progressFor(App a, int level) {
    final lv = level.clamp(1, 6);
    _keepOldSeals(a);
    final chapters = chaptersFor(a, lv);
    final sy = _sy(a);
    final toSet = _strSet(sy, 'to');
    final gSet = _strSet(sy, 'g');
    final mSet = _strSet(sy, 'm');
    final stSet = _strSet(sy, 'st');
    final dnSet = _strSet(sy, 'dn');

    final curRealm = a.lm.realm();
    final baseLv = curRealm >= 1 ? a.lm.baseLevel() : 1;
    final levelCredited = curRealm >= 2 && lv < baseLv;
    final levelLocked = lv > baseLv;

    // First compute raw pillar status per chapter (with seamless existing-user migration!)
    final raw = [for (final ch in chapters) _pillars(a, ch, toSet, gSet, mSet, dnSet, stSet)];

    // Apply Strict Lock sequentially within the level
    final out = <ChapterProgress>[];
    var foundActive = false;
    var foundTestOut = false;

    for (final r in raw) {
      ChapterState st;
      if (levelCredited) {
        st = ChapterState.credited;
      } else if (levelLocked) {
        st = ChapterState.locked;
      } else if (r.rawDone) {
        st = ChapterState.done;
      } else if (!foundActive) {
        st = ChapterState.active;
        foundActive = true;
      } else if (!foundTestOut) {
        st = ChapterState.testOut;
        foundTestOut = true;
      } else {
        st = ChapterState.locked;
      }
      final all = levelCredited || r.sealed;
      out.add(ChapterProgress(
        ch: r.ch,
        state: st,
        wordsSeen: r.seen,
        wordsTotal: r.total,
        wordRatio: r.ratio,
        wordsDone: all || r.wDone,
        grammarDone: all || r.gDone,
        missionDone: all || r.mDone,
        strokeBonusDone: r.stDone,
        passedTestOut: r.passedTo,
        talksDone: all || r.mDone ? r.ch.talks.length : r.talks,
        talksTotal: r.ch.talks.length,
      ));
    }
    return out;
  }

  /// One chapter's pillars. [legacy] reads them as they were before the second dialogues: one dialogue, no kept seals.
  static ({
    SyllabusChapter ch,
    int seen,
    int total,
    double ratio,
    bool wDone,
    bool gDone,
    bool mDone,
    int talks,
    bool stDone,
    bool passedTo,
    bool sealed,
    bool rawDone,
  }) _pillars(App a, SyllabusChapter ch, Set<String> toSet, Set<String> gSet, Set<String> mSet, Set<String> dnSet,
      Set<String> stSet) {
    // the word pillar: 70 % of the chapter's core words strong (out of the red band, level ≥ 7:
    // answered right over several days), not just met once
    final pw = ch.pillarWords;
    var seen = 0, strong = 0;
    for (final w in ch.words) {
      if (a.lm.mem.containsKey(w.id)) seen++;
    }
    for (final w in pw) {
      if (a.lm.levelOf(a.lm.mem[w.id]) >= strongLevel) strong++;
    }
    final total = pw.length;
    final ratio = total > 0 ? strong / total : 1.0;
    final seenRatio = ch.words.isEmpty ? 1.0 : seen / ch.words.length;
    final passedTo = toSet.contains(ch.id);
    final wDone = passedTo || ratio >= 0.70;
    // the grammar pillar: every practisable grammar point of the chapter practised at least once. A mark (`g`)
    // counts where the chapter has nothing to practise (read-only points), and for marks made before Dec 2026,
    // when opening the grammar book still marked the pillar
    final gDone = passedTo || gSet.contains(ch.id) || grammarPractised(a, ch.grammar);
    // Seamless migration: if learner already knew >= 80% of chapter words from before syllabus launch, don't trap them on mission!
    final migrated = seenRatio >= 0.80 && a.lm.mem.length >= 40;
    // the mission pillar: every dialogue of the chapter played to the end (from HSK 3: two)
    final t2 = ch.talk2;
    final talks = (mSet.contains(ch.id) ? 1 : 0) + (t2 != null && mSet.contains(talk2Mark(ch.id)) ? 1 : 0);
    final mDone = passedTo || talks >= ch.talks.length || migrated;
    final stDone = stSet.contains(ch.id);
    // a chapter sealed before the second dialogues came stays sealed ([_keepOldSeals])
    final sealed = dnSet.contains(ch.id);
    // 2.1: a guided lesson played to the end opens the next chapter too (app/lesson.dart)
    final rawDone = passedTo || sealed || (wDone && gDone && mDone) || LessonMarks.finished(a, ch.id);
    return (
      ch: ch,
      seen: strong,
      total: total,
      ratio: ratio,
      wDone: wDone,
      gDone: gDone,
      mDone: mDone,
      talks: talks,
      stDone: stDone,
      passedTo: passedTo,
      sealed: sealed,
      rawDone: rawDone,
    );
  }

  /// Once, on the first start after HSK 3–6 got a second dialogue per chapter (Dec 2026): the chapters sealed under the
  /// old rules (one dialogue, the core words of syllabus_core_v1.g.dart) are written into `sy.dn` and stay sealed, and
  /// a first dialogue already played counts for the second too, so nobody loses a seal or must play a mission again.
  /// Marked done in `note['sy2']` (this phone only: a backup carries `dn` and the `t2:` marks themselves, and says with
  /// `syv` that its marks follow these rules; see [adoptOldMarks]).
  /// Then once more (`note['sy3']`, v2.1): the chapters finished before a chapter's patterns had to be used in its own
  /// dialogues ([_keepDone]) stay finished.
  static void _keepOldSeals(App a) {
    if (a.note['sy2'] == 1 && a.note['sy3'] == 1) return;
    if (a.note['sy2'] != 1) {
      _convertOld(a, null);
      a.note['sy2'] = 1;
    }
    if (a.note['sy3'] != 1) {
      _keepDone(a);
      a.note['sy3'] = 1;
    }
    a.saveNote(); // no changed(): this runs while a screen is being built
  }

  /// The marks of a backup made before v2.1 (`syv` below 3, applied already): its chapters finished under the old
  /// placement stay finished, as [_keepOldSeals] did on its phone.
  static void adoptOldDone(App a) {
    _keepDone(a);
    a.saveNote();
  }

  /// Every HSK chapter finished under the placement before v2.1 (syllabus_core_v2.g.dart: its words and patterns then)
  /// goes into `sy.dn`, so a chapter that gained a pattern or a word in v2.1 is not taken back from anyone.
  static void _keepDone(App a) {
    final sy = _sy(a);
    final mSet = _strSet(sy, 'm');
    // nothing can be finished without a mission mark, unless the learner knew most words already
    if (mSet.isEmpty && a.lm.mem.length < 40) return;
    final dn = _strSet(sy, 'dn');
    final before = dn.length;
    final toSet = _strSet(sy, 'to');
    final gSet = _strSet(sy, 'g');
    final stSet = _strSet(sy, 'st');
    for (var lv = 1; lv <= 6; lv++) {
      for (final ch in _buildHskLevel(a, lv, frozen: 2)) {
        final r = _pillars(a, ch, toSet, gSet, mSet, dn, stSet);
        if (r.rawDone && !r.passedTo) dn.add(ch.id);
      }
    }
    if (dn.length != before) {
      sy['dn'] = dn.toList()..sort();
      a.note['sy'] = sy;
    }
  }

  /// Before a backup's marks are applied: this phone's own marks are turned to the two-dialogue rules first, so the
  /// one-time step never runs later over marks that already follow them (a free second dialogue for every first one).
  static void beforeRestore(App a) => _keepOldSeals(a);

  /// The marks of a backup made before the second dialogues ([old], applied already): its missions count for both
  /// dialogues and its chapters sealed under the old rules stay sealed, as [_keepOldSeals] did on its phone. Only the
  /// chapters whose mission mark came from [old] are read, so nothing played here under the new rules gains.
  static void adoptOldMarks(App a, Map<String, dynamic> old) {
    final only = _strSet(old, 'm');
    if (only.isEmpty) return;
    _convertOld(a, only);
    a.saveNote();
  }

  /// Old-rule seals into `dn` and second-dialogue marks for played first dialogues: every chapter ([only] null) or
  /// the chapters whose mission mark is in [only].
  static void _convertOld(App a, Set<String>? only) {
    final sy = _sy(a);
    final mSet = _strSet(sy, 'm');
    final dn = _strSet(sy, 'dn');
    final before = mSet.length + dn.length;
    // nothing can have been sealed without a mission mark, unless the learner knew most words already
    if (only != null || mSet.isNotEmpty || a.lm.mem.length >= 40) {
      final toSet = _strSet(sy, 'to');
      final gSet = _strSet(sy, 'g');
      final stSet = _strSet(sy, 'st');
      final played = only ?? Set<String>.of(mSet);
      for (var lv = 3; lv <= 6; lv++) {
        for (final ch in _buildHskLevel(a, lv, frozen: 1)) {
          if (only != null && !only.contains(ch.id)) continue;
          final r = _pillars(a, ch, toSet, gSet, mSet, const {}, stSet);
          if (r.rawDone && !r.passedTo) dn.add(ch.id);
        }
        for (final ch in chaptersFor(a, lv)) {
          if (ch.talk2 != null && played.contains(ch.id)) mSet.add(talk2Mark(ch.id));
        }
      }
    }
    if (mSet.length + dn.length != before) {
      sy['m'] = mSet.toList()..sort();
      if (dn.isNotEmpty) sy['dn'] = dn.toList()..sort();
      a.note['sy'] = sy;
    }
  }

  // ---- BCT A & B Career Curriculum (8 progressive modules per book) ----
  static List<BctModule> bctModulesFor(App a, String book) {
    final bk = book == 'b' ? 'b' : 'a';
    final bank = a.lm.bct;
    final sig = bank?.words.length ?? 0;
    if (sig != _bctCacheSig) {
      _bctCacheSig = sig;
      _bctCache.clear();
    }
    return _bctCache.putIfAbsent(bk, () => _buildBctBook(bank, bk, a.gram?.inBook('bct', bk == 'b' ? 2 : 1) ?? const []));
  }

  static List<BctModule> _buildBctBook(BctBank? bank, String bk, List<GPoint> gPts) {
    final specs = bk == 'a' ? _bctASpecs : _bctBSpecs;
    final words = bank?.words.where((w) => w.b == bk).toList() ?? const <BctW>[];
    final topics = <String>{for (final w in words) if (w.s.isNotEmpty) w.s}.toList()..sort();
    final count = specs.length;
    final tBuckets = List.generate(count, (_) => <String>[]);
    final usedTopics = <String>{};

    for (var i = 0; i < count; i++) {
      for (final tp in topics) {
        if (usedTopics.contains(tp)) continue;
        final low = tp.toLowerCase();
        if (specs[i].keywords.any(low.contains)) {
          tBuckets[i].add(tp);
          usedTopics.add(tp);
        }
      }
    }
    var cur = 0;
    for (final tp in topics) {
      if (usedTopics.contains(tp)) continue;
      tBuckets[cur % count].add(tp);
      cur++;
    }

    final byHan = {for (final w in words) w.h: w};
    final modWords = [
      for (var i = 0; i < count; i++)
        [
          for (final w in words)
            if (tBuckets[i].contains(w.s) || (tBuckets[i].isEmpty && w.s.isEmpty)) w,
        ],
    ];
    final cores = <List<BctW>>[];
    for (var i = 0; i < count; i++) {
      final id = 'b$bk-${(i + 1).toString().padLeft(2, '0')}';
      final c = <BctW>[
        for (final h in syllabusBctCore[id] ?? const <String>[])
          if (byHan[h] != null) byHan[h]!,
      ];
      final have = {for (final w in c) w.h};
      for (final w in modWords[i]) {
        if (c.length >= 12) break;
        if (have.add(w.h)) c.add(w);
      }
      cores.add(c);
    }
    // the book's points: first where the module's dialogue and core words use them (syllabusBctGrammar,
    // make_syllabus_core.py), any point it does not list where the book's order puts it; each module in learning order
    final gBuckets = List.generate(count, (_) => <GPoint>[]);
    final rank = {for (var k = 0; k < gPts.length; k++) gPts[k].id: k};
    final placed = <String>{};
    for (var i = 0; i < count; i++) {
      for (final id in syllabusBctGrammar['b$bk-${(i + 1).toString().padLeft(2, '0')}'] ?? const <String>[]) {
        final k = rank[id];
        if (k != null && placed.add(id)) gBuckets[i].add(gPts[k]);
      }
    }
    for (var k = 0; k < gPts.length; k++) {
      if (!placed.contains(gPts[k].id)) gBuckets[(k * count ~/ gPts.length).clamp(0, count - 1)].add(gPts[k]);
    }
    for (final b in gBuckets) {
      b.sort((x, y) => rank[x.id]! - rank[y.id]!);
    }

    return [
      for (var i = 0; i < count; i++)
        BctModule(
          id: 'b$bk-${(i + 1).toString().padLeft(2, '0')}',
          book: bk,
          index: i + 1,
          phase: i ~/ 2, // 8 modules → 2 per phase (初期 · 中期 · 后期 · 圆满)
          sealZh: specs[i].sealZh,
          title: specs[i].title,
          topics: List.unmodifiable(tBuckets[i]),
          words: List.unmodifiable(modWords[i]),
          core: List.unmodifiable(cores[i]),
          grammar: List.unmodifiable(gBuckets[i]),
        ),
    ];
  }

  static List<BctModuleProgress> bctProgressFor(App a, String book) {
    final mods = bctModulesFor(a, book);
    final sy = _sy(a);
    final toSet = _strSet(sy, 'to');
    final gSet = _strSet(sy, 'g');
    final mSet = _strSet(sy, 'm');

    final out = <BctModuleProgress>[];
    var foundActive = false;
    var foundTestOut = false;

    for (final mod in mods) {
      // like an HSK chapter: 70 % of the module's core words strong (level ≥ 7), every practisable grammar point
      // practised, the business dialogue played to the end. A module 80 % of whose words were met before Dec 2026
      // (when meeting words filled every pillar) stays finished.
      var seen = 0, strong = 0;
      for (final w in mod.words) {
        if (a.bprog.seen(w.h)) seen++;
      }
      for (final w in mod.core) {
        if (a.bprog.level(w.h) >= strongLevel) strong++;
      }
      final total = mod.core.length;
      final ratio = total > 0 ? strong / total : 0.0;
      final legacy = mod.words.isNotEmpty && seen / mod.words.length >= 0.80;
      final passedTo = toSet.contains(mod.id);
      final wDone = passedTo || legacy || (total > 0 && ratio >= 0.70);
      final gDone = passedTo || legacy || gSet.contains(mod.id) || grammarPractised(a, mod.grammar);
      final mDone = passedTo || legacy || mSet.contains(mod.id);
      final rawDone = passedTo || (wDone && gDone && mDone);

      ChapterState st;
      if (rawDone) {
        st = ChapterState.done;
      } else if (!foundActive) {
        st = ChapterState.active;
        foundActive = true;
      } else if (!foundTestOut) {
        st = ChapterState.testOut;
        foundTestOut = true;
      } else {
        st = ChapterState.locked;
      }

      out.add(BctModuleProgress(
        mod: mod,
        state: st,
        wordsHeld: strong,
        wordsTotal: total,
        wordsDone: wDone,
        grammarDone: gDone,
        missionDone: mDone,
      ));
    }
    return out;
  }

  // ---- Active Snapshot for Home, Laoshi Huhu & Soul Sea ----
  static ActivePathSnapshot activeSnapshot(App a) {
    final lang = a.lang;
    final copy = SyllabusCopy(lang);
    if (a.bctMode) {
      final bk = a.bctBook == 'b' ? 'b' : 'a';
      final list = bctProgressFor(a, bk);
      final doneN = list.where((x) => x.state == ChapterState.done).length;
      final active = list.where((x) => x.state == ChapterState.active).firstOrNull ?? (list.isNotEmpty ? list.last : null);
      if (active == null) {
        return ActivePathSnapshot(
          isBct: true,
          inStage0: false,
          stage0Done: stage0Total,
          level: bk == 'b' ? 2 : 1,
          levelTag: 'BCT ${bk.toUpperCase()}',
          chapterTag: 'M1',
          chapterTitle: copy.titleBct,
          chapterId: 'b$bk-01',
          phase: 0,
          pillarsDone: 0,
          pillarsTotal: 3,
          chaptersDone: 0,
          chaptersTotal: 8,
          nextKind: NextPillarKind.words,
        );
      }
      final nextKind = a.bctInfo.waitExam
          ? NextPillarKind.realmExam
          : (!active.wordsDone
              ? NextPillarKind.words
              : (!active.grammarDone
                  ? NextPillarKind.grammar
                  : (!active.missionDone ? NextPillarKind.mission : NextPillarKind.nextChapter)));
      return ActivePathSnapshot(
        isBct: true,
        inStage0: false,
        stage0Done: stage0Total,
        level: bk == 'b' ? 2 : 1,
        levelTag: 'BCT ${bk.toUpperCase()}',
        chapterTag: 'M${active.mod.index}',
        chapterTitle: active.mod.titleOf(lang),
        chapterId: active.mod.id,
        phase: active.mod.phase,
        pillarsDone: active.pillarsDone,
        pillarsTotal: 3,
        chaptersDone: doneN,
        chaptersTotal: list.length,
        nextKind: nextKind,
        bctModule: active.mod,
      );
    }

    // HSK mode
    if (!isStage0Done(a)) {
      return ActivePathSnapshot(
        isBct: false,
        inStage0: true,
        stage0Done: stage0DoneCount(a),
        level: 0,
        levelTag: copy.stage0Tab,
        chapterTag: '0.${(stage0DoneCount(a) + 1).clamp(1, stage0Total)}',
        chapterTitle: copy.stage0HomeTitle,
        chapterId: 's0',
        phase: 0,
        pillarsDone: stage0DoneCount(a),
        pillarsTotal: stage0Total,
        chaptersDone: 0,
        chaptersTotal: chaptersFor(a, 1).length,
        nextKind: NextPillarKind.stage0,
      );
    }

    final lv = (a.lm.realm() >= 1 ? a.lm.baseLevel() : a.level).clamp(1, 6);
    final list = progressFor(a, lv);
    final doneN = list.where((x) => x.mastered).length;
    final active = list.where((x) => x.state == ChapterState.active).firstOrNull ?? (list.isNotEmpty ? list.last : null);
    final btReady = a.lm.btOpen() && a.lm.canTest();
    final chTag = active != null
        ? (lang == 'en'
            ? 'Ch. ${active.ch.index}'
            : (lang == 'th' ? 'บท ${active.ch.index}' : (lang == 'vi' ? 'Bài ${active.ch.index}' : 'Bab ${active.ch.index}')))
        : 'HSK $lv';
    final nextKind = btReady
        ? NextPillarKind.realmExam
        : (active == null
            ? NextPillarKind.words
            : (!active.wordsDone
                ? NextPillarKind.words
                : (!active.grammarDone
                    ? NextPillarKind.grammar
                    : (!active.missionDone ? NextPillarKind.mission : NextPillarKind.nextChapter))));
    return ActivePathSnapshot(
      isBct: false,
      inStage0: false,
      stage0Done: stage0Total,
      level: lv,
      levelTag: 'HSK $lv',
      chapterTag: chTag,
      chapterTitle: active?.ch.titleOf(lang) ?? 'HSK $lv',
      chapterId: active?.ch.id ?? 'h$lv-01',
      phase: active?.ch.phase ?? 0,
      pillarsDone: active?.pillarsDone ?? 0,
      pillarsTotal: 3,
      chaptersDone: doneN,
      chaptersTotal: list.length,
      nextKind: nextKind,
      hskChapter: active?.ch,
    );
  }

  /// Returns unlearned words from the currently active HSK chapter so `LM.session` prioritizes them
  /// ahead of alphabetical level order, harmoniously mixed with FSRS-6 reviews!
  static List<Word> activeChapterNewWords(App a) {
    if (a.bctMode) return const [];
    final snap = activeSnapshot(a);
    final ch = snap.hskChapter;
    if (ch == null) return const [];
    return [for (final w in ch.words) if (!a.lm.mem.containsKey(w.id)) w];
  }

  // ---- Interactive Chapter Test-Out Question Generator (8–10 mixed items) ----
  static List<TestOutQuestion> buildChapterTestOut(App a, SyllabusChapter ch, {int count = 8}) {
    final pool = ch.words.isNotEmpty ? ch.words : a.by(ch.level);
    final levelPool = a.by(ch.level);
    if (pool.isEmpty || levelPool.length < 3) return const [];
    final rng = math.Random(ch.id.hashCode ^ a.lm.today());
    final picked = List<Word>.from(pool)..shuffle(rng);
    final qs = <TestOutQuestion>[];
    final target = math.min(count, picked.length);

    for (var i = 0; i < target; i++) {
      final w = picked[i];
      final askPinyin = i % 3 == 1 && ch.level <= 3;
      final distractors = <Word>[];
      final cand = List<Word>.from(levelPool)..shuffle(rng);
      for (final d in cand) {
        if (d.id == w.id) continue;
        final val = askPinyin ? d.p : a.tr(d);
        final want = askPinyin ? w.p : a.tr(w);
        if (val.isEmpty || val == want) continue;
        if (distractors.any((x) => (askPinyin ? x.p : a.tr(x)) == val)) continue;
        distractors.add(d);
        if (distractors.length >= 2) break;
      }
      if (distractors.length < 2) continue;
      final opts = <String>[
        askPinyin ? w.p : a.tr(w),
        askPinyin ? distractors[0].p : a.tr(distractors[0]),
        askPinyin ? distractors[1].p : a.tr(distractors[1]),
      ];
      final correct = opts[0];
      opts.shuffle(rng);
      qs.add(TestOutQuestion(
        prompt: w.h,
        sub: askPinyin ? a.tr(w) : (ch.level <= 3 ? w.p : ''),
        options: opts,
        answerIndex: opts.indexOf(correct),
        word: w,
        isPinyin: askPinyin,
      ));
    }
    return qs;
  }

  static List<TestOutQuestion> buildBctTestOut(App a, BctModule mod, {int count = 8}) {
    final all = a.lm.bct?.words.where((w) => w.b == mod.book).toList() ?? const <BctW>[];
    final pool = mod.words.isNotEmpty ? mod.words : all;
    if (pool.isEmpty || all.length < 3) return const [];
    final rng = math.Random(mod.id.hashCode ^ a.lm.today());
    final picked = List<BctW>.from(pool)..shuffle(rng);
    final qs = <TestOutQuestion>[];
    final target = math.min(count, picked.length);
    String trOf(BctW w) => w.t[a.lang] ?? w.t['en'] ?? w.t['id'] ?? w.p;

    for (var i = 0; i < target; i++) {
      final w = picked[i];
      final want = trOf(w);
      final dists = <String>[];
      final cand = List<BctW>.from(all)..shuffle(rng);
      for (final d in cand) {
        if (d.h == w.h) continue;
        final v = trOf(d);
        if (v.isEmpty || v == want || dists.contains(v)) continue;
        dists.add(v);
        if (dists.length >= 2) break;
      }
      if (dists.length < 2) continue;
      final opts = [want, dists[0], dists[1]]..shuffle(rng);
      qs.add(TestOutQuestion(
        prompt: w.h,
        sub: mod.book == 'a' ? w.p : '',
        options: opts,
        answerIndex: opts.indexOf(want),
      ));
    }
    return qs;
  }

  // ---- 5-Skill CLEC Competence Telemetry (Listen, Speak, Read, Write, Grammar) ----
  static FiveSkills computeFiveSkills(App a) {
    final lm = a.lm;
    final sy = _sy(a);
    final missions = _strSet(sy, 'm').length;
    final strokes = _strSet(sy, 'st').length;

    if (a.bctMode) {
      final info = a.bctInfo;
      final total = math.max(1, info.total);
      final base = ((info.solid / total) * 100).round().clamp(0, 100);
      final acc = info.answers >= 5 ? ((info.right * 100) / info.answers).round().clamp(0, 100) : base;
      final speak = (base * 0.6 + missions * 12).round().clamp(0, 100);
      final gram = (base * 0.7 + _strSet(sy, 'g').length * 10).round().clamp(0, 100);
      return FiveSkills(
        listen: ((base + acc) ~/ 2).clamp(0, 100),
        speak: speak,
        read: acc,
        write: (base * 0.65 + strokes * 10).round().clamp(0, 100),
        grammar: gram,
      );
    }

    final lv = (lm.realm() >= 1 ? lm.baseLevel() : a.level).clamp(1, 6);
    final lvWords = a.by(lv);
    var listenSum = 0.0, readSum = 0.0, writeSum = 0.0, nMem = 0;
    final now = lm.now();
    for (final w in lvWords) {
      final m = lm.mem[w.id];
      if (m == null) continue;
      nMem++;
      final r = lm.rEff(w.id, m, now);
      readSum += r;
      listenSum += m.s != null ? r : r * 0.72;
      writeSum += m.f != null ? r : r * 0.55;
    }
    final cov = lvWords.isNotEmpty ? (nMem / lvWords.length).clamp(0.0, 1.0) : 0.0;
    final read = nMem == 0 ? 0 : (((readSum / nMem) * 0.65 + cov * 0.35) * 100).round().clamp(0, 100);
    final listen = nMem == 0 ? 0 : (((listenSum / nMem) * 0.65 + cov * 0.35) * 100).round().clamp(0, 100);
    final writeBase = nMem == 0 ? 0 : (((writeSum / nMem) * 0.55 + cov * 0.30) * 100).round();
    final write = (writeBase + strokes * 8).clamp(0, 100);

    final gPts = a.gram?.inBook('h3', lv) ?? const <GPoint>[];
    final gHeld = gPts.where((p) => a.gprog.j.containsKey(p.id)).length;
    final gMark = _strSet(sy, 'g').where((id) => id.startsWith('h$lv-')).length;
    final grammar = gPts.isEmpty
        ? (gMark * 12).clamp(0, 100)
        : (((gHeld / gPts.length) * 85) + gMark * 4).round().clamp(0, 100);

    final mLv = _strSet(sy, 'm').where((id) => id.startsWith('h$lv-')).length;
    final speak = (listen * 0.45 + mLv * 14).round().clamp(0, 100);

    return FiveSkills(listen: listen, speak: speak, read: read, write: write, grammar: grammar);
  }

  // ---- Curated Thematic Chapter Specs (HSK 1–6 & BCT A–B) ----
  static List<_HskSpec> _hskSpecs(int lv) => switch (lv) {
    1 => _hsk1Specs,
    2 => _hsk2Specs,
    3 => _hsk3Specs,
    4 => _hsk4Specs,
    5 => _hsk5Specs,
    _ => _hsk6Specs,
  };
}

class _HskSpec {
  final String zhTag;
  final String dailyId;
  final Map<String, String> title;
  final Set<String> seeds;
  final Map<String, String> l1Tip;
  const _HskSpec(this.zhTag, this.dailyId, this.title, this.seeds, this.l1Tip);
}

class _BctSpec {
  final String sealZh;
  final Map<String, String> title;
  final List<String> keywords;
  const _BctSpec(this.sealZh, this.title, this.keywords);
}

const _tipAdjNoShi = {
  'id': 'Kata sifat tidak memakai 是: katakan 我很好 / 很好吃, bukan 我是很好.',
  'en': 'Do not put 是 before adjectives: say 我很好 / 很好吃, never 我是很好.',
  'th': 'ไม่ใส่ 是 หน้าคำคุณศัพท์: ใช้ 我很好 / 很好吃 แทน 我是很好',
  'vi': 'Không đặt 是 trước tính từ: nói 我很好 / 很好吃, không nói 我是很好.',
};
const _tipMeasureWord = {
  'id': 'Angka + benda selalu butuh kata satuan di tengahnya: 一杯茶, 两个人, 三本书.',
  'en': 'Number + noun always needs a measure word in between: 一杯茶, 两个人, 三本书.',
  'th': 'ตัวเลข + คำนามต้องมีลักษณนามคั่นเสมอ: 一杯茶, 两个人, 三本书',
  'vi': 'Số đếm + danh từ luôn cần lượng từ ở giữa: 一杯茶, 两个人, 三本书.',
};
const _tipTimePlace = {
  'id': 'Urutan kalimat Mandarin: Subjek + Waktu + Tempat + Aksi (我明天在家学习).',
  'en': 'Mandarin word order: Subject + Time + Place + Action (我明天在家学习).',
  'th': 'ลำดับประโยคจีน: ประธาน + เวลา + สถานที่ + กริยา (我明天在家学习)',
  'vi': 'Trật tự câu tiếng Trung: Chủ ngữ + Thời gian + Nơi chốn + Hành động (我明天在家学习).',
};
const _tipModifierDe = {
  'id': 'Pemilik & penjelas diletakkan SEBELUM benda: 我的书 (bukuku), 中国菜 (masakan Tiongkok).',
  'en': 'Possessors & modifiers always go BEFORE the noun: 我的书, 中国菜.',
  'th': 'ส่วนขยายวางไว้หน้าคำนามเสมอ: 我的书 (หนังสือของฉัน), 中国菜',
  'vi': 'Định ngữ luôn đứng TRƯỚC danh từ: 我的书 (sách của tôi), 中国菜.',
};
const _tipLeAspect = {
  'id': '了 menandai aksi selesai atau perubahan keadaan, bukan penanda waktu lampau seperti bahasa Inggris.',
  'en': '了 marks completed action or a new state, not simple past tense.',
  'th': '了 บอกการกระทำที่เสร็จสิ้นหรือสภาพที่เปลี่ยนไป ไม่ใช่รูปอดีตกาลเสมอไป',
  'vi': '了 đánh dấu hành động hoàn thành hoặc trạng thái mới, không đơn thuần là thì quá khứ.',
};
const _tipBaBei = {
  'id': 'Pola 把 menekankan perlakuan pada objek (把门关上), sedangkan 被 menekankan dampak pasif.',
  'en': '把 highlights handling an object (把门关上); 被 highlights passive impact.',
  'th': 'โครงสร้าง 把 เน้นการจัดการกรรม (把门关上) ส่วน 被 เน้นการถูกกระทำ',
  'vi': 'Câu chữ 把 nhấn mạnh xử lý tân ngữ (把门关上), còn 被 nhấn mạnh bị động.',
};

// HSK 1: 10 thematic chapters (~30 words/chapter, aligned with BLCU HSK Standard Course + daily_talk h1-01..20)
const _hsk1Specs = <_HskSpec>[
  _HskSpec('你好·认识', 'h1-01', {'id': 'Sapaan & Perkenalan', 'en': 'Greetings & Introductions', 'th': 'ทักทายและแนะนำตัว', 'vi': 'Chào hỏi & Tự giới thiệu'},
    {'你', '好', '我', '他', '她', '们', '叫', '什', '么', '名', '字', '是', '认', '识', '高', '兴', '谢', '对', '不', '起', '没', '关', '系', '再', '见', '请', '问', '中', '国', '人'}, _tipAdjNoShi),
  _HskSpec('点菜·喝茶', 'h1-02', {'id': 'Pesan Makan & Minuman', 'en': 'Ordering Food & Drinks', 'th': 'สั่งอาหารและเครื่องดื่ม', 'vi': 'Gọi món ăn & đồ uống'},
    {'吃', '喝', '茶', '水', '米', '饭', '菜', '面', '包', '子', '苹', '果', '杯', '店', '想', '要', '热', '冷', '甜', '蛋', '奶', '咖', '啡', '肉', '鱼'}, _tipMeasureWord),
  _HskSpec('买东西·价格', 'h1-03', {'id': 'Belanja & Angka Harga', 'en': 'Shopping & Asking Prices', 'th': 'ซื้อของและถามราคา', 'vi': 'Mua sắm & Hỏi giá'},
    {'买', '卖', '东', '西', '多', '少', '钱', '块', '毛', '百', '千', '一', '二', '两', '三', '四', '五', '六', '七', '八', '九', '十', '零', '贵', '便', '宜', '商', '店', '衣', '服'}, _tipMeasureWord),
  _HskSpec('时间·日程', 'h1-04', {'id': 'Waktu, Hari & Jadwal', 'en': 'Time, Days & Schedule', 'th': 'เวลา วัน และตารางนัด', 'vi': 'Thời gian, Ngày & Lịch trình'},
    {'今', '天', '明', '昨', '年', '月', '日', '号', '星', '期', '点', '分', '钟', '半', '现', '在', '上', '午', '下', '早', '晚', '时', '候', '每', '忙', '空'}, _tipTimePlace),
  _HskSpec('家人·职业', 'h1-05', {'id': 'Keluarga & Pekerjaan', 'en': 'Family & Occupations', 'th': 'ครอบครัวและอาชีพ', 'vi': 'Gia đình & Nghề nghiệp'},
    {'家', '爸', '妈', '哥', '姐', '弟', '妹', '儿', '女', '孩', '夫', '妻', '老', '师', '学', '生', '医', '工', '作', '朋', '友', '同', '岁', '大', '小', '爱'}, _tipModifierDe),
  _HskSpec('地方·方向', 'h1-18', {'id': 'Lokasi & Arah Dasar', 'en': 'Places & Basic Directions', 'th': 'สถานที่และทิศทางพื้นฐาน', 'vi': 'Địa điểm & Phương hướng'},
    {'在', '哪', '儿', '里', '这', '那', '前', '后', '左', '右', '上', '下', '边', '旁', '外', '间', '房', '门', '楼', '路', '远', '近', '厕', '所', '找'}, _tipTimePlace),
  _HskSpec('出行·交通', 'h1-19', {'id': 'Transportasi & Bepergian', 'en': 'Transport & Getting Around', 'th': 'การเดินทางและขนส่ง', 'vi': 'Đi lại & Phương tiện'},
    {'去', '来', '回', '到', '走', '坐', '开', '车', '飞', '机', '火', '地', '铁', '站', '票', '出', '租', '公', '交', '快', '慢', '旅', '行', '玩'}, _tipTimePlace),
  _HskSpec('天气·日常', 'h1-07', {'id': 'Cuaca & Aktivitas Harian', 'en': 'Weather & Daily Life', 'th': 'อากาศและกิจวัตรประจำวัน', 'vi': 'Thời tiết & Sinh hoạt'},
    {'天', '气', '冷', '热', '雨', '雪', '风', '阴', '晴', '暖', '凉', '穿', '睡', '觉', '起', '床', '洗', '休', '息', '运', '动', '跑', '步', '游', '泳'}, _tipAdjNoShi),
  _HskSpec('兴趣·周末', 'h1-15', {'id': 'Hobi & Rencana Akhir Pekan', 'en': 'Hobbies & Weekend Plans', 'th': 'งานอดิเรกและแผนวันหยุด', 'vi': 'Sở thích & Kế hoạch cuối tuần'},
    {'喜', '欢', '歌', '唱', '音', '乐', '影', '球', '运', '动', '游', '泳', '跑', '公', '园', '周', '末', '玩', '画'}, _tipModifierDe),
  _HskSpec('联系·相约', 'h1-09', {'id': 'Telepon, Kontak & Janji', 'en': 'Calls, Contacts & Plans', 'th': 'โทรศัพท์ ติดต่อ และนัดหมาย', 'vi': 'Điện thoại, Liên hệ & Hẹn gặp'},
    {'打', '电', '话', '手', '机', '号', '码', '给', '发', '信', '网', '脑', '帮', '助', '等', '客', '气', '送', '约', '见', '聊', '告', '诉', '知', '道'}, _tipLeAspect),
];

// HSK 2: 10 thematic chapters (~20 words/chapter, aligned with daily_talk h2-01..20)
const _hsk2Specs = <_HskSpec>[
  _HskSpec('问路·交通', 'h2-01', {'id': 'Tanya Arah & Naik Taksi', 'en': 'Directions & Taking a Taxi', 'th': 'ถามทางและนั่งแท็กซี่', 'vi': 'Hỏi đường & Đi taxi'},
    {'路', '往', '拐', '直', '离', '附', '近', '口', '桥', '红', '绿', '灯', '司', '机', '车', '站', '场'}, _tipTimePlace),
  _HskSpec('订票·旅行', 'h2-03', {'id': 'Tiket Kereta & Perjalanan', 'en': 'Train Tickets & Travel', 'th': 'ซื้อตั๋วรถไฟและท่องเที่ยว', 'vi': 'Mua vé tàu & Du lịch'},
    {'票', '张', '旅', '游', '景', '区', '护', '照', '行', '李', '准', '备', '发', '到', '达', '早', '晚'}, _tipMeasureWord),
  _HskSpec('订座·做客', 'h2-04', {'id': 'Reservasi & Jamuan Makan', 'en': 'Reservations & Hosting', 'th': 'จองโต๊ะและเชิญเพื่อนทานข้าว', 'vi': 'Đặt bàn & Mời khách'},
    {'订', '位', '桌', '餐', '厅', '点', '味', '道', '辣', '咸', '酸', '饱', '饿', '请', '客', '厨'}, _tipLeAspect),
  _HskSpec('衣服·尺码', 'h2-06', {'id': 'Belanja Baju & Tawar Harga', 'en': 'Clothes, Sizes & Bargaining', 'th': 'ซื้อเสื้อผ้าและต่อราคา', 'vi': 'Mua quần áo & Mặc cả'},
    {'穿', '件', '条', '双', '鞋', '裤', '裙', '颜', '色', '白', '黑', '红', '蓝', '黄', '合', '适', '折'}, _tipMeasureWord),
  _HskSpec('银行·换钱', 'h2-12', {'id': 'Tukar Uang di Bank', 'en': 'Exchanging Money at a Bank', 'th': 'แลกเงินที่ธนาคาร', 'vi': 'Đổi tiền ở ngân hàng'},
    {'银', '行', '换', '钱', '卡', '存', '取', '码', '付', '万', '千', '百', '块', '元', '零', '签', '字'}, _tipTimePlace),
  _HskSpec('健康·买药', 'h2-18', {'id': 'Kesehatan & Beli Obat', 'en': 'Health & Pharmacy Visit', 'th': 'สุขภาพและซื้อยา', 'vi': 'Sức khỏe & Mua thuốc'},
    {'病', '痛', '疼', '发', '烧', '感', '冒', '药', '身', '体', '头', '眼', '睛', '肚', '舒', '服', '休', '息'}, _tipLeAspect),
  _HskSpec('理发·服务', 'h2-09', {'id': 'Potong Rambut di Salon', 'en': 'Getting a Haircut', 'th': 'ตัดผมที่ร้าน', 'vi': 'Cắt tóc ở tiệm'},
    {'剪', '头', '发', '洗', '短', '长', '前', '后', '面', '镜', '满', '卡', '等', '坐'}, _tipBaBei),
  _HskSpec('兴趣·健身', 'h2-10', {'id': 'Olahraga, Gym & Akhir Pekan', 'en': 'Sports, Gym & Weekends', 'th': 'กีฬา ฟิตเนส และวันหยุด', 'vi': 'Thể thao, Gym & Cuối tuần'},
    {'跑', '跳', '踢', '篮', '足', '泳', '健', '身', '练', '比', '赛', '赢', '输', '累', '放', '松', '假'}, _tipAdjNoShi),
  _HskSpec('电影·邀约', 'h2-15', {'id': 'Ajak Nonton Film', 'en': 'A Night at the Movies', 'th': 'ชวนไปดูหนัง', 'vi': 'Rủ nhau đi xem phim'},
    {'影', '院', '票', '场', '晚', '坐', '后', '笑', '哭', '意', '思', '演', '舞', '门', '口'}, _tipModifierDe),
  _HskSpec('失物·咖啡', 'h2-17', {'id': 'Barang Hilang di Kafe', 'en': 'Lost Item at a Café', 'th': 'ของหายที่ร้านกาแฟ', 'vi': 'Quên đồ ở quán cà phê'},
    {'丢', '找', '忘', '记', '包', '黑', '色', '颜', '刚', '才', '别', '急', '坐', '桌', '手', '机'}, _tipLeAspect),
];

// HSK 3–6: Built cleanly from real daily_talk.bin topic sequence (16 for HSK 3, 20 for HSK 4–6)
const _hsk3Specs = <_HskSpec>[
  _HskSpec('办入住·酒店', 'h3-01', {'id': 'Check-in & Fasilitas Hotel', 'en': 'Hotel Check-in & Requests', 'th': 'เช็กอินและสิ่งอำนวยความสะดวกโรงแรม', 'vi': 'Nhận phòng khách sạn'}, {'酒', '店', '房', '间', '退', '押', '钥', '匙', '梯', '净', '安', '静'}, _tipTimePlace),
  _HskSpec('看病·药房', 'h3-02', {'id': 'Ke Dokter & Apotek', 'en': 'Visiting a Doctor', 'th': 'ไปหาหมอและร้านยา', 'vi': 'Đi khám bác sĩ & nhà thuốc'}, {'医', '院', '检', '查', '症', '状', '打', '针', '健', '康', '护'}, _tipLeAspect),
  _HskSpec('改时间·预约', 'h3-03', {'id': 'Mengatur & Mengubah Janji', 'en': 'Rescheduling an Appointment', 'th': 'เลื่อนนัดหมาย', 'vi': 'Sắp xếp & đổi lịch hẹn'}, {'约', '改', '推', '迟', '提', '前', '确', '认', '临', '时', '碰'}, _tipTimePlace),
  _HskSpec('寄快递·物流', 'h3-04', {'id': 'Kirim Paket di Ekspedisi', 'en': 'Sending a Package', 'th': 'ส่งพัสดุไปรษณีย์', 'vi': 'Gửi bưu kiện chuyển phát'}, {'寄', '快', '递', '重', '填', '单', '保', '碎', '箱', '收'}, _tipBaBei),
  _HskSpec('同事·互助', 'h3-05', {'id': 'Minta Bantuan Rekan Kerja', 'en': 'Asking a Colleague for Help', 'th': 'ขอความช่วยเหลือเพื่อนร่วมงาน', 'vi': 'Nhờ đồng nghiệp giúp đỡ'}, {'同', '事', '帮', '忙', '麻', '烦', '解', '决', '办', '公', '资', '料'}, _tipModifierDe),
  _HskSpec('维修·电子', 'h3-06', {'id': 'Perbaiki Barang Elektronik', 'en': 'Repairing Electronics', 'th': 'ซ่อมอุปกรณ์อิเล็กทรอนิกส์', 'vi': 'Sửa chữa thiết bị điện tử'}, {'坏', '修', '屏', '幕', '电', '池', '充', '保', '质', '检'}, _tipBaBei),
  _HskSpec('生日·礼物', 'h3-07', {'id': 'Ulang Tahun & Memilih Hadiah', 'en': 'Birthdays & Choosing Gifts', 'th': 'วันเกิดและเลือกของขวัญ', 'vi': 'Sinh nhật & Chọn quà'}, {'礼', '物', '蛋', '糕', '祝', '贺', '惊', '喜', '挑', '选', '送'}, _tipMeasureWord),
  _HskSpec('电影·读书', 'h3-08', {'id': 'Membahas Film & Buku', 'en': 'Discussing Movies & Books', 'th': 'คุยเรื่องหนังและหนังสือ', 'vi': 'Thảo luận phim & sách'}, {'感', '动', '剧', '情', '角', '色', '作', '者', '印', '象', '推', '荐'}, _tipModifierDe),
  _HskSpec('失物·招领', 'h3-09', {'id': 'Lapor Barang Tertinggal', 'en': 'Lost & Found Inquiry', 'th': 'แจ้งของหาย', 'vi': 'Báo mất & tìm đồ'}, {'丢', '忘', '落', '包', '证', '联', '系', '登', '记', '认', '领'}, _tipLeAspect),
  _HskSpec('报班·课程', 'h3-10', {'id': 'Daftar Kelas & Kursus', 'en': 'Enrolling in a Course', 'th': 'สมัครเรียนคอร์ส', 'vi': 'Đăng ký khóa học'}, {'报', '名', '课', '程', '水', '平', '练', '习', '成', '绩', '提', '高'}, _tipTimePlace),
  _HskSpec('合租·室友', 'h3-13', {'id': 'Mencari Teman Sekamar', 'en': 'Finding a Roommate', 'th': 'หาเพื่อนร่วมห้อง', 'vi': 'Tìm bạn ở ghép'}, {'租', '室', '友', '习', '惯', '卫', '生', '分', '摊', '厨', '房'}, _tipAdjNoShi),
  _HskSpec('改签·航班', 'h3-14', {'id': 'Ubah Jadwal Tiket Pesawat', 'en': 'Rescheduling a Flight', 'th': 'เปลี่ยนตั๋วเครื่องบิน', 'vi': 'Đổi lịch vé máy bay'}, {'航', '班', '登', '机', '改', '签', '延', '误', '座', '舱', '差', '价'}, _tipBaBei),
  _HskSpec('计划·假期', 'h3-16', {'id': 'Merencanakan Liburan Bersama', 'en': 'Planning a Holiday Together', 'th': 'วางแผนเที่ยวด้วยกัน', 'vi': 'Lên kế hoạch du lịch chung'}, {'假', '期', '打', '算', '攻', '略', '风', '景', '拍', '照', '预'}, _tipTimePlace),
  _HskSpec('报修·住房', 'h3-17', {'id': 'Lapor Kerusakan ke Pemilik Kos', 'en': 'Reporting a Home Issue', 'th': 'แจ้งซ่อมหอพัก', 'vi': 'Báo hỏng đồ cho chủ nhà'}, {'空', '调', '漏', '响', '房', '东', '联', '系', '师', '傅', '尽', '快'}, _tipBaBei),
  _HskSpec('换码·购物', 'h3-18', {'id': 'Tukar Ukuran di Toko', 'en': 'Exchanging Sizes in Store', 'th': 'เปลี่ยนไซส์เสื้อผ้าที่ร้าน', 'vi': 'Đổi cỡ đồ tại cửa hàng'}, {'尺', '码', '换', '退', '小', '票', '吊', '牌', '试', '穿', '库', '存'}, _tipMeasureWord),
  _HskSpec('作息·习惯', 'h3-20', {'id': 'Kebiasaan Tidur & Hidup Sehat', 'en': 'Sleep & Healthy Habits', 'th': 'การนอนและสุขภาพดี', 'vi': 'Thói quen ngủ & sống khỏe'}, {'熬', '夜', '早', '睡', '精', '神', '饮', '食', '坚', '持', '养', '成'}, _tipLeAspect),
];

List<_HskSpec> _makeLevelSpecs(int lv, List<(String zh, String daily, String id, String en, String th, String vi, String seeds)> rows) => [
  for (var i = 0; i < rows.length; i++)
    _HskSpec(
      rows[i].$1,
      rows[i].$2,
      {'id': rows[i].$3, 'en': rows[i].$4, 'th': rows[i].$5, 'vi': rows[i].$6},
      rows[i].$7.split('').where((c) => c.trim().isNotEmpty).toSet(),
      switch (syllabusTips[rows[i].$2]) {
        final t? => {'id': t[0], 'en': t[1], 'th': t[2], 'vi': t[3]},
        _ => i % 3 == 0 ? _tipBaBei : (i % 3 == 1 ? _tipLeAspect : _tipModifierDe),
      },
    ),
];

final _hsk4Specs = _makeLevelSpecs(4, const [
  ('退换·售后', 'h4-01', 'Tukar & Retur Barang', 'Returns & Exchanges', 'เปลี่ยนหรือคืนสินค้า', 'Đổi trả hàng hóa', '退换货质量售后发票'),
  ('面试·求职', 'h4-02', 'Wawancara Kerja', 'Job Interview', 'สัมภาษณ์งาน', 'Phỏng vấn xin việc', '面试简历经验优势职位'),
  ('租房·合同', 'h4-03', 'Sewa Apartemen', 'Renting an Apartment', 'เช่าอพาร์ตเมนต์', 'Thuê căn hộ', '租房合同押金交通周边'),
  ('银行·支付', 'h4-04', 'Bank & Pembayaran Digital', 'Banking & Digital Pay', 'ธนาคารและการชำระเงิน', 'Ngân hàng & Thanh toán số', '银行转账支付账户安全'),
  ('旅行·安排', 'h4-05', 'Merencanakan Liburan', 'Trip Planning', 'วางแผนท่องเที่ยว', 'Lên kế hoạch du lịch', '行程安排景点特色体验'),
  ('机场·延误', 'h4-06', 'Kendala Tiket Bandara', 'Flight Delay at Airport', 'ปัญหาตั๋วที่สนามบิน', 'Trễ chuyến ở sân bay', '航班延误取消证明补偿'),
  ('外卖·投诉', 'h4-07', 'Komplain Pesanan Online', 'Delivery Issue', 'ปัญหาสั่งอาหารออนไลน์', 'Khiếu nại giao đồ ăn', '外卖超时漏送退款联系'),
  ('健康·生活', 'h4-08', 'Gaya Hidup Sehat', 'Healthy Lifestyle', 'วิถีชีวิตเพื่อสุขภาพ', 'Lối sống lành mạnh', '饮食均衡锻炼压力调节'),
  ('请假·职场', 'h4-09', 'Minta Izin Cuti Kantor', 'Requesting Work Leave', 'ขอลางาน', 'Xin nghỉ phép công ty', '请假批准安排负责进度'),
  ('学习·方法', 'h4-10', 'Tips Belajar Mandarin', 'Mandarin Study Methods', 'วิธีเรียนภาษาจีน', 'Kinh nghiệm học tiếng Trung', '积累方法坚持效率记忆'),
  ('续租·谈判', 'h4-11', 'Negosiasi Perpanjangan Sewa', 'Lease Renewal Talk', 'เจรจาต่อสัญญาเช่า', 'Đàm phán gia hạn thuê', '续租涨价商量条件合理'),
  ('网购·维权', 'h4-12', 'Salah Kirim Belanja Online', 'Wrong Online Order', 'แก้ปัญหาส่งของผิด', 'Xử lý giao nhầm đơn', '网购客服核对寄回运费'),
  ('实习·科技', 'h4-13', 'Wawancara Magang Tech', 'Tech Internship Interview', 'สัมภาษณ์ฝึกงานสายเทค', 'Phỏng vấn thực tập công nghệ', '实习项目团队技术能力'),
  ('开户·理财', 'h4-14', 'Rekening & Mobile Banking', 'Account & Mobile Bank', 'เปิดบัญชีและแอปธนาคาร', 'Mở tài khoản & Mobile Banking', '证件办理开通密码限额'),
  ('体检·减压', 'h4-15', 'Konsultasi Stres & Pola Makan', 'Stress & Diet Checkup', 'ปรึกษาหมอเรื่องเครียด', 'Tư vấn bác sĩ về stress', '检查指标睡眠营养建议'),
  ('聚会·组织', 'h4-16', 'Mengatur Reuni Alumni', 'Organizing a Reunion', 'จัดงานเลี้ยงรุ่น', 'Tổ chức họp lớp', '组织通知统计场地回忆'),
  ('交接·责任', 'h4-17', 'Cuti & Serah Terima Kerja', 'Leave & Work Handover', 'ส่งมอบงานก่อนลา', 'Bàn giao công việc', '交接清单文档紧急联系'),
  ('文艺·影评', 'h4-18', 'Diskusi Film & Buku Favorit', 'Books & Film Discussion', 'คุยเรื่องหนังและหนังสือโปรด', 'Thảo luận phim & sách hay', '表达观点深刻结构启发'),
  ('签证·留学', 'h4-19', 'Perpanjang Izin Pelajar', 'Student Permit Extension', 'ต่อวีซ่านักเรียน', 'Gia hạn giấy phép du học', '材料申请审核期限证明'),
  ('数码·对比', 'h4-20', 'Bandingkan Spesifikasi Laptop', 'Comparing Laptop Specs', 'เปรียบเทียบสเปกโน้ตบุ๊ก', 'So sánh cấu hình laptop', '性能配置性价比屏幕电池'),
]);

final _hsk5Specs = _makeLevelSpecs(5, const [
  ('项目·节点', 'h5-01', 'Diskusi Proyek & Tenggat', 'Project Timeline Discussion', 'หารือกำหนดการโปรเจกต์', 'Thảo luận tiến độ dự án', '项目节点风险协调交付'),
  ('升级·售后', 'h5-02', 'Eskalasi Komplain Layanan', 'Escalating Service Issue', 'ร้องเรียนบริการและขอทางออก', 'Khiếu nại dịch vụ', '投诉升级方案赔偿效率'),
  ('文化·职场', 'h5-03', 'Perbedaan Budaya Kerja', 'Workplace Culture', 'ความต่างวัฒนธรรมองค์กร', 'Khác biệt văn hóa công sở', '文化沟通习惯尊重适应'),
  ('远程·协作', 'h5-04', 'Kerja Jarak Jauh & Teknologi', 'Tech & Remote Work', 'งานทางไกลและเทคโนโลยี', 'Làm việc từ xa & công nghệ', '远程工具效率边界协作'),
  ('分工·优先', 'h5-05', 'Pembagian Tugas & Prioritas', 'Task Priorities', 'จัดลำดับความสำคัญงาน', 'Phân chia ưu tiên việc', '分工核心优先资源分配'),
  ('教育·线上', 'h5-06', 'Pendidikan Online vs Tatap Muka', 'Online vs Offline Study', 'การเรียนออนไลน์กับห้องเรียน', 'Học trực tuyến & trực tiếp', '教育互动自律效果模式'),
  ('租赁·博弈', 'h5-07', 'Nego Harga Sewa & Syarat', 'Negotiating Lease Terms', 'เจรจาค่าเช่าและเงื่อนไข', 'Đàm phán giá thuê', '市场行情让步条款双赢'),
  ('活动·社区', 'h5-08', 'Mengatur Acara Komunitas', 'Community Event Planning', 'จัดกิจกรรมชุมชน', 'Tổ chức sự kiện cộng đồng', '筹备宣传招募预算流程'),
  ('消费·渠道', 'h5-09', 'Belanja Online vs Toko Fisik', 'Online vs Retail Shopping', 'ช้อปออนไลน์กับหน้าร้าน', 'Mua sắm online & cửa hàng', '体验便利比较消费趋势'),
  ('平衡·心态', 'h5-10', 'Stres & Keseimbangan Hidup', 'Work-Life Balance', 'สมดุลชีวิตและความเครียด', 'Cân bằng cuộc sống', '情绪调节焦虑休息界限'),
  ('绩效·复盘', 'h5-11', 'Evaluasi Kinerja Tahunan', 'Annual Performance Review', 'ประเมินผลงานประจำปี', 'Đánh giá hiệu suất năm', '指标成果不足成长目标'),
  ('办公·辩论', 'h5-12', 'Debat Kerja Remote vs Kantor', 'Remote vs Office Debate', 'โต้แย้งงานรีโมตกับออฟฟิศ', 'Tranh luận làm từ xa & văn phòng', '灵活归属感管理成本'),
  ('跨部·冲突', 'h5-13', 'Konflik Jadwal Lintas Tim', 'Cross-Team Schedule Conflict', 'แก้ปัญหาตารางชนข้ามทีม', 'Xung đột lịch liên phòng', '冲突妥协调整共识推进'),
  ('理财·风险', 'h5-14', 'Tabungan & Manajemen Risiko', 'Savings & Risk Basics', 'การออมและบริหารความเสี่ยง', 'Tiết kiệm & quản trị rủi ro', '储蓄收益风险分散规划'),
  ('环保·志愿', 'h5-15', 'Proposal Proyek Lingkungan', 'Eco-Volunteer Pitch', 'เสนอโครงการอาสาสิ่งแวดล้อม', 'Đề xuất dự án môi trường', '环保公益参与影响持续'),
  ('变革·就业', 'h5-16', 'Dampak Teknologi di Dunia Kerja', 'Tech Impact on Careers', 'ผลกระทบเทคโนโลยีต่องาน', 'Tác động công nghệ lên nghề nghiệp', '转型技能替代创新机会'),
  ('调解·邻里', 'h5-17', 'Mediasi Keluhan Renovasi', 'Mediating Noise Complaints', 'ไกล่เกลี่ยเสียงรบกวนรีโนเวต', 'Hòa giải khiếu nại sửa nhà', '噪音施工体谅协议时段'),
  ('创业·路演', 'h5-18', 'Presentasi Rencana Bisnis', 'Business Plan Pitch', 'นำเสนอแผนธุรกิจกับพาร์ตเนอร์', 'Thuyết trình kế hoạch kinh doanh', '定位成本客群盈利合作'),
  ('减塑·倡议', 'h5-19', 'Kebijakan Ramah Lingkungan Kantor', 'Green Office Policy', 'นโยบายลดพลาสติกในออฟฟิศ', 'Chính sách xanh công sở', '减少浪费循环制度推动'),
  ('双语·成长', 'h5-20', 'Pendidikan Bilingual Anak', 'Bilingual Education', 'การศึกษาสองภาษาสำหรับเด็ก', 'Giáo dục song ngữ trẻ em', '环境母语培养引导阶段'),
]);

final _hsk6Specs = _makeLevelSpecs(6, const [
  ('生态·低碳', 'h6-01', 'Lingkungan & Gaya Hidup Hijau', 'Environment & Green Living', 'สิ่งแวดล้อมและวิถีชีวิตสีเขียว', 'Môi trường & lối sống xanh', '生态低碳循环可持续排放'),
  ('宏观·市场', 'h6-02', 'Analisis Tren Pasar & Ekonomi', 'Market & Economy Trends', 'วิเคราะห์แนวโน้มตลาดและเศรษฐกิจ', 'Phân tích thị trường & kinh tế', '宏观周期消费通胀结构'),
  ('调解·共识', 'h6-03', 'Mediasi Beda Pendapat Tim', 'Mediating Team Conflict', 'ไกล่เกลี่ยความเห็นต่างในทีม', 'Hòa giải bất đồng nhóm', '立场分歧倾听平衡共识'),
  ('舆论·隐私', 'h6-04', 'Media Sosial & Privasi Data', 'Social Media & Privacy', 'โซเชียลมีเดียและความเป็นส่วนตัว', 'Mạng xã hội & quyền riêng tư', '舆论隐私算法边界规范'),
  ('战略·长期', 'h6-05', 'Strategi Produk Jangka Panjang', 'Long-Term Product Strategy', 'วางกลยุทธ์ผลิตภัณฑ์ระยะยาว', 'Chiến lược sản phẩm dài hạn', '战略壁垒迭代布局增长'),
  ('智慧·出行', 'h6-06', 'Kota Pintar & Mobilitas Masa Depan', 'Smart Cities & Mobility', 'เมืองอัจฉริยะและคมนาคมอนาคต', 'Đô thị thông minh & giao thông', '智慧交通拥堵规划设施'),
  ('遗产·现代', 'h6-07', 'Pelestarian Budaya & Modernisasi', 'Heritage & Modernity', 'อนุรักษ์วัฒนธรรมกับความทันสมัย', 'Bảo tồn di sản & hiện đại hóa', '传统遗产传承改造活力'),
  ('专才·通才', 'h6-08', 'Karier: Spesialis vs Generalis', 'Specialist vs Generalist', 'สายอาชีพเฉพาะทางกับรอบด้าน', 'Chuyên sâu hay đa năng', '深耕跨界竞争路径天花板'),
  ('文旅·持续', 'h6-09', 'Pariwisata Berkelanjutan', 'Sustainable Tourism', 'การท่องเที่ยวอย่างยั่งยืน', 'Du lịch bền vững', '旅游承载保护商业平衡'),
  ('心理·休养', 'h6-10', 'Kesehatan Mental & Kualitas Istirahat', 'Mental Health & Rest', 'สุขภาพจิตและการพักผ่อน', 'Sức khỏe tinh thần & nghỉ ngơi', '心理倦怠恢复觉察节奏'),
  ('专访·文化', 'h6-11', 'Wawancara Media Pelestarian Budaya', 'Heritage Media Interview', 'สัมภาษณ์สื่อเรื่องวัฒนธรรม', 'Phỏng vấn báo chí về di sản', '受访阐述价值公众关注'),
  ('公关·危机', 'h6-12', 'Penanganan Krisis PR', 'Handling a PR Crisis', 'จัดการวิกฤตประชาสัมพันธ์', 'Xử lý khủng hoảng truyền thông', '危机回应透明信任修复'),
  ('论坛·绿经', 'h6-13', 'Panel Ekonomi Hijau Perkotaan', 'Urban Green Economy Panel', 'เวทีเสวนาเศรษฐกิจสีเขียว', 'Tọa đàm kinh tế xanh đô thị', '能源转型投资政策激励'),
  ('伦理·医疗', 'h6-14', 'Etika Privasi Data Kesehatan', 'Health Data Privacy Ethics', 'จริยธรรมข้อมูลสุขภาพ', 'Đạo đức dữ liệu y tế', '伦理授权敏感加密监管'),
  ('治理·限行', 'h6-15', 'Debat Pembatasan Kendaraan Kota', 'Downtown Car Restrictions', 'ถกประเด็นจำกัดรถใจกลางเมือง', 'Tranh luận hạn chế xe trung tâm', '治理排放配套民意效率'),
  ('青年·文创', 'h6-16', 'Tren Konsumsi & Ekonomi Kreatif', 'Youth & Creative Economy', 'เทรนด์บริโภคและเศรษฐกิจสร้างสรรค์', 'Xu hướng tiêu dùng sáng tạo', '文创审美情绪品牌升级'),
  ('议事·空间', 'h6-17', 'Revitalisasi Ruang Publik', 'Public Space Renewal', 'ฟื้นฟูพื้นที่สาธารณะ', 'Tái thiết không gian công cộng', '社区议事兼容设施参与'),
  ('深度·疗愈', 'h6-18', 'Refleksi Keseimbangan Hidup', 'Deep Work-Life Reflection', 'บทสนทนาเชิงลึกเรื่องชีวิต', 'Suy ngẫm cân bằng cuộc sống', '内耗取舍专注长期主义'),
  ('产学·合作', 'h6-19', 'Kemitraan Riset & Industri', 'University-Industry Research', 'ความร่วมมือวิจัยและอุตสาหกรรม', 'Hợp tác nghiên cứu & doanh nghiệp', '科研转化专利机制协同'),
  ('跨界·海外', 'h6-20', 'Refleksi Lintas Budaya Global', 'Cross-Cultural Living', 'มุมมองข้ามวัฒนธรรมต่างแดน', 'Trải nghiệm đa văn hóa', '归属偏见理解视角融合'),
]);

const _bctASpecs = <_BctSpec>[
  _BctSpec('入职', {'id': 'Dasar Perusahaan & Perkenalan', 'en': 'Company Basics & Introductions', 'th': 'พื้นฐานบริษัทและการแนะนำตัว', 'vi': 'Cơ bản công ty & Giới thiệu'}, ['company basics', 'company and org', 'greetings', 'people', 'personal', 'office']),
  _BctSpec('日常', {'id': 'Komunikasi & Layanan Harian', 'en': 'Everyday Workplace Services', 'th': 'การสื่อสารและบริการประจำวัน', 'vi': 'Giao tiếp & Dịch vụ công sở'}, ['everyday', 'bank, post', 'eating', 'body', 'daily', 'time', 'travel']),
  _BctSpec('会议', {'id': 'Janji, Jadwal & Rapat', 'en': 'Appointments & Meetings', 'th': 'นัดหมายและการประชุม', 'vi': 'Lịch hẹn & Cuộc họp'}, ['appointment', 'meeting', 'schedule', 'phone', 'correspondence']),
  _BctSpec('买卖', {'id': 'Produk, Jual Beli & Harga', 'en': 'Products, Pricing & Sales', 'th': 'สินค้า ราคา และการขาย', 'vi': 'Sản phẩm, Giá cả & Bán hàng'}, ['buying', 'product', 'shopping', 'price', 'sales', 'customer']),
  _BctSpec('物流', {'id': 'Pesanan, Transport & Logistik', 'en': 'Orders, Transport & Logistics', 'th': 'คำสั่งซื้อ ขนส่ง และโลจิสติกส์', 'vi': 'Đơn hàng, Vận tải & Logistics'}, ['transport', 'logistics', 'delivery', 'shipping', 'order', 'factory', 'manufactur']),
  _BctSpec('财务', {'id': 'Perbankan & Keuangan Dasar', 'en': 'Banking & Basic Finance', 'th': 'ธนาคารและการเงินพื้นฐาน', 'vi': 'Ngân hàng & Tài chính cơ bản'}, ['banking', 'finance', 'accounting', 'money', 'payment', 'tax']),
  _BctSpec('协作', {'id': 'Kata Kerja & Situasi Kantor', 'en': 'Core Action Verbs & Situations', 'th': 'คำกริยาและสถานการณ์ทำงาน', 'vi': 'Động từ & Tình huống văn phòng'}, ['verb', 'situation', 'adjective', 'describing', 'abstract']),
  _BctSpec('协议', {'id': 'Kontrak Dasar & Penutup', 'en': 'Basic Contracts & Wrap-up', 'th': 'สัญญาพื้นฐานและสรุปผล', 'vi': 'Hợp đồng cơ bản & Tổng kết'}, ['contract', 'law', 'closing', 'policy', 'hr', 'recruit']),
];

const _bctBSpecs = <_BctSpec>[
  _BctSpec('组织', {'id': 'Struktur Organisasi & SDM', 'en': 'Organization & HR Leadership', 'th': 'โครงสร้างองค์กรและ HR', 'vi': 'Cơ cấu tổ chức & Nhân sự'}, ['company', 'hr', 'human', 'recruit', 'manage', 'staff', 'office']),
  _BctSpec('公文', {'id': 'Korespondensi & Laporan Resmi', 'en': 'Formal Writing & Reports', 'th': 'จดหมายทางการและรายงาน', 'vi': 'Văn bản & Báo cáo chính thức'}, ['correspondence', 'writing', 'report', 'document', 'jargon', 'loanword']),
  _BctSpec('运营', {'id': 'Pemasaran, Iklan & Operasi Digital', 'en': 'Marketing & Digital Operations', 'th': 'การตลาด โฆษณา และดิจิทัล', 'vi': 'Tiếp thị, Quảng cáo & Vận hành số'}, ['advertising', 'marketing', 'media', 'digital', 'brand', 'retail', 'consumer']),
  _BctSpec('产业', {'id': 'Industri, Teknologi & Supply Chain', 'en': 'Industry, Tech & Supply Chain', 'th': 'อุตสาหกรรม เทคโนโลยี และซัพพลายเชน', 'vi': 'Công nghiệp, Công nghệ & Chuỗi cung ứng'}, ['electronics', 'automotive', 'agriculture', 'manufactur', 'supply', 'tech', 'energy']),
  _BctSpec('金融', {'id': 'Akuntansi, Investasi & Pasar Modal', 'en': 'Accounting, Investment & Markets', 'th': 'บัญชี การลงทุน และตลาดทุน', 'vi': 'Kế toán, Đầu tư & Thị trường vốn'}, ['accounting', 'investment', 'capital', 'banking', 'finance', 'audit', 'insurance']),
  _BctSpec('法务', {'id': 'Hukum Bisnis & Klausul Kontrak', 'en': 'Business Law & Contract Terms', 'th': 'กฎหมายธุรกิจและเงื่อนไขสัญญา', 'vi': 'Luật kinh doanh & Điều khoản hợp đồng'}, ['contract', 'law', 'legal', 'compliance', 'ip', 'risk']),
  _BctSpec('宏观', {'id': 'Ekonomi, Kebijakan & Global', 'en': 'Economy, Policy & Global Trade', 'th': 'เศรษฐกิจ นโยบาย และการค้าโลก', 'vi': 'Kinh tế, Chính sách & Toàn cầu'}, ['economy', 'policy', 'international', 'trade', 'macro', 'government']),
  _BctSpec('战略', {'id': 'Strategi Eksekutif & Negosiasi', 'en': 'Executive Strategy & Negotiation', 'th': 'กลยุทธ์ผู้บริหารและการเจรจา', 'vi': 'Chiến lược điều hành & Đàm phán'}, ['strategy', 'negotiation', 'executive', 'closing', 'abstract', 'situation']),
];
