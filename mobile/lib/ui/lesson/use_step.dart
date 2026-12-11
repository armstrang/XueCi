/// Step 6 用: at HSK 4–6 the chapter's short reading (story.json, when it is there) with its three questions, then a
/// new moment at the same place, answered in the learner's own words.
library;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/haptics.dart';
import '../../app/lesson.dart';
import '../glass.dart';
import '../theme.dart';
import 'common.dart';
import 'reply_step.dart';
import 'shadow_step.dart' show lessonTapped;

class UseStep extends StatefulWidget {
  final Lesson l;
  final VoidCallback onNext;
  const UseStep({super.key, required this.l, required this.onNext});
  @override
  State<UseStep> createState() => _UseStepState();
}

class _UseStepState extends State<UseStep> {
  int q = 0;
  int? picked;

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final t = app.t;
    final l = widget.l;
    final st = l.story;
    final reading = st != null && q < st.qs.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHead(lessonSeals[6], reading ? t.lsStoryT : t.lsUseT),
        if (reading) ...[
          LCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TapText(st.text.zh, size: 19, onWord: (w) => lessonTapped(l, w)),
                if (picked != null || q > 0) ...[
                  const SizedBox(height: 8),
                  Text(st.text.trIn(app.lang), style: F.s(13.5, c: p.soft, h: 1.4)),
                ],
              ],
            ),
          ),
          Text('${st.qs[q].q.zh}  ${q + 1}/${st.qs.length}', style: F.s(17, family: F.hz, w: FontWeight.w600, c: p.fg)),
          Text(st.qs[q].q.trIn(app.lang), style: F.s(13.5, c: p.soft)),
          const SizedBox(height: 8),
          Choices(
            key: ValueKey('sq$q'),
            opts: st.qs[q].opts,
            ans: st.qs[q].ans,
            picked: picked,
            onPick: (k) {
              k == st.qs[q].ans ? Hx.ok() : Hx.no();
              setState(() => picked = k);
            },
          ),
          LMain(
            label: t.lsNext,
            onTap: picked == null
                ? null
                : () => setState(() {
                    q++;
                    picked = null;
                  }),
          ),
        ] else
          ReplyBody(key: const ValueKey('sit'), l: l, task: l.situation, onNext: widget.onNext),
      ],
    );
  }
}
