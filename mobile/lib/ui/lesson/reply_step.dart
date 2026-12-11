/// Step 5 写 (and the new situation in step 6, and the revisit's reply): a message from the other person, answered
/// in the learner's own words, typed or spoken. "Bantu" shows the key words and the start of a model answer (the
/// words then count Hard). An answer without the chapter's pattern where the model uses it is accepted, but the
/// pattern is not counted as used (5.1A: avoidance).
library;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/haptics.dart';
import '../../app/lesson.dart';
import '../glass.dart';
import '../theme.dart';
import 'common.dart';
import 'pattern_step.dart' show lessonPatternRight;

/// characters of the model answer shown by "Bantu"
const replyHelpChars = 2;

class ReplyBody extends StatefulWidget {
  final Lesson l;
  final OpenTask task;
  final VoidCallback onNext;

  /// who says the prompt (the lesson's other person when not given)
  final String? who;
  const ReplyBody({super.key, required this.l, required this.task, required this.onNext, this.who});
  @override
  State<ReplyBody> createState() => _ReplyBodyState();
}

class _ReplyBodyState extends State<ReplyBody> {
  bool helped = false;
  String? text;
  bool ok = false, avoided = false, used = false;

  void _answer(String s, {bool spoken = false, int score = 0}) {
    final l = widget.l;
    final task = widget.task;
    final right = task.accepts(s);
    right ? Hx.ok() : Hx.no();
    final p = l.pattern;
    var u = false, av = false;
    if (right && p != null) {
      if (p.fits(s)) {
        u = true;
        lessonPatternRight(l);
      } else if (p.fits(task.model.zh)) {
        av = true;
        l.evidence.avoided = true;
      }
    }
    if (right) {
      LessonGrader(app).used(l.wordsIn(s), helped: helped, spoken: spoken);
      if (spoken) l.evidence.speak.add(score);
    } else {
      l.evidence.failed.addAll(l.wordsIn(task.model.zh).map((w) => w.id));
    }
    l.evidence.lastAnswer = s;
    setState(() {
      text = s;
      ok = right;
      avoided = av;
      used = u;
    });
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final t = app.t;
    final l = widget.l;
    final task = widget.task;
    final m = task.model;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Bubble(
          who: widget.who ?? widget.task.who ?? l.other,
          zh: task.prompt.zh,
          py: task.prompt.py,
          tr: task.prompt.trIn(app.lang),
          showPy: !l.revisit,
          onPlay: lessonCanHear() ? () => lessonSay(task.prompt.zh, py: task.prompt.py) : null,
        ),
        if (helped && text == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              [if (task.kw.isNotEmpty) task.kw.join(' · '), if (m.zh.length > replyHelpChars) '${m.zh.substring(0, replyHelpChars)}…']
                  .join('   '),
              style: F.s(19, family: F.hz, c: th.acc),
            ),
          ),
        if (text == null) ...[
          AnswerBox(target: m.zh.isNotEmpty ? m.zh : task.prompt.zh, hint: t.lsHint, onAnswer: _answer),
          if (!helped && !l.revisit)
            Center(
              child: TextButton(
                onPressed: () => setState(() => helped = true),
                style: TextButton.styleFrom(minimumSize: const Size(lessonTap * 2, lessonTap)),
                child: Text(t.lsHelp, style: F.s(14.5, w: FontWeight.w700, c: th.acc)),
              ),
            ),
        ] else ...[
          Bubble(who: l.learner, zh: text!, mine: true, showPy: false, showTr: false),
          Verdict(
            ok: ok,
            title: ok ? (m.zh.isNotEmpty && m.zh != text ? '${t.lsRight} · ${t.lsModel}' : t.lsRight) : t.lsAlmost,
            zh: m.zh.isNotEmpty && m.zh != text ? m.zh : null,
            py: m.zh != text ? m.py : null,
            tr: m.zh != text ? m.trIn(app.lang) : null,
            note: used ? t.lsPatUsed : (avoided ? t.lsAvoid : null),
          ),
          LMain(label: t.lsNext, onTap: widget.onNext),
        ],
      ],
    );
  }
}

class ReplyStep extends StatelessWidget {
  final Lesson l;
  final VoidCallback onNext;
  const ReplyStep({super.key, required this.l, required this.onNext});
  @override
  Widget build(BuildContext context) {
    final t = app.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHead(l.revisit ? revisitSeals[2] : lessonSeals[5], t.lsReplyT(castLabel(app, l.msgWho))),
        ReplyBody(l: l, task: l.reply, onNext: onNext, who: l.msgWho),
      ],
    );
  }
}
