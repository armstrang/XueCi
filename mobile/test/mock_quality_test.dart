// The HSK simulation follows the real paper (汉考国际, 新版HSK 1–6 考试结构与样题, 2025-12) and every question has one
// right answer (Josh, Dec 2026: "你__在哪儿" with 现在/明天/晚上, "__好吗" with 你/他/它, 画/花/划/滑 to tell apart by ear).
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/engine/learn.dart';

import 'screens_test.dart' show bootApp, sample;

void main() {
  testWidgets('papers: minutes, options, no sound drills, no gap two words fit', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'id'));
    final lm = app.lm;
    lm.ttsReady = () => true;
    // the official minutes (listening, reading, writing); writing on HSK 5–6 waits for the essays
    expect(LM.mockPaper[1]!.min, [12, 20, 0]);
    expect(LM.mockPaper[2]!.min, [17, 25, 10]);
    expect(LM.mockPaper[3]!.min, [23, 30, 20]);
    expect(LM.mockPaper[4]!.min.sublist(0, 2), [20, 30]);
    expect(LM.mockPaper[5]!.min.sublist(0, 2), [25, 35]);
    expect(LM.mockPaper[6]!.min.sublist(0, 2), [30, 40]);
    var cloze = 0, loose = 0;
    for (var l = 1; l <= 6; l++) {
      for (var k = 0; k < 12; k++) {
        final m = lm.mockExam(l);
        for (final it in m.items) {
          expect(it.q, isNot('ls'), reason: 'HSK $l: no "which word was in the sentence"');
          final q = lm.mockQ(it.d, it.q!);
          if (it.q == 'wh') {
            expect(q.typed, isTrue, reason: 'HSK $l: 根据拼音写汉字 is typed');
            continue;
          }
          final w = q.words;
          if (w == null || it.q == 'lj' || it.q == 'wo') continue;
          expect(w.length, lessThanOrEqualTo(l <= 3 ? 3 : 4), reason: 'HSK $l ${it.q}: options');
          expect(w.length, greaterThanOrEqualTo(2));
          if (it.q == 'l') {
            final pk = w.map((x) => x.pk).toSet();
            expect(pk.length, w.length, reason: 'HSK $l: two options sound alike: ${w.map((x) => x.h)}');
          }
          if (it.q == 'c') {
            cloze++;
            for (final x in w) {
              if (x.id == it.d.id) continue;
              expect(lm.clozeFits(it.d, x, strict: false), isFalse,
                  reason: 'HSK $l: ${it.d.z} — ${x.h} fills the same slot as ${it.d.h}');
              if (lm.clozeFits(it.d, x)) loose++;
            }
          }
        }
      }
    }
    // the second pass (only the open slot refused) stays rare
    expect(cloze, greaterThan(100));
    expect(loose / cloze, lessThan(0.15), reason: '$loose of $cloze gaps needed a looser option');
  });

  testWidgets('the cases Josh found', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'id'));
    final lm = app.lm;
    Iterable<dynamic> words(String h) => lm.data.where((w) => w.h == h);
    for (final (gap, other) in [('现在', '明天'), ('现在', '晚上'), ('你', '他'), ('你', '它')]) {
      for (final d in words(gap)) {
        for (final x in words(other)) {
          expect(lm.clozeFits(d, x), isTrue, reason: '${d.z}: $other must not be an option for $gap');
        }
      }
    }
  });
}
