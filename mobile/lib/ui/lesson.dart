/// The guided lesson's screen (route `lesson`; app/lesson.dart): one chapter in nine steps 景 识 仿 法 演 写 用 验 结,
/// one screen each with one main button, opened where it was left; or the revisit 回 (scene, role, reply, a quiz of
/// five, the seal). Which chapter: `LessonNav` (set before `app.go('lesson')`).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/chapter_quiz.dart';
import '../app/lesson.dart';
import '../app/me.dart';
import '../app/native.dart';
import '../app/syllabus.dart';
import '../data/words.dart';
import 'focus.dart';
import 'glass.dart';
import 'kit.dart' show Paper;
import 'lesson/close_step.dart';
import 'lesson/common.dart' show LMain;
import 'lesson/pattern_step.dart';
import 'lesson/quiz_step.dart';
import 'lesson/reply_step.dart';
import 'lesson/role_step.dart';
import 'lesson/scene_step.dart';
import 'lesson/shadow_step.dart';
import 'lesson/use_step.dart';
import 'lesson/words_step.dart';
import 'me_setup.dart';
import 'motion.dart' show inkSwap;
import 'theme.dart';

/// the revisit's steps, as steps of the lesson
const revisitSteps = [LStep.scene, LStep.role, LStep.reply, LStep.quiz, LStep.close];

/// a fixed quiz (screenshots and tests)
int? lessonQuizSeed;

/// the chapter of [id] at its level (null when there is none)
SyllabusChapter? lessonChapter(App a, String id) {
  final m = RegExp(r'^h(\d)-').firstMatch(id);
  if (m == null) return null;
  return SyllabusEngine.chaptersFor(a, int.parse(m.group(1)!)).where((c) => c.id == id).firstOrNull;
}

/// loads what a lesson needs (dialogues, grammar, the blocks) and builds it
Future<Lesson?> loadLesson(App a, String chapterId, {bool revisit = false}) async {
  await Future.wait([a.ensureDailyTalk(), a.ensureGram(), LessonBook.ensure(a.bundle, fill: Me.filler(a).fillTree)]);
  final ch = lessonChapter(a, chapterId);
  if (ch == null) return null;
  return LessonBuilder.build(a, ch, book: LessonBook.cur, revisit: revisit);
}

