// Automated tests for the Offline ASR Speaking Suite:
// - 60 HSK 1-6 Daily Conversation scenarios (10 per level x 3 turns, 4 languages, zero Indonesian leakage)
// - DailySession multi-turn scoring & ASR hotwords
// - BctQuizKind.speak engine generation
// - SpeakingCopy 4-language coverage
// - Widget smoke tests for HskkScreen hub cards, ShadowingScreen, and DailyTalkScreen
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/bct_engine.dart';
import 'package:xueci/app/daily_talk.dart';
import 'package:xueci/app/speaking_i18n.dart';
import 'package:xueci/data/bct.dart';
import 'package:xueci/ui/shell.dart';

import 'screens_test.dart' show bootApp;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HSK 1-6 Daily Conversation bank & session engine (60 topics)', () {
    test('loads daily_talk.bin with 10 scenarios per level (HSK 1-6), 4 languages, and valid scoring', () async {
      await bootApp({'xc_onb': '1'}, lang: 'id');
      final bank = await app.ensureDailyTalk();
      expect(bank, isNotNull);
      expect(bank!.all.length, 60);

      for (var lv = 1; lv <= 6; lv++) {
        final list = bank.byLevel(lv);
        expect(list.length, 10, reason: 'HSK $lv should have exactly 10 topics');
        for (final sc in list) {
          expect(sc.turns.length, 3, reason: '${sc.id} should have 3 turns');
          for (final lang in const ['en', 'th', 'vi']) {
            expect(sc.titleIn(lang), isNotEmpty);
            expect(sc.titleIn(lang), isNot(equals(sc.titleIn('id'))), reason: '${sc.id} title $lang leaked ID');
            expect(sc.roleIn(lang), isNot(equals(sc.roleIn('id'))), reason: '${sc.id} role $lang leaked ID');
            expect(sc.closeTrIn(lang), isNot(equals(sc.closeTrIn('id'))), reason: '${sc.id} close $lang leaked ID');
          }
          final ses = DailySession(sc, lang: 'en');
          expect(ses.over, isFalse);
          expect(ses.messages.length, 1);
          for (final turn in sc.turns) {
            expect(ses.currentHotwords(), isNotEmpty, reason: '${sc.id} hotwords empty');
            for (final lang in const ['en', 'th', 'vi']) {
              expect(turn.trIn(lang), isNot(equals(turn.trIn('id'))), reason: '${sc.id} turn tr $lang leaked ID');
              expect(turn.hintIn(lang), isNot(equals(turn.hintIn('id'))), reason: '${sc.id} turn hint $lang leaked ID');
              expect(turn.sampleTrIn(lang), isNot(equals(turn.sampleTrIn('id'))), reason: '${sc.id} sampleTr $lang leaked ID');
            }
            expect(DailySession.scoreTurn(turn, '石头木头。'), lessThan(5), reason: '${sc.id} nonsense scored too high');
            final scTurn = ses.submit(turn.sampleZh);
            expect(scTurn, greaterThanOrEqualTo(8), reason: '${sc.id} sample "${turn.sampleZh}" scored $scTurn');
          }
          expect(ses.over, isTrue);
          expect(ses.messages.length, 7);
          expect(ses.totalScore, greaterThanOrEqualTo(80));
        }
      }
    });
  });

  group('BCT Speaking Quiz & SpeakingCopy i18n', () {
    test('BctEngine builds speak questions cleanly', () {
      const sample = [
        BctW('报价', 'bàojià', 'a', {'id': 'penawaran harga', 'en': 'price quote'}),
        BctW('合同', 'hétong', 'a', {'id': 'kontrak', 'en': 'contract'}),
      ];
      expect(BctEngine.supports(sample[0], BctQuizKind.speak, 'en'), isTrue);
      final q = BctEngine.buildQuestion(
        word: sample[0],
        kind: BctQuizKind.speak,
        pool: sample,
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
        expect(c.shadowTitle, isNot(equals(id.shadowTitle)));
        expect(c.dailyTitle, isNot(equals(id.dailyTitle)));
        expect(c.dailyPick, isNot(equals(id.dailyPick)));
        expect(c.freeSection, isNot(equals(id.freeSection)));
      }
    });
  });

  group('Widget smoke tests for Speaking Hub, Shadowing, and Daily Talk', () {
    testWidgets('HskkScreen opens ShadowingScreen and DailyTalkScreen cleanly', (t) async {
      t.view.physicalSize = const Size(412, 1200);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);

      await t.runAsync(() async {
        await bootApp({'xc_onb': '1'}, lang: 'en');
        await app.ensureDailyTalk();
      });

      app.go('hskk');
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(milliseconds: 500));

      await t.scrollUntilVisible(find.text('HSK Daily Conversation'), 240, scrollable: find.byType(Scrollable).first);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Sentence Shadowing'), findsOneWidget);
      expect(find.text('HSK Daily Conversation'), findsOneWidget);

      // Navigate to ShadowingScreen.
      app.go('shadowing');
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('HSK 1–6'), findsOneWidget);
      expect(find.text('BCT A'), findsOneWidget);
      expect(find.text('BCT B'), findsOneWidget);

      // Navigate to DailyTalkScreen and verify HSK 1 topic list renders.
      app.go('dailytalk');
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('HSK Daily Conversation'), findsOneWidget);
      expect(find.text('Self-introduction'), findsOneWidget);

      // Open first topic.
      await t.tap(find.text('Self-introduction'));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('你好！请问你叫什么名字？'), findsOneWidget);

      // Cleanly drain startTasks timers.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  });
}
