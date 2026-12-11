/// Step 0 景 (and the revisit's first step): the place, the two people, what is happening and the task; the learner
/// tries an answer first, before any help (kept in `note['sl']` as `try`, shown again at the end).
library;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/lesson.dart';
import '../../app/syllabus_content.dart';
import '../glass.dart';
import '../theme.dart';
import 'common.dart';

class SceneStep extends StatefulWidget {
  final Lesson l;
  final VoidCallback onNext;
  const SceneStep({super.key, required this.l, required this.onNext});
  @override
  State<SceneStep> createState() => _SceneStepState();
}

class _SceneStepState extends State<SceneStep> {
  String? tried;

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final t = app.t;
    final l = widget.l;
    final place = sceneName(l.place, app.lang);
    final q = l.tryTask.prompt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHead(l.revisit ? revisitSeals[0] : lessonSeals[0], place, sub: sceneZh[l.place]),
        LessonPic(sceneId: l.sceneId, place: l.place, height: lessonSmall(context) ? 110 : 160),
        const SizedBox(height: 12),
        CastRow(l.cast),
        const SizedBox(height: 12),
        Text(l.narr.isNotEmpty ? l.narr : t.lsAt(place), style: F.s(15, c: p.fg, h: 1.45)),
        const SizedBox(height: 6),
        Text(
          l.revisit ? t.lsRevisitSub : (l.task.isNotEmpty ? l.task : t.lsTaskDef),
          style: F.s(15, w: FontWeight.w700, c: p.fg, h: 1.45),
        ),
        const SizedBox(height: 14),
        Bubble(
          who: l.talkWhoFor(l.ch.dailyId),
          zh: q.zh,
          py: q.py,
          tr: q.trIn(app.lang),
          showPy: !l.revisit,
          showTr: !l.revisit,
          onPlay: () => lessonSay(q.zh, py: q.py, talkId: l.ch.dailyId),
        ),
        if (tried == null) ...[
          Text(t.lsTry, style: F.s(13.5, c: p.soft, h: 1.4)),
          const SizedBox(height: 8),
          AnswerBox(
            target: l.tryTask.model.zh,
            hint: t.lsHint,
            onSkip: widget.onNext,
            onAnswer: (text, {spoken = false, score = 0}) {
              LessonMarks.saveTry(app, l.ch.id, text);
              setState(() => tried = text);
            },
          ),
        ] else ...[
          Bubble(who: l.learner, zh: tried!, mine: true, showPy: false, showTr: false),
          LMain(label: t.lsNext, onTap: widget.onNext),
        ],
      ],
    );
  }
}
