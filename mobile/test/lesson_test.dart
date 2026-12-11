// The guided lesson (2.1 "Bab Hidup", docs/bab-hidup.md §10): every HSK 1–6 chapter builds its nine steps from the
// data the app already has, the quiz asks only about the chapter, the grading table gives the right FSRS grades,
// the 好 seal comes only after the revisit, a lesson opens where it was left, and the marks travel in backups.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/backup.dart';
import 'package:xueci/app/chapter_quiz.dart';
import 'package:xueci/app/lesson.dart';
import 'package:xueci/app/me.dart';
import 'package:xueci/app/syllabus.dart';
import 'package:xueci/app/native.dart';
import 'package:xueci/data/store.dart';
import 'package:xueci/data/words.dart';
import 'package:xueci/engine/js.dart' show LcgRandom;
import 'package:xueci/engine/model.dart';
import 'package:xueci/ui/lesson.dart';
import 'package:xueci/ui/shell.dart';

import 'screens_test.dart' show bootApp, clockMin;

LessonBook fixtureBook() => LessonBook(
  LessonBook.parseBlocks(json.decode(File('test/fixtures/lesson/lesson.json').readAsStringSync())),
  const {},
);

Future<App> bootLesson({Map<String, String> saved = const {}}) async {
  SyllabusEngine.clearCache();
  LessonBook.reset();
  await bootApp(saved);
  await app.ensureDailyTalk();
  await app.ensureGram();
  return app;
}

