/// Pure, unit-testable Advanced Learning Analytics & Duolingo-style Streak computation.
/// Reads existing local logs & FSRS memory states (`LM`, `GProg`, `BProg`, `SpkLog`) without mutating schema keys.
library;

import 'dart:math' as math;

import '../engine/learn.dart';

class DayTrend {
  final int day;
  final int total;
  final int ok;
  const DayTrend({required this.day, required this.total, required this.ok});
  int get accPct => total == 0 ? 0 : ((ok * 100) / total).round();
}

class WeekDayStatus {
  /// 0 = Monday .. 6 = Sunday (matching LM.weekday convention: 0=Sun? Wait: check LM.weekday!)
  /// Actually stores ISO weekday 1 (Mon) .. 7 (Sun).
  final int isoWeekday;
  final int epochDay;
  /// 0 = missed/none, 1 = studied, 2 = rest day
  final int state;
  final bool isToday;
  const WeekDayStatus({
    required this.isoWeekday,
    required this.epochDay,
    required this.state,
    required this.isToday,
  });
}

class AdvStats {
  final List<int> heatmap84;
  final int activeDays;
  final int currentStreak;
  final int bestStreak;
  final bool litToday;
  final int todayEpochDay;
  final int? peakHour;
  final List<DayTrend> trend14;
  final int? acc14Pct;
  final double? medianSec;
  /// FSRS stability buckets: [<1d, 1-7d, 7-30d, 30-90d, 90d+]
  final List<int> stabilityBuckets;
  /// Due counts for today (index 0) through today+6 (index 6).
  final List<int> forecast7;
  /// Last 7 days rolling ending today, ordered oldest -> today.
  final List<WeekDayStatus> weekStrip;
  final int totalLogged;

  const AdvStats({
    required this.heatmap84,
    required this.activeDays,
    required this.currentStreak,
    required this.bestStreak,
    required this.litToday,
    required this.todayEpochDay,
    required this.peakHour,
    required this.trend14,
    required this.acc14Pct,
    required this.medianSec,
    required this.stabilityBuckets,
    required this.forecast7,
    required this.weekStrip,
    required this.totalLogged,
  });

  /// Computes ISO weekday (1=Mon..7=Sun) for an epoch day (days since 1970-01-01, which was Thursday = 4).
  static int isoWeekdayOf(int epochDay) => ((epochDay + 3) % 7 + 7) % 7 + 1;

  /// Computes longest consecutive streak across all recorded study days (respecting rest days).
  static int computeBestStreak(Set<int> studyDays, bool Function(int day) isRest) {
    if (studyDays.isEmpty) return 0;
    final sorted = studyDays.toList()..sort();
    var best = 1;
    var cur = 1;
    for (var i = 1; i < sorted.length; i++) {
      final prev = sorted[i - 1];
      final d = sorted[i];
      if (d == prev + 1) {
        cur++;
      } else {
        // Check if every gap day between prev and d is a scheduled rest day (max 2 gap days)
        var bridged = d - prev <= 3;
        if (bridged) {
          for (var g = prev + 1; g < d; g++) {
            if (!isRest(g)) {
              bridged = false;
              break;
            }
          }
        }
        if (bridged) {
          cur += (d - prev);
        } else {
          cur = 1;
        }
      }
      if (cur > best) best = cur;
    }
    return best;
  }

