/// The real exam's date (Dec 2026, the plan "Kilas balik, hadiah, dan latihan pintar"): the goal sheet already takes an
/// HSK exam and its date (xc_goal t 'exam'), and the plan counts back from it (7 days kept for reviewing, the last week
/// reviews only). Here: the countdown on the Today card's pill (green on time, red behind), and after the date one
/// question: how did it go? The answer stays in the goal (`res`: 1 passed, 0 not yet, -1 skipped) and a pass gives 金榜.
/// No extra reminders (Josh: discipline is the learner's).
library;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import 'kit.dart';
import 'sheet.dart';
import 'theme.dart';
import 'glass.dart';
import 'widgets.dart';

/// the pill's text and colours while an exam goal counts down (null: no exam goal, or its date has passed)
({String text, Color? bg, Color? ink})? examPill(BuildContext context) {
  final g = app.lm.goal;
  if (g == null || g['t'] != 'exam') return null;
  final P = app.memo('plan', () => app.lm.plan());
  final d = P.days;
  if (d == null || d < 0 || P.lv == null) return null;
  final p = Th.pal(context);
  final text = app.t.exPill(P.lv!, d);
  return switch (P.status) {
    'ok' || 'review' => (text: text, bg: p.sky.okBg, ink: p.good),
    'behind' => (text: text, bg: Color.alphaBlend(p.bad.withValues(alpha: .14), p.surface), ink: p.bad),
    _ => (text: text, bg: null, ink: null),
  };
}

/// after the exam's date: one question (once; "skip" counts as an answer)
void askExamResult(BuildContext context) {
  final lm = app.lm;
  final g = lm.goal;
  if (g == null || g['t'] != 'exam' || g['res'] != null || g['date'] is! String) return;
  if (lm.daysTo(g['date'] as String) >= 0) return;
  final lv = (g['lv'] as num).toInt();
  void set(int r) {
    final n = Map<String, dynamic>.from(g)..['res'] = r;
    lm.setGoal(n);
    if (r == 1) {
      Hx.win();
      app.rewardsCheck();
    }
    app.changed();
  }

  openSheet(context, (c) {
    final p = Th.pal(c);
    final t = app.t;
    return SheetBody(
      title: t.exAskT(lv),
      children: [
        Text(t.exAskQ, style: F.s(15, c: p.fg, h: 1.45)),
        const SizedBox(height: 16),
        GoBtn(
          label: t.exPass,
          wide: true,
          onTap: () {
            Navigator.of(c).pop();
            set(1);
            if (app.rw.pending.isNotEmpty) app.onRewards?.call();
          },
        ),
        const SizedBox(height: 10),
        Tonal(
          label: t.exFail,
          onTap: () {
            Navigator.of(c).pop();
            set(0);
            app.toast(t.exFailMsg, 5000);
          },
        ),
        const SizedBox(height: 6),
        Center(
          child: GhostBtn(
            t.exSkip,
            onTap: () {
              Navigator.of(c).pop();
              set(-1);
            },
          ),
        ),
      ],
    );
  });
}
