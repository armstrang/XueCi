/// Step 4 演 (and the revisit's role): the learner plays their part of the dialogue. Help fades with the strength
/// of the line's words: weak words show the whole line, middling ones its first character, strong ones only the
/// meaning (at the revisit: never more than the meaning). Spoken, the score grades recall and sound; typed, the
/// line is checked against the dialogue's accepted answers.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/haptics.dart';
import '../../app/lesson.dart';
import '../glass.dart';
import '../theme.dart';
import 'common.dart';
import 'pattern_step.dart' show sameSentence;
import 'shadow_step.dart' show lessonTapped;

/// the learner's turns played (a longer dialogue stops here)
const roleMost = 4;

/// a typed line that matches the dialogue's accepted answer counts as this score (not as perfect)
const roleTypedAccepted = 80;

/// help by the weakest word of the line: from this level only the meaning, from [roleHintLevel] the first character
/// PENDING-JOSH: thresholds (doc 5.1A: "help fades with word strength")
const roleBareLevel = 10, roleHintLevel = 7;

RoleHelp roleHelpFor(Lesson l, DLine d) {
  if (l.revisit) return RoleHelp.none;
  final ws = l.wordsIn(d.zh, among: [...l.core, ...l.newWords]);
  if (ws.isEmpty) return RoleHelp.full;
  final weakest = ws.map((w) => app.lm.levelOf(app.lm.mem[w.id])).reduce(math.min);
  return weakest >= roleBareLevel ? RoleHelp.none : (weakest >= roleHintLevel ? RoleHelp.firstChar : RoleHelp.full);
}

class RoleStep extends StatefulWidget {
  final Lesson l;
  final VoidCallback onNext;
  const RoleStep({super.key, required this.l, required this.onNext});
  @override
  State<RoleStep> createState() => _RoleStepState();
}

class _RoleStepState extends State<RoleStep> {
  int k = 0;
  String? said;
  int score = 0;

  List<DLine> get turns => widget.l.role.where((d) => d.learner).take(roleMost).toList();

  void _answer(String text, {bool spoken = false, int score = 0}) {
    final l = widget.l;
    final d = turns[k];
    final s = spoken
        ? score
        : (sameSentence(text, [d.zh]) ? 100 : ((d.accept?.hasMatch(text) ?? false) ? roleTypedAccepted : 0));
    s >= LessonGrader.rolePass ? Hx.ok() : Hx.no();
    LessonGrader(app).role(l.wordsIn(d.zh), help: roleHelpFor(l, d), score: s);
    if (spoken) l.evidence.speak.add(s);
    setState(() {
      said = text;
      this.score = s;
    });
  }

  void _next() {
    if (k + 1 >= turns.length) {
      widget.onNext();
      return;
    }
    setState(() {
      k++;
      said = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final l = widget.l;
    final d = turns[k];
    final help = roleHelpFor(l, d);
    // the lines up to this turn: what the other person said, and the learner's lines already played
    final shown = [
      for (final x in l.role)
        if (x.turn < d.turn || (x.turn == d.turn && !x.learner)) x,
    ].where((x) => x.part != 'close').toList();
    final from = math.max(0, shown.length - 3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHead(l.revisit ? revisitSeals[1] : lessonSeals[4], t.lsRoleT(castLabel(app, l.learner)), sub: t.lsRoleSub),
        for (final x in shown.sublist(from))
          Bubble(
            who: x.learner ? l.learner : l.talkWho,
            zh: x.zh,
            py: x.py,
            tr: x.tr,
            mine: x.learner,
            showPy: !l.revisit,
            onPlay: lessonCanHear() ? () => lessonSay(x.zh, py: x.py, talkId: x.talkId, turn: x.turn, part: x.part) : null,
            onWord: (w) => lessonTapped(l, w),
          ),
        LCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${t.lsYourTurn} · ${k + 1}/${turns.length}', style: F.s(14, w: FontWeight.w800, c: p.soft)),
              const SizedBox(height: 6),
              Text(d.tr, style: F.s(15.5, w: FontWeight.w600, c: p.fg, h: 1.4)),
              if (help == RoleHelp.firstChar)
                Text('${d.zh.substring(0, 1)}…', style: F.s(22, family: F.hz, c: th.acc)),
              if (help == RoleHelp.full) ...[
                Text(d.zh, style: F.s(21, family: F.hz, c: p.fg, h: 1.35)),
                Text(d.py, style: F.s(13, c: p.soft)),
              ],
              const SizedBox(height: 10),
              if (said == null)
                AnswerBox(key: ValueKey('rl$k'), target: d.zh, hint: t.lsHint, onAnswer: _answer)
              else ...[
                Verdict(
                  ok: score >= LessonGrader.rolePass,
                  title: score >= LessonGrader.rolePass ? t.lsRight : t.lsAlmost,
                  zh: d.zh,
                  py: d.py,
                ),
                LMain(label: t.lsNext, onTap: _next),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
