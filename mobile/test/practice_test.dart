// Phase 3 practices inside Sharp Ear (Bab Hidup, plan 5.8): Tone Pairs (the 20 pairs, their words, the tally, the
// grades, the backup) and Dictation (the lines, typed pinyin marked per syllable, the pieces, the grades).
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/backup.dart';
import 'package:xueci/app/dikte.dart';
import 'package:xueci/app/native.dart';
import 'package:xueci/app/practice_grade.dart';
import 'package:xueci/app/tone_pairs.dart';
import 'package:xueci/data/store.dart';
import 'package:xueci/data/words.dart' show Word;
import 'package:xueci/engine/fsrs.dart' as fsrs;
import 'package:xueci/engine/js.dart';
import 'package:xueci/engine/learn.dart' show Ans;

final base = jsRound((DateTime.utc(2026, 12, 7, 2).millisecondsSinceEpoch - fsrs.epochMs) / 6e4);
var now = base;

Future<App> boot([Map<String, String>? saved]) async {
  Native.off = true;
  now = base;
  return App.boot(backend: MemoryBackend(Map.of(saved ?? {})), random: LcgRandom(3), clock: () => now, tzOffset: -420, sysLang: 'id');
}

/// a hand-made dictation line: hanzi, one syllable per hanzi, each hanzi its own word
DikteLine line(String zh, String syl) {
  final s = syl.split(' ');
  return DikteLine('t', 0, 1, zh, s, [for (var i = 0; i < s.length; i++) (1, '')], true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Tone Pairs', () {
    test('20 pairs, every one with HSK 1–4 words, each word in the right pair', () async {
      app = await boot();
      expect(tonePairKeys.length, 20);
      expect(tonePairKeys.toSet().length, 20);
      final g = tonePairGroups(app.vocab.data, 4);
      for (final k in tonePairKeys) {
        expect(g[k], isNotEmpty, reason: k);
      }
      Word w(String h) => app.vocab.data.firstWhere((x) => x.h == h && x.l <= 4);
      expect(tonePairOf(w('老师')), '31');
      expect(tonePairOf(w('妈妈')), '15');
      expect(tonePairOf(w('朋友')), '25');
      expect(tonePairOf(w('你好')), '33'); // written 3+3, said 2+3
      expect(tonePairOf(w('电视')), '44');
      expect(tonePairOf(w('一起')), isNull); // 一 changes its tone
      expect(tonePairOf(w('不错')), isNull);
      expect(tonePairOf(w('爱')), isNull); // one syllable
      // only the learner's level, never past HSK 4
      final g1 = tonePairGroups(app.vocab.data, 1);
      expect(g1.values.expand((x) => x).every((x) => x.l == 1), isTrue);
      final g6 = tonePairGroups(app.vocab.data, 6);
      expect(g6.values.expand((x) => x).every((x) => x.l <= 4), isTrue);
    });

    test('a round: ten words, never twice, four different pairs offered with the right one', () async {
      app = await boot();
      final tp = TonePairs(app);
      final r = tp.round(2, seed: 7);
      expect(r.length, tpRoundN);
      expect(r.map((q) => q.word.id).toSet().length, r.length);
      for (final q in r) {
        expect(q.opts.length, 4);
        expect(q.opts.toSet().length, 4);
        expect(q.opts, contains(q.key));
        expect(tonePairOf(q.word), q.key);
        expect(q.word.l, lessThanOrEqualTo(2));
      }
    });

    test('answers fill the tally, weak pairs come first, the tally halves past its cap', () async {
      app = await boot();
      final tp = TonePairs(app);
      final w = app.vocab.data.firstWhere((x) => x.h == '电视');
      for (var i = 0; i < 3; i++) {
        tp.answer(TpQ(w, '44', ['44', '41', '14', '23']), '41', 3000);
      }
      expect(tp.tally['44'], [0, 3]);
      expect(tp.isWeak('44'), isTrue);
      expect(tp.weak(), ['44']);
      expect(tp.round(4, seed: 1).first.key, '44');
      // a right answer, then many: the count never passes the cap
      for (var i = 0; i < 40; i++) {
        tp.answer(TpQ(w, '44', ['44', '41', '14', '23']), '44', 3000);
      }
      expect(tp.tally['44']![1], lessThanOrEqualTo(tallyCap));
      expect(tp.isWeak('44'), isFalse);
      // a question answers once
      final q = TpQ(w, '44', ['44', '41', '14', '23']);
      tp.answer(q, '41', 1000);
      final before = tp.tally['44']!;
      tp.answer(q, '44', 1000);
      expect(tp.tally['44'], before);
    });

    test('grades: a met word on skill s (listening, then the first spoken try), never a word not met yet', () async {
      app = await boot();
      final tp = TonePairs(app);
      final w = app.vocab.data.firstWhere((x) => x.h == '老师');
      final fresh = app.vocab.data.firstWhere((x) => x.h == '电视');
      tp.answer(TpQ(fresh, '44', ['44', '41', '14', '23']), '44', 3000);
      expect(app.lm.mem.containsKey(fresh.id), isFalse);
      app.lm.answer(w, Ans('m', true, ms: 3000));
      expect(app.lm.mem[w.id]!.sk('s'), isNull);
      final q = TpQ(w, '31', ['31', '32', '11', '24']);
      tp.answer(q, '31', 3000);
      final s1 = app.lm.mem[w.id]!.sk('s')!;
      expect(s1[3], 3); // Good
      now += 60 * 24 * 3;
      tp.spoken(q, 70);
      final s2 = app.lm.mem[w.id]!.sk('s')!;
      expect(s2[3], 2); // Hard
      tp.spoken(q, 20); // later tries only show
      expect(app.lm.mem[w.id]!.sk('s')![2], s2[2]);
      expect(speakGrade(90), Grade.good);
      expect(speakGrade(84), Grade.hard);
      expect(speakGrade(59), Grade.again);
    });

    test('the tally travels in backups: replace, merge, and an older backup keeps this phone\'s', () async {
      app = await boot();
      app.note['tp'] = {'44': [1, 5], '31': [3, 3]};
      final code = makeCode(app);
      // replace
      final other = await boot();
      app = other;
      expect(await applyCode(other, (await readCode(other, code))!), isTrue);
      expect(cleanTonePairs(other.note['tp']), {'44': [1, 5], '31': [3, 3]});
      // merge: per pair the side with more answers
      other.note['tp'] = {'44': [4, 8], '12': [1, 2]};
      final b = (await readCode(other, code))!;
      expect(await applyRestore(other, b, mode: RestoreMode.merge, saveUndo: false), isTrue);
      expect(cleanTonePairs(other.note['tp']), {'44': [4, 8], '12': [1, 2], '31': [3, 3]});
      // bad values are dropped
      expect(cleanTonePairs({'44': [9, 3], '66': [1, 1], '11': ['x', 2], '12': [0, 0]}), {'44': [3, 3]});
      expect(mergeTonePairs(null, {'21': [1, 1]}), {'21': [1, 1]});
    });
  });

  group('Dictation', () {
    test('typed pinyin is marked per syllable: numbers or marks, spaces optional, ü as v', () {
      final l = line('你好吗？', 'nǐ hǎo ma');
      const r = SylMark.right, tn = SylMark.tone, x = SylMark.wrong;
      expect(markPinyin(l, 'ni3 hao3 ma'), [r, r, r]);
      expect(markPinyin(l, 'nǐhǎoma'), [r, r, r]);
      expect(markPinyin(l, 'NI3HAO3MA5?'), [r, r, r]);
      expect(markPinyin(l, 'ni3 hao3 ma4'), [r, r, r]); // a neutral syllable takes any tone
      expect(markPinyin(l, 'ni hao3 ma'), [tn, r, r]); // no tone given
      expect(markPinyin(l, 'ni3 hao4 ma'), [r, tn, r]);
      expect(markPinyin(l, 'ni3 hao3'), [r, r, x]);
      expect(markPinyin(l, 'ni3 hou3 ma'), [r, x, r]);
      expect(markPinyin(l, 'ni3 haoo3 ma'), [r, x, r]); // a letter too many spoils its syllable
      expect(markPinyin(l, ''), [x, x, x]);
      expect(markPinyin(l, '你好'), [x, x, x]);
      final nv = line('女儿', 'nǚ ér');
      expect(markPinyin(nv, 'nv3 er2'), [r, r]);
      expect(markPinyin(nv, 'nǚ ér'), [r, r]);
      expect(markPinyin(nv, 'nu3 er2'), [x, r]);
      // 一 and 不: the tone written or the tone it changes to
      final yi = line('一起不去', 'yì qǐ bú qù');
      expect(markPinyin(yi, 'yi1 qi3 bu4 qu4'), [r, r, r, r]);
      expect(markPinyin(yi, 'yi4 qi3 bu2 qu4'), [r, r, r, r]);
      expect(markPinyin(yi, 'yi3 qi3 bu3 qu4'), [tn, r, tn, r]);
      // erhua's r stands alone
      final er = line('哪儿', 'nǎ r');
      expect(markPinyin(er, 'nar3'), [r, r]);
    });

    test('words are right when all their syllables are; pieces in place mark their words', () {
      final l = DikteLine('t', 0, 1, '我们是朋友。', ['wǒ', 'men', 'shì', 'péng', 'you'], const [(2, '1:我们'), (1, '1:是'), (2, '1:朋友')], true);
      expect(wordsRight(l, markPinyin(l, 'wo3men shi4 peng2you')), [true, true, true]);
      expect(wordsRight(l, markPinyin(l, 'wo3men shi4 peng4you')), [true, true, false]);
      final right = ['我们', '是', '朋友'];
      final placed = marksOrder(right, ['我们', '朋友', '是']);
      expect(placed, [true, false, false]);
      expect(wordsInOrder(l, right, placed), [true, false, false]);
      expect(wordsInOrder(l, right, marksOrder(right, right)), [true, true, true]);
    });

    test('the lines: one syllable per hanzi, every level; a round keeps to the level; pieces join to the line', () async {
      app = await boot();
      final lines = await Dikte.load(app.bundle);
      expect(lines.length, greaterThan(400));
      for (final lv in [1, 2, 3, 4, 5, 6]) {
        expect(lines.where((x) => x.level == lv).length, greaterThan(40), reason: 'HSK $lv');
      }
      for (final x in lines) {
        expect(x.syl.length, x.hanzi.length, reason: x.zh);
        expect(x.zh.contains('{'), isFalse);
      }
      final dk = Dikte(app);
      final r1 = dk.round(1, DkMode.pinyin, seed: 3);
      expect(r1.length, dkRoundN);
      expect(r1.every((x) => x.level == 1), isTrue);
      final r3 = dk.round(3, DkMode.order, seed: 3);
      expect(r3.length, dkRoundN);
      expect(r3.where((x) => x.level == 3).length, greaterThanOrEqualTo(3));
      for (final x in r3) {
        final p = x.pieces(app.lm)!;
        expect(p.join(), x.body, reason: x.zh);
        expect(p.length, greaterThanOrEqualTo(3));
      }
      // every line's own pinyin, typed back, is all right
      for (final x in lines) {
        expect(markPinyin(x, x.syl.join(' ')).every((m) => m == SylMark.right), isTrue, reason: x.zh);
      }
    });

    test('a checked line grades the words met on skill s (pinyin) or f (order), only up to the level', () async {
      app = await boot();
      final lines = await Dikte.load(app.bundle);
      final x = lines.firstWhere((l) => l.level == 1 && l.words.any((w) => w.$2 == '1:我'));
      final wo = app.vocab.idx['1:我']!;
      app.lm.answer(wo, Ans('m', true, ms: 3000));
      final dk = Dikte(app);
      final marks = dk.answerPinyin(x, x.syl.join(' '), 1);
      expect(marks.every((m) => m == SylMark.right), isTrue);
      expect(app.lm.mem[wo.id]!.sk('s')![3], 3);
      // the words not met stay unmet
      for (final (_, id) in x.words) {
        if (id.isNotEmpty && id != wo.id) expect(app.lm.mem.containsKey(id), isFalse, reason: id);
      }
      final y = lines.firstWhere((l) => l.level == 1 && l.words.any((w) => w.$2 == '1:我') && l.pieces(app.lm) != null);
      final right = y.pieces(app.lm)!;
      now += 60 * 24 * 2;
      dk.answerOrder(y, right, [...right.skip(1), right.first], 1); // every piece one place off
      expect(app.lm.mem[wo.id]!.sk('f')![3], 1); // Again: the pieces were out of place
    });
  });
}
