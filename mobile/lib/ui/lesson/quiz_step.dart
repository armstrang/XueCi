/// Step 7 验 (and the revisit's short quiz): the chapter quiz (app/chapter_quiz.dart) one question at a time, then
/// the wrong ones once more in another form; [onDone] gets the quiz (its score counts first tries only).
library;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/chapter_quiz.dart';
import '../../app/haptics.dart';
import '../../app/lesson.dart';
import '../glass.dart';
import '../icons.dart';
import '../theme.dart';
import 'common.dart';

class QuizStep extends StatefulWidget {
  final Lesson l;
  final void Function(ChapterQuiz q) onDone;

  /// a fixed order of questions and options (screenshots, tests)
  final int? seed;
  const QuizStep({super.key, required this.l, required this.onDone, this.seed});
  @override
  State<QuizStep> createState() => _QuizStepState();
}

class _QuizStepState extends State<QuizStep> {
  late final ChapterQuiz quiz = ChapterQuiz.build(app, widget.l, seed: widget.seed, canHear: lessonCanHear());
  int i = 0, firstCount = 0;
  bool redo = false;
  int? picked;
  String? text;
  bool? ok;

  @override
  void initState() {
    super.initState();
    firstCount = quiz.items.length;
    WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  QItem get q => quiz.items[i];

  void _play() {
    if (!mounted || i >= quiz.items.length) return;
    if (q.kind == QKind.listen && lessonCanHear()) lessonSay(q.say);
  }

  void _answer({int pick = -1, String s = '', bool spoken = false}) {
    final r = quiz.answer(i, pick: pick, text: s, spoken: spoken);
    r ? Hx.ok() : Hx.no();
    setState(() {
      picked = pick;
      text = s;
      ok = r;
    });
  }

  void _next() {
    var n = i + 1;
    var again = redo;
    if (n >= quiz.items.length && !redo) {
      again = true;
      if (quiz.redoRound(canHear: lessonCanHear()).isEmpty) n = quiz.items.length;
    }
    if (n >= quiz.items.length) {
      widget.onDone(quiz);
      return;
    }
    setState(() {
      i = n;
      redo = again;
      picked = null;
      text = null;
      ok = null;
    });
    _play();
  }

  String _ask() {
    final t = app.t;
    return switch (q.kind) {
      QKind.listen => lessonCanHear() ? t.lsQListen : t.lsQRead,
      QKind.tone => t.lsQTone,
      QKind.char => t.lsQChar,
      QKind.word => t.lsQWord,
      QKind.mean => t.lsQMean,
      QKind.pattern => q.pieces.isNotEmpty ? t.lsQOrder : (q.ask.contains('＿') ? t.lsQPatKey : t.lsQPat),
      QKind.order => t.lsQOrder,
      QKind.story => t.lsQStory,
      QKind.reply => t.lsQReply,
    };
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final l = widget.l;
    final total = redo ? quiz.items.length - firstCount : firstCount;
    final at = redo ? i - firstCount + 1 : i + 1;
    final hanziOpts = q.kind != QKind.mean && q.kind != QKind.tone;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHead(
          l.revisit ? revisitSeals[3] : lessonSeals[7],
          redo ? t.lsQuizRedo : t.lsQuizT,
          sub: '$at / $total',
        ),
        LCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_ask(), style: F.s(15, w: FontWeight.w800, c: p.soft)),
              const SizedBox(height: 10),
              if (q.kind == QKind.listen && lessonCanHear())
                Center(
                  child: Press(
                    onTap: () => lessonSay(q.say),
                    label: t.lsQListen,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(color: p.sky.pc, shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Icon2(I.speaker, size: 36, color: p.sky.onPc),
                    ),
                  ),
                )
              else if (q.kind == QKind.reply)
                Bubble(who: l.talkWhoFor(l.ch.dailyId), zh: q.ask, tr: q.sub, showPy: false)
              else if (q.ask.isNotEmpty)
                Text(
                  q.ask,
                  textAlign: TextAlign.center,
                  style: q.kind == QKind.word || q.kind == QKind.order || q.pieces.isNotEmpty
                      ? F.s(18, w: FontWeight.w700, c: p.fg, h: 1.4)
                      : F.s(q.ask.length > 8 ? 21 : 34, family: F.hz, w: FontWeight.w600, c: p.fg, h: 1.35),
                ),
              if (q.sub.isNotEmpty && q.kind != QKind.reply)
                Text(q.sub, textAlign: TextAlign.center, style: F.s(13.5, c: p.soft, h: 1.35)),
            ],
          ),
        ),
        if (!q.open)
          Choices(
            key: ValueKey('q$i'),
            opts: q.opts,
            ans: q.ans,
            picked: ok == null ? null : picked,
            hanzi: hanziOpts,
            onPick: (k) => _answer(pick: k),
          )
        else if (q.pieces.isNotEmpty)
          PiecesBox(key: ValueKey('q$i'), pieces: q.pieces, seed: i + 1, enabled: ok == null, onDone: (s) => _answer(s: s))
        else if (ok == null)
          AnswerBox(
            key: ValueKey('q$i'),
            target: q.task?.model.zh ?? q.ask,
            hint: t.lsHint,
            onAnswer: (s, {spoken = false, score = 0}) => _answer(s: s, spoken: spoken),
          ),
        if (ok != null) ...[
          Verdict(
            ok: ok!,
            title: ok! ? t.lsRight : t.lsAlmost,
            zh: switch (q.kind) {
              _ when q.pieces.isNotEmpty => q.whole,
              QKind.reply => q.task?.model.zh,
              _ => ok! ? null : q.opts[q.ans],
            },
            py: q.w != null && q.kind != QKind.tone ? q.w!.p : null,
            tr: q.w != null ? app.m1(q.w!) : null,
          ),
          LMain(label: t.lsNext, onTap: _next),
        ],
      ],
    );
  }
}
