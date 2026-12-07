// The Dec 2026 pages in screenshots (test/goldens/rw-*.png, not committed: look at them): the Soul Sea without the
// cards that went, the collection, a reward's sheet, the new-reward sheet, the look back, Sharp Ear, the exam pill.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/rewards.dart';
import 'package:xueci/ui/shell.dart' show navKey;

import 'screens_test.dart' show bootApp, loadFonts, sample, shot;

void main() {
  setUpAll(() async {
    noBlur = true;
    await loadFonts();
  });

  // the badge pictures decode off the test clock: give them real time before the picture is taken
  Future<void> settle(WidgetTester t) async {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    await t.pump(const Duration(milliseconds: 100));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump(const Duration(milliseconds: 100));
  }

  Map<String, String> rich(String theme) => {
    ...sample(),
    'hsk16_theme': '"$theme"',
    'xc_onb': '1',
    'xc_rw': '{"v":1,"g":{"start":1,"w100":2,"sim10":3,"tingfeng":4,"r7":5,"r30":6},"t":"tingfeng","u":{"1-1":1,"1-2":2},"c":{"h":1,"g":1,"r":0,"k":[]}}',
  };

  for (final th in ['light', 'dark']) {
    testWidgets('soul sea, $th', (t) async {
      await t.runAsync(() => bootApp(rich(th), lang: 'id'));
      await shot(t, 'rw-soul-$th', size: const Size(412, 2200), before: () => app.go('soul'), act: () => settle(t));
    });
    testWidgets('collection, $th', (t) async {
      await t.runAsync(() => bootApp(rich(th), lang: 'id'));
      await shot(t, 'rw-koleksi-$th', size: const Size(412, 3400), before: () => app.go('koleksi'), act: () => settle(t));
    });
  }

  // 护法: a donor sees the badge and the four titles open; the new-reward sheet after a first donation
  testWidgets('collection, donor', (t) async {
    await t.runAsync(
      () => bootApp({
        ...rich('dark'),
        'xc_dn': '{"n":1}',
        'xc_rw': '{"v":1,"g":{"start":1,"w100":2,"hufa":3,"pHufa":3,"pZongmen":3,"pJishi":3,"pHudao":3},"t":"pZongmen"}',
      }, lang: 'id'),
    );
    await shot(t, 'rw-koleksi-donor', size: const Size(412, 3400), before: () => app.go('koleksi'), act: () => settle(t));
  });
  testWidgets('a donor title, locked', (t) async {
    await t.runAsync(() => bootApp(rich('light'), lang: 'id'));
    await shot(
      t,
      'rw-patron-sheet',
      before: () => app.go('koleksi'),
      act: () async {
        openReward(navKey.currentContext!, 'pZongmen');
        await t.pump(const Duration(milliseconds: 800));
        await settle(t);
      },
    );
  });
  testWidgets('soul sea, new learner', (t) async {
    await t.runAsync(() => bootApp({'hsk16_theme': '"dark"', 'xc_onb': '1'}, lang: 'id'));
    await shot(t, 'rw-soul-new', size: const Size(412, 2200), before: () => app.go('soul'), act: () => settle(t));
  });

  testWidgets('a reward sheet', (t) async {
    await t.runAsync(() => bootApp(rich('light'), lang: 'id'));
    await shot(
      t,
      'rw-sheet',
      before: () => app.go('koleksi'),
      act: () async {
        openReward(navKey.currentContext!, 'tingfeng');
        await t.pump(const Duration(milliseconds: 800));
        await settle(t);
      },
    );
  });

  testWidgets('new rewards', (t) async {
    await t.runAsync(() => bootApp({...rich('dark'), 'xc_rw': '{"v":1,"g":{"bt1":1},"p":["bt1"]}'}, lang: 'id'));
    await shot(
      t,
      'rw-new',
      act: () async {
        openNewRewards(navKey.currentContext!);
        await t.pump(const Duration(milliseconds: 900));
        await settle(t);
      },
    );
  });

  testWidgets('the look back', (t) async {
    await t.runAsync(() => bootApp(rich('light'), lang: 'id'));
    await shot(
      t,
      'rw-recap',
      before: () {
        app.wraps.keep();
        app.recapOpen = app.wraps.archive().isNotEmpty ? app.wraps.archive().first : null;
        app.go('recap');
      },
    );
  });

  testWidgets('sharp ear', (t) async {
    await t.runAsync(() async {
      await bootApp(rich('light'), lang: 'id');
      await app.ear.load(app.bundle);
    });
    await shot(t, 'rw-ear', before: () => app.go('ear'));
  });

  testWidgets('home with an exam goal', (t) async {
    await t.runAsync(
      () => bootApp({
        ...rich('light'),
        'xc_goal': '{"t":"exam","lv":3,"date":"2027-03-20","pace":"auto"}',
      }, lang: 'id'),
    );
    await shot(t, 'rw-home-exam');
  });
}
