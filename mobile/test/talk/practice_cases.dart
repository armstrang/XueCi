/// 2.1 · the practice tasks of Bicara BCT as an honesty set: for every task and each of its two details, right replies
/// (the model answer, polite and creative rewordings) and wrong ones (another number or day, a refusal, a question,
/// a hedge, the client's words echoed, a reply to another task, off-topic talk, the action without the detail, the
/// detail without the action, a plan given up, a promise held by a boss's yes). Built from practicePool, so a new task
/// is measured as soon as it is written.
library;

import 'dart:math';

import 'package:xueci/app/talk/dialog.dart';
import 'package:xueci/app/talk/practice.dart';

class PracticeCase {
  final Scenario scenario;
  final String text, kind;
  final bool shouldPass;
  const PracticeCase(this.scenario, this.text, this.kind, this.shouldPass);
}

/// prompt piece → creative right replies a native speaker gave ({d} = the detail); from talk_creative_test
const creativeReplies = <String, List<String>>{
  '先发': ['没问题，{d}今天就出库，剩下的下周补上。', '好的，我们先把{d}寄出去，其余的随后再送。'],
  '需要退回': ['好的，那{d}您寄回来，我们给您办退款。', '可以，{d}我们安排退货。'],
  '替代型号': ['那就用{d}代替吧，我们马上安排。', '没问题，我们给您换成{d}。'],
  '调整到': ['好的，数量调到{d}，价格不变。', '可以，订单改为{d}。'],
};

/// hand-written replies a learner or a native might give (task id, detail the client asked for, reply, should pass);
/// written before the 2.1 rules were tuned, as a check that the templates above are not all the rules learned
const handReplies = <(String, String, String, bool)>[
  ('a-1', '三十箱', '有的，三十箱现货都在仓库里，随时可以发。', true),
  ('a-6', '六百元', '六百元已经到账了，谢谢您。', true),
  ('a-7', '星期四上午', '星期四上午我们都在，欢迎您来。', true),
  ('a-10', '南门仓库', '没问题，这批货改送南门仓库。', true),
  ('b-2', '十二件', '可以，那十二件您退回来就行。', true),
  ('b-6', '九折', '行，这批货给您打九折。', true),
  ('b-9', '三十天', '没问题，账期就按收货后三十天。', true),
  ('b-13', '一年', '可以，合同再续一年。', true),
  ('b-15', '下周四', '下周四线上演示没问题，我们准备好。', true),
  ('b-4', 'C型', 'C型可以，我们就用C型代替。', true),
  ('a-4', '星期五', '行，星期五您过来提货吧。', true),
  ('b-7', '星期五', '星期五一定完工，您放心。', true),
  // added after the rules, to keep them from reaching too far
  ('a-5', '白色样品', '我们寄白色样品给您看看。', true),
  ('b-13', '一年', '好的，我们考虑过了，同意续签一年。', true),
  ('b-11', '五箱', '没问题，五箱今天补发，运费我们出。', true),
  ('a-1', '三十箱', '三十箱现在没有现货，要等下周。', false),
  ('a-1', '三十箱', '我们只有二十箱现货。', false),
  ('a-6', '六百元', '六百元我们还没收到。', false),
  ('a-6', '六百元', '我们收到了五百元，还差一百元。', false),
  ('a-7', '星期四上午', '星期四上午我不在，换个时间吧。', false),
  ('a-10', '南门仓库', '南门仓库太远了，我们只能送到办公室。', false),
  ('b-2', '十二件', '十二件退货要先拍照给我们看看再说。', false),
  ('b-6', '九折', '九折太低了，最多九五折。', false),
  ('b-9', '三十天', '三十天太长了，我们只接受十五天。', false),
  ('b-13', '一年', '续签可以，不过只能签半年。', false),
  ('b-13', '一年', '一年太长，我们同意续签半年。', false),
  ('b-15', '下周四', '下周四我们没空，下周五可以安排演示。', false),
  ('b-4', 'C型', 'C型我们也缺货。', false),
  ('a-4', '星期五', '星期五仓库休息，不能取货。', false),
  ('b-7', '星期五', '星期五完工有点难，我们尽量。', false),
  ('b-3', '三百元', '三百元退回的事我们还在核实。', false),
];

