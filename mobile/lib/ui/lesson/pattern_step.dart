/// Step 3 法: the chapter's one pattern, seen first in the dialogue, then two sentences of the learner's own (pieces
/// in order at HSK 1–2, typed from HSK 3), then the trap the chapter warns about. A sentence made right with the
/// pattern counts for the pattern's days (`note['sp']`) and in the grammar book.
library;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/grammar.dart';
import '../../app/lesson.dart';
import '../../app/haptics.dart';
import '../glass.dart';
import '../theme.dart';
import 'common.dart';

/// a sentence the same as one of [ok] apart from punctuation and spaces
bool sameSentence(String a, Iterable<String> ok) {
  String n(String s) => s.replaceAll(RegExp(r'[\s，。？！、,.?!：:；;“”"]'), '');
  final x = n(a);
  return ok.any((o) => n(o) == x);
}

/// the learner used the chapter's pattern right in [text] (counted once per answer)
void lessonPatternRight(Lesson l) {
  final p = l.pattern;
  if (p == null) return;
  l.evidence.patternUsed = true;
  LessonMarks.patternUsed(app, p.id);
  app.gprog.answer(p.id, true);
}

/// a sentence with the pattern's key words in the accent colour
class KeyLine extends StatelessWidget {
  final String zh;
  final GPoint p;
  final double size;
  const KeyLine(this.zh, this.p, {super.key, this.size = 21});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final keys = [...p.keys]..sort((a, b) => b.length - a.length);
    final spans = <TextSpan>[];
    var i = 0;
    while (i < zh.length) {
      final k = keys.where((k) => k.isNotEmpty && zh.startsWith(k, i)).firstOrNull;
      if (k != null) {
        spans.add(TextSpan(text: k, style: TextStyle(color: th.acc, fontWeight: FontWeight.w800)));
        i += k.length;
      } else {
        spans.add(TextSpan(text: zh[i]));
        i++;
      }
    }
    return Text.rich(TextSpan(children: spans), style: F.s(size, family: F.hz, c: th.p.fg, h: 1.4));
  }
}

class PatternStep extends StatefulWidget {
  final Lesson l;
  final VoidCallback onNext;
  const PatternStep({super.key, required this.l, required this.onNext});
  @override
  State<PatternStep> createState() => _PatternStepState();
}

class _PatternStepState extends State<PatternStep> {
  int k = 0;
  String? answer;
  bool ok = false;

  void _check(String text) {
    final l = widget.l;
    final m = l.make[k];
    final typed = m.pieces.isEmpty;
    final right = sameSentence(text, m.ok) || (typed && l.pattern!.fits(text) && text.runes.length >= 3);
    right ? Hx.ok() : Hx.no();
    if (right) {
      lessonPatternRight(l);
    } else {
      app.gprog.answer(l.pattern!.id, false);
    }
    setState(() {
      answer = text;
      ok = right;
    });
  }

  void _next() => setState(() {
    k++;
    answer = null;
    ok = false;
  });

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final l = widget.l;
    final g = l.pattern!;
    final lang = app.lang;
    final done = k >= l.make.length;
    final trap = l.trap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHead(lessonSeals[3], t.lsPatT, sub: g.title(lang)),
        LCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(g.formula, style: F.s(19, family: F.hz, w: FontWeight.w700, c: th.acc, h: 1.35)),
              const SizedBox(height: 6),
              Text(g.text(lang), maxLines: 5, overflow: TextOverflow.ellipsis, style: F.s(14, c: p.fg, h: 1.45)),
              if (l.patternLine != null) ...[
                const SizedBox(height: 12),
                Text(t.lsPatSeen, style: F.s(13, w: FontWeight.w700, c: p.soft)),
                const SizedBox(height: 4),
                KeyLine(l.patternLine!.zh, g),
                Text(l.patternLine!.tr, style: F.s(13.5, c: p.soft, h: 1.35)),
              ],
            ],
          ),
        ),
        if (!done) ...[
          Text('${t.lsPatMake} · ${k + 1}/${l.make.length}', style: F.s(14, w: FontWeight.w800, c: p.soft)),
          const SizedBox(height: 6),
          Text(l.make[k].prompt, style: F.s(15.5, w: FontWeight.w600, c: p.fg, h: 1.4)),
          const SizedBox(height: 10),
          if (l.make[k].pieces.isNotEmpty)
            PiecesBox(
              key: ValueKey('mk$k'),
              pieces: l.make[k].pieces,
              seed: k + 1,
              enabled: answer == null,
              onDone: _check,
            )
          else if (answer == null)
            AnswerBox(key: ValueKey('mk$k'), target: l.make[k].ok.first, hint: t.lsHint, onAnswer: (s, {spoken = false, score = 0}) => _check(s)),
          if (answer != null) ...[
            Verdict(ok: ok, title: ok ? t.lsRight : t.lsAlmost, zh: ok ? answer : l.make[k].ok.first),
            LMain(label: t.lsNext, onTap: _next),
          ],
        ] else ...[
          if (trap != null)
            LCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.lsTrapT, style: F.s(14, w: FontWeight.w800, c: p.bad)),
                  const SizedBox(height: 6),
                  Text(
                    trap.wrong,
                    style: F.s(19, family: F.hz, c: p.soft, h: 1.35).copyWith(decoration: TextDecoration.lineThrough),
                  ),
                  KeyLine(trap.right, g, size: 19),
                  const SizedBox(height: 6),
                  Text(trap.whyIn(lang), style: F.s(13.5, c: p.fg, h: 1.4)),
                ],
              ),
            ),
          LMain(label: t.lsNext, onTap: widget.onNext),
        ],
      ],
    );
  }
}
