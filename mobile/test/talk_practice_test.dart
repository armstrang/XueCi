import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/talk/dialog.dart';
import 'package:xueci/app/talk/practice.dart';

void main() {
  test('both levels offer fifteen distinct cases and two facts for each added case', () {
    final variants = <String, Set<String>>{};
    for (final level in PracticeLevel.values) {
      for (var seed = 0; seed < 30; seed++) {
        final pool = practicePool(level, Random(seed));
        expect(pool.map((item) => item.$1.id).toSet(), hasLength(15));
        for (final (scenario, hint) in pool) {
          expect(hint.isNotEmpty, isTrue);
          // v14 · mulus (Josh): B gets two words too, hanzi only and harder
          if (level == PracticeLevel.b) {
            expect(hint.split('|'), hasLength(2));
            expect(RegExp(r'[a-zA-Zāáǎàēéěèīíǐìōóǒòūúǔù]').hasMatch(hint), isFalse);
          }
          final goal = scenario.practice;
          if (goal == null) continue;
          final prompts = variants.putIfAbsent(scenario.id, () => {});
          if (!prompts.add(goal.prompt.zh)) continue;
          final dialog = TalkDialog(scenario);
          expect(dialog.turnScore(goal.example.zh, []), greaterThanOrEqualTo(8), reason: goal.example.zh);
          expect(dialog.practiceAccepted('学校。'), isFalse);
          dialog.reply(goal.example.zh, []);
          expect(dialog.over, isTrue);
        }
      }
    }
    expect(variants, hasLength(27));
    expect(variants.values.every((prompts) => prompts.length == 2), isTrue);
  });
}
