// The backup within reach (Josh, Dec 2026): a cloud in Home's capsule opens the Backup sheet,
// and Backup & Sync is the first group of Settings. Screenshots → test/goldens/bk-* (not committed: look at them).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/drive_sync.dart';
import 'package:xueci/app/speaking_i18n.dart';
import 'package:xueci/ui/backup_sheet.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/icons.dart';
import 'package:xueci/ui/shell.dart' show XueCiApp, navKey;

import 'screens_test.dart' show bootApp, loadFonts, sample, shot;

void main() {
  setUpAll(() async {
    noBlur = true;
    await loadFonts();
  });

  Future<void> boot(String theme, {Map<String, String> extra = const {}}) =>
      bootApp({...sample(), 'hsk16_theme': '"$theme"', 'xc_onb': '1', ...extra}, lang: 'id');
  DriveSyncStatus synced([int ago = 5 * 60000]) =>
      DriveSyncStatus(available: true, connected: true, email: 'josh@gmail.com', lastSyncMs: app.nowMs() - ago);

  group('state', () {
    testWidgets('no backup: the cloud is plain, due, and TalkBack says so', (t) async {
      await t.runAsync(() => boot('light'));
      final c = SpeakingCopy('id');
      expect(app.bkDue(), isTrue);
      expect(bkCloudIc(), same(I.cloud));
      expect(bkCloudLabel(), '${app.t.bkBtn}, ${c.bkDueAria}');
      expect(bkCloudSub(), app.t.bkNever);
    });

    testWidgets('a Drive sync counts as a backup: check, not due, "5 menit lalu · email"', (t) async {
      await t.runAsync(() => boot('light'));
      final c = SpeakingCopy('id');
      app.driveSync.debugState(synced());
      expect(app.bkDue(), isFalse);
      expect(app.bkAge(), 0);
      expect(bkCloudIc(), same(I.cloudOk));
      expect(bkCloudLabel(), '${app.t.bkBtn}, ${c.bkDriveSynced}');
      expect(bkCloudSub(), '5 menit lalu · josh@gmail.com');
      // syncing = the arrow; waiting changes = the plain cloud
      app.driveSync.debugState(synced().copyWith(syncing: true));
      expect(bkCloudIc(), same(I.cloudUp));
      expect(bkCloudSub(), c.bkDriveSyncing);
      app.driveSync.debugState(synced().copyWith(pendingUpload: true));
      expect(bkCloudIc(), same(I.cloud));
      expect(bkCloudSub(), c.bkDrivePending);
      // a Drive copy older than the month is due again
      app.driveSync.debugState(synced(40 * 864e5.toInt()));
      expect(app.bkDue(), isTrue);
    });

    test('relative times in four languages', () {
      for (final l in ['id', 'en', 'th', 'vi']) {
        final c = SpeakingCopy(l);
        final seen = {c.bkAgo(0, 'D'), c.bkAgo(5, 'D'), c.bkAgo(150, 'D')};
        expect(seen.length, 3, reason: l);
        expect(c.bkAgo(5, 'D'), contains('5'));
        expect(c.bkAgo(150, 'D'), contains('2'));
        expect(c.bkAgo(24 * 60, 'D'), 'D');
        expect(c.bkGroup, isNotEmpty);
        expect(c.bkDueAria, isNotEmpty);
      }
    });
  });

  testWidgets('a tap on the cloud opens the Backup sheet', (t) async {
    await t.runAsync(() => boot('light'));
    t.view.physicalSize = const Size(412, 892) * 2.625;
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text(app.t.bkT), findsNothing);
    await t.tap(find.bySemanticsLabel(RegExp('^${RegExp.escape(app.t.bkBtn)}')).first);
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(seconds: 1));
    expect(find.text(app.t.bkT), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });

  group('screens', () {
    for (final (name, theme, st) in [
      ('due-light', 'light', null),
      ('ok-dark', 'dark', 'ok'),
      ('busy-sore', 'sore', 'busy'),
    ]) {
      testWidgets('home $name', (t) async {
        await t.runAsync(() => boot(theme));
        if (st == 'ok') app.driveSync.debugState(synced());
        if (st == 'busy') app.driveSync.debugState(synced().copyWith(syncing: true));
        await shot(t, 'bk-home-$name');
      });
    }
    for (final (name, theme, st) in [('due-light', 'light', null), ('ok-dark', 'dark', 'ok')]) {
      testWidgets('settings $name', (t) async {
        await t.runAsync(() => boot(theme));
        if (st == 'ok') app.driveSync.debugState(synced());
        await shot(
          t,
          'bk-set-$name',
          size: const Size(412, 1100),
          after: () => app.openSettings!(navKey.currentContext!),
        );
      });
      testWidgets('sheet $name', (t) async {
        await t.runAsync(() => boot(theme));
        if (st == 'ok') app.driveSync.debugState(synced());
        await shot(t, 'bk-sheet-$name', after: () => app.openBackupSheet!(navKey.currentContext!));
      });
    }
    testWidgets('home on a short phone (360×540) and at 160 % text', (t) async {
      await t.runAsync(() => boot('light'));
      await shot(t, 'bk-home-short', size: const Size(360, 540));
      await t.runAsync(() => boot('light'));
      await shot(t, 'bk-home-big', size: const Size(360, 720), fs: 1.6);
    });
  });
}