  /// Builds a complete [AdvStats] snapshot from [lm].
  static AdvStats compute(LM lm) {
    final nowMin = lm.now();
    final today = lm.dayOf(nowMin);
    final studyDays = lm.studyDays();
    final st = lm.streak();
    final best = math.max(st.days, computeBestStreak(studyDays, lm.isRest));

    // Count daily answers, 14-day trend, peak study hour, and response times in a single pass.
    final byDayCount = <int, int>{};
    final byDayOk = <int, int>{};
    final hourCounts = List<int>.filled(24, 0);
    final recentTenths = <int>[];
    var totalLogged = 0;

    void visit(Iterable<dynamic> list) {
      for (final e in list) {
        if ((e.f as int) & 16 != 0) continue;
        totalLogged++;
        final t = e.t as int;
        final d = lm.dayOf(t);
        byDayCount[d] = (byDayCount[d] ?? 0) + 1;
        final ok = (e.g as int) >= 2;
        if (ok) byDayOk[d] = (byDayOk[d] ?? 0) + 1;

        final localMin = ((t - lm.tz) % 1440 + 1440) % 1440;
        hourCounts[localMin ~/ 60]++;

        if (today - d < 14 && d <= today) {
          final tenths = e.ms as int;
          if (tenths > 0 && tenths < 600) recentTenths.add(tenths);
        }
      }
    }

    visit(lm.logA);
    visit(lm.logR);

    // 84-day heatmap (12 weeks ending today)
    final heatmap84 = List<int>.generate(84, (i) {
      final d = today - (83 - i);
      final c = byDayCount[d] ?? 0;
      return c > 0 ? c : (studyDays.contains(d) ? 1 : 0);
    });

    // Peak hour
    int? peakHour;
    var maxH = 0;
    for (var h = 0; h < 24; h++) {
      if (hourCounts[h] > maxH) {
        maxH = hourCounts[h];
        peakHour = h;
      }
    }

    // 14-day trend
    final trend14 = <DayTrend>[];
    var sum14 = 0, ok14 = 0;
    for (var i = 13; i >= 0; i--) {
      final d = today - i;
      final tot = byDayCount[d] ?? 0;
      final ok = byDayOk[d] ?? 0;
      sum14 += tot;
      ok14 += ok;
      trend14.add(DayTrend(day: d, total: tot, ok: ok));
    }
    final acc14Pct = sum14 == 0 ? null : ((ok14 * 100) / sum14).round();

    double? medianSec;
    if (recentTenths.isNotEmpty) {
      recentTenths.sort();
      final mid = recentTenths.length ~/ 2;
      final medTenths = recentTenths.length.isOdd
          ? recentTenths[mid].toDouble()
          : (recentTenths[mid - 1] + recentTenths[mid]) / 2.0;
      medianSec = medTenths / 10.0;
    }

    // FSRS memory stability buckets & 7-day due forecast
    final stab = List<int>.filled(5, 0);
    final forecast = List<int>.filled(7, 0);
    lm.mem.forEach((id, e) {
      if (e.w.length < 3) return;
      final s = e.w[1];
      if (s < 1) {
        stab[0]++;
      } else if (s < 7) {
        stab[1]++;
      } else if (s < 30) {
        stab[2]++;
      } else if (s < 90) {
        stab[3]++;
      } else {
        stab[4]++;
      }
      final due = lm.nextDue(id);
      if (due != null) {
        final daysAway = due <= 0 ? 0 : due.ceil();
        if (daysAway >= 0 && daysAway < 7) {
          forecast[daysAway]++;
        }
      }
    });

    // 7-day rolling strip (oldest -> today) for both UI & Duolingo-style Android Streak Widget
    final weekStrip = <WeekDayStatus>[
      for (var i = 6; i >= 0; i--)
        () {
          final d = today - i;
          final state = studyDays.contains(d) ? 1 : (lm.isRest(d) ? 2 : 0);
          return WeekDayStatus(
            isoWeekday: isoWeekdayOf(d),
            epochDay: d,
            state: state,
            isToday: i == 0,
          );
        }(),
    ];

    return AdvStats(
      heatmap84: heatmap84,
      activeDays: studyDays.length,
      currentStreak: st.days,
      bestStreak: best,
      litToday: st.today,
      todayEpochDay: today,
      peakHour: peakHour,
      trend14: trend14,
      acc14Pct: acc14Pct,
      medianSec: medianSec,
      stabilityBuckets: stab,
      forecast7: forecast,
      weekStrip: weekStrip,
      totalLogged: totalLogged,
    );
  }
}
