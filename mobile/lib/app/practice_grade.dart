/// Grades for the listening practices of Phase 3 (Tone Pairs, Dictation): every result goes through `LM.answer`, as
/// the lesson contract asks (docs/bab-hidup.md): Good, Hard or Again, never Easy.
library;

import 'dart:math' as math;

import '../data/words.dart';
import '../engine/learn.dart' show Ans, LM;

/// Again, Hard, Good (the engine's grades 1–3; Easy is never given here)
enum Grade { again, hard, good }

/// a speaking score (0–100) as a grade: the same bands as shadowing in the lesson contract
Grade speakGrade(int score) => score >= goodSpeak ? Grade.good : (score >= hardSpeak ? Grade.hard : Grade.again);
const goodSpeak = 85, hardSpeak = 60;

/// the engine grades by time (LM._grade): up to [_goodUpTo] median times is Good, below [_easyBelow] may be Easy;
/// a Hard answer is given [_hardAt] median times
const _goodUpTo = 1.8, _easyBelow = 0.6, _hardAt = 2.0;

/// how many words of one sentence are graded at most (a long line should not move a dozen schedules at once)
const maxGradedPerLine = 6;

/// Records [g] for [w] on question kind [q] ('l' listening → skill s, 'c' word order → skill f, 's' speaking →
/// skill s). Only words the learner has already met are graded: a practice line is no place to meet a word for the
/// first time (PENDING-JOSH: grade unmet words too, as Sharp Ear does?). [ms] is the real answer time when there is
/// one; it never makes the answer Easy. Returns whether the word was graded.
bool gradeWord(LM lm, Word w, String q, Grade g, {num? ms}) {
  if (!lm.mem.containsKey(w.id)) return false;
  final med = lm.medMs(q);
  final num t = switch (g) {
    Grade.again => ms ?? med,
    Grade.hard => med * _hardAt,
    Grade.good => ms == null ? med : math.min(math.max(ms, med * _easyBelow), med * _goodUpTo),
  };
  lm.answer(w, Ans(q, g != Grade.again, ms: t));
  return true;
}
