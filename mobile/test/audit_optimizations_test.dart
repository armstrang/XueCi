// Regression tests for the deep audit optimizations across FSRS-6 BPTT, scheduler/distractors,
// Mandarin TTS normalization/segmentation, ASR scoring/alignment, Bicara BCT NLU & localized coach,
// BctEngine, and Backup decompression bounds + round-trip.
import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/backup.dart';
import 'package:xueci/app/bct_engine.dart';
import 'package:xueci/app/bct_prog.dart';
import 'package:xueci/app/hskk.dart';
import 'package:xueci/app/native.dart';
import 'package:xueci/app/speech.dart';
import 'package:xueci/app/talk/coach.dart';
import 'package:xueci/app/talk/delivery.dart';
import 'package:xueci/app/talk/dialog.dart';
import 'package:xueci/app/talk/dialog_i18n.dart';
import 'package:xueci/app/talk/nlu.dart';
import 'package:xueci/app/talk/practice.dart';
import 'package:xueci/data/bct.dart';
import 'package:xueci/data/pinyin.dart';
import 'package:xueci/data/store.dart';
import 'package:xueci/data/strokes.dart';
import 'package:xueci/data/words.dart';
import 'package:xueci/engine/fsrs.dart' as fsrs;
import 'package:xueci/engine/js.dart';
import 'package:xueci/engine/learn.dart';
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/write_sheet.dart';