SyllabusChapter chapter(App a, String id) => lessonChapter(a, id)!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the nine steps build for every HSK 1–6 chapter from the existing data', () async {
    final a = await bootLesson();
    var n = 0;
    for (var lv = 1; lv <= 6; lv++) {
      for (final ch in SyllabusEngine.chaptersFor(a, lv)) {
        final l = LessonBuilder.build(a, ch)!;
        n++;
        expect(l.dialogue, isNotEmpty, reason: ch.id);
        expect(l.dialogue.where((d) => d.learner), isNotEmpty, reason: ch.id);
        expect(l.tryTask.prompt.zh, isNotEmpty, reason: ch.id);
        expect(l.reply.prompt.zh, isNotEmpty, reason: ch.id);
        expect(l.reply.model.zh, isNotEmpty, reason: ch.id);
        expect(l.situation.prompt.zh, isNotEmpty, reason: ch.id);
        expect(l.cast, hasLength(2), reason: ch.id);
        expect(l.minutes, inInclusiveRange(8, 12));
        // core words present; the new ones come from them, 4–6 at most
        expect(l.core, isNotEmpty, reason: ch.id);
        expect(l.core, ch.pillarWords);
        expect(l.newWords.length, lessThanOrEqualTo(LessonBuilder.newMost));
        expect(l.core.toSet().containsAll(l.newWords), isTrue, reason: ch.id);
        // a pattern for every chapter with grammar, with two own sentences
        if (ch.grammar.isNotEmpty) {
          expect(l.pattern, isNotNull, reason: ch.id);
          expect(l.make, isNotEmpty, reason: ch.id);
        }
        // the steps walk from 0 to 8, passing over the empty ones
        var s = 0, walked = 1;
        while (s < LessonMarks.steps - 1) {
          s = l.nextStep(s);
          walked++;
        }
        expect(s, LessonMarks.steps - 1);
        expect(walked, inInclusiveRange(7, 9));
        expect(l.skips(LStep.role.index) || l.skips(LStep.quiz.index), isFalse);
      }
    }
    expect(n, 10 + 10 + 16 + 20 + 20 + 20);
  });

  test('a chapter block: its pattern shows in the dialogue, its cast, task and traps come through', () async {
    final a = await bootLesson();
    final book = fixtureBook();
    final l = LessonBuilder.build(a, chapter(a, 'h3-05'), book: book)!;
    expect(l.pattern!.id, '3-048');
    expect(l.patternLine, isNotNull, reason: 'pat: must fit a line of the chapter dialogue');
    expect(l.pattern!.fits(l.patternLine!.zh), isTrue);
    expect(l.cast, ['ni', 'wangdan', 'suhaimi'], reason: '你 plays the learner; the block names the others');
    expect(l.learner, 'ni');
    expect(l.other, 'wangdan');
    expect(l.task, isNotEmpty);
    expect(l.tryTask.model.zh, '麻烦你帮我看一下，这个文件我打不开。');
    expect(l.trap!.kind, 'avoid');
    expect(l.make, hasLength(2));
    expect(l.make.first.pieces, isEmpty, reason: 'typed from HSK 3');
    expect(l.reply.prompt.zh, '文件打开了吗？还要我帮忙吗？');
    expect(l.situation.kw, ['门', '办法']);
    // HSK 1: pieces in order instead of typing
    final l1 = LessonBuilder.build(a, chapter(a, 'h1-01'), book: book)!;
    expect(l1.tryTask.model.zh, '你好，我叫王丹。');
    expect(l1.make.every((m) => m.pieces.length >= 2), isTrue);
  });

  test('a stranger (the clinic doctor) is an unnamed role with its own voice, never a cast member', () async {
    final a = await bootLesson();
    final real = LessonBook(LessonBook.parseBlocks(json.decode(File('assets/data/lesson.json').readAsStringSync())), const {});
    final l = LessonBuilder.build(a, chapter(a, 'h3-02'), book: real)!;
    final who = l.talkWhoFor(l.ch.dailyId);
    expect(who, startsWith('role:'), reason: 'the doctor is not a fixed character');
    expect(castLabel(a, who), '医生');
    expect(roleName('wangdan'), isNull);
  });

  test("a friend's message is shown from the friend, in step 5 and in the quiz, never from the place's stranger", () async {
    final a = await bootLesson();
    final real = LessonBook(LessonBook.parseBlocks(json.decode(File('assets/data/lesson.json').readAsStringSync())), const {});
    final wrong = <String>[];
    for (var lv = 1; lv <= 6; lv++) {
      for (final ch in SyllabusEngine.chaptersFor(a, lv)) {
        final l = LessonBuilder.build(a, ch, book: real);
        if (l == null || l.block.msg == null) continue;
        final who = l.reply.who ?? l.other;
        if (who != l.msgWho) wrong.add('${ch.id} $who');
      }
    }
    expect(wrong, isEmpty);
    final l = LessonBuilder.build(a, chapter(a, 'h1-02'), book: real)!;
    expect(l.reply.who, isNot(startsWith('role:')));
  });

  test("role-play choices: the dialogue's answer and the block's picks, each with its own answer back", () async {
    final a = await bootLesson();
    final l = LessonBuilder.build(a, chapter(a, 'h1-01'), book: fixtureBook())!;
    expect(l.talkWho, 'wangdan', reason: 'the voice of the dialogue, not the first cast name');
    final mine = l.role.where((d) => d.learner).toList();
    final at2 = l.choicesFor(mine.firstWhere((d) => d.turn == 2));
    expect(at2, hasLength(2));
    expect(at2.first.line.zh, mine.firstWhere((d) => d.turn == 2).zh);
    expect(at2.first.back, isNull, reason: 'the dialogue goes on as written');
    expect(at2.last.line.zh, '我学习汉语一年了。');
    expect(at2.last.back!.part, 're0', reason: 'voiced as h1-01-2-re0');
    expect(at2.last.back!.learner, isFalse);
    expect(l.choicesFor(mine.firstWhere((d) => d.turn == 0)), hasLength(1), reason: 'no pick: nothing to choose');
  });

  test('the quiz asks only about the chapter; wrong options are never random words of the level', () async {
    final a = await bootLesson();
    final book = fixtureBook();
    for (final id in ['h1-01', 'h1-06', 'h2-04', 'h3-05', 'h4-10', 'h5-03', 'h6-12']) {
      final ch = chapter(a, id);
      final l = LessonBuilder.build(a, ch, book: book)!;
      for (final seed in [1, 2, 3]) {
        final q = ChapterQuiz.build(a, l, seed: seed);
        expect(q.items, hasLength(ChapterQuiz.size), reason: id);
        expect(q.openCount, greaterThanOrEqualTo(ChapterQuiz.openMin), reason: id);
        final kinds = q.items.map((x) => x.kind).toSet();
        // every part of the chapter: sound or tone, a character, a word, the pattern
        expect(kinds.contains(QKind.listen) || kinds.contains(QKind.tone), isTrue, reason: id);
        expect(kinds.contains(QKind.char), isTrue, reason: '$id: a character question');
        expect(kinds.contains(QKind.word) || kinds.contains(QKind.mean), isTrue, reason: id);
        if (l.pattern != null) expect(kinds.contains(QKind.pattern), isTrue, reason: id);
        final chapterWords = {for (final w in [...l.core, ...l.newWords]) w.h};
        // the sentences of the chapter as the pieces join them (punctuation dropped)
        final chapterText = [for (final d in l.dialogue) d.zh, ?l.patternLine?.zh, ?l.trap?.right]
            .join('|')
            .replaceAll(RegExp(r'[，。？！、,.?!：:；;“”"\s]'), '');
        for (final x in q.items) {
          final w = x.w;
          switch (x.kind) {
            case QKind.listen || QKind.word:
              // the answer is a chapter word; each wrong one is a chapter word, a pair line or a look-alike of it
              expect(chapterWords.contains(x.opts[x.ans]), isTrue, reason: '$id ${x.kind}');
              final alike = {for (final s in a.lm.similar(w!)) s.h};
              final pairs = {for (final p in l.block.pairs) ...p};
              for (final o in x.opts) {
                expect(chapterWords.contains(o) || alike.contains(o) || pairs.contains(o), isTrue, reason: '$id: $o');
              }
            case QKind.order:
              expect(chapterText.contains(x.whole), isTrue, reason: '$id: ${x.whole}');
            case QKind.reply:
              expect(x.task, isNotNull);
            case QKind.story:
              expect(x.opts.length, greaterThanOrEqualTo(2));
            case QKind.char || QKind.tone || QKind.mean:
              if (w != null && x.kind != QKind.mean) expect(chapterWords.contains(w.h), isTrue, reason: '$id ${x.kind}');
            case QKind.pattern:
              expect(x.opts, isNotEmpty);
          }
        }
      }
    }
  });

  test('wrong answers come back in another form; the score counts after the redo', () async {
    final a = await bootLesson();
    final l = LessonBuilder.build(a, chapter(a, 'h2-04'))!;
    final q = ChapterQuiz.build(a, l, seed: 5);
    for (var i = 0; i < q.items.length; i++) {
      final x = q.items[i];
      // the first two wrong, the rest right
      if (i < 2) {
        q.answer(i, pick: x.open ? -1 : (x.ans + 1) % x.opts.length, text: '错');
      } else {
        q.answer(i, pick: x.ans, text: x.kind == QKind.order ? x.whole : (x.task?.model.zh ?? ''));
      }
    }
    final first = q.items.length;
    final again = q.redoRound();
    expect(again, hasLength(2));
    for (var k = 0; k < again.length; k++) {
      expect(again[k].kind == q.items[again[k].of].kind && again[k].opts.isEmpty == q.items[again[k].of].opts.isEmpty, isFalse,
          reason: 'another form');
    }
    expect(q.score, 75);
    final r = again.first;
    q.answer(first, pick: r.ans, text: r.kind == QKind.order ? r.whole : (r.task?.model.zh ?? ''));
    expect(q.score, 75, reason: 'a redo answer never lifts the score toward the 80 % seal');
    // the close shows the quiz per part: every question counted once, right in the end = 7 of 8
    final parts = q.byPart;
    expect(parts.fold<int>(0, (s, p) => s + p.$2), first);
    expect(parts.fold<int>(0, (s, p) => s + p.$1), first - 1);
  });

  test('written story options come in a new order each time, the right one still right', () {
    final ch = (jsonDecode(File('assets/data/lesson.json').readAsStringSync()) as Map)['ch'] as Map;
    final at = <int>{};
    var n = 0;
    for (final e in ch.entries.where((e) => '${e.key}'.startsWith('h1-'))) {
      final b = LAsk.of((e.value as Map)['story']);
      if (b == null) continue;
      n++;
      for (var seed = 1; seed <= 6; seed++) {
        final (o, i) = ChapterQuiz.shuffleOpts(b.opts, b.ans, math.Random(seed));
        expect(o[i], b.opts[b.ans]);
        expect(o.toSet(), b.opts.toSet());
        at.add(i);
      }
    }
    expect(n, 10);
    expect(at.length, 3, reason: 'the answer is not always where the file has it');
  });

  test('the grading table gives the right FSRS grades, never Easy', () async {
    final a = await bootLesson();
    final g = LessonGrader(a);
    final ws = a.by(1).take(6).toList();
    int last() => a.lm.allLog().last.g;
    expect(g.answer(ws[0], 'f', LGrade.good), LGrade.good);
    expect(g.answer(ws[1], 'f', LGrade.hard), LGrade.hard);
    expect(g.answer(ws[2], 'm', LGrade.again), LGrade.again);
    g.shadow([ws[3]], 90);
    expect(last(), LGrade.good);
    g.shadow([ws[3]], 70);
    expect(last(), LGrade.hard);
    g.shadow([ws[3]], 30);
    expect(last(), LGrade.again);
    // help in the role: the first character = Hard on recall; the whole line = sound only, by the score
    g.role([ws[4]], help: RoleHelp.firstChar, score: 90);
    expect(a.lm.allLog().last.q, 'f');
    expect(last(), LGrade.hard);
    g.role([ws[4]], help: RoleHelp.full, score: 90);
    expect(a.lm.allLog().last.q, 's');
    g.used([ws[5]], helped: true);
    expect(last(), LGrade.hard);
    // a word tapped for its meaning: only a known one (level ≥ 7) counts as forgotten
    final n = a.lm.allLog().length;
    expect(g.tapped(ws[5]), isFalse);
    expect(a.lm.allLog().length, n);
    a.lm.mem[ws[0].id] = Mem(w: [4, 40, a.lm.now().toDouble()], i: a.lm.now() - 10);
    expect(g.tapped(ws[0]), isTrue);
    expect(last(), LGrade.again);
    expect(a.lm.allLog().every((e) => e.g < 4), isTrue);
  });

  test('the 好 seal comes only after the revisit, never at the end of the lesson', () async {
    final a = await bootLesson();
    final ch = chapter(a, 'h1-03');
    final today = a.lm.today();
    LessonMarks.reach(a, ch.id, 0);
    LessonMarks.finish(a, ch.id, quizPct: 100, speakAvg: 95);
    expect(LessonMarks.finished(a, ch.id), isTrue);
    expect(LessonMarks.sealed(a, ch.id), isFalse);
    expect(LessonMarks.of(a, ch.id)!.rv, today + LessonMarks.revisitAfter);
    expect(LessonMarks.revisitDue(a, ch.id), isFalse);
    expect(LessonMarks.dueRevisit(a), isNull);
    // the revisit is due three days later
    final m = LessonMarks.of(a, ch.id)!..rv = today;
    a.note['sl'] = {ch.id: m.toJson()};
    expect(LessonMarks.dueRevisit(a), ch.id);
    // the words are not strong yet: no seal, back in two days
    expect(LessonMarks.revisitDone(a, ch, quizPct: 100, speakAvg: 90), isFalse);
    expect(LessonMarks.of(a, ch.id)!.rv, today + LessonMarks.revisitRetry);
    // the words strong (met before the lesson), a good revisit: sealed
    for (final w in ch.pillarWords) {
      a.lm.mem[w.id] = Mem(w: [4, 40, a.lm.now().toDouble()], i: a.lm.now() - 1440 * 30);
    }
    final m2 = LessonMarks.of(a, ch.id)!
      ..rv = today
      ..d = today;
    a.note['sl'] = {ch.id: m2.toJson()};
    expect(LessonMarks.revisitDone(a, ch, quizPct: 60, speakAvg: 90), isFalse, reason: 'the revisit quiz needs 80 %');
    expect(LessonMarks.revisitDone(a, ch, quizPct: 90, speakAvg: 50), isFalse, reason: 'speaking needs 70');
    expect(LessonMarks.revisitDone(a, ch, quizPct: 90, speakAvg: 80), isTrue);
    expect(LessonMarks.sealed(a, ch.id), isTrue);
    expect(LessonMarks.dueRevisit(a), isNull);
  });

  test('the pattern needs two days; an avoided pattern does not count', () async {
    final a = await bootLesson();
    final l = LessonBuilder.build(a, chapter(a, 'h3-05'), book: fixtureBook())!;
    final gid = l.pattern!.id;
    // a reply without 打不开 is accepted, the pattern not counted
    expect(l.reply.accepts('不用了，谢谢你！'), isTrue);
    expect(l.pattern!.fits('不用了，谢谢你！'), isFalse);
    expect(LessonMarks.patternDaysOf(a, gid), isEmpty);
    LessonMarks.patternUsed(a, gid);
    LessonMarks.patternUsed(a, gid);
    expect(LessonMarks.patternDone(a, gid), isFalse, reason: 'twice the same day is one day');
    a.note['sp'] = {
      gid: [a.lm.today() - 1],
    };
    LessonMarks.patternUsed(a, gid);
    expect(LessonMarks.patternDone(a, gid), isTrue);
  });

  test('the next chapter opens once the lesson is played to the end; no new progress key is written', () async {
    SyllabusEngine.clearCache();
    Native.off = true;
    final be = MemoryBackend({});
    final a = app = await App.boot(backend: be, random: LcgRandom(3), clock: () => clockMin, tzOffset: -420, sysLang: 'en');
    a.store.flush();
    final keys = {...be.loadAll().keys};
    final ch = SyllabusEngine.chaptersFor(a, 1).first;
    expect(SyllabusEngine.progressFor(a, 1).first.state, isNot(ChapterState.done));
    LessonMarks.finish(a, ch.id, quizPct: 80, speakAvg: 70);
    a.store.flush();
    expect(SyllabusEngine.progressFor(a, 1).first.state, ChapterState.done);
    expect(be.loadAll().keys.toSet().difference({...keys, 'xc_note'}), isEmpty);
    expect((json.decode(be.loadAll()['xc_note']!) as Map)['sl'], isA<Map>());
  });

  testWidgets('without 你\'s profile the lesson asks for it first, then goes on', (t) async {
    await t.runAsync(() async {
      await bootLesson(saved: {'hsk16_theme': '"light"', 'xc_onb': '1'});
      LessonBook.cur = fixtureBook();
      await loadLesson(app, 'h3-05');
    });
    LessonNav.chapterId = 'h3-05';
    LessonNav.revisit = false;
    app.go('lesson');
    await t.pumpWidget(const XueCiApp());
    for (var k = 0; k < 10; k++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text(app.t.meTitle), findsOneWidget);
    await t.tap(find.text(app.t.meFemale));
    await t.pump(const Duration(milliseconds: 300));
    await t.ensureVisible(find.text(app.t.meSave));
    await t.tap(find.text(app.t.meSave));
    await t.runAsync(() async {
      LessonBook.cur = fixtureBook();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    for (var k = 0; k < 10; k++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(Me.of(app)?.g, 'f');
    expect(find.text(app.t.meTitle), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });

  testWidgets('a lesson left halfway opens where it was left', (t) async {
    await t.runAsync(() async {
      await bootLesson(saved: {
        'hsk16_theme': '"light"',
        'xc_onb': '1',
        'xc_note': '{"me":{"g":"f","n":"明月","c":"id","k":1}}',
      });
      LessonBook.cur = fixtureBook();
      await loadLesson(app, 'h3-05');
    });
    LessonMarks.reach(app, 'h3-05', 4);
    expect(LessonMarks.resumeStep(app, 'h3-05'), 4);
    LessonNav.chapterId = 'h3-05';
    LessonNav.revisit = false;
    app.go('lesson');
    await t.pumpWidget(const XueCiApp());
    for (var k = 0; k < 10; k++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.textContaining(app.t.lsStepOf(5, 9)), findsWidgets);
    expect(find.textContaining(app.t.lsRoleT('你：明月')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });

  test('backups carry the lesson marks: replace sets them, merge joins them, old backups keep them', () async {
    await clearUndoSnapshot();
    final devA = await bootLesson();
    devA.note['sl'] = {
      'h1-01': {'st': 9, 'd': 300, 'rv': 303, 'sp': 72, 'q': 88, 'rq': 0, 'try': '你好'},
      'h1-02': {'st': 4, 'd': 301},
    };
    devA.note['sp'] = {
      '1-036': [300, 302],
    };
    devA.saveNote();
    final bytes = makeBackupBytes(devA, includeLogs: true);

    final fresh = await bootLesson();
    final snap = (await readBackupBytes(fresh, bytes))!;
    expect(snap.sl, isNotNull);
    expect(await applyRestore(fresh, snap, mode: RestoreMode.replace, saveUndo: false), isTrue);
    expect(LessonMarks.of(fresh, 'h1-01')!.q, 88);
    expect(LessonMarks.of(fresh, 'h1-01')!.tryText, '你好');
    expect(LessonMarks.resumeStep(fresh, 'h1-02'), 4);
    expect(LessonMarks.patternDaysOf(fresh, '1-036'), [300, 302]);

    // a phone with its own marks: the furthest step and the best scores win
    final devC = await bootLesson();
    devC.note['sl'] = {
      'h1-02': {'st': 7, 'd': 305},
      'h1-01': {'st': 9, 'd': 300, 'q': 95, 'sp': 60},
    };
    devC.saveNote();
    final snap2 = (await readBackupBytes(devC, bytes))!;
    expect(await applyRestore(devC, snap2, mode: RestoreMode.merge, saveUndo: false), isTrue);
    expect(LessonMarks.resumeStep(devC, 'h1-02'), 7);
    expect(LessonMarks.of(devC, 'h1-01')!.q, 95);
    expect(LessonMarks.of(devC, 'h1-01')!.sp, 72);

    // a backup made before 2.1 (no `sl`) leaves this phone's marks alone
    final old = Restore(stats: const {}, at: 0, hasGoal: false);
    expect(old.sl, isNull);
    LessonMarks.restore(devC, old.sl, old.sp);
    expect(LessonMarks.resumeStep(devC, 'h1-02'), 7);
    // junk is dropped
    expect(LessonMarks.clean({'zz': 1, 'h1-01': 'x', '<b>': {'st': 3}}), isNull);
  });

  test('make_lesson.py writes the committed fixture (when python is there)', () async {
    final r = await Process.run('python3', ['tool/make_lesson.py', '--src', 'test/fixtures/lesson', '--out', '/dev/stdout']);
    if (r.exitCode != 0 && '${r.stderr}'.contains('No such file')) return;
    expect(r.exitCode, 0, reason: '${r.stderr}');
  });

  test('make_lesson.py: the level check reads names and measure words right, and still finds a hard word', () async {
    final dir = Directory.systemTemp.createTempSync('lesson_src');
    addTearDown(() => dir.deleteSync(recursive: true));
    Future<ProcessResult> run(String block) {
      File('${dir.path}/2.txt').writeAsStringSync('## h2-03\ncast: wangdan liuxiaolu\n$block\n');
      return Process.run('python3', ['tool/make_lesson.py', '--src', dir.path, '--check']);
    }

    // 四个人 is 四|个|人 (not 个人, HSK 5); 晓露 is a cast name, not 露 (HSK 6)
    final ok = await run('try: 我们四个人，晓露也来。 | Wǒmen sì ge rén. | a | b | c | d');
    if (ok.exitCode != 0 && '${ok.stderr}'.contains('No such file')) return;
    expect('${ok.stdout}', isNot(contains('above HSK')), reason: '${ok.stdout}');
    final hard = await run('try: 我遇到了老师。 | x | a | b | c | d');
    expect('${hard.stdout}', contains('遇到(3)'));
  });

  test('story.json: a reading for HSK 4–6 chapters, read defensively', () async {
    final a = await bootLesson();
    final st = LessonBook.parseStories({
      'h4-01': {
        'cast': ['wangdan', 'zhengximo'],
        'zh': '王丹买的电脑坏了。',
        'py': '',
        'tr': {'en': 'Wang Dan’s new computer broke.'},
        'words': ['电脑'],
        'q': [
          {'zh': '什么坏了？', 'o': ['电脑', '手机', '门'], 'a': 0, 'tr': {'en': 'What broke?'}},
        ],
      },
      'bad': 7,
      'h4-02': {'zh': ''},
    });
    expect(st.keys, ['h4-01']);
    final l = LessonBuilder.build(a, chapter(a, 'h4-01'), book: LessonBook(const {}, st))!;
    expect(l.story!.qs.single.ans, 0);
    expect(LessonBook.parseStories('nonsense'), isEmpty);
    expect(LessonBook.parseBlocks(null), isEmpty);
  });

  test('every word a lesson shows is in the dialogue lexicon or a name', () async {
    final a = await bootLesson();
    final lex = LessonLex.of(a);
    final l = LessonBuilder.build(a, chapter(a, 'h1-01'), book: fixtureBook())!;
    for (final d in l.dialogue) {
      expect(lex.pinyinOf(d.zh), isNotEmpty);
    }
    expect(lex.pieces('我叫王丹。').join(), '我叫王丹');
    final Word w = l.core.first;
    expect(l.wordsIn('${w.h}。'), contains(w));
  });
}
