// Unit and widget verification for official FSRS-6 (21 params + decay propagation),
// LaoshiEngine offline cognitive/psychological planner, BCT 98-topic analytics,
// 4-language LaoshiCopy (zero AI / zero secret leakage), and LaoshiScreen click-click UI.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/bct_prog.dart';
import 'package:xueci/app/grammar.dart';
import 'package:xueci/app/laoshi.dart';
import 'package:xueci/app/laoshi_counsel.dart';
import 'package:xueci/app/laoshi_i18n.dart';
import 'package:xueci/data/store.dart';
import 'package:xueci/data/words.dart';
import 'package:xueci/engine/fsrs.dart' as fsrs;
import 'package:xueci/engine/learn.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/qi.dart' show qiOn;
import 'package:xueci/ui/shell.dart';

import 'screens_test.dart' show bootApp, loadFonts, sample;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FSRS-6 21-param & decay propagation', () {
    test('uses official FSRS-6 defaults and preserves 19-param legacy migration', () {
      expect(fsrs.paramCount, 21);
      expect(fsrs.w0.length, 21);
      expect(fsrs.w0[19], closeTo(0.0658, 1e-9));
      expect(fsrs.w0[20], closeTo(0.1542, 1e-9));

      // 19-element vector from saved FSRS-5 profile keeps legacy [0.0, 0.5] tail.
      final legacy = fsrs.normalizeW(List<double>.filled(19, 1.0));
      expect(legacy.length, 21);
      expect(legacy[19], 0.0);
      expect(legacy[20], 0.5);

      // 21-element vector normalizes decay exponent within bounds.
      final v6 = fsrs.normalizeW([...List<double>.filled(20, 0.5), 0.1542]);
      expect(v6[20], closeTo(0.1542, 1e-9));
      expect(fsrs.rt(10, 10, fsrs.decayOf(v6)), closeTo(0.9, 1e-9));
      expect(fsrs.rt(50, 10, fsrs.decayOf(v6)), greaterThan(fsrs.rt(50, 10, 0.5)));
    });

    test('propagates LM.decay to BProg and GProg recall/interval calculations', () {
      final words = [
        Word(l: 1, n: 1, u: 1, h: '好', p: 'hǎo', s: const ['hǎo'], z: ''),
      ];
      final v = Vocab(words, lang: 'id')..buildKeys();
      final customW = [...fsrs.w0]..[20] = 0.2;
      final st = Store(MemoryBackend({'xc_w': jsonEncode({'w': customW})}))..open();
      final lm = LM(st, v, clock: () => 20000);
      expect(lm.decay, closeTo(0.2, 1e-9));

      final bp = BProg(st, lm);
      bp.j['合同'] = [5.0, 10.0, 20000 - 10 * 1440, 2, 2];
      expect(bp.recall('合同'), closeTo(fsrs.rt(10, 10, 0.2), 1e-6));
      expect(bp.reviewAt('合同'), isNotNull);

      final gp = GProg(st, lm);
      gp.j['1-001'] = [5.0, 10.0, 20000 - 10 * 1440, 2, 2];
      expect(gp.recall('1-001'), closeTo(fsrs.rt(10, 10, 0.2), 1e-6));
    });

    test('analytic BPTT matches finite differences at official FSRS-6 defaults', () {
      final seqs = <List<List<int>>>[
        [
          [1000, 3],
          [1045, 3],
          [1000 + 3 * 1440, 4],
          [1000 + 21 * 1440, 1],
          [1000 + 24 * 1440, 3],
        ],
        [
          [2000, 2],
          [2000 + 2 * 1440, 3],
          [2000 + 10 * 1440, 3],
        ],
      ];
      final res = fsrs.lossAndGrad(fsrs.w0, seqs, -420);
      const eps = 1e-6;
      // Check key indices including FSRS-6 w[19] & w[20]
      for (final i in [2, 8, 10, 17, 18, 19, 20]) {
        final wp = List<double>.of(fsrs.w0)..[i] += eps;
        final wm = List<double>.of(fsrs.w0)..[i] -= eps;
        final numG = (fsrs.lossOf(wp, seqs, -420).ll - fsrs.lossOf(wm, seqs, -420).ll) / (2 * eps);
        final anaG = res.grad[i];
        final scale = math.max(1.0, math.max(numG.abs(), anaG.abs()));
        expect((anaG - numG).abs() / scale, lessThan(1e-4), reason: 'w[$i] num=$numG ana=$anaG');
      }
    });
  });

  group('LaoshiCopy & secret/brand hygiene', () {
    test('all 4 languages never mention AI or banned secret words', () {
      const banned = [
        '真仙', '玄仙', '大罗', '仙门', 'HSK 7', 'HSK 8', 'HSK 9', '7–9', '7-9',
        'xiānmén', 'zhēnxiān', 'xuánxiān', 'dàluó',
      ];
      for (final lang in const ['id', 'en', 'th', 'vi']) {
        final c = LaoshiCopy(lang);
        final samples = [
          c.brand,
          c.homeHint,
          c.orbSemantics,
          c.verdictNewbieHsk(),
          c.verdictNewbieBct(),
          c.verdictTired(),
          c.verdictComeback(4, 30),
          c.verdictFrustrated(50),
          c.verdictCliff(32, 10),
          c.verdictExam(7, 3),
          c.verdictBreakthrough(2),
          c.verdictSteadyHsk(6, c.axisRecall, 74),
          c.verdictBctSteady(c.bctAxisMeeting, 82, c.bctAxisContract, 35),
          for (final id in ['cards', 'grammar', 'sim', 'stats', 'write', 'ear', 'dailytalk', 'bct_talk', 'shadow', 'backup'])
            '${c.scrollTitle(id)} ${c.scrollWhy(id)}',
          c.closureRemark(pct: 90, ok: 9, total: 10),
          c.closureRemark(pct: 50, ok: 5, total: 10, bct: true),
        ];
        for (final text in samples) {
          expect(text.trim(), isNotEmpty);
          expect(RegExp(r'\bAI\b', caseSensitive: false).hasMatch(text), isFalse, reason: 'lang=$lang leaked AI: $text');
          for (final secret in banned) {
            expect(text.contains(secret), isFalse, reason: 'lang=$lang leaked $secret');
          }
        }
      }
    });
  });

  group('LaoshiEngine logic & UI widget flow', () {
    setUpAll(() async {
      noBlur = true;
      qiOn = false;
      await loadFonts();
    });

    testWidgets('psychology check-in, compact storage, snooze, BCT steps, and click-click tabs', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1'}, lang: 'id'));
      t.view.physicalSize = const Size(412, 892) * 2;
      t.view.devicePixelRatio = 2;
      app.deviceCores = 8;

      // Energy persistence & tired de-escalation
      LaoshiEngine.setEnergy(app, LaoshiEnergy.tired);
      final tiredSnap = LaoshiEngine.compute(app);
      expect(tiredSnap.mood, LaoshiMood.gentle);
      expect(tiredSnap.hideMilestone, isTrue);
      expect(tiredSnap.budgetOptions, const [3, 5, 10]);

      // BCT tired fallback guarantees steps are never empty
      final bctTired = LaoshiEngine.compute(app, bctMode: true, energyOverride: LaoshiEnergy.tired);
      expect(bctTired.steps, isNotEmpty);

      // Compact storage < 1 KB & scroll snooze
      LaoshiEngine.markScrollSeen(app, 'ear');
      LaoshiEngine.snoozeScroll(app, 'grammar');
      expect(utf8.encode(jsonEncode(app.note['lh'])).length, lessThan(1024));
      final snapAfter = LaoshiEngine.compute(app);
      expect(snapAfter.scrolls.firstWhere((s) => s.id == 'ear').discovered, isTrue);
      expect(snapAfter.scrolls.firstWhere((s) => s.id == 'grammar').snoozed, isTrue);

      // Navigate to LaoshiScreen and exercise all 4 seals & Mirror sub-toggles
      app.note['nav14'] = 1;
      app.note['back'] = app.lm.today();
      app.go('laoshi');
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(milliseconds: 500));
      app.toastV.value = null;
      await t.pump(const Duration(milliseconds: 300));

      final copy = LaoshiCopy('id');
      expect(find.text(copy.brand), findsWidgets);

      await t.tap(find.text(copy.sealMirror));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(copy.subWeather), findsOneWidget);

      await t.tap(find.text(copy.subWeather));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(copy.openSoulStats), findsOneWidget);

      await t.tap(find.text(copy.sealMemory));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(copy.writeGridBtn), findsOneWidget);

      await t.tap(find.text(copy.sealScrolls));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(copy.chapters[1]), findsOneWidget);

      // Two-way bridge to Soul Sea focuses an element
      await t.tap(find.text(copy.sealMirror));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text(copy.openSoulStats));
      await t.pump(const Duration(milliseconds: 400));
      expect(app.screen, 'soul');

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });

    testWidgets('LaoshiCounsel 3-tap flow, 4-lang hygiene, 3-day pact persistence & Racikan steering', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1'}, lang: 'id'));
      t.view.physicalSize = const Size(412, 892) * 2;
      t.view.devicePixelRatio = 2;
      app.deviceCores = 8;

      const banned = [
        '真仙', '玄仙', '大罗', '仙门', 'HSK 7', 'HSK 8', 'HSK 9', '7–9', '7-9',
        'xiānmén', 'zhēnxiān', 'xuánxiān', 'dàluó', 'Sweller', 'Perfetti', 'Krashen', 'Bjork', 'Dweck',
      ];
      for (final lang in const ['id', 'en', 'th', 'vi']) {
        app.lang = lang;
        final snap = LaoshiEngine.compute(app);
        final cc = CounselCopy(lang);
        final topics = LaoshiCounsel.topics(app, snap, bct: false);
        expect(topics.length, 10);
        for (final topic in topics) {
          final cl = LaoshiCounsel.clarify(app, snap, topic.id);
          expect(cl.options.length, 3);
          for (final opt in cl.options) {
            final rx = LaoshiCounsel.prescribe(app, snap, topic.id, opt.id);
            for (final txt in [
              cc.heroBtnTitle,
              topic.title,
              topic.subtitle,
              cl.dataMirror,
              cl.question,
              opt.label,
              rx.empathy,
              rx.diagnosis,
              rx.langCultureTip,
              rx.pactTitle,
              rx.pactEffect,
              rx.actionLabel,
            ]) {
              expect(txt.trim(), isNotEmpty);
              expect(txt.contains('*'), isFalse, reason: 'lang=$lang markdown leaked: $txt');
              expect(RegExp(r'\bAI\b').hasMatch(txt), isFalse, reason: 'lang=$lang AI leaked: $txt');
              for (final b in banned) {
                expect(txt.contains(b), isFalse, reason: 'lang=$lang leaked $b');
              }
            }
          }
        }
      }
      app.lang = 'id';

      // Verify Zi-Benwei morpheme families populate on leeches & remain band-safe (l <= 6 when !band)
      final idSnap = LaoshiEngine.compute(app);
      expect(idSnap.leeches.any((l) => l.morphemeAnchor != null && l.morphemeSiblings.isNotEmpty), isTrue);
      final idGram = LaoshiCounsel.prescribe(app, idSnap, 'grammar_flow', 'order').diagnosis;
      app.lang = 'en';
      final enGram = LaoshiCounsel.prescribe(app, LaoshiEngine.compute(app), 'grammar_flow', 'order').diagnosis;
      expect(idGram.contains('不') && idGram.contains('没'), isTrue);
      expect(enGram.contains('我很高'), isTrue);
      app.lang = 'id';

      // Pact persistence & Racikan recovery de-escalation
      LaoshiCounsel.setPact(app, CounselPactKind.recovery, 'overwhelmed');
      expect(utf8.encode(jsonEncode(app.note['lh'])).length, lessThan(1024));
      final recSnap = LaoshiEngine.compute(app, energyOverride: LaoshiEnergy.normal);
      expect(recSnap.activePact?.kind, CounselPactKind.recovery);
      expect(recSnap.activePactDay, 1);
      expect(recSnap.budgetOptions, const [3, 5, 10]);
      expect(recSnap.hideMilestone, isTrue);

      LaoshiCounsel.clearPact(app);
      expect(LaoshiCounsel.activePact(app), isNull);

      // Exercise 3-tap UI flow inside LaoshiCounselSheet
      app.note['nav14'] = 1;
      app.note['back'] = app.lm.today();
      app.go('laoshi');
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(milliseconds: 500));
      app.toastV.value = null;
      await t.pump(const Duration(milliseconds: 300));

      final cc = CounselCopy('id');
      await t.tap(find.text(cc.heroBtnTitle));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 40));
      }
      expect(find.text(cc.sheetTitle), findsOneWidget);

      await t.tap(find.text(cc.trackLesson));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 40));
      }
      await t.tap(find.text('Bingung nada & bunyi Mandarin'));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 40));
      }
      expect(find.text(cc.dataHeading), findsOneWidget);

      await t.tap(find.text('Nada 2/3 tertukar atau bingung perubahan nada (seperti 你好, 不是, 一个)'));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 40));
      }
      expect(find.text(cc.langCultureHeading), findsOneWidget);

      await t.ensureVisible(find.text(cc.savePactOnly));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.text(cc.savePactOnly));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 40));
      }

      expect(LaoshiCounsel.activePact(app)?.kind, CounselPactKind.toneEar);
      expect(find.text(cc.heroPactLine(1, cc.pactName(CounselPactKind.toneEar))), findsOneWidget);

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  });
}
