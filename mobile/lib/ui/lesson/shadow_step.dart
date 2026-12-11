/// Step 2 仿: the chapter's dialogue, line by line, words tappable (a known word tapped counts as forgotten), then
/// the learner's own lines said back one by one, scored offline (Good ≥ 85, Hard ≥ 60, else Again on the sound of
/// their words). Without a microphone the lines are read aloud and not graded; without a Chinese voice listening
/// becomes reading, with one hint.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/lesson.dart';
import '../../data/words.dart';
import '../glass.dart';
import '../theme.dart';
import '../word_ui.dart' show SpeakArea, SpokenText;
import 'common.dart';

/// how many of the learner's lines are said back
const shadowMost = 3;

void lessonTapped(Lesson l, Word w) {
  l.evidence.tapped.add(w.id);
  LessonGrader(app).tapped(w);
}

class ShadowStep extends StatefulWidget {
  final Lesson l;
  final VoidCallback onNext;
  const ShadowStep({super.key, required this.l, required this.onNext});
  @override
  State<ShadowStep> createState() => _ShadowStepState();
}

class _ShadowStepState extends State<ShadowStep> {
  int k = 0;
  bool said = false;

  List<DLine> get mine => widget.l.dialogue.where((d) => d.learner).take(shadowMost).toList();

  void _next() {
    if (k + 1 >= mine.length) {
      widget.onNext();
      return;
    }
    setState(() {
      k++;
      said = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final t = app.t;
    final l = widget.l;
    final cur = mine[math.min(k, mine.length - 1)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHead(lessonSeals[2], t.lsShadowT, sub: t.lsShadowSub),
        if (!lessonCanHear())
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(t.lsNoVoice, style: F.s(13.5, c: p.soft, h: 1.4)),
          ),
        for (final d in l.dialogue)
          Bubble(
            who: d.learner ? l.learner : l.talkWhoFor(d.talkId),
            zh: d.zh,
            py: d.py,
            tr: d.tr,
            mine: d.learner,
            onPlay: lessonCanHear() ? () => lessonSay(d.zh, py: d.py, talkId: d.talkId, turn: d.turn, part: d.part) : null,
            onWord: (w) => lessonTapped(l, w),
          ),
        const SizedBox(height: 6),
        LCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${t.lsShadowNow} · ${k + 1}/${mine.length}', style: F.s(14, w: FontWeight.w800, c: p.soft)),
              const SizedBox(height: 8),
              if (lessonCanTalk())
                SpeakArea(
                  key: ValueKey('sh$k'),
                  target: cur.zh,
                  pinyin: cur.py,
                  top: (c, res, busy, heard) => Column(
                    children: [
                      SpokenText(cur.zh, res?.ok, size: 24),
                      const SizedBox(height: 4),
                      Text(cur.py, textAlign: TextAlign.center, style: F.s(13, c: p.soft)),
                    ],
                  ),
                  onResult: (r) {
                    final score = (r.share(cur.zh) * 100).round();
                    LessonGrader(app).shadow(l.wordsIn(cur.zh), score);
                    setState(() => said = true);
                  },
                )
              else ...[
                Text(cur.zh, style: F.s(22, family: F.hz, c: p.fg, h: 1.35)),
                Text(cur.py, style: F.s(13, c: p.soft)),
                const SizedBox(height: 8),
                Text(t.lsNoMic, style: F.s(13.5, c: p.soft, h: 1.4)),
              ],
            ],
          ),
        ),
        LMain(label: t.lsNext, onTap: said || !lessonCanTalk() ? _next : null),
      ],
    );
  }
}
