// Screenshots of the guided lesson (ui/lesson.dart), every step in light, dark and on a small phone, for review:
// written to test/goldens/ (git-ignored) with --update-goldens. Also checks that nothing overflows.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/lesson.dart';
import 'package:xueci/app/syllabus.dart';
import 'package:xueci/ui/glass.dart' show noBlur, Press;
import 'package:xueci/ui/lesson.dart';
import 'package:xueci/ui/lesson/answers.dart';
import 'package:xueci/ui/lesson/quiz_step.dart';

import 'screens_test.dart' show bootApp, loadFonts, sample, shot;

LessonBook fixtureBook() => LessonBook(
  LessonBook.parseBlocks(json.decode(File('test/fixtures/lesson/lesson.json').readAsStringSync())),
  LessonBook.parseStories({
    'h4-01': {
      'cast': ['wangdan', 'zhengximo'],
      'zh': '王丹上个月在网上买了一台电脑，可是用了不到一个月就坏了。他给商店打电话，问能不能免费修理。',
      'tr': {'id': 'Bulan lalu Wang Dan membeli komputer secara daring, tetapi belum sebulan sudah rusak.', 'en': 'Wang Dan bought a computer online last month; it broke within a month.'},
      'words': ['电脑', '修理'],
      'q': [
        {'zh': '电脑是什么时候买的？', 'o': ['上个月', '昨天', '去年'], 'a': 0, 'tr': {'id': 'Kapan komputernya dibeli?'}},
        {'zh': '王丹想做什么？', 'o': ['免费修理', '买新电脑', '退钱'], 'a': 0, 'tr': {'id': 'Apa yang Wang Dan mau?'}},
        {'zh': '电脑在哪儿买的？', 'o': ['网上', '商店里', '朋友那儿'], 'a': 0, 'tr': {'id': 'Di mana komputernya dibeli?'}},
      ],
    },
  }),
);

Future<void> openLesson(WidgetTester t, String id, int step, Map<String, String> saved, {String lang = 'id', bool revisit = false}) async {
  await t.runAsync(() async {
    SyllabusEngine.clearCache();
    await bootApp(saved, lang: lang);
    // 你's profile, so the lesson opens on its step (without one it asks for the profile first)
    app.note['me'] ??= {'g': 'f', 'n': '明月', 'c': 'id', 'k': 1};
    LessonBook.cur = fixtureBook();
    await loadLesson(app, id, revisit: revisit);
  });
  if (!revisit) {
    LessonMarks.reach(app, id, 0);
    LessonMarks.saveTry(app, id, '帮我看看文件');
    final m = LessonMarks.of(app, id)!
      ..st = step
      ..q = 88;
    app.note['sl'] = {id: m.toJson()};
  }
  lessonQuizSeed = 3;
  LessonNav.chapterId = id;
  LessonNav.revisit = revisit;
}

void main() {
  setUpAll(() async {
    noBlur = true;
    await loadFonts();
  });

  const small = Size(360, 540);
  final themes = <(String, Map<String, String>, Size)>[
    ('light', {'hsk16_theme': '"light"', 'xc_onb': '1'}, const Size(412, 892)),
    ('dark', {'xc_onb': '1'}, const Size(412, 892)),
    ('small', {'hsk16_theme': '"black"', 'xc_onb': '1'}, small),
  ];
  for (var step = 0; step < LessonMarks.steps; step++) {
    for (final (name, saved, size) in themes) {
      testWidgets('lesson step $step, $name', (t) async {
        await openLesson(t, 'h3-05', step, {...sample(), ...saved});
        await shot(t, 'lesson-$step-$name', size: size, before: () => app.go('lesson'));
      });
    }
  }

  testWidgets('lesson: the reading in step 6 (HSK 4), light', (t) async {
    await openLesson(t, 'h4-01', LStep.use.index, {...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'});
    await shot(t, 'lesson-6-story-light', size: const Size(412, 1200), before: () => app.go('lesson'));
  });

  testWidgets('lesson: HSK 1 pattern pieces, Thai, light', (t) async {
    await openLesson(t, 'h1-01', LStep.pattern.index, {...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'}, lang: 'th');
    await shot(t, 'lesson-3-h1-th', size: const Size(412, 1100), before: () => app.go('lesson'));
  });

  testWidgets('lesson: a chapter with no lesson yet, light', (t) async {
    await openLesson(t, 'h3-05', 0, {...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'});
    LessonNav.chapterId = 'h3-99';
    await shot(t, 'lesson-empty-light', size: const Size(412, 700), before: () => app.go('lesson'));
  });

  testWidgets('lesson: the close after the quiz, per part, light', (t) async {
    await openLesson(t, 'h3-05', LStep.quiz.index, {...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'});
    await shot(
      t,
      'lesson-8-parts-light',
      size: const Size(412, 1400),
      before: () => app.go('lesson'),
      act: () async {
        // the first option of a choice, the pieces as they lie, a typed answer; then the redo round
        Future<void> tapAll(Finder f) async {
          for (final e in f.evaluate().toList()) {
            await t.tap(find.byWidget(e.widget), warnIfMissed: false);
            await t.pump(const Duration(milliseconds: 50));
          }
        }

        for (var n = 0; n < 40 && find.byType(QuizStep).evaluate().isNotEmpty; n++) {
          final next = find.text(app.t.lsNext);
          if (next.evaluate().isNotEmpty) {
            await t.tap(next.first);
          } else if (find.byType(Choices).evaluate().isNotEmpty) {
            await t.tap(find.descendant(of: find.byType(Choices), matching: find.byType(Press)).first);
          } else if (find.byType(PiecesBox).evaluate().isNotEmpty) {
            await tapAll(find.descendant(of: find.byType(PiecesBox), matching: find.byType(Press)));
          } else if (find.byType(TextField).evaluate().isNotEmpty) {
            await t.enterText(find.byType(TextField).first, '谢谢');
            await t.pump();
            await t.tap(find.text(app.t.lsCheck).first);
          } else {
            break;
          }
          await t.pump(const Duration(milliseconds: 400));
        }
      },
    );
  });

  testWidgets('lesson: the revisit, dark', (t) async {
    await openLesson(t, 'h3-05', 0, {...sample(), 'xc_onb': '1'}, revisit: true);
    await shot(t, 'lesson-revisit-dark', before: () => app.go('lesson'));
  });

  testWidgets('lesson: the chapter sheet head, light', (t) async {
    await openLesson(t, 'h3-05', 2, {...sample(), 'hsk16_theme': '"light"', 'xc_onb': '1'});
    await shot(
      t,
      'lesson-sheet-light',
      size: const Size(412, 1000),
      before: () => app.go('syllabus'),
      act: () async {
        final open = find.textContaining('3 Pilar');
        if (open.evaluate().isNotEmpty) {
          await t.tap(open.first);
          await t.pump(const Duration(milliseconds: 900));
        }
      },
    );
  });
}