import 'screens_test.dart' show bootApp;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FSRS-6 analytic BPTT gradient & invariants', () {
    test('analytic lossAndGrad matches central finite differences across all 21 weights', () {
      // Non-degenerate interior point avoiding clamp kinks so every weight is differentiable.
      final w = [
        0.55, 1.35, 3.4, 14.0, 6.8, 0.58, 1.35, 0.08, 1.45, 0.15, 1.05,
        1.85, 0.12, 0.31, 2.1, 0.30, 2.75, 0.45, 0.55, 0.18, 0.42,
      ];
      // Multiple words covering grades 1..4, same-day reviews, multi-day lapses & successes, and over-time flag.
      final seqs = <List<List<int>>>[
        // Grade 1 initial -> same-day grade 3 -> next-day grade 3 -> later grade 4 -> lapse -> grade 3
        [
          [1000, 1],
          [1060, 3],
          [1000 + 2 * 1440, 3],
          [1000 + 8 * 1440, 4],
          [1000 + 28 * 1440, 1],
          [1000 + 31 * 1440, 3],
        ],
        // Grade 2 initial -> same-day grade 1 -> later grade 2 -> later grade 3 (over-time) -> later grade 3
        [
          [2000, 2],
          [2040, 1],
          [2000 + 3 * 1440, 2],
          [2000 + 9 * 1440, 3, 1],
          [2000 + 22 * 1440, 3],
        ],
        // Grade 3 initial -> later grade 3 -> later grade 1 -> same-day grade 2 -> later grade 3
        [
          [3000, 3],
          [3000 + 4 * 1440, 3],
          [3000 + 18 * 1440, 1],
          [3000 + 18 * 1440 + 45, 2],
          [3000 + 24 * 1440, 3],
        ],
        // Grade 4 initial -> later grade 3 -> later grade 4
        [
          [4000, 4],
          [4000 + 12 * 1440, 3],
          [4000 + 42 * 1440, 4],
        ],
      ];
      final priors = [0.2, 0.5, 0.0, 0.8];
      final dds = [-0.2, 0.3, 0.1, -0.3];
      const tz = -420;

      final res = fsrs.lossAndGrad(w, seqs, tz, priors: priors, dds: dds);
      final base = fsrs.lossOf(w, seqs, tz, priors: priors, dds: dds);
      expect(res.n, base.n);
      expect(res.ll, closeTo(base.ll, 1e-12));

      const eps = 1e-6;
      for (var i = 0; i < fsrs.paramCount; i++) {
        final wp = List<double>.of(w)..[i] += eps;
        final wm = List<double>.of(w)..[i] -= eps;
        final numG = (fsrs.lossOf(wp, seqs, tz, priors: priors, dds: dds).ll -
                fsrs.lossOf(wm, seqs, tz, priors: priors, dds: dds).ll) /
            (2 * eps);
        final anaG = res.grad[i];
        final scale = math.max(1.0, math.max(numG.abs(), anaG.abs()));
        expect(
          (anaG - numG).abs() / scale,
          lessThan(1e-4),
          reason: 'weight w[$i]: analytic=$anaG vs numeric=$numG',
        );
      }
    });

    test('same-day Hard never shrinks stability and caps same-day cramming gain', () {
      final w = fsrs.normalizeW(fsrs.w0);
      final st0 = fsrs.step(w, null, 3, 1000, -420);
      final stHard = fsrs.step(w, st0, 2, 1030, -420);
      expect(stHard[1], greaterThanOrEqualTo(st0[1]));
      final stEasy = fsrs.step(w, st0, 4, 1030, -420);
      expect(stEasy[1], lessThanOrEqualTo(st0[1] + 0.5 + 1e-9));
    });

    test('fuzzFactor is deterministic within ±4% for mature words and 1.0 for new words', () {
      expect(fsrs.fuzzFactor('1:好', 100, 1.5), 1.0);
      final f1 = fsrs.fuzzFactor('1:好', 100, 10.0);
      final f2 = fsrs.fuzzFactor('1:好', 100, 10.0);
      expect(f1, f2);
      expect(f1, inInclusiveRange(0.96, 1.04));
    });
  });

  group('TTS normalization, polyphonic disambiguation & segmentation', () {
    test('disambiguates isolated polyphones, serial codes, and 4-digit years', () {
      expect(ttsNormalize('行', pinyin: 'háng'), '航');
      expect(ttsNormalize('长', pinyin: 'zhǎng'), '掌');
      expect(ttsNormalize('重', pinyin: 'chóng'), '虫');
      expect(ttsNormalize('觉', pinyin: 'jiào'), '叫');
      expect(ttsNormalize('还', pinyin: 'huán'), '环');
      expect(ttsNormalize('订单XC-2048在2018年发出'), '订单X C，二零四八在二零一八年发出');
      // flight/train/room/phone numbers digit by digit, 1 as 幺 (the BCT listening reads them so)
      expect(ttsNormalize('CA4108次航班'), 'C A四幺零八次航班');
      expect(ttsNormalize('欢迎乘坐G105次列车'), '欢迎乘坐G幺零五次列车');
      expect(ttsNormalize('您的房间是805，这是房卡。'), '您的房间是八零五，这是房卡。');
      expect(ttsNormalize('十二楼1205。'), '十二楼幺二零五。');
      expect(ttsNormalize('我的手机号码是13811112222。'), '我的手机号码是幺三八幺幺幺幺二二二二。');
      expect(ttsNormalize('我们 A 组'), '我们A组');
      // quantities stay quantities
      expect(ttsNormalize('换100美元'), '换100美元');
      expect(ttsNormalize('4月25日'), '4月25日');
    });

    test('preserves question intonation and splits quoted dialogues & long passages', () {
      expect(ttsNormalize('你好吗？'), contains('？'));
      final dialog = ttsSegments('“你好吗？”“我很好，谢谢！”');
      expect(dialog, ['你好吗？', '我很好，谢谢！']);
      final longSegs = ttsSegments(
        '今天天气非常好，我们一起去公园散步吧！顺便买一杯热咖啡，然后在湖边坐一会儿，顺便聊聊最近的学习计划和工作安排。',
      );
      expect(longSegs.length, 2);
    });
  });

  group('ASR hanDigits, N-best talk scoring & live prefix alignment', () {
    test('converts multi-digit Arabic numbers, currency 万, and traditional Hanzi in CharSounds', () {
      expect(hanDigits('123'), '一百二十三');
      expect(hanDigits('2005'), '二千零五');
      expect(hanDigits('10000元'), '一万元');
      expect(hanDigits('2026年'), '二零二六年');
      expect(hanDigits('50%'), '百分之五十');
      final cs = CharSounds([
        Word(l: 1, n: 1, u: 1, h: '谢谢', p: 'xièxie', s: const ['xiè', 'xie'], z: ''),
      ]);
      expect(cs.same('谢', '謝', 's'), isTrue);
    });

    test('alignLivePrefix tracks monotonic prefix without flashing unread tail', () {
      final words = [
        Word(l: 1, n: 1, u: 1, h: '今天', p: 'jīntiān', s: const ['jīn', 'tiān'], z: ''),
        Word(l: 1, n: 2, u: 1, h: '天气', p: 'tiānqì', s: const ['tiān', 'qì'], z: ''),
        Word(l: 1, n: 3, u: 1, h: '很好', p: 'hěnhǎo', s: const ['hěn', 'hǎo'], z: ''),
        Word(l: 1, n: 4, u: 1, h: '我们', p: 'wǒmen', s: const ['wǒ', 'men'], z: ''),
        Word(l: 1, n: 5, u: 1, h: '去', p: 'qù', s: const ['qù'], z: ''),
        Word(l: 1, n: 6, u: 1, h: '学校', p: 'xuéxiào', s: const ['xué', 'xiào'], z: ''),
      ];
      final cs = CharSounds(words);
      final target = '今天天气很好，我们去学校。今天我们都很开心。';
      final res = alignLivePrefix(target, '今天天气很好', 'n', cs);
      expect(res.frontier, 5);
      expect(res.ok.sublist(0, 6).every((x) => x), isTrue);
      // Unread suffix "今天" at the end must NOT be marked matched ahead of reader!
      expect(res.ok[13], isFalse);
      expect(res.progress, inInclusiveRange(0.25, 0.45));
    });

    test('scoreTalkBest picks the highest-scoring N-best candidate', () {
      final words = [
        Word(l: 1, n: 1, u: 1, h: '喜欢', p: 'xǐhuan', s: const ['xǐ', 'huan'], z: ''),
        Word(l: 1, n: 2, u: 1, h: '工作', p: 'gōngzuò', s: const ['gōng', 'zuò'], z: ''),
        Word(l: 1, n: 3, u: 1, h: '学习', p: 'xuéxí', s: const ['xué', 'xí'], z: ''),
      ];
      final v = Vocab(words, lang: 'id')..buildKeys();
      final cs = CharSounds(words);
      final item = const SpkItem(
        1,
        'q',
        1,
        '你喜欢什么工作？',
        'nǐ xǐhuan shénme gōngzuò?',
        ['喜欢', '工作', '学习'],
        {'id': 'Pekerjaan apa yang kamu suka?'},
        null,
      );
      final res = scoreTalkBest(
        ['嗯', '我很喜欢现在的工作，因为可以每天学习很多新东西。'],
        item,
        8,
        cs,
        v,
      );
      expect(res.score, greaterThan(40));
    });
  });

  group('Talk NLU fixes & 4-language localized coach', () {
    test('preserves real words like 物流 and parses 打10折 / 两三天 / half-days', () {
      expect(TalkNlu.repair('物流已经发货了'), contains('物流'));
      final nlu = TalkNlu();
      final f1 = nlu.said(['我们重新发货，两三天就能送到。']);
      final k1 = f1.map((f) => f.key).toList();
      expect(k1, contains('resend+'));
      expect(k1, contains('promise_time+'));

      final deliv = deliveryTerms('半天内送到。', nlu.said(['半天内送到。']), today: 1, deadline: 3);
      expect(deliv.arrival, 0);

      expect(TalkNlu.readPct('这次给您打10折作为补偿。'), isNull);
      expect(TalkNlu.readPct('这次给您打九折。'), 10);
      expect(TalkNlu.readWhen('两三天内送到'), '3_days');
    });

    test('coach produces localized non-Indonesian copy for en, th, and vi', () {
      final nlu = TalkNlu();
      final d = TalkDialog(lateDelivery);
      final msg = '真的非常抱歉，因为海关查验，我们周四送到。';
      d.reply(msg, nlu.said([msg]));
      for (final lang in const ['en', 'th', 'vi']) {
        final rep = coach(d, lang: lang);
        expect(rep.parts, isNotEmpty);
        expect(
          rep.parts.any((p) => p.name.contains('Minta maaf') || p.name.contains('Alasan')),
          isFalse,
          reason: 'lang=$lang leaked Indonesian label',
        );
      }
      final idRep = coach(d, lang: 'id');
      expect(idRep.parts.any((p) => p.name.contains('Minta maaf')), isTrue);
    });
  });

  group('BctEngine & LM homophone-safe distractors', () {
    test('BctEngine varies tones across all syllables and caps reviewDeck salvage-first', () {
      final rnd = math.Random(7);
      final sampleWords = [
        const BctW('合同', 'hétong', 'b', {'id': 'kontrak', 'en': 'contract'}),
        const BctW('合作', 'hézuò', 'b', {'id': 'kerja sama', 'en': 'cooperation'}),
        const BctW('财务', 'cáiwù', 'b', {'id': 'keuangan', 'en': 'finance'}),
        const BctW('发票', 'fāpiào', 'b', {'id': 'faktur', 'en': 'invoice'}),
        const BctW('报关', 'bàoguān', 'b', {'id': 'bea cukai', 'en': 'customs'}),
        const BctW('物流', 'wùliú', 'b', {'id': 'logistik', 'en': 'logistics'}),
      ];
      final choices = BctEngine.toneChoices(sampleWords[1], rnd);
      expect(choices.length, 4);
      expect(choices.toSet().length, 4);
      // Verify at least one distractor flips the 2nd syllable (not only syllable 1).
      final orig2 = BctEngine.splitSyllables(sampleWords[1])[1];
      expect(choices.any((c) => c.split(' ').length == 2 && c.split(' ')[1] != orig2), isTrue);

      // Salvage-first cap on reviewDeck + undoToMiss.
      final st = Store(MemoryBackend())..open();
      final v = Vocab([Word(l: 1, n: 1, u: 1, h: '好', p: 'hǎo', s: const ['hǎo'], z: '')], lang: 'id')..buildKeys();
      final lm = LM(st, v, random: LcgRandom(42));
      final prog = BProg(st, lm);
      final many = [
        for (var i = 0; i < 40; i++)
          BctW('词$i', 'cí', 'a', {'id': 'kata $i', 'en': 'word $i'}),
      ];
      for (var i = 0; i < many.length; i++) {
        // Older entries (higher i) have higher elapsed days -> lower recall.
        prog.j[many[i].h] = [5.0, 2.0, 1000 - i * 1000, 1, 1];
      }
      final deck = BctEngine.reviewDeck(many, prog);
      expect(deck.length, BctEngine.maxReviewDeck);
      // Salvage-first: first item in capped deck should have higher recall than the dropped tail.
      expect(prog.recall(deck.first.h), greaterThanOrEqualTo(prog.recall(deck.last.h)));

      final prev = List<num>.of(prog.j['词0']!);
      prog.answer('词0', true, verified: false);
      prog.undoToMiss('词0', prev);
      expect(prog.j['词0']![3], prev[3] + 1);
      expect(prog.j['词0']![4], prev[4]);
    });

    test('LM.question excludes exact homophones for listen/meaning (lm) questions', () {
      final words = [
        Word(l: 1, n: 1, u: 1, h: '一', p: 'yī', s: const ['yī'], z: '')..m['id'] = 'satu',
        Word(l: 1, n: 2, u: 1, h: '衣', p: 'yī', s: const ['yī'], z: '')..m['id'] = 'baju',
        Word(l: 1, n: 3, u: 1, h: '医', p: 'yī', s: const ['yī'], z: '')..m['id'] = 'dokter',
        Word(l: 1, n: 4, u: 1, h: '人', p: 'rén', s: const ['rén'], z: '')..m['id'] = 'orang',
        Word(l: 1, n: 5, u: 1, h: '水', p: 'shuǐ', s: const ['shuǐ'], z: '')..m['id'] = 'air',
        Word(l: 1, n: 6, u: 1, h: '火', p: 'huǒ', s: const ['huǒ'], z: '')..m['id'] = 'api',
        Word(l: 1, n: 7, u: 1, h: '山', p: 'shān', s: const ['shān'], z: '')..m['id'] = 'gunung',
      ];
      final v = Vocab(words, lang: 'id')..buildKeys();
      final st = Store(MemoryBackend())..open();
      final lm = LM(st, v, random: LcgRandom(42));
      for (var k = 0; k < 20; k++) {
        final q = lm.question(words[0], 'lm');
        final others = q.words!.where((w) => w.id != words[0].id).toList();
        expect(others.any((w) => w.p == 'yī'), isFalse);
      }
    });
  });

  group('Backup zip-bomb protection & extended fields round-trip', () {
    test('rejects oversized raw-deflate payload (zip-bomb guard) and round-trips ttsRate/ttsVoice', () async {
      await bootApp({}, lang: 'id');
      app.setTtsRate(1.05, silent: true);
      await app.setTtsVoice('cmn-cn-x-ccc-local', silent: true);
      final code = makeCode(app);

      // Reset preferences and verify applyCode restores them.
      app.setTtsRate(0.7, silent: true);
      await app.setTtsVoice(null, silent: true);
      final r = await readCode(app, code);
      expect(r, isNotNull);
      await applyCode(app, r!);
      expect(app.ttsRate, closeTo(1.05, 1e-6));
      expect(app.ttsVoice, 'cmn-cn-x-ccc-local');

      // Construct a tiny compressed payload that inflates past 16 MB limit.
      final big = List<int>.filled(17 * 1024 * 1024, 0x41);
      final deflated = ZLibCodec(raw: true, level: 9).encode(big);
      final bomb = 'XUECI1:${base64Url.encode(deflated).replaceAll('=', '')}';
      final bad = await readCode(app, bomb);
      expect(bad, isNull);
    });
  });

  group('Wave 2: Hanzi strokes, 田字格 writing sheet & offline neural voices', () {
    test('StrokeBank covers all public + sealed Hanzi and parseStrokeSvg/matchStroke behave accurately', () async {
      await bootApp({}, lang: 'id');
      final bank = await app.loadStrokes();
      expect(bank.length, greaterThanOrEqualTo(1970));

      final xue = bank['学'];
      expect(xue, isNotNull);
      expect(xue!.count, 8);
      for (var i = 0; i < xue.count; i++) {
        final path = xue.buildPath(i, 240);
        final bounds = path.getBounds();
        expect(bounds.width, greaterThan(0));
        expect(bounds.height, greaterThan(0));
      }

      // Forward stroke matches; reversed stroke and far-off stroke are rejected.
      final horiz = bank['一']!;
      expect(horiz.count, 1);
      final med = horiz.medians.first;
      expect(matchStroke(med, med), isTrue);
      expect(matchStroke(med.reversed.toList(), med), isFalse);
      expect(
        matchStroke([for (final p in med) Offset(p.dx, (p.dy + 0.4).clamp(0.0, 1.0))], med),
        isFalse,
      );

      // Dot stroke tolerance (e.g. first stroke of 学).
      final dotMed = xue.medians.first;
      expect(matchStroke(dotMed, dotMed), isTrue);

      // Unlocking the band loads the remaining sealed characters seamlessly.
      await app.openBand();
      expect(bank.length, greaterThanOrEqualTo(3100));
    });

    testWidgets('openWriteSheet renders 田字格, character tabs, controls, and guided stroke progress', (tester) async {
      await tester.runAsync(() async {
        await bootApp({'xc_onb': '1'}, lang: 'id');
        await app.loadStrokes();
      });

      await tester.pumpWidget(const XueCiApp());
      await tester.pump(const Duration(milliseconds: 500));

      final ctx = navKey.currentContext!;
      final fut = openWriteSheet(ctx, hanzi: '一二', pinyin: 'yī èr', meaning: 'satu dua');
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.textContaining('Latihan tulis'), findsOneWidget);
      expect(find.text('Putar'), findsOneWidget);
      expect(find.text('Bayangan'), findsOneWidget);
      expect(find.text('Ulang'), findsOneWidget);
      expect(find.text('Goresan 1 dari 1'), findsOneWidget);

      // Toggle Bayangan & Putar safely.
      await tester.tap(find.text('Bayangan'));
      await tester.pump();
      await tester.tap(find.text('Putar'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.text('Ulang'));
      await tester.pump();

      // Switch to second character tab ('二', 2 strokes).
      await tester.tap(find.text('二'));
      await tester.pump();
      expect(find.text('Goresan 1 dari 2'), findsOneWidget);

      // Close cleanly and drain startTasks 6s timer.
      Navigator.of(ctx).pop();
      await tester.pump(const Duration(milliseconds: 400));
      await fut;
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 8));
    });

    test('System TTS voice labels format cleanly in ID/EN and migrate legacy neural prefs to system default', () async {
      await bootApp({'xc_ui': '{"tv":"neural:f1"}'}, lang: 'id');
      expect(app.ttsVoice, isNull);
      expect(app.ttsVoiceLabel(null), app.t.ttsVoiceDef);
      expect(app.ttsVoiceLabel('neural:m1'), app.t.ttsVoiceDef);
      expect(app.ttsVoiceLabel('system'), app.t.ttsVoiceDef);
      expect(app.ttsVoiceLabel('cmn-cn-x-ccc-local'), 'ccc');

      await app.setTtsVoice('cmn-cn-x-ccc-local', silent: true);
      expect(app.ttsVoice, 'cmn-cn-x-ccc-local');
      await app.setTtsVoice('neural:m2', silent: true);
      expect(app.ttsVoice, isNull);
      await app.setLang('en', silent: true);
      expect(app.ttsVoiceLabel(null), app.t.ttsVoiceDef);
    });
  });

  group('Wave 3: Instant lazy boot, zlib assets, pre-indexed BCT search, SFX & combo flow', () {
    test('App.boot(lazyExtras: true) loads core immediately and hydrates compressed grammar.bin & bct.bin', () async {
      Native.off = true;
      final a = await App.boot(
        backend: MemoryBackend({'xc_onb': '1'}),
        sysLang: 'id',
        lazyExtras: true,
      );
      expect(a.vocab.data.length, greaterThan(2000));
      final gram = await a.ensureGram();
      final bct = await a.ensureBct();
      expect(gram, isNotNull);
      expect(gram!.levelsOf('h3'), isNotEmpty);
      expect(bct, isNotNull);
      expect(bct!.wordsOf('a'), isNotEmpty);
      expect(bct.wordsOf('b'), isNotEmpty);
    });

    test('BctBank.topicsOf and filterWords pre-indexed search match hanzi, pinyin, and meaning', () async {
      await bootApp({}, lang: 'id');
      final bct = await app.ensureBct();
      expect(bct, isNotNull);
      final topics = bct!.topicsOf('b');
      expect(topics, isNotEmpty);
      final allB = bct.wordsOf('b');
      final sample = allB.first;

      final byHanzi = bct.filterWords('b', '', sample.h, 'id');
      expect(byHanzi.any((w) => w.h == sample.h), isTrue);

      final byPinyin = bct.filterWords('b', '', sample.p.toUpperCase(), 'id');
      expect(byPinyin.any((w) => w.h == sample.h), isTrue);

      final firstTopic = topics.first;
      final byTopic = bct.filterWords('b', firstTopic, '', 'id');
      expect(byTopic, isNotEmpty);
      expect(byTopic.every((w) => w.s == firstTopic), isTrue);
    });

    test('app.sfx persists via saveUI and Wave 3 i18n keys exist across all 4 languages', () async {
      Native.off = true;
      final be = MemoryBackend({});
      var a = await App.boot(backend: be, sysLang: 'id');
      expect(a.sfx, isTrue);
      for (final l in langs) {
        final t = a.texts[l]!;
        expect(t.sfxT, isNotEmpty);
        expect(t.sfxD, isNotEmpty);
        expect(t.comboN(3), contains('3'));
      }
      a.setSfx(false);
      expect(a.sfx, isFalse);
      a.store.flush();

      a = await App.boot(backend: be, sysLang: 'id');
      expect(a.sfx, isFalse);
    });

    test('Runner tracks combo and bestCombo across right answers, misses, and cardOops', () async {
      await bootApp({}, lang: 'id');
      final r = app.runner.make('quiz');
      expect(r.combo, 0);
      expect(r.bestCombo, 0);

      for (var k = 0; k < 3; k++) {
        final it = r.cur!;
        app.runner.qPrepare(it);
        app.runner.qAnswer(it, it.ans);
        r.i++;
      }
      expect(r.combo, 3);
      expect(r.bestCombo, 3);

      // A miss resets current combo while preserving bestCombo.
      final miss = r.cur!;
      app.runner.qPrepare(miss);
      final wrongIdx = miss.ans == 0 ? 1 : 0;
      app.runner.qAnswer(miss, wrongIdx);
      expect(r.combo, 0);
      expect(r.bestCombo, 3);
    });
  });

  group('Post-alpha-51: 4-lang Bicara BCT i18n & non-draggable Hanzi write sheet', () {
    test('all 20 practicePool scenarios and hints localize cleanly without Indonesian leakage', () {
      const forbiddenIdWords = [
        'pengembalian',
        'faktur',
        'minta maaf',
        'tukar barang',
        'stok tersedia',
        'harga grosir',
        'ambil barang',
        'kirim sampel',
        'menerima pembayaran',
        'bertemu',
        'Tolong konfirmasi',
      ];
      for (final level in PracticeLevel.values) {
        final idPool = practicePool(level, math.Random(1), lang: 'id');
        for (final lang in const ['en', 'th', 'vi']) {
          final pool = practicePool(level, math.Random(1), lang: lang);
          expect(pool.length, idPool.length);
          for (var i = 0; i < pool.length; i++) {
            final (sc, hint) = pool[i];
            final (idSc, idHint) = idPool[i];
            if (sc.practice != null) {
              expect(
                sc.title,
                isNot(equals(idSc.title)),
                reason: 'level=$level id=${sc.id} lang=$lang title leaked Indonesian',
              );
            }
            if (level == PracticeLevel.a) {
              expect(hint, isNotEmpty);
              expect(
                hint,
                isNot(equals(idHint)),
                reason: 'level=$level id=${sc.id} lang=$lang hint leaked Indonesian',
              );
              for (final bad in forbiddenIdWords) {
                expect(
                  hint.toLowerCase(),
                  isNot(contains(bad.toLowerCase())),
                  reason: 'lang=$lang hint contained "$bad": $hint',
                );
              }
              if (sc.practice != null) {
                expect(sc.practice!.prompt.id, isNotEmpty);
                expect(
                  sc.practice!.prompt.id,
                  isNot(equals(idSc.practice!.prompt.id)),
                  reason: 'id=${sc.id} lang=$lang prompt leaked Indonesian',
                );
              }
            }
          }
        }
      }
    });

    test('every dialog line across all 3 main BCT scenarios has non-Indonesian translations for en, th, vi', () {
      for (final sc in [lateDelivery, wrongBatch, invoiceMismatch]) {
        for (final entry in sc.lines.entries) {
          for (final line in entry.value) {
            for (final lang in const ['en', 'th', 'vi']) {
              final tr = dialogLineForLang(line.zh, line.id, lang);
              expect(tr, isNotEmpty, reason: '${sc.id}/${entry.key} lang=$lang empty');
              expect(
                tr,
                isNot(equals(line.id)),
                reason: '${sc.id}/${entry.key} lang=$lang fell back to Indonesian: ${line.zh}',
              );
            }
          }
        }
        for (final lang in const ['en', 'th', 'vi']) {
          final d = TalkDialog(sc, seed: 1, forwardOnly: true, lang: lang);
          final opened = d.open();
          expect(opened.id, isNotEmpty);
          expect(opened.id, isNot(contains('Pak Wang')));
          expect(opened.id, isNot(contains('Bu Chen')));
          expect(opened.id, isNot(contains('Pak Lin')));
          expect(opened.id, isNot(contains('faktur')));
        }
      }
    });

    testWidgets('openWriteSheet stays open when user draws a downward stroke', (t) async {
      await t.runAsync(() async {
        await bootApp({'xc_onb': '1'}, lang: 'en');
        await app.loadStrokes();
      });

      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(milliseconds: 500));

      final ctx = navKey.currentContext!;
      final fut = openWriteSheet(ctx, hanzi: '一', pinyin: 'yī', meaning: 'one');
      await t.pump(const Duration(milliseconds: 500));

      // Sheet is open: drag downward steeply across the canvas area.
      final box = find.byType(CustomPaint).last;
      expect(box, findsOneWidget);
      await t.drag(box, const Offset(0, 260));
      await t.pump(const Duration(milliseconds: 400));

      // Sheet must STILL be open after a downward stroke!
      expect(find.text('yī'), findsOneWidget);

      // Cleanly close and drain background timers.
      Navigator.of(ctx).pop();
      await t.pump(const Duration(milliseconds: 400));
      await fut;
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  });
}
