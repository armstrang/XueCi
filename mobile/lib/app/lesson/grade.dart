/// The guided lesson's grading table (docs/bab-hidup.md, the doc's 5.1A §2): every action in a chapter becomes an
/// answer through `LM.answer`, so the words learned there follow the same FSRS memory as the daily review.
/// The engine reads the grade from the answer's time (Good within 1.8× the median time, Hard beyond it, Easy only
/// when very fast); the lesson sets that time so the table's grade comes out, and never Easy.
library;

import '../../data/words.dart';
import '../../engine/learn.dart';
import '../app.dart';

/// FSRS grades as the engine numbers them
abstract final class LGrade {
  static const again = 1;
  static const hard = 2;
  static const good = 3;
}

/// help given in the role-play (step 4): it fades with the word's strength
enum RoleHelp { none, firstChar, full }

class LessonGrader {
  final App a;
  LessonGrader(this.a);

  /// a shadowing score from this up is Good, from [shadowHard] Hard, below Again
  static const shadowGood = 85;
  static const shadowHard = 60;

  /// a role line passes from this score
  static const rolePass = 60;

  /// a word asked for its meaning from this mastery level was "known" before: tapping it counts as forgotten
  static const tapForgot = 7;

  /// the engine's Hard: just past 1.8× the median answer time
  static const _hardFactor = 1.8;
  static const _hardExtraMs = 100;

  /// one answer with the grade [g] on question type [q] (m meaning, f recall, s sound, l listening, c ordering)
  int answer(Word w, String q, int g) {
    final med = a.lm.medMs(q);
    final o = switch (g) {
      LGrade.again => Ans(q, false, ms: med),
      LGrade.hard => Ans(q, true, ms: med * _hardFactor + _hardExtraMs),
      _ => Ans(q, true, ms: med),
    };
    return a.lm.answer(w, o).g;
  }

  void _each(Iterable<Word> ws, String q, int g) {
    for (final w in ws) {
      answer(w, q, g);
    }
  }

  static int shadowGrade(int score) =>
      score >= shadowGood ? LGrade.good : (score >= shadowHard ? LGrade.hard : LGrade.again);

  /// step 2: a line repeated with [score] (0–100) on the sound of its words
  void shadow(Iterable<Word> ws, int score) => _each(ws, 's', shadowGrade(score));

  /// step 4: a role line. Without help and passed: Good on recall and sound; with the first character: Hard on
  /// recall; with the whole sentence shown: sound only, by the score
  void role(Iterable<Word> ws, {required RoleHelp help, required int score}) {
    final passed = score >= rolePass;
    switch (help) {
      case RoleHelp.none:
        _each(ws, 'f', passed ? LGrade.good : LGrade.again);
        _each(ws, 's', passed ? LGrade.good : shadowGrade(score));
      case RoleHelp.firstChar:
        _each(ws, 'f', passed ? LGrade.hard : LGrade.again);
      case RoleHelp.full:
        _each(ws, 's', shadowGrade(score));
    }
  }

  /// step 5 (and the new situation): words used right in an own reply; Hard when "Bantu" was pressed. Spoken
  /// replies count on sound, never above Good
  void used(Iterable<Word> ws, {bool helped = false, bool spoken = false}) =>
      _each(ws, spoken ? 's' : 'f', helped ? LGrade.hard : LGrade.good);

  /// a word tapped for its meaning: Again on meaning when it was known before (level ≥ 7), else nothing
  bool tapped(Word w) {
    if (a.lm.levelOf(a.lm.mem[w.id]) < tapForgot) return false;
    answer(w, 'm', LGrade.again);
    return true;
  }

  /// the chapter quiz: a choice (meaning; sound for listening) or a typed/ordered/spoken answer, right or wrong
  void quiz(Word w, {required bool ok, required String q}) => answer(w, q, ok ? LGrade.good : LGrade.again);
}
