/// Step 8 结 (and the revisit's end 回): the quiz score, speaking, the chapter's words and the ones to go over again,
/// the first try beside what fits now; after the lesson, when to come back for the 好 seal; after the revisit,
/// the seal or the day it comes back.
library;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/lesson.dart';
import '../../data/words.dart';
import '../focus.dart' show backFrom;
import '../glass.dart';
import '../kit.dart';
import '../theme.dart';
import 'common.dart';

/// chips of the chapter's words shown at the end
const closeWordsMost = 8;

class CloseStep extends StatelessWidget {
  final Lesson l;
  final int quizPct;
  final List<Word> missed;

  /// the revisit's verdict (null after the lesson)
  final bool? sealed;

  /// the quiz per part of the chapter (ChapterQuiz.byPart: right, asked); null when the lesson was reopened here
  final List<(int, int)>? parts;

  /// opens the next chapter's lesson (null at the end of a level, or after the revisit)
  final VoidCallback? onNextChapter;
  const CloseStep({
    super.key,
    required this.l,
    required this.quizPct,
    this.missed = const [],
    this.sealed,
    this.parts,
    this.onNextChapter,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final t = app.t;
    final ev = l.evidence;
    final tried = LessonMarks.of(app, l.ch.id)?.tryText ?? '';
    final words = {...l.newWords, ...l.core}.take(closeWordsMost).toList();
    final ringC = quizPct >= LessonMarks.sealQuiz ? p.good : p.gold;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHead(l.revisit ? revisitSeals[4] : lessonSeals[8], l.revisit ? t.lsRevisitT : t.lsCloseT, sub: l.title),
        LCard(
          child: Row(
            children: [
              ResultRing(
                value: quizPct / 100,
                color: ringC,
                size: 96,
                child: Text('$quizPct%', style: F.s(22, w: FontWeight.w800, c: p.fg)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(parts == null ? t.lsQuizPct(quizPct) : t.lsQuizT, style: F.s(15, w: FontWeight.w700, c: p.fg)),
                    // each part of the chapter: sound, characters, words, pattern, story
                    for (var k = 0; k < (parts?.length ?? 0); k++)
                      if (parts![k].$2 > 0 && k < t.lsParts.length)
                        Text(
                          '${t.lsParts[k]}  ${parts![k].$1}/${parts![k].$2}',
                          style: F.s(13.5, w: FontWeight.w600, c: parts![k].$1 == parts![k].$2 ? p.good : p.soft, h: 1.35),
                        ),
                    if (ev.speak.isNotEmpty) Text(t.lsSpeakN(ev.speakAvg), style: F.s(14, c: p.soft)),
                    if (ev.patternUsed) Text(t.lsPatUsed, style: F.s(13.5, c: p.good, h: 1.35)),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (sealed == true)
          LCard(
            child: Row(
              children: [
                const Stamp(child: GoodSeal(size: 64)),
                const SizedBox(width: 14),
                Expanded(child: Text(t.lsSealed, style: F.s(15, w: FontWeight.w700, c: p.fg, h: 1.4))),
              ],
            ),
          )
        else if (sealed == false)
          LCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.lsNotYet(LessonMarks.revisitRetry), style: F.s(15, w: FontWeight.w700, c: p.fg, h: 1.4)),
                const SizedBox(height: 4),
                Text(t.lsNotYetWhy, style: F.s(13.5, c: p.soft, h: 1.4)),
              ],
            ),
          )
        else
          Text(t.lsComeBack(LessonMarks.revisitAfter), style: F.s(15, w: FontWeight.w700, c: p.fg, h: 1.4)),
        const SizedBox(height: 12),
        if (!l.revisit && tried.isNotEmpty) ...[
          Text(t.lsYourTry, style: F.s(13.5, w: FontWeight.w700, c: p.soft)),
          Bubble(who: l.learner, zh: tried, mine: true, showPy: false, showTr: false),
          Text(t.lsNowFit, style: F.s(13.5, w: FontWeight.w700, c: p.soft)),
          Bubble(who: l.learner, zh: l.tryTask.model.zh, py: l.tryTask.model.py, mine: true, showTr: false),
        ],
        Text(t.lsLearned, style: F.s(13.5, w: FontWeight.w700, c: p.soft)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final w in words) WordChip(w: w)]),
        if (missed.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(t.lsMissed, style: F.s(13.5, w: FontWeight.w700, c: p.soft)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final w in missed) WordChip(w: w, dot: p.bad)]),
        ],
        const SizedBox(height: 8),
        // one main button: the next chapter when there is one, else back; leaving stays a quiet link
        if (onNextChapter != null) ...[
          LMain(label: t.lsNextCh, onTap: onNextChapter),
          Center(
            child: TextButton(
              onPressed: () => backFrom(context),
              style: TextButton.styleFrom(minimumSize: const Size(lessonTap * 2, lessonTap)),
              child: Text(t.lsDone, style: F.s(14.5, w: FontWeight.w700, c: Th.of(context).acc)),
            ),
          ),
        ] else
          LMain(label: t.lsDone, onTap: () => backFrom(context)),
      ],
    );
  }
}
