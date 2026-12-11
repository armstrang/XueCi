import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:xueci/app/app.dart';
import 'package:xueci/app/backup.dart';
import 'package:xueci/app/syllabus.dart';
import 'package:xueci/app/syllabus_core.g.dart';
import 'package:xueci/app/syllabus_core_v1.g.dart';
import 'package:xueci/app/syllabus_core_v2.g.dart';
import 'package:xueci/app/syllabus_story.g.dart';
import 'package:xueci/app/syllabus_talk2.g.dart';
import 'package:xueci/app/syllabus_i18n.dart';
import 'package:xueci/app/syllabus_tips.dart';
import 'package:xueci/engine/learn.dart';
import 'package:xueci/app/syllabus_content.dart';
import 'package:xueci/ui/huhu_art.dart';
import 'package:xueci/ui/syllabus_scroll.dart';
import 'package:xueci/ui/qi.dart' show qiOn;
import 'package:xueci/ui/shell.dart';

import 'screens_test.dart' show bootApp, loadFonts;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<App> bootFresh({bool withProgress = false}) async {
    SyllabusEngine.clearCache();
    await bootApp({});
    final a = app;
    a.note['nav14'] = 1;
    a.note['back'] = a.lm.today();
    a.saveNote();
    if (withProgress) {
      // Seed 10 words from HSK 1 so app is out of newbie mode
      for (final w in a.by(1).take(10)) {
        a.lm.answer(w, Ans('m', true, ms: 1500));
      }
      SyllabusEngine.skipStage0(a);
    }
    return a;
  }

  test('HSK 1–6 thematic partition is 100% lossless with zero duplicates and valid phases', () async {
    final a = await bootFresh();
    final expectedCounts = {1: 10, 2: 10, 3: 16, 4: 20, 5: 20, 6: 20};
    for (var lv = 1; lv <= 6; lv++) {
      final chs = SyllabusEngine.chaptersFor(a, lv);
      expect(chs.length, expectedCounts[lv], reason: 'HSK $lv chapter count');
      final seenIds = <String>{};
      for (final ch in chs) {
        expect(ch.level, lv);
        expect(ch.phase, inInclusiveRange(0, 3));
        expect(ch.words, isNotEmpty, reason: '${ch.id} should have words');
        expect(ch.dailyId.startsWith('h$lv-'), isTrue);
        for (final w in ch.words) {
          expect(seenIds.add(w.id), isTrue, reason: 'Duplicate word ${w.id} in HSK $lv');
        }
      }
      final allLv = a.by(lv);
      expect(seenIds.length, allLv.length, reason: 'HSK $lv lossless partition');
    }
  });

  test('Stage 0 foundation progresses, skips cleanly, and auto-credits after placement', () async {
    final a = await bootFresh();
    expect(SyllabusEngine.isStage0Done(a), isFalse);
    expect(SyllabusEngine.activeSnapshot(a).inStage0, isTrue);

    SyllabusEngine.completeStage0Lesson(a, 0);
    expect(SyllabusEngine.stage0DoneCount(a), 1);
    expect(SyllabusEngine.isStage0Done(a), isFalse);

    SyllabusEngine.skipStage0(a);
    expect(SyllabusEngine.isStage0Done(a), isTrue);
    expect(SyllabusEngine.activeSnapshot(a).inStage0, isFalse);
    expect(SyllabusEngine.activeSnapshot(a).level, 1);

    // Placement to HSK 3 auto-credits Stage 0 + HSK 1 & HSK 2
    final b = await bootFresh();
    b.lm.setRealm(3, 'test', {'m': 2});
    expect(SyllabusEngine.isStage0Credited(b), isTrue);
    expect(SyllabusEngine.isStage0Done(b), isTrue);
    final h1 = SyllabusEngine.progressFor(b, 1);
    final h2 = SyllabusEngine.progressFor(b, 2);
    final h3 = SyllabusEngine.progressFor(b, 3);
    expect(h1.every((c) => c.state == ChapterState.credited), isTrue);
    expect(h2.every((c) => c.state == ChapterState.credited), isTrue);
    expect(h3.first.state, ChapterState.active);
    expect(h3[1].state, ChapterState.testOut);
    expect(h3[2].state, ChapterState.locked);
  });

  test('Strict lock 3-pillar unlock, Chapter Test-Out, 14-day Realm Jump cooldown, and preferredNew FSRS-6 sync', () async {
    final a = await bootFresh(withProgress: true);
    final p0 = SyllabusEngine.progressFor(a, 1);
    expect(p0[0].state, ChapterState.active);
    expect(p0[1].state, ChapterState.testOut);
    expect(p0[2].state, ChapterState.locked);

    // Active chapter new words are prioritized in LM.session
    final pref = SyllabusEngine.activeChapterNewWords(a);
    expect(pref, isNotEmpty);
    final sess = a.lm.session(true, preferredNew: pref);
    expect(sess, isNotEmpty);

    // Chapter Test-Out generator builds 8 valid 3-option questions
    final qs = SyllabusEngine.buildChapterTestOut(a, p0[1].ch, count: 8);
    expect(qs.length, 8);
    for (final q in qs) {
      expect(q.options.length, 3);
      expect(q.answerIndex, inInclusiveRange(0, 2));
    }

    // Passing Chapter Test-Out unlocks the chapter
    SyllabusEngine.passChapterTestOut(a, p0[1].ch);
    final p1 = SyllabusEngine.progressFor(a, 1);
    expect(p1[1].state, ChapterState.done);

    // 14-day Realm Jump cooldown
    expect(SyllabusEngine.canRealmJump(a), isTrue);
    SyllabusEngine.recordRealmJump(a);
    expect(SyllabusEngine.canRealmJump(a), isFalse);
    expect(SyllabusEngine.realmJumpDaysLeft(a), 14);
  });

  test('a chapter teaches what its dialogue says; its pillars ask for strong words and every grammar point', () async {
    final a = await bootFresh();
    // the generated core lists sit at the front of their chapters, for every chapter of HSK 1–6
    for (var lv = 1; lv <= 6; lv++) {
      for (final ch in SyllabusEngine.chaptersFor(a, lv)) {
        final listed = syllabusDialogCore[ch.dailyId];
        expect(listed, isNotNull, reason: '${ch.dailyId} missing from syllabus_core.g.dart: run tool/make_syllabus_core.py');
        final core = {for (final w in ch.words.take(ch.core)) w.h};
        for (final h in listed!) {
          expect(core, contains(h), reason: '$h should lead ${ch.id}');
        }
        expect(ch.pillarWords.length, greaterThanOrEqualTo(ch.core));
      }
    }
    // the titles and the words match: ordering food says 吃/喝/茶, renting says 房东
    final h1 = SyllabusEngine.chaptersFor(a, 1);
    expect(h1[1].words.take(h1[1].core).map((w) => w.h), containsAll(['吃', '喝', '茶']));
    final h4 = SyllabusEngine.chaptersFor(a, 4);
    expect(h4[2].words.take(h4[2].core).map((w) => w.h), contains('房东'));

    // meeting the words once is not enough for the word pillar; strong words are
    final ch = h1[0];
    for (final w in ch.pillarWords) {
      a.lm.answer(w, Ans('m', true, ms: 1500));
    }
    expect(SyllabusEngine.progressFor(a, 1)[0].wordsDone, isFalse);
    for (final w in ch.pillarWords) {
      a.lm.mem[w.id]!.w[1] = 12; // remembered for about twelve days: level 10
    }
    expect(SyllabusEngine.progressFor(a, 1)[0].wordsDone, isTrue);

    // the grammar pillar wants every point of the chapter, not just one
    expect(ch.grammar.length, greaterThanOrEqualTo(2));
    a.gprog.j[ch.grammar.first.id] = [1, 1, a.lm.now(), 1, 1];
    expect(SyllabusEngine.progressFor(a, 1)[0].grammarDone, isFalse);
    for (final gp in ch.grammar) {
      a.gprog.j[gp.id] = [1, 1, a.lm.now(), 1, 1];
    }
    expect(SyllabusEngine.progressFor(a, 1)[0].grammarDone, isTrue);
  });

  test('from HSK 3 a chapter has a second dialogue: its words are the chapter\'s, the mission wants both', () async {
    final a = await bootFresh();
    final bank = await a.ensureDailyTalk();
    final seconds = <String>{};
    for (var lv = 1; lv <= 6; lv++) {
      for (final ch in SyllabusEngine.chaptersFor(a, lv)) {
        if (lv <= 2) {
          expect(ch.talk2, isNull, reason: '${ch.id}: HSK 1–2 chapters keep one dialogue');
          continue;
        }
        final t2 = ch.talk2;
        // every chapter's own: another scenario of its level, used by no other chapter
        expect(t2, isNotNull, reason: '${ch.id} has no second dialogue');
        expect(seconds.add(t2!), isTrue, reason: '$t2 is the second dialogue of two chapters');
        expect(t2, isNot(ch.dailyId));
        final sc = bank!.all.firstWhere((s) => s.id == t2);
        expect(sc.level, lv);
        expect(sc.bct, isFalse);
        expect(ch.talks, [ch.dailyId, t2]);
      }
    }
    // the second dialogue's words lead its chapter: the front desk call says 牙刷, 地图, 附近
    final h3 = SyllabusEngine.chaptersFor(a, 3);
    expect(h3[0].words.take(h3[0].core).map((w) => w.h), containsAll(['牙刷', '地图', '附近']));

    // the mission pillar fills once both dialogues were played to the end, in either order
    final ch = h3[0];
    expect(SyllabusEngine.nextTalk(a, ch), ch.dailyId);
    SyllabusEngine.markMissionDoneByDailyId(a, ch.dailyId);
    var cp = SyllabusEngine.progressFor(a, 3)[0];
    expect((cp.talksDone, cp.talksTotal, cp.missionDone), (1, 2, false));
    expect(SyllabusEngine.nextTalk(a, ch), ch.talk2);
    SyllabusEngine.markMissionDoneByDailyId(a, ch.talk2!);
    cp = SyllabusEngine.progressFor(a, 3)[0];
    expect((cp.talksDone, cp.missionDone), (2, true));

    // h3-12 is chapter 12's id and chapter 6's second dialogue: playing that dialogue marks chapter 6, not chapter 12
    final ch6 = h3[5];
    expect(ch6.talk2, 'h3-12');
    SyllabusEngine.markMissionDoneByDailyId(a, 'h3-12');
    final list = SyllabusEngine.progressFor(a, 3);
    expect(list[5].talksDone, 1);
    expect(list[11].ch.id, 'h3-12');
    expect(list[11].talksDone, 0);
  });

  test('an HSK 4–6 chapter knows its graded reading\'s words, and the word pillar does not ask for them', () async {
    final a = await bootFresh();
    final said = {for (final ws in syllabusDialogCore.values) ...ws};
    for (var lv = 1; lv <= 6; lv++) {
      for (final ch in SyllabusEngine.chaptersFor(a, lv)) {
        final listed = syllabusStoryWords[ch.dailyId] ?? const <String>[];
        expect(ch.storyWords.map((w) => w.h), listed, reason: '${ch.id}: story words as make_story.py wrote them');
        if (lv <= 3) {
          expect(ch.storyWords, isEmpty, reason: '${ch.id}: graded readings start at HSK 4');
          continue;
        }
        final pillar = ch.pillarWords.map((w) => w.h).toSet();
        for (final w in ch.storyWords) {
          expect(w.l, lv, reason: '${ch.id}: ${w.h} is not a word of its level');
          expect(pillar.contains(w.h), isFalse, reason: '${ch.id}: the word pillar asks for the story word ${w.h}');
          expect(said.contains(w.h), isFalse, reason: '${ch.id}: ${w.h} is already said by a chapter dialogue');
        }
      }
    }
  });

  test('a chapter sealed before the second dialogues stays sealed, and a first dialogue played counts for both', () async {
    final a = await bootFresh();
    a.note.remove('sy2');
    // chapter 1 of HSK 3 sealed under the one-dialogue rules: its old core words strong, its old patterns practised,
    // its dialogue played; chapter 2 only had its dialogue played
    final byH = {for (final w in a.by(3)) w.h: w};
    for (final h in syllabusDialogCoreV1['h3-01']!) {
      final w = byH[h]!;
      a.lm.answer(w, Ans('m', true, ms: 1500));
      a.lm.mem[w.id]!.w[1] = 12;
    }
    for (final id in syllabusGrammarV1['h3-01']!) {
      a.gprog.j[id] = [1, 1, a.lm.now(), 1, 1];
    }
    a.note['sy'] = {
      'm': ['h3-01', 'h3-02'],
    };
    SyllabusEngine.clearCache();
    final list = SyllabusEngine.progressFor(a, 3);
    final sy = a.note['sy'] as Map;
    expect(sy['dn'], ['h3-01']);
    expect(a.note['sy2'], 1);
    // its new words are not strong and its second dialogue was never played, yet it stays sealed
    expect(list[0].wordRatio, lessThan(0.7));
    expect((list[0].wordsDone, list[0].grammarDone, list[0].missionDone), (true, true, true));
    expect(list[0].talksDone, 2);
    // chapter 2 keeps its mission (its second dialogue counts as played), not a seal
    expect(list[1].missionDone, isTrue);
    expect(list[1].wordsDone, isFalse);
    expect(sy['m'], containsAll(['t2:h3-01', 't2:h3-02']));
    expect(syllabusTalk2['h3-02'], isNotNull);
    // once only: a later start finds the flag and changes nothing
    a.note['sy'] = {
      'm': ['h3-03'],
    };
    SyllabusEngine.progressFor(a, 3);
    expect((a.note['sy'] as Map)['m'], ['h3-03']);
  });

  test('a backup made before the second dialogues is converted when restored; a newer one is taken as it is', () async {
    // phone A, an app from before the change: HSK 3 chapter 1 sealed under the old rules, chapter 2's dialogue played
    final a = await bootFresh();
    a.note['sy2'] = 1; // its marks stay as an older app wrote them
    final byH = {for (final w in a.by(3)) w.h: w};
    for (final h in syllabusDialogCoreV1['h3-01']!) {
      final w = byH[h]!;
      a.lm.answer(w, Ans('m', true, ms: 1500));
      a.lm.mem[w.id]!.w[1] = 12;
    }
    for (final id in syllabusGrammarV1['h3-01']!) {
      a.gprog.j[id] = [1, 1, a.lm.now(), 1, 1];
    }
    a.note['sy'] = {
      'm': ['h3-01', 'h3-02'],
    };
    a.saveNote();
    final s = (await readBackupBytes(a, makeBackupBytes(a, includeLogs: true)))!;
    expect(s.syNew, isTrue);
    // the same backup as an older app made it: no `syv`
    final old = Restore(
      stats: s.stats,
      at: s.at,
      mem: s.mem,
      logs: s.logs,
      hasGoal: s.hasGoal,
      goal: s.goal,
      gram: s.gram,
      sy: s.sy,
    );

    // phone B already follows the new rules; a full replace with the old backup keeps its seal and both missions
    final b = await bootFresh();
    SyllabusEngine.progressFor(b, 3);
    expect(b.note['sy2'], 1);
    expect(await applyRestore(b, old, mode: RestoreMode.replace, saveUndo: false), isTrue);
    final sy = b.note['sy'] as Map;
    expect(sy['dn'], ['h3-01']);
    expect(sy['m'], containsAll(['h3-01', 'h3-02', 't2:h3-01', 't2:h3-02']));
    SyllabusEngine.clearCache();
    final list = SyllabusEngine.progressFor(b, 3);
    expect((list[0].wordsDone, list[0].grammarDone, list[0].missionDone), (true, true, true));
    expect((list[1].missionDone, list[1].talksDone), (true, 2));

    // phone C from a newer app played only chapter 2's first dialogue; phone D, fresh, restores it before anything
    // else ran: the first dialogue must not count for the second
    final c = await bootFresh();
    SyllabusEngine.progressFor(c, 3);
    c.note['sy'] = {
      'm': ['h3-02'],
    };
    c.saveNote();
    final sc = (await readBackupBytes(c, makeBackupBytes(c, includeLogs: true)))!;
    final d = await bootFresh();
    d.note.remove('sy2');
    expect(await applyRestore(d, sc, mode: RestoreMode.replace, saveUndo: false), isTrue);
    SyllabusEngine.clearCache();
    final dl = SyllabusEngine.progressFor(d, 3);
    expect((d.note['sy'] as Map)['m'], ['h3-02']);
    expect((dl[1].missionDone, dl[1].talksDone), (false, 1));
  });

  test('a chapter finished before its patterns had to come from its dialogues stays finished (v2.1)', () async {
    final a = await bootFresh();
    a.note['sy2'] = 1; // already on the two-dialogue rules, not yet on v2.1's
    // HSK 4 chapter 4 under the old placement: its words strong, its patterns practised, both dialogues played
    final byH = {for (final w in a.by(4)) w.h: w};
    for (final h in syllabusDialogCoreV2['h4-04']!) {
      final w = byH[h];
      if (w == null) continue;
      a.lm.answer(w, Ans('m', true, ms: 1500));
      a.lm.mem[w.id]!.w[1] = 12;
    }
    for (final id in syllabusGrammarV2['h4-04']!) {
      a.gprog.j[id] = [1, 1, a.lm.now(), 1, 1];
    }
    // v2.1 gave it a pattern the learner never practised
    expect(syllabusGrammar['h4-04']!.any((id) => !a.gprog.j.containsKey(id)), isTrue);
    a.note['sy'] = {
      'm': ['h4-04', 't2:h4-04'],
    };
    a.saveNote();
    SyllabusEngine.clearCache();
    final list = SyllabusEngine.progressFor(a, 4);
    expect(a.note['sy3'], 1);
    expect((a.note['sy'] as Map)['dn'], contains('h4-04'));
    expect((list[3].wordsDone, list[3].grammarDone, list[3].missionDone), (true, true, true));
    // a backup made before v2.1 (syv 2) brings the same chapter back finished on a fresh phone
    final s = (await readBackupBytes(a, makeBackupBytes(a, includeLogs: true)))!;
    expect(s.syDone, isTrue);
    (a.note['sy'] as Map).remove('dn');
    final old = (await readBackupBytes(a, makeBackupBytes(a, includeLogs: true)))!;
    final b = await bootFresh();
    SyllabusEngine.progressFor(b, 4);
    final asOld = Restore(stats: old.stats, at: old.at, mem: old.mem, logs: old.logs, hasGoal: old.hasGoal,
        goal: old.goal, gram: old.gram, sy: old.sy, syNew: true);
    expect(await applyRestore(b, asOld, mode: RestoreMode.replace, saveUndo: false), isTrue);
    expect((b.note['sy'] as Map)['dn'], contains('h4-04'));
  });

  test('BCT A & B curriculum modules and 5-skill telemetry compute cleanly with zero jargon or forbidden words', () async {
    final a = await bootFresh(withProgress: true);
    await a.ensureBct();
    final modA = SyllabusEngine.bctModulesFor(a, 'a');
    final modB = SyllabusEngine.bctModulesFor(a, 'b');
    expect(modA.length, 8);
    expect(modB.length, 8);

    final skills = SyllabusEngine.computeFiveSkills(a);
    for (final v in skills.asList) {
      expect(v, inInclusiveRange(0, 100));
    }

    // Hygiene: zero academic institution names, zero AI branding, zero secret leaks across all 4 languages
    final badRe = RegExp(r'\b(BLCU|CLEC|BNU|PKU|BFSU|AI)\b|真仙|玄仙|大罗|仙门|HSK\s*7|xiānmén|zhēnxiān|xuánxiān|dàluó');
    for (final lang in const ['id', 'en', 'th', 'vi']) {
      final c = SyllabusCopy(lang);
      final texts = <String>[
        c.titleHsk,
        c.titleBct,
        c.mapBtn,
        c.freePracticeHead,
        c.stage0Header,
        c.realmJumpDesc,
        c.soulCardTitle,
        for (var i = 0; i < 4; i++) c.phaseName(i),
        for (var i = 0; i < 4; i++) c.bctPhaseName(i),
        for (var i = 0; i < 4; i++) ...[c.stage0Lesson(i).$1, c.stage0Lesson(i).$2, c.stage0Lesson(i).$3],
        for (var lv = 1; lv <= 6; lv++)
          for (var i = 0; i < 4; i++) ...[c.cultureGift(lv, i).$1, c.cultureGift(lv, i).$2],
        for (var b = 1; b <= 2; b++)
          for (var i = 0; i < 4; i++) ...[c.cultureGift(b, i, bct: true).$1, c.cultureGift(b, i, bct: true).$2],
        c.reviewNodeTitle,
        c.reviewNodeSub(3),
        c.testOutPassDesc,
        c.realmExamWaitDesc,
        c.chestBadge,
        c.scrollLabel('HSK 2'),
        c.noteLocked,
        for (final s in Scene.values) sceneName(s, lang),
      ];
      for (final s in texts) {
        expect(badRe.hasMatch(s), isFalse, reason: 'Forbidden/jargon match in ($lang): $s');
      }
    }
  });

  test('every chapter stands at a place that fits it, and each level paints a varied scroll', () async {
    final a = await bootFresh(withProgress: true);
    await a.ensureBct();
    expect(sceneFor('衣服·尺码'), Scene.market);
    expect(sceneFor('银行·通信'), Scene.bank);
    expect(sceneFor('点菜·喝茶'), Scene.teahouse);
    expect(sceneFor('出行·交通'), Scene.boat);
    for (var lv = 1; lv <= 6; lv++) {
      final scenes = {for (final ch in SyllabusEngine.chaptersFor(a, lv)) sceneFor(ch.zhTag)};
      expect(scenes.length, greaterThanOrEqualTo(4), reason: 'HSK $lv paints only $scenes');
    }
    for (final b in const ['a', 'b']) {
      final scenes = {for (final m in SyllabusEngine.bctModulesFor(a, b)) sceneFor(m.sealZh)};
      expect(scenes.length, greaterThanOrEqualTo(4), reason: 'BCT $b paints only $scenes');
    }
    expect(stage0Scenes.length, SyllabusEngine.stage0Total);
    expect(hanNum(4), '四');
    expect(hanNum(10), '十');
    expect(hanNum(14), '十四');
    expect(hanNum(20), '二十');
  });

  test('every chapter has a full core of topic words, its own patterns and its own language note', () async {
    final a = await bootFresh(withProgress: true);
    final cs = File('assets/fonts/charset.txt').readAsStringSync().runes.toSet();
    final han = RegExp(r'[\u4e00-\u9fff]');
    for (var lv = 1; lv <= 6; lv++) {
      final chs = SyllabusEngine.chaptersFor(a, lv);
      // the word pillar asks for core words only: every chapter has at least 12 that fit it
      for (final ch in chs) {
        expect(ch.core, greaterThanOrEqualTo(lv == 1 ? 6 : 12), reason: '${ch.id} core ${ch.core}');
        expect(ch.grammar, isNotEmpty, reason: '${ch.id} has no pattern');
      }
      // every point a chapter's dialogues use is taught once; the others stay in the grammar book (v2.1:
      // check_content.py and content_check_test check that each is used in its chapter's dialogues)
      final ids = [for (final ch in chs) ...ch.grammar.map((g) => g.id)];
      expect(ids.toSet().length, ids.length, reason: 'HSK $lv repeats a point');
      final book = {for (final g in a.gram!.inBook('h3', lv)) g.id};
      final placed = {for (final ch in chs) ...?syllabusGrammar[ch.dailyId]}.intersection(book);
      expect(ids.toSet(), placed, reason: 'HSK $lv: a point outside its dialogues');
      // one language note per chapter, written for it (syllabus_tips.dart), never the same twice
      for (final ch in chs) {
        expect(syllabusTips[ch.dailyId], isNotNull, reason: '${ch.id} has no note of its own');
      }
      {
        final tips = [for (final ch in chs) ch.l1Tip['id']!];
        expect(tips.toSet().length, chs.length, reason: 'HSK $lv repeats a language note');
        for (final ch in chs) {
          for (final lang in const ['id', 'en', 'th', 'vi']) {
            final tip = ch.l1Tip[lang]!;
            expect(tip.trim(), isNotEmpty);
            for (final m in han.allMatches(tip)) {
              expect(cs.contains(m.group(0)!.runes.first), isTrue, reason: '${m.group(0)} not in the fonts (${ch.id})');
            }
          }
        }
      }
    }
    // the patterns land where tool/make_syllabus_core.py placed them (by the chapter's own sentences)
    for (var lv = 1; lv <= 6; lv++) {
      final book = {for (final g in a.gram!.inBook('h3', lv)) g.id};
      for (final ch in SyllabusEngine.chaptersFor(a, lv)) {
        final mine = {for (final g in ch.grammar) g.id};
        for (final id in syllabusGrammar[ch.dailyId] ?? const <String>[]) {
          if (book.contains(id)) expect(mine.contains(id), isTrue, reason: '$id should be in ${ch.id}');
        }
      }
    }
  });

  test('a BCT module is learnt like a chapter: its dialogue\'s words, its own patterns, the dialogue played through', () async {
    final a = await bootFresh(withProgress: true);
    await a.ensureBct();
    for (final b in const ['a', 'b']) {
      final mods = SyllabusEngine.bctModulesFor(a, b);
      expect(mods.length, 8);
      // the module's core leads with words its business dialogue says, and holds at least 12
      for (final m in mods) {
        expect(m.core.length, greaterThanOrEqualTo(12), reason: '${m.id} core');
        final said = syllabusBctCore[m.id] ?? const <String>[];
        expect(said, isNotEmpty, reason: '${m.id} dialogue words');
        expect(m.core.first.h, said.first, reason: '${m.id} core starts with its dialogue');
        expect(m.grammar, isNotEmpty, reason: '${m.id} patterns');
      }
      // every point of the BCT grammar book is taught once, in the module whose dialogue uses it first
      final ids = [for (final m in mods) ...m.grammar.map((g) => g.id)];
      expect(ids.toSet().length, ids.length);
      expect(ids.length, a.gram!.inBook('bct', b == 'b' ? 2 : 1).length);
      for (final m in mods) {
        final mine = {for (final g in m.grammar) g.id};
        for (final id in syllabusBctGrammar[m.id] ?? const <String>[]) {
          expect(mine.contains(id), isTrue, reason: '$id should be in ${m.id}');
        }
      }
    }
    // meeting the core words once is not enough; strong ones are
    final m = SyllabusEngine.bctModulesFor(a, 'a').first;
    for (final w in m.core) {
      a.bprog.answer(w.h, true);
    }
    var mp = SyllabusEngine.bctProgressFor(a, 'a').first;
    expect(mp.wordsDone, isFalse);
    expect(mp.grammarDone, isFalse);
    expect(mp.missionDone, isFalse);
    for (final w in m.core) {
      a.bprog.j[w.h] = [5, 12, a.lm.now(), 4, 0];
    }
    mp = SyllabusEngine.bctProgressFor(a, 'a').first;
    expect(mp.wordsDone, isTrue);
    expect(mp.wordsHeld, m.core.length);
    // the pillar fills as the patterns are practised, and when the dialogue is played to the end
    for (final g in m.grammar) {
      a.gprog.j[g.id] = [1, 1, a.lm.now(), 1, 1];
    }
    SyllabusEngine.markMissionDoneByDailyId(a, m.id);
    mp = SyllabusEngine.bctProgressFor(a, 'a').first;
    expect(mp.grammarDone, isTrue);
    expect(mp.missionDone, isTrue);
  });

  test('every dialogue ends on its own question, in the fonts the app ships', () async {
    final raw = jsonDecode(File('../content/speak/daily_talk.json').readAsStringSync()) as List;
    final cs = File('assets/fonts/charset.txt').readAsStringSync().runes.toSet();
    final han = RegExp(r'[\u4e00-\u9fff]');
    final last = <String, String>{};
    for (final sc in raw.cast<Map>()) {
      final turns = (sc['turns'] as List).cast<Map>();
      final zh = turns.last['zh'] as String;
      expect(last[zh], isNull, reason: '${sc['id']} ends like ${last[zh]}: $zh');
      last[zh] = sc['id'] as String;
      // what the learner sees (the answer patterns are never shown)
      final shown = jsonEncode([
        for (final t in turns) {for (final e in t.entries) if (e.key != 're') e.key: e.value},
        {for (final e in sc.entries) if (e.key != 'turns') e.key: e.value},
      ]);
      for (final mm in han.allMatches(shown)) {
        expect(cs.contains(mm.group(0)!.runes.first), isTrue, reason: '${mm.group(0)} in ${sc['id']} is not in the fonts');
      }
    }
  });

  test('each level has its own culture notes, written in the fonts the app ships', () {
    final cs = File('assets/fonts/charset.txt').readAsStringSync().runes.toSet();
    final han = RegExp(r'[\u4e00-\u9fff]');
    for (final lang in const ['id', 'en', 'th', 'vi']) {
      final c = SyllabusCopy(lang);
      final seen = <String>{};
      for (var lv = 1; lv <= 6; lv++) {
        for (var ph = 0; ph < 4; ph++) {
          final (title, body) = c.cultureGift(lv, ph);
          expect(title.trim(), isNotEmpty);
          expect(body.trim(), isNotEmpty);
          expect(seen.add(title), isTrue, reason: 'note repeated: $title');
          for (final m in han.allMatches(title + body)) {
            expect(cs.contains(m.group(0)!.runes.first), isTrue, reason: '${m.group(0)} is not in the font subset ($title)');
          }
        }
      }
      for (var i = 0; i < 4; i++) {
        final l = c.stage0Lesson(i);
        for (final m in han.allMatches([l.$1, l.$2, l.$3, l.$4, ...l.$5].join())) {
          expect(cs.contains(m.group(0)!.runes.first), isTrue, reason: '${m.group(0)} is not in the font subset (0.${i + 1})');
        }
      }
      for (var b = 1; b <= 2; b++) {
        for (var ph = 0; ph < 4; ph++) {
          final (title, body) = c.cultureGift(b, ph, bct: true);
          expect(seen.add(title), isTrue, reason: 'note repeated: $title');
          for (final m in han.allMatches(title + body)) {
            expect(cs.contains(m.group(0)!.runes.first), isTrue, reason: '${m.group(0)} is not in the font subset ($title)');
          }
        }
      }
    }
  });

  testWidgets('Unified Home card opens the syllabus scroll with its chapter card', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    qiOn = false;
    addTearDown(() => qiOn = true);
    await tester.runAsync(() async {
      await loadFonts();
      await bootFresh(withProgress: true);
    });
    await tester.pumpWidget(const XueCiApp());
    await tester.pump(const Duration(milliseconds: 250));

    // Unified Home card shows Peta Bab button
    final copy = SyllabusCopy(app.lang);
    expect(find.text(copy.mapBtn), findsOneWidget);

    // Tap Peta Bab to enter the chapter map
    await tester.tap(find.text(copy.mapBtn));
    await tester.pump(const Duration(milliseconds: 350));

    expect(app.screen, 'syllabus');
    expect(find.byType(HandScroll), findsOneWidget);
    expect(find.byType(HuhuMascot), findsOneWidget); // on the chapter card, never beside the chapters
    expect(find.text('初期'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // let the shell's start-up work (the 6 s model fit) and any toast run out before the test ends
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 8));
  });
}
