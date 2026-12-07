/// The screens other than Home (filled in by their own files).
library;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/native.dart';
import '../i18n/l10.dart' show jsTruthy;
import 'dart:async';

import 'backup_sheet.dart' show openBackup, openBackupWithBytes;
import 'bct_stats.dart';
import 'bct_study.dart';
import 'donate.dart';
import 'focus.dart';
import 'fx.dart';
import 'goal.dart';
import 'grammar.dart';
import 'info.dart';
import 'settings.dart';
import 'shell.dart' show navKey;
import 'realm.dart';
import 'run_view.dart';
import 'share.dart';
import 'soul.dart';
import 'tests.dart';
import 'widget_sky.dart';
import 'rewards.dart';
import 'recap.dart';
import 'ear_screen.dart';
import 'exam_date.dart';

class StatsScreenHost extends StatelessWidget {
  const StatsScreenHost({super.key});
  @override
  Widget build(BuildContext context) => const SoulScreen();
}

class SoulScreenHost extends StatelessWidget {
  const SoulScreenHost({super.key});
  @override
  Widget build(BuildContext context) => const SoulScreen();
}

class FocusScreenHost extends StatelessWidget {
  final String mode;
  const FocusScreenHost({super.key, required this.mode});
  @override
  Widget build(BuildContext context) => switch (mode) {
    'list' => const ListScreen(),
    'card' || 'quiz' || 'session' => RunScreen(mode: mode),
    'placement' => const PlacementScreen(),
    'bt' => const TribScreen(),
    'grammar' => const GrammarScreen(),
    'bct' => const BctStudyScreen(),
    'bctstats' => const BctStatsScreen(),
    'koleksi' => const RewardsScreen(),
    'recap' => const RecapScreen(),
    'ear' => const EarScreen(),
    _ => const SizedBox(),
  };
}

void unused() => app;

/// the sheets Home and the other screens open, and the work after the first frame (registered once)
void wireSheets() {
  app.openRealm = openRealmSheet;
  app.openShare = openShareSheet;
  app.openSettings = openSettings;
  app.openBackupSheet = openBackup;
  app.openStreak = openStreak;
  app.openDonate = openDonate;
  wireRewards();
  app.openInfo = (c, topic) => openInfo(c, topic);
  app.openGoal = (c, first, [focus]) => openGoal(c, first, focus);
  app.onWordmark = () {
    final c = navKey.currentContext;
    if (c != null) eggTap(c);
  };
  if (app.startHooks.isNotEmpty) return; // once per App (tests boot several)
  app.beforeShow.add(leaveTest);
  app.beforeShow.add(watchFrames);
  app.startHooks.add((context) {
    app.syncRest();
    // Dec 2026: the charm, the rewards earned while away, the weeks to look back on, the real exam's result
    if (!App.underTest) {
      app.charmTick();
      app.rewardsCheck();
      if (app.rw.pending.isNotEmpty) app.onRewards?.call();
      Timer(const Duration(seconds: 2), () {
        app.wraps.keep();
        app.changed();
      });
      Timer(const Duration(milliseconds: 1500), () {
        final c = navKey.currentContext;
        // one question a start: the HSK exam's result first, else the BCT exam's
        if (c != null && c.mounted && !askExamResult(c)) askBctExamResult(c);
      });
      // Opt-in Google Drive Sync: quietly refresh status and sync if connected & due.
      app.driveSync.refreshStatus().then((_) => app.driveSync.syncIfDue(app));
    }
    // v1.4 the word widget: a tap on its hanzi opens that word in the List (at start, or while the app runs)
    Native.I.openWord = app.openWidgetWord;
    Native.I.takeWord().then((w) {
      if (w != null && w.isNotEmpty) app.openWidgetWord(w);
    });
    // Open .huhulingo backup files directly from Files / Downloads / chat apps
    Native.I.openBackupFile = (bytes) {
      final c = navKey.currentContext;
      if (c != null && c.mounted && bytes.isNotEmpty) openBackupWithBytes(c, bytes);
    };
    Native.I.takeBackupFile().then((bytes) {
      final c = navKey.currentContext;
      if (bytes != null && bytes.isNotEmpty && c != null && c.mounted) openBackupWithBytes(c, bytes);
    });
    // v14: the realm widget's skies, painted by the app once per version of the painting (after the opening)
    if (Native.I.isAndroid) Timer(const Duration(seconds: 4), () => writeWidgetSkies());
    // v1.4: List, Cards and Quiz left the tab bar for the HSK tab (said once, to learners who knew the old bar)
    if (app.note['nav14'] == null) {
      app.note['nav14'] = 1;
      app.saveNote();
      if (!app.isNewbie()) Timer(const Duration(milliseconds: 1200), () => app.toast(app.t.navMoved, 7000));
    }
    // back after two or more days off: how much is still remembered (once a day)
    final s = app.lm.sinceLast();
    final day = app.lm.today();
    if (s != null && s.gap >= 2 && s.recall != null && app.note['back'] != day) {
      app.note['back'] = day;
      app.saveNote();
      Timer(const Duration(milliseconds: 900), () => app.toast(app.t.backMsg(s.gap, s.recall), 6500));
    }
    // the gate: its ceremony was not finished (or a v1.x breakthrough to 飞升 opened it)
    final lv = app.lm.lvInfo;
    if (app.band && lv != null && !jsTruthy(lv['gs'])) {
      Timer(const Duration(milliseconds: 700), () {
        final c = navKey.currentContext;
        if (c != null) gateShow(c);
      });
    }
    // first start: the short tour, which ends in the goal sheet
    final firstStart = app.lm.goal == null && !jsTruthy(app.store.get('xc_onb', 0));
    if (firstStart) {
      Timer(const Duration(milliseconds: 500), () {
        final c = navKey.currentContext;
        if (c != null && app.screen == 'home' && ModalRoute.of(c)?.isCurrent != false) openTour(c, true);
      });
    }
  });
}
