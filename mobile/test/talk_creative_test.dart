// v14 · cepat (Josh: a native speaker's creative, right answer scored low in Bicara BCT B): replies are judged by what
// they do, in other words too; off-topic and refusals still score low.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/talk/dialog.dart';
import 'package:xueci/app/talk/practice.dart';

void main() {
  // prompt piece → (creative right replies, wrong replies)
  final cases = <String, (List<String>, List<String>)>{
    '先发': (
      ['没问题，{d}今天就出库，剩下的下周补上。', '好的，我们先把{d}寄出去，其余的随后再送。'],
      ['{d}我们发不了。', '请问{d}是什么意思？'],
    ),
    '需要退回': (
      ['好的，那{d}您寄回来，我们给您办退款。', '可以，{d}我们安排退货。'],
      ['{d}不能退。'],
    ),
    '替代型号': (
      ['那就用{d}代替吧，我们马上安排。', '没问题，我们给您换成{d}。'],
      ['{d}我们没有。'],
    ),
    '调整到': (
      ['好的，数量调到{d}，价格不变。', '可以，订单改为{d}。'],
      ['{d}改不了。'],
    ),
  };

  test('creative right replies pass, refusals and off-topic do not', () {
    var checked = 0;
    for (var seed = 0; seed < 20; seed++) {
      for (final (scenario, _) in practicePool(PracticeLevel.b, Random(seed))) {
        final goal = scenario.practice;
        if (goal == null) continue;
        final key = cases.keys.where((k) => goal.prompt.zh.contains(k)).firstOrNull;
        if (key == null) continue;
        final d = goal.detail.firstMatch(goal.example.zh)!.group(0)!;
        final (good, bad) = cases[key]!;
        for (final g in good) {
          final text = g.replaceAll('{d}', d);
          expect(TalkDialog(scenario, forwardOnly: true).turnScore(text, []), greaterThanOrEqualTo(8), reason: text);
        }
        for (final b in bad) {
          final text = b.replaceAll('{d}', d);
          expect(TalkDialog(scenario, forwardOnly: true).turnScore(text, []), lessThanOrEqualTo(6), reason: text);
        }
        expect(TalkDialog(scenario, forwardOnly: true).turnScore('今天天气很好。', []), 0);
        checked++;
      }
    }
    expect(checked, greaterThan(0));
  });

  test('off the task the client asks the same question again (no hint)', () {
    final (scenario, _) = practicePool(PracticeLevel.b, Random(1)).firstWhere((s) => s.$1.practice != null);
    final d = TalkDialog(scenario, forwardOnly: true);
    final line = d.reply('今天天气很好。', []);
    expect(line.zh, contains(scenario.practice!.prompt.zh));
  });
}
