/// Step 1 识: the words new for this learner (5.1A §1), each with its picture or its hanzi, the pinyin, the meaning
/// and its sound; the scene's spots point at them when the picture is there. Looking is not graded.
library;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/lesson.dart';
import '../../data/words.dart';
import '../art_img.dart';
import '../glass.dart';
import '../peek.dart';
import '../theme.dart';
import '../word_ui.dart' show Spk;
import 'common.dart';

class WordsStep extends StatelessWidget {
  final Lesson l;
  final VoidCallback onNext;
  const WordsStep({super.key, required this.l, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final t = app.t;
    final art = l.spots.isNotEmpty && ArtImg.hasScene(l.sceneId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHead(lessonSeals[1], t.lsWordsT, sub: t.lsWordsSub),
        if (art) ...[
          LessonPic(
            sceneId: l.sceneId,
            place: l.place,
            height: lessonSmall(context) ? 120 : 180,
            spots: l.spots.values.toList(),
            onSpot: (h) {
              final w = l.newWords.where((x) => x.h == h).firstOrNull ?? LessonLex.of(app).byHan[h];
              if (w != null) Peek.show(context, w);
            },
          ),
          const SizedBox(height: 12),
        ],
        for (final w in l.newWords) _WordRow(w),
        LMain(label: t.lsNext, onTap: onNext),
      ],
    );
  }
}

class _WordRow extends StatelessWidget {
  final Word w;
  const _WordRow(this.w);
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    const pic = 56.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Press(
        onTap: () => Peek.show(context, w),
        label: w.h,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
          decoration: BoxDecoration(
            color: p.cardC,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.line),
          ),
          child: Row(
            children: [
              if (ArtImg.hasWord(w))
                ClipRRect(borderRadius: BorderRadius.circular(12), child: ArtImg.word(w, size: pic))
              else
                Container(
                  width: pic,
                  height: pic,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(12)),
                  child: FittedBox(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text(w.h, style: F.s(26, family: F.hz, w: FontWeight.w600, c: p.fg)),
                    ),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // the hanzi is in the picture's place while the art is missing: then the pinyin alone
                    Text(ArtImg.hasWord(w) ? '${w.h}  ${w.p}' : w.p, style: F.s(17, family: F.hz, w: FontWeight.w600, c: p.fg)),
                    Text(app.m1(w), maxLines: 2, overflow: TextOverflow.ellipsis, style: F.s(13.5, c: p.soft, h: 1.3)),
                  ],
                ),
              ),
              Spk(w.h, pinyin: w.p, size: 44),
            ],
          ),
        ),
      ),
    );
  }
}
