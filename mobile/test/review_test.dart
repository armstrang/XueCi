// Josh's review mode (v2.1, plan 5.5): seven taps on About's heading open it (five still toggle the frame meter),
// every chapter shows its core words, both dialogues and its grammar points, marks are kept compactly in
// note['rv'] and leave as one plain text. Screenshot → test/goldens/review-*.png (not committed: look at it).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/review.dart';
import 'package:xueci/app/syllabus.dart';
import 'package:xueci/ui/frame_meter.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/review_sheet.dart';
import 'package:xueci/ui/sheet.dart';
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/splash.dart' show splashOn;

import 'screens_test.dart' show bootApp, loadFonts, sample;

void main() {
  setUpAll(() async {
    noBlur = true;
    splashOn = false;
    await loadFonts();
  });
  setUp(() {
    Review.reset();
    SyllabusEngine.clearCache();
  });

  test('a chapter shows its core words, both dialogues and its patterns; marks export as plain text', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await bootApp(sample(), lang: 'id');
    await Review.load(app);
    final ch = SyllabusEngine.chaptersFor(app, 3).firstWhere((c) => c.id == 'h3-05');
    final rc = Review.chapter(app, ch);
    expect(rc.words.length, ch.core);
    expect(rc.talks.length, 2, reason: 'HSK 3 chapters have two dialogues');
    expect(rc.grammar.length, ch.grammar.length);
    for (final w in rc.words) {
      for (final l in Review.langs) {
        expect(w.tr[l], isNotEmpty, reason: '${w.zh} $l');
      }
      expect(w.extra, isNot(contains('{')));
    }
    for (final (_, rows) in rc.talks) {
      expect(rows.first.id, endsWith(':t'));
      expect(rows.last.id, endsWith(':c'));
      for (final r in rows.skip(1)) {
        expect(r.zh, isNotEmpty);
        expect(r.tr['id'], isNotEmpty, reason: r.id);
      }
    }

    final w = rc.words.first, d = rc.talks.first.$2[1], g = rc.grammar.first;
    final day = DateTime(2026, 12, 11);
    Review.setMark(app, w.key, ReviewMark.ok, now: day);
    Review.setMark(app, d.key, ReviewMark.fix, note: 'lebih alami: 麻烦你', now: day);
    Review.setMark(app, g.key, ReviewMark.drop, now: day);
    expect(app.note['rv'][w.key], [1, 20261211], reason: 'compact: verdict and date');
    expect(Review.markOf(app, d.key), (ReviewMark.fix, 'lebih alami: 麻烦你'));
    expect(Review.marked(app, rc.all), 3);

    final lines = Review.export(app).trim().split('\n');
    expect(lines.first, Review.exportHead);
    expect(lines, contains('ok\tw\t${w.id}\t2026-12-11\t\t${w.zh}'));
    expect(lines, contains('ubah\td\t${d.id}\t2026-12-11\tlebih alami: 麻烦你\t${d.zh}'));
    expect(lines, contains('buang\tg\t${g.id}\t2026-12-11\t\t${g.zh}'));

    Review.setMark(app, g.key, ReviewMark.none);
    expect(Review.marked(app, rc.all), 2);
  });

  test('a level says it was checked by a Mandarin translator only once every row has a verdict', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await bootApp(sample(), lang: 'id');
    await Review.load(app);
    expect(Review.levelReviewed(app, 1), isFalse);
    expect(Review.reviewedLabel(app, 1), isNull);
    final chs = SyllabusEngine.chaptersFor(app, 1);
    for (final ch in chs) {
      for (final r in Review.chapter(app, ch).all) {
        Review.setMark(app, r.key, ReviewMark.ok);
      }
    }
    expect(Review.levelReviewed(app, 1), isTrue);
    expect(Review.reviewedLabel(app, 1), app.t.rvBadge);
    expect(Review.levelReviewed(app, 2), isFalse, reason: 'only the level that was checked');
    final last = Review.chapter(app, chs.last).all.last;
    Review.setMark(app, last.key, ReviewMark.none);
    expect(Review.levelReviewed(app, 1), isFalse);
  });

  testWidgets('five taps on About still toggle the frame meter; seven open the review and leave the meter as it was', (
    t,
  ) async {
    await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1'}, lang: 'id'));
    await t.runAsync(() => Review.load(app));
    t.view.physicalSize = const Size(412, 892) * 2.625;
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(milliseconds: 600));
    app.openInfo!(navKey.currentContext!, 'gloss');
    await t.pump(const Duration(seconds: 1));
    final heading = find.text(app.t.aboutT);
    await t.ensureVisible(heading);
    await t.pump(const Duration(milliseconds: 400));
    final was = FrameMeter.on.value;

    Future<void> taps(int n) async {
      for (var i = 0; i < n; i++) {
        await t.tap(heading, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 60));
      }
    }

    await taps(5);
    expect(FrameMeter.on.value, !was);
    expect(find.byType(ReviewView), findsNothing);
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 1600))); // the count starts again
    await taps(5);
    expect(FrameMeter.on.value, was);
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 1600)));

    await taps(7);
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(ReviewView), findsOneWidget);
    expect(FrameMeter.on.value, was);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });

  test('lesson and story blocks give one row per field, kept apart per chapter', () {
    final a = Review.blockRows('l', 'h3-05', {
      'narr': 'Printer macet.',
      'kw': ['麻烦', '帮'],
      'x': null,
    });
    final b = Review.blockRows('l', 'h3-06', {'narr': 'Lain.'});
    expect(a.map((r) => r.key), ['l:h3-05:narr', 'l:h3-05:kw']);
    expect(a[1].zh, '["麻烦","帮"]');
    expect(b.single.key, 'l:h3-06:narr');
    expect(Review.blockRows('s', 'h4-01', null), isEmpty);
  });

  for (final theme in ['light', 'dark']) {
    testWidgets('screenshot ($theme): HSK 3 chapter 5 with a few rows marked', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1', 'hsk16_theme': '"$theme"'}, lang: 'id'));
      await t.runAsync(() => Review.load(app));
      final ch = SyllabusEngine.chaptersFor(app, 3)[4];
      final rc = Review.chapter(app, ch);
      Review.setMark(app, rc.words[0].key, ReviewMark.ok);
      Review.setMark(app, rc.words[1].key, ReviewMark.fix, note: 'contoh kurang alami');
      Review.setMark(app, rc.words[2].key, ReviewMark.drop);
      t.view.physicalSize = const Size(412, 892) * 2.625;
      t.view.devicePixelRatio = 2.625;
      addTearDown(t.view.reset);
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(milliseconds: 600));
      openSheet(navKey.currentContext!, (c) => const ReviewView(level: 3, chapter: 4));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 250));
      }
      await expectLater(find.byType(XueCiApp), matchesGoldenFile('goldens/review-h3-05-$theme.png'));
      expect(find.textContaining(rc.words[0].zh, findRichText: true), findsWidgets);
      // further down: the first dialogue, line by line
      await t.ensureVisible(find.textContaining(app.t.rvTalk(1)).first);
      await t.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(XueCiApp), matchesGoldenFile('goldens/review-h3-05-talk-$theme.png'));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  }
}
