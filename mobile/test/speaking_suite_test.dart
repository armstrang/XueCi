// Automated tests for the Offline ASR Speaking Suite v2, Advanced Soul Sea Statistics, and Streak Analytics:
// - HSK 1-6 Daily Conversation scenarios (20 per level, plus the second dialogue of each HSK 3-6 chapter; 4 turns,
//   >=2 randomized variants, 4 langs, 0 ID leakage)
// - Graduated difficulty (HSK 1-3 pinyin vs HSK 4-6 Hanzi-only) & Local AI branching/coaching engine
// - Separated HSK Shadowing (in HSKK) vs BCT Shadowing (in Speak BCT)
// - AdvStats (84-day heatmap, 14-day trend, best streak, FSRS stability, 7-day forecast, 7-day strip)
// - SoulScreen segmented Lautan Jiwa | Statistik tab widget smoke test
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/bct_engine.dart';
import 'package:xueci/app/daily_talk.dart';
import 'package:xueci/app/speaking_i18n.dart';
import 'package:xueci/app/stats_analytics.dart';
import 'package:xueci/app/syllabus_talk2.g.dart';
import 'package:xueci/data/bct.dart';
import 'package:xueci/ui/kit.dart' show SegPill;
import 'package:xueci/ui/shell.dart';

import 'screens_test.dart' show bootApp, sample;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HSK 1-6 Daily Conversation bank v2 & Local AI engine', () {
    test('loads daily_talk.bin with 20 scenarios/level plus the chapters\' second dialogues, 4 turns, >=2 variants, graduated pinyin, and Local AI scoring', () async {
      await bootApp({'xc_onb': '1'}, lang: 'id');
      final bank = await app.ensureDailyTalk();
      expect(bank, isNotNull);
      // the first twenty of each level, and from HSK 3 the second dialogues written for the chapters (four HSK 3
      // chapters took a dialogue the bank had: h3-11, h3-12, h3-15, h3-19)
      int extra(int lv) => syllabusTalk2.values.where((d) => d.startsWith('h$lv-') && int.parse(d.substring(3)) > 20).length;
      expect(bank!.all.where((s) => !s.bct).length, 120 + [for (var lv = 1; lv <= 6; lv++) extra(lv)].fold(0, (x, y) => x + y));
      for (final e in syllabusTalk2.entries) {
        expect(bank.all.any((s) => s.id == e.value && s.level == int.parse(e.key[1])), isTrue, reason: '${e.value} missing');
      }

      for (var lv = 1; lv <= 6; lv++) {
        final list = bank.byLevel(lv);
        expect(list.length, 20 + extra(lv), reason: 'HSK $lv topics');
        final diff = DailyDifficulty.forLevel(lv);
        expect(diff.showPinyin, lv <= 3);
        expect(diff.showTransByDefault, lv <= 2);

        for (final sc in list) {
          expect(sc.turns.length, 4, reason: '${sc.id} should have 4 turns');
          expect(sc.variants.length, greaterThanOrEqualTo(2), reason: '${sc.id} should have >=2 randomized variants');
          for (final lang in const ['en', 'th', 'vi']) {
            expect(sc.titleIn(lang), isNotEmpty);
            expect(sc.titleIn(lang), isNot(equals(sc.titleIn('id'))), reason: '${sc.id} title $lang leaked ID');
            expect(sc.roleIn(lang), isNot(equals(sc.roleIn('id'))), reason: '${sc.id} role $lang leaked ID');
            expect(sc.closeTrIn(lang), isNot(equals(sc.closeTrIn('id'))), reason: '${sc.id} close $lang leaked ID');
          }
          final ses = DailySession(sc, lang: 'en', seed: 1);
          expect(ses.over, isFalse);
          expect(ses.messages.length, 1);
          if (lv <= 3) {
            expect(ses.messages.first.py, isNotEmpty, reason: '${sc.id} HSK $lv should display pinyin');
          } else {
            expect(ses.messages.first.py, isEmpty, reason: '${sc.id} HSK $lv must hide pinyin');
          }
          for (final turn in sc.turns) {
            expect(ses.currentHotwords(), isNotEmpty, reason: '${sc.id} hotwords empty');
            for (final lang in const ['en', 'th', 'vi']) {
              expect(turn.trIn(lang), isNot(equals(turn.trIn('id'))), reason: '${sc.id} turn tr $lang leaked ID');
              expect(turn.hintIn(lang), isNot(equals(turn.hintIn('id'))), reason: '${sc.id} turn hint $lang leaked ID');
              expect(turn.sampleTrIn(lang), isNot(equals(turn.sampleTrIn('id'))), reason: '${sc.id} sampleTr $lang leaked ID');
            }
            expect(DailySession.scoreTurn(turn, '石头木头。', level: lv), lessThan(5), reason: '${sc.id} nonsense scored too high');
            final sample = ses.fillZh(turn.sampleZh);
            final scTurn = ses.submit(sample, allowClarify: false);
            expect(scTurn, greaterThanOrEqualTo(7), reason: '${sc.id} sample "$sample" scored $scTurn');
          }
          expect(ses.over, isTrue);
          expect(ses.messages.length, 9);
          expect(ses.totalScore, greaterThanOrEqualTo(75));
          expect(ses.avgRelevance, greaterThanOrEqualTo(80));
        }
      }
    });

    test('the 16 BCT module missions play like the daily dialogues and stay out of the HSK lists', () async {
      await bootApp({'xc_onb': '1'}, lang: 'id');
      final bank = await app.ensureDailyTalk();
      final bct = bank!.all.where((s) => s.bct).toList();
      expect([for (final s in bct) s.id], [
        for (final b in const ['a', 'b'])
          for (var i = 1; i <= 8; i++) 'b$b-0$i',
      ]);
      for (var lv = 1; lv <= 6; lv++) {
        expect(bank.byLevel(lv).any((s) => s.bct), isFalse);
      }
      for (final sc in bct) {
        expect(sc.turns.length, 4, reason: sc.id);
        expect(sc.variants.length, greaterThanOrEqualTo(2), reason: sc.id);
        for (final lang in const ['en', 'th', 'vi']) {
          expect(sc.titleIn(lang), isNot(equals(sc.titleIn('id'))), reason: '${sc.id} title $lang');
          expect(sc.closeTrIn(lang), isNot(equals(sc.closeTrIn('id'))), reason: '${sc.id} close $lang');
        }
        final ses = DailySession(sc, lang: 'en', seed: 1);
        if (sc.level <= 3) expect(ses.messages.first.py, isNotEmpty, reason: '${sc.id} shows pinyin');
        for (final turn in sc.turns) {
          for (final lang in const ['en', 'th', 'vi']) {
            expect(turn.trIn(lang), isNot(equals(turn.trIn('id'))), reason: '${sc.id} tr $lang');
            expect(turn.hintIn(lang), isNot(equals(turn.hintIn('id'))), reason: '${sc.id} hint $lang');
          }
          expect(DailySession.scoreTurn(turn, '石头木头。', level: sc.level), lessThan(5), reason: '${sc.id} nonsense');
          final sample = ses.fillZh(turn.sampleZh);
          expect(ses.submit(sample, allowClarify: false), greaterThanOrEqualTo(7), reason: '${sc.id} "$sample"');
        }
        expect(ses.over, isTrue);
        expect(ses.totalScore, greaterThanOrEqualTo(75), reason: sc.id);
      }
    });

    test('Local AI triggers one gentle clarification on off-topic reply before advancing', () async {
      await bootApp({'xc_onb': '1'}, lang: 'id');
      final bank = await app.ensureDailyTalk();
      final sc = bank!.byLevel(1).first;
      final ses = DailySession(sc, lang: 'id', seed: 0);
      expect(ses.turnIndex, 0);
      // Off-topic first attempt stays on turn 0 with in-character clarification prompt
      ses.submit('石头木头。');
      expect(ses.turnIndex, 0);
      expect(ses.messages.length, 3);
      // Second attempt advances cleanly
      ses.submit(ses.fillZh(sc.turns[0].sampleZh));
      expect(ses.turnIndex, 1);
    });
  });

  group('BCT Speaking Quiz, SpeakingCopy i18n, and Advanced Analytics', () {
    test('BctEngine builds speak questions cleanly', () {
      const sampleWords = [
        BctW('报价', 'bàojià', 'a', {'id': 'penawaran harga', 'en': 'price quote'}),
        BctW('合同', 'hétong', 'a', {'id': 'kontrak', 'en': 'contract'}),
      ];
      expect(BctEngine.supports(sampleWords[0], BctQuizKind.speak, 'en'), isTrue);
      final q = BctEngine.buildQuestion(
        word: sampleWords[0],
        kind: BctQuizKind.speak,
        pool: sampleWords,
        lang: 'en',
        rnd: math.Random(1),
      );
      expect(q, isNotNull);
      expect(q!.kind, BctQuizKind.speak);
      expect(q.opts, ['报价']);
      expect(q.ans, 0);
    });

    test('SpeakingCopy provides distinct non-Indonesian strings for en, th, and vi', () {
      const id = SpeakingCopy('id');
      for (final lang in const ['en', 'th', 'vi']) {
        final c = SpeakingCopy(lang);
        expect(c.shadowHskTitle, isNot(equals(id.shadowHskTitle)));
        expect(c.shadowBctTitle, isNot(equals(id.shadowBctTitle)));
        expect(c.dailyTitle, isNot(equals(id.dailyTitle)));
        expect(c.segStats, isNot(equals(id.segStats)));
        expect(c.wStreakLit, isNot(equals(id.wStreakLit)));
      }
    });

    test('AdvStats computes 84-day heatmap, 14-day trend, best streak, FSRS buckets, and 7-day strip', () async {
      await bootApp(sample(strong: true), lang: 'en');
      final adv = AdvStats.compute(app.lm);
      expect(adv.heatmap84.length, 84);
      expect(adv.trend14.length, 14);
      expect(adv.stabilityBuckets.length, 5);
      expect(adv.forecast7.length, 7);
      expect(adv.weekStrip.length, 7);
      expect(adv.activeDays, greaterThan(0));
      expect(adv.bestStreak, greaterThanOrEqualTo(adv.currentStreak));
      expect(adv.stabilityBuckets.fold<int>(0, (a, b) => a + b), greaterThan(0));
    });
  });

  group('Widget smoke tests for HSK/BCT Shadowing split, Daily Talk, and Soul Sea Statistics', () {
    testWidgets('HSKK -> HSK Shadowing & Daily Talk, Speak BCT -> BCT Shadowing, Soul -> Statistics', (t) async {
      t.view.physicalSize = const Size(412, 1200);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);

      await t.runAsync(() async {
        await bootApp(sample(), lang: 'en');
        await app.ensureDailyTalk();
      });

      // 1. HSKK hub shows HSK-only Shadowing and 120-topic Daily Talk.
      app.go('hskk');
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(milliseconds: 500));

      // v14 · hidup: the free practice is two modes at the top of the hub
      expect(find.text('Shadowing'), findsOneWidget);
      expect(find.text('Conversation'), findsOneWidget);
      await t.tap(find.text('Conversation'));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text("Today's situation"), findsOneWidget);
      await t.tap(find.text('Shadowing'));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text("Today's sentence"), findsOneWidget);
      await t.tap(find.descendant(of: find.byType(SegPill), matching: find.text('HSKK')));
      await t.pump(const Duration(milliseconds: 400));

      // 2. HSK Shadowing shows HSK 1-6 only (NOT BCT A/B) and hides pinyin on HSK 4.
      app.go('shadowing');
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500)); // (v14 · sutra: touches wait until the page has arrived)
      expect(find.text('HSK 1'), findsOneWidget);
      expect(find.text('HSK 6'), findsOneWidget);
      expect(find.text('BCT A'), findsNothing);
      await t.tap(find.text('HSK 4'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Hanzi Only · No Pinyin'), findsOneWidget);

      // 3. Speak BCT hosts BCT Sentence Shadowing (BCT A & BCT B only).
      app.go('talk');
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Shadowing'), findsOneWidget);
      app.go('bctshadow');
      // v14 · tinta: the page rises over Bicara BCT; once it rests the screen under it is gone
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(); // v14 · sutra: the slower rise comes to rest in the last frame
      expect(find.text('BCT A'), findsAtLeastNWidgets(1));
      expect(find.text('BCT B'), findsOneWidget);
      expect(find.text('HSK 1'), findsNothing);

      // 4. DailyTalkScreen opens HSK 1 topic list and Local AI chat cleanly.
      app.go('dailytalk');
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500)); // (touches wait until the page has arrived)
      expect(find.text('HSK Daily Conversation'), findsOneWidget);
      await t.tap(find.text('HSK 1'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Self-introduction'), findsOneWidget);
      await t.tap(find.text('Self-introduction'));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('你好！请问你叫什么名字？'), findsOneWidget);
      expect(find.text('Local AI'), findsOneWidget);

      // 5. Soul Sea contains segmented "Soul Sea" | "Statistics" tab with Advanced Analytics.
      app.go('soul');
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(app.soulTab, 0);
      expect(find.text('Soul Sea'), findsWidgets);
      // the full statistics open from the path card under the dial (Dec 2026: mastery and path in one card)
      await t.scrollUntilVisible(find.text(app.t.pcStats), 300, scrollable: find.byType(Scrollable).first);
      Scrollable.ensureVisible(t.element(find.text(app.t.pcStats)), alignment: .5);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text(app.t.pcStats));
      await t.pump(const Duration(milliseconds: 500));
      expect(app.soulTab, 1);
      expect(find.text('Statistics'), findsOneWidget);
      expect(find.text('12-Week Activity Heatmap'), findsOneWidget);
      expect(find.text('Less'), findsOneWidget);
      expect(find.text('More'), findsOneWidget);
      expect(find.text('Tap a cell for detail'), findsOneWidget);
      expect(find.text('14-Day Activity & Accuracy'), findsOneWidget);

      // 6. Route 'stats' opens the single unified Soul Sea -> Statistics tab (zero duplicate page).
      app.go('home');
      await t.pump(const Duration(milliseconds: 300));
      app.go('stats');
      await t.pump(const Duration(milliseconds: 500));
      expect(app.soulTab, 1);
      expect(find.text('Soul Sea'), findsWidgets);
      expect(find.text('12-Week Activity Heatmap'), findsOneWidget);

      // Collapsible HSK Word Map header appears and can expand cleanly.
      final mapLabel = 'HSK ${app.level} Word Map';
      await t.scrollUntilVisible(find.text(mapLabel), 300, scrollable: find.byType(Scrollable).first);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(mapLabel), findsOneWidget);
      await t.tap(find.text(mapLabel));
      await t.pump(const Duration(milliseconds: 300));

      // Verify new 4-language interactive stats copy
      for (final lang in ['id', 'en', 'th', 'vi']) {
        final copy = SpeakingCopy(lang);
        expect(copy.advMonths.length, 12);
        expect(copy.advLess, isNotEmpty);
        expect(copy.advMore, isNotEmpty);
        expect(copy.advTapHeat, isNotEmpty);
        expect(copy.advTapBar, isNotEmpty);
        expect(copy.advWordMap(1), contains('HSK 1'));
        expect(copy.advDate(20000, 20000), copy.advToday);
        expect(copy.advDate(19999, 20000), isNot(equals(copy.advToday)));
      }

      // Cleanly drain startTasks timers.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  });
}