class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key});
  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  Lesson? l;
  bool loading = true;

  /// the place in [steps]
  int at = 0;
  int quizPct = 0;
  List<Word> missed = const [];
  bool? sealed;
  final _scroll = ScrollController();

  bool get revisit => LessonNav.revisit;
  List<LStep> get steps => revisit ? revisitSteps : LStep.values;

  /// the quiz per part, for the close (lost when the lesson is reopened at the close)
  List<(int, int)>? parts;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// loads the chapter in [LessonNav]; a lesson that cannot be built (a broken asset) shows the empty state
  void _load() {
    final id = LessonNav.chapterId;
    if (id == null) {
      loading = false;
      return;
    }
    unawaited(
      loadLesson(app, id, revisit: revisit).then<Lesson?>((x) => x, onError: (Object e) {
        debugPrint('lesson $id: $e');
        return null;
      }).then((x) {
        if (!mounted) return;
        setState(() {
          l = x;
          loading = false;
          if (x != null && !revisit) {
            var s = LessonMarks.resumeStep(app, x.ch.id);
            if (x.skips(s)) s = x.nextStep(s);
            at = math.min(s, LessonMarks.steps - 1);
            quizPct = LessonMarks.of(app, x.ch.id)?.q ?? 0;
            LessonMarks.reach(app, x.ch.id, at);
          }
        });
      }),
    );
  }

  /// the chapter after this one at its level (null at the level's end)
  SyllabusChapter? get _nextChapter {
    final x = l;
    if (x == null || revisit) return null;
    final chs = SyllabusEngine.chaptersFor(app, x.ch.level);
    final i = chs.indexWhere((c) => c.id == x.ch.id);
    return i < 0 || i + 1 >= chs.length ? null : chs[i + 1];
  }

  /// "Bab berikutnya": the next chapter's lesson in this same screen
  void _openNext(SyllabusChapter ch) {
    LessonNav.chapterId = ch.id;
    LessonNav.revisit = false;
    setState(() {
      l = null;
      loading = true;
      at = 0;
      quizPct = 0;
      missed = const [];
      parts = null;
      sealed = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _next() {
    final x = l!;
    var n = at + 1;
    if (!revisit) {
      n = x.nextStep(at);
      if (n < LessonMarks.steps) LessonMarks.reach(app, x.ch.id, n);
    }
    setState(() => at = math.min(n, steps.length - 1));
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _quizDone(ChapterQuiz q) {
    final x = l!;
    quizPct = q.score;
    missed = q.missed;
    parts = q.byPart;
    if (revisit) {
      sealed = LessonMarks.revisitDone(app, x.ch, quizPct: quizPct, speakAvg: x.evidence.speakAvg, patternId: x.pattern?.id);
      if (sealed == true) _askReviewOnce();
    } else {
      LessonMarks.finish(app, x.ch.id, quizPct: quizPct, speakAvg: x.evidence.speakAvg);
    }
    _next();
  }

  /// after the first 好 seal ever: Google Play's review sheet, once, a moment after the close step shows.
  /// No reward, no question first, nothing filtered; note['ar'] = 1 so it is never asked again.
  void _askReviewOnce() {
    if (app.note['ar'] == 1) return;
    app.note['ar'] = 1;
    app.saveNote();
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) Native.I.askReview();
    });
  }

  Widget _step(Lesson x) => switch (steps[at]) {
    LStep.scene => SceneStep(l: x, onNext: _next),
    LStep.words => WordsStep(l: x, onNext: _next),
    LStep.shadow => ShadowStep(l: x, onNext: _next),
    LStep.pattern => PatternStep(l: x, onNext: _next),
    LStep.role => RoleStep(l: x, onNext: _next),
    LStep.reply => ReplyStep(l: x, onNext: _next),
    LStep.use => UseStep(l: x, onNext: _next),
    LStep.quiz => QuizStep(l: x, onDone: _quizDone, seed: lessonQuizSeed),
    LStep.close => CloseStep(
      l: x,
      quizPct: quizPct,
      missed: missed,
      sealed: revisit ? sealed : null,
      parts: parts,
      onNextChapter: switch (_nextChapter) {
        final n? => () => _openNext(n),
        null => null,
      },
    ),
  };

  @override
  Widget build(BuildContext context) {
    final t = app.t;
    final pad = MediaQuery.paddingOf(context);
    final hp = math.max(16.0, (MediaQuery.sizeOf(context).width - 680) / 2);
    final x = l;
    final title = x?.ch.titleOf(app.lang) ?? '';
    final seals = revisit ? revisitSeals : lessonSeals;
    final names = t.lsSteps;
    final stepName = !revisit && at < names.length ? ' · ${names[at]}' : '';
    final Widget body = loading
        ? const _Skeleton()
        : x == null
        ? const _Empty()
        // 你's profile first: the lines are filled with it, so the lesson is read again once it is saved
        : Me.of(app) == null
        ? MeSetup(
            onDone: () {
              setState(() {
                l = null;
                loading = true;
              });
              _load();
            },
          )
        : _step(x);
    return Stack(
      children: [
        SingleChildScrollView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(hp, pad.top + 10, hp, pad.bottom + 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Capsule(
                title: title,
                sub: x == null ? null : '${t.lsStepOf(at + 1, steps.length)}$stepName',
                onBack: () => backFrom(context),
              ),
              if (x != null) _Seals(seals: seals, at: at),
              AnimatedSwitcher(
                duration: motion(context, 220),
                reverseDuration: Duration.zero,
                layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
                transitionBuilder: inkSwap,
                child: KeyedSubtree(key: ValueKey('st$at$loading'), child: body),
              ),
            ],
          ),
        ),
        FloatTitle(controller: _scroll, title: title),
      ],
    );
  }
}

/// the steps as small seals: done, this one, to come
class _Seals extends StatelessWidget {
  final List<String> seals;
  final int at;
  const _Seals({required this.seals, required this.at});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var k = 0; k < seals.length; k++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: AnimatedContainer(
                duration: motion(context, 240),
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: k == at ? th.acc : (k < at ? p.sky.pc : Colors.transparent),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: k <= at ? th.acc : p.line),
                ),
                child: Text(
                  seals[k],
                  textScaler: TextScaler.noScaling,
                  style: F.s(15, family: F.brush, c: k == at ? p.onAcc : (k < at ? p.sky.onPc : p.soft), h: 1),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// the shape of a step while it loads (no spinner)
class _Skeleton extends StatelessWidget {
  const _Skeleton();
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: p.fgA(.07), borderRadius: BorderRadius.circular(12)),
    );
    return LayoutBuilder(
      builder: (c, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bar(box.maxWidth * .6, 28),
          bar(box.maxWidth, 150),
          bar(box.maxWidth * .45, 18),
          bar(box.maxWidth, 18),
          bar(box.maxWidth * .8, 18),
          bar(box.maxWidth, 64),
        ],
      ),
    );
  }
}

/// a chapter with no lesson yet: say so, and offer the free practice (the old pillars, on the syllabus map)
class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) {
    final t = app.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Paper(child: Text(t.lsNoLesson, style: F.s(15, c: Th.of(context).p.fg, h: 1.45))),
        const SizedBox(height: 12),
        LMain(
          label: t.lsFree,
          onTap: () => app.go('syllabus'),
        ),
      ],
    );
  }
}