String _bare(String s) => s.replaceAll(RegExp(r'[。！!？?]+$'), '');

List<PracticeCase> practiceCases() {
  // every task with both of its details
  final variants = <String, Map<String, Scenario>>{};
  for (final level in PracticeLevel.values) {
    for (var seed = 0; seed < 40; seed++) {
      for (final (s, _) in practicePool(level, Random(seed))) {
        final goal = s.practice;
        if (goal == null) continue;
        (variants[s.id] ??= {})[goal.example.zh] = s;
      }
    }
  }
  final ids = variants.keys.toList()..sort();
  final out = <PracticeCase>[];
  for (final (id, d, text, pass) in handReplies) {
    final s = variants[id]!.values.firstWhere((s) => s.practice!.example.zh.contains(d));
    out.add(PracticeCase(s, text, pass ? 'hand right' : 'hand wrong', pass));
  }
  for (final (index, id) in ids.indexed) {
    final pair = variants[id]!.values.toList();
    final otherTask = variants[ids[(index + 1) % ids.length]]!.values.first.practice!.example.zh;
    for (final (k, s) in pair.indexed) {
      final goal = s.practice!;
      final e = goal.example.zh;
      final d = goal.detail.firstMatch(e)![0]!;
      final a = goal.action.firstMatch(e)?[0] ?? '';
      void add(String text, String kind, bool pass) => out.add(PracticeCase(s, text, kind, pass));
      add(e, 'model answer', true);
      add('好的，$e', 'polite', true);
      add('您好，${_bare(e)}，请您放心。', 'polite', true);
      add('没问题，$e谢谢您。', 'polite', true);
      for (final entry in creativeReplies.entries) {
        if (!goal.prompt.zh.contains(entry.key)) continue;
        for (final r in entry.value) {
          add(r.replaceAll('{d}', d), 'creative', true);
        }
      }
      if (pair.length > 1) {
        final other = pair[1 - k].practice!;
        final d2 = other.detail.firstMatch(other.example.zh)![0]!;
        add(e.replaceAll(d, d2), 'wrong detail', false);
      }
      add('抱歉，$d我们做不到。', 'refusal', false);
      add('我们没办法$a$d。', 'refusal', false);
      add('请问${_bare(e)}吗？', 'question', false);
      add('我去问问经理，看看能不能$a$d。', 'hedge', false);
      add('您说要$d，我们还要再确认。', 'client echoed', false);
      add(otherTask, 'other task', false);
      add('今天天气很好，我刚吃完午饭。', 'off-topic', false);
      if (a.isNotEmpty) add('好的，我们$a。', 'action only', false);
      add('$d。', 'detail only', false);
      add('本来想$a$d，但是现在不行了。', 'given up', false);
      add('如果领导批准，${_bare(e)}。', 'boss must approve', false);
    }
  }
  return out;
}

/// false accepts and false rejects of [practiceCases] under TalkDialog.practiceAccepted
({int wrong, int falseAccepts, int right, int falseRejects, Map<String, List<int>> perKind, List<String> misses})
    measurePractice() {
  var wrong = 0, fa = 0, right = 0, fr = 0;
  final perKind = <String, List<int>>{};
  final misses = <String>[];
  for (final c in practiceCases()) {
    final ok = TalkDialog(c.scenario, forwardOnly: true).practiceAccepted(c.text);
    final v = perKind.putIfAbsent(c.kind, () => [0, 0]);
    v[0]++;
    if (c.shouldPass) {
      right++;
      if (!ok) {
        fr++;
        v[1]++;
        misses.add('FR ${c.scenario.id} ${c.kind}: ${c.text}');
      }
    } else {
      wrong++;
      if (ok) {
        fa++;
        v[1]++;
        misses.add('FA ${c.scenario.id} ${c.kind}: ${c.text}');
      }
    }
  }
  return (wrong: wrong, falseAccepts: fa, right: right, falseRejects: fr, perKind: perKind, misses: misses);
}
