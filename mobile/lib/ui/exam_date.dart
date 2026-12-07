/// The real exam's date (Dec 2026, the plan "Kilas balik, hadiah, dan latihan pintar"): the goal sheet already takes an
/// HSK exam and its date (xc_goal t 'exam'), and the plan counts back from it (7 days kept for reviewing, the last week
/// reviews only). Here: the countdown on the Today card's pill (green on time, red behind), and after the date one
/// question: how did it go? The answer stays in the goal (`res`: 1 passed, 0 not yet, -1 skipped) and a pass gives 金榜.
/// No extra reminders (Josh: discipline is the learner's).
library;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../engine/learn.dart' show LM;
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
bool askExamResult(BuildContext context) {
  final lm = app.lm;
  final g = lm.goal;
  if (g == null || g['t'] != 'exam' || g['res'] != null || g['date'] is! String) return false;
  if (lm.daysTo(g['date'] as String) >= 0) return false;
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
  return true;
}

// ---------------------------------------------------------------- the real BCT exam (Josh, Dec 2026)
// A date for BCT (A) or (B) beside the HSK goal: Ujian BCT counts down to it, and after the date the app asks how it
// went (a pass gives 金榜 too). It plans nothing: the daily plan stays the HSK goal's.

String _bctBook(int lv) => lv == 102 ? 'B' : 'A';

/// the countdown's text and colours (null: no BCT exam set, or its date has passed)
({String text, Color bg, Color ink})? bctExamPill(BuildContext context) {
  final x = app.bctExam;
  if (x == null) return null;
  final d = app.lm.daysTo(x['date'] as String);
  if (d < 0) return null;
  final p = Th.pal(context);
  return (text: app.t.bxPill(_bctBook(x['lv'] as int), d), bg: p.sky.okBg, ink: p.good);
}

/// set, change or clear the BCT exam's date
void openBctExamSheet(BuildContext context) {
  final x0 = app.bctExam;
  var lv = (x0?['lv'] as int?) ?? (app.bctInfo.rank >= 2 ? 102 : 101);
  var date = x0 != null ? DateTime.parse(x0['date'] as String) : app.lm.dayAfter(60);
  openSheet(context, (c) {
    final t = app.t;
    return StatefulBuilder(
      builder: (c, set) {
        final p = Th.pal(c);
        return SheetBody(
          title: t.bxT,
          children: [
            Text(t.bxLead, style: F.s(14, c: p.soft, h: 1.45)),
            const SizedBox(height: 14),
            SegPill(
              items: const ['BCT（A）', 'BCT（B）'],
              selected: lv == 102 ? 1 : 0,
              label: t.bxT,
              onSelect: (i) => set(() => lv = i == 1 ? 102 : 101),
            ),
            const SizedBox(height: 12),
            Press(
              onTap: () async {
                final first = app.lm.dayAfter(1);
                final d = await showDatePicker(
                  context: c,
                  firstDate: first,
                  lastDate: DateTime(first.year + 3),
                  initialDate: date.isBefore(first) ? first : date,
                );
                if (d != null) set(() => date = d);
              },
              scale: .99,
              label: '${t.gDateExam}: ${app.dateS(date)}',
              child: Glass(
                solid: true,
                radius: 13,
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Expanded(child: Text(t.gDateExam, style: F.s(14, c: p.soft))),
                    Text(app.dateS(date), style: F.s(15, w: FontWeight.w700, c: p.fg)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            GoBtn(
              label: t.bxSave,
              wide: true,
              onTap: () {
                Navigator.of(c).pop();
                Hx.ok();
                app.setBctExam({'lv': lv, 'date': LM.isoDay(date)});
              },
            ),
            if (x0 != null) ...[
              const SizedBox(height: 8),
              Center(
                child: GhostBtn(
                  t.bxRemove,
                  onTap: () {
                    Navigator.of(c).pop();
                    app.setBctExam(null);
                  },
                ),
              ),
            ],
          ],
        );
      },
    );
  });
}

/// after the BCT exam's date: the same one question as for HSK. Returns whether it asked.
bool askBctExamResult(BuildContext context) {
  final x = app.bctExam;
  if (x == null || x['res'] != null) return false;
  if (app.lm.daysTo(x['date'] as String) >= 0) return false;
  final book = _bctBook(x['lv'] as int);
  void set(int r) {
    app.setBctExam({...x, 'res': r});
    if (r == 1) {
      Hx.win();
      app.rewardsCheck();
    }
  }

  openSheet(context, (c) {
    final p = Th.pal(c);
    final t = app.t;
    return SheetBody(
      title: t.bxAskT(book),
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
            app.toast(t.bxFailMsg, 5000);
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
  return true;
}
