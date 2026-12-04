/// Advanced Statistics visualization widgets rendered inside Soul Sea's `Statistik` tab and `StatsScreen`:
/// 1. 12-Week Activity Heatmap + Streak & Peak Hour KPIs
/// 2. 14-Day Activity & Accuracy Bar Chart + Median Response Speed
/// 3. FSRS Memory Stability Distribution + 7-Day Review Forecast
/// 4. Cross-Mode Mastery Dashboard (HSK 1–6, Grammar, BCT, HSKK)
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/speaking_i18n.dart';
import '../app/stats_analytics.dart';
import 'glass.dart';
import 'theme.dart';
import 'widgets.dart';

class AdvStatsSection extends StatefulWidget {
  const AdvStatsSection({super.key});

  @override
  State<AdvStatsSection> createState() => _AdvStatsSectionState();
}

class _AdvStatsSectionState extends State<AdvStatsSection> {
  int? _pickedHeatIdx;
  int? _pickedTrendIdx;

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final c = SpeakingCopy(app.lang);
    final adv = app.memo('advStats', () => AdvStats.compute(app.lm));
    final detailColor = p.dark ? p.fg : p.soft;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heatmapCard(th, p, c, adv, detailColor),
        const SizedBox(height: 12),
        _trendCard(th, p, c, adv, detailColor),
        const SizedBox(height: 12),
        _memoryCard(th, p, c, adv, detailColor),
        const SizedBox(height: 12),
        _crossModeCard(th, p, c, detailColor),
      ],
    );
  }

  Widget _kpi(Pal p, Color detailColor, String val, String lbl, {Color? dotColor}) => Expanded(
    child: Tile(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      radius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (dotColor != null) ...[
                Dot(dotColor, size: 7),
                const SizedBox(width: 5),
              ],
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(val, maxLines: 1, style: F.s(18, w: FontWeight.w800, c: p.fg, feat: F.tab)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 1),
          Text(lbl, maxLines: 2, overflow: TextOverflow.ellipsis, style: F.s(11, c: detailColor, h: 1.25)),
        ],
      ),
    ),
  );

  Widget _heatmapCard(Th th, Pal p, SpeakingCopy c, AdvStats adv, Color detailColor) {
    final maxDay = adv.heatmap84.fold<int>(0, math.max);
    final swatches = [
      p.fgA(.07),
      th.acc.withValues(alpha: .28),
      th.acc.withValues(alpha: .52),
      th.acc.withValues(alpha: .78),
      th.acc,
    ];
    Color cellColor(int count) {
      if (count <= 0) return swatches[0];
      if (maxDay <= 1) return swatches[2];
      final ratio = count / maxDay;
      if (ratio < .25) return swatches[1];
      if (ratio < .55) return swatches[2];
      if (ratio < .80) return swatches[3];
      return swatches[4];
    }

    final peakTxt = adv.peakHour == null
        ? '–'
        : '${adv.peakHour!.toString().padLeft(2, '0')}:00';

    // Compute short month labels across the 12 week columns without crowding.
    const cols = 12;
    const rows = 7;
    final colMonths = List<String>.filled(cols, '');
    var prevMonth = -1;
    var lastLabeledCol = -3;
    for (var w = 0; w < cols; w++) {
      final epochDay = adv.todayEpochDay - (83 - w * 7);
      final dt = DateTime.utc(1970, 1, 1).add(Duration(days: epochDay));
      if (dt.month != prevMonth && w - lastLabeledCol >= 2) {
        colMonths[w] = c.advMonths[dt.month - 1];
        lastLabeledCol = w;
      }
      prevMonth = dt.month;
    }

    // Weekday label per row (0..6) matching the calendar weekday of today - (6 - row).
    final weekDays = c.wWeekDays;
    final rowLbls = List<String>.generate(rows, (d) {
      final iso = AdvStats.isoWeekdayOf(adv.todayEpochDay - (6 - d));
      return weekDays[iso - 1];
    });

    final picked = _pickedHeatIdx;
    final pickedText = picked != null && picked >= 0 && picked < adv.heatmap84.length
        ? '${c.advDate(adv.todayEpochDay - (83 - picked), adv.todayEpochDay)} · ${c.advAnswers(adv.heatmap84[picked])}'
        : null;

    return Glass(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(c.advHeatmap, style: F.s(16.5, w: FontWeight.w800, c: p.fg)),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _kpi(p, detailColor, c.advDaysVal(adv.currentStreak), c.advCurStreak, dotColor: adv.litToday ? p.sGreen : p.sYellow),
                const SizedBox(width: 8),
                _kpi(p, detailColor, c.advDaysVal(adv.bestStreak), c.advBestStreak),
              ],
            ),
          ),
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _kpi(p, detailColor, app.fmt(adv.activeDays), c.advActiveDays),
                const SizedBox(width: 8),
                _kpi(p, detailColor, peakTxt, c.advPeakHour),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // 12 columns (weeks) × 7 rows (days) with weekday & month axes + tap-to-inspect
          LayoutBuilder(
            builder: (_, bc) {
              const axisW = 20.0;
              const gap = 4.0;
              final availW = math.max(120.0, bc.maxWidth - axisW - 6);
              final cell = ((availW - gap * (cols - 1)) / cols).clamp(10.0, 21.0);
              final gridW = cell * cols + gap * (cols - 1);
              final gridH = cell * rows + gap * (rows - 1);
              return Center(
                child: SizedBox(
                  width: axisW + 6 + gridW,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Month axis row
                      Padding(
                        padding: const EdgeInsets.only(left: axisW + 6, bottom: 4),
                        child: SizedBox(
                          width: gridW,
                          height: 14,
                          child: MediaQuery.withNoTextScaling(
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                for (var w = 0; w < cols; w++)
                                  if (colMonths[w].isNotEmpty)
                                    Positioned(
                                      left: w * (cell + gap),
                                      top: 0,
                                      child: Text(
                                        colMonths[w],
                                        maxLines: 1,
                                        style: F.s(10, w: FontWeight.w700, c: detailColor),
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Weekday axis column (rows 0, 2, 4, 6)
                          SizedBox(
                            width: axisW,
                            height: gridH,
                            child: MediaQuery.withNoTextScaling(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  for (var d = 0; d < rows; d++)
                                    SizedBox(
                                      height: cell,
                                      child: Center(
                                        child: (d == 0 || d == 2 || d == 4 || d == 6)
                                            ? FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  rowLbls[d],
                                                  maxLines: 1,
                                                  style: F.s(9.5, w: FontWeight.w700, c: detailColor),
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          // Interactive 12×7 cell grid (single hit surface for performance & a11y)
                          Semantics(
                            label: '${c.advHeatmap} · ${pickedText ?? c.advTapHeat}',
                            button: true,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (det) {
                                final step = cell + gap;
                                final col = (det.localPosition.dx / step).floor().clamp(0, cols - 1);
                                final row = (det.localPosition.dy / step).floor().clamp(0, rows - 1);
                                final idx = col * rows + row;
                                setState(() => _pickedHeatIdx = _pickedHeatIdx == idx ? null : idx);
                              },
                              child: SizedBox(
                                width: gridW,
                                height: gridH,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    for (var w = 0; w < cols; w++)
                                      Column(
                                        children: [
                                          for (var d = 0; d < rows; d++) ...[
                                            if (d > 0) const SizedBox(height: gap),
                                            Builder(
                                              builder: (_) {
                                                final idx = w * rows + d;
                                                final isPicked = _pickedHeatIdx == idx;
                                                final isToday = w == cols - 1 && d == rows - 1;
                                                return Container(
                                                  width: cell,
                                                  height: cell,
                                                  decoration: BoxDecoration(
                                                    borderRadius: BorderRadius.circular(4),
                                                    color: cellColor(adv.heatmap84[idx]),
                                                    border: isPicked
                                                        ? Border.all(color: p.fg, width: 1.8)
                                                        : isToday
                                                        ? Border.all(color: p.fg.withValues(alpha: .55), width: 1.2)
                                                        : null,
                                                  ),
                                                );
                                              },
                                            ),
                                          ],
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          // Selected day detail + intensity legend
          Wrap(
            spacing: 10,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                pickedText ?? c.advTapHeat,
                style: F.s(
                  11.5,
                  w: pickedText != null ? FontWeight.w800 : FontWeight.w500,
                  c: pickedText != null ? p.fg : detailColor,
                  feat: F.tab,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(c.advLess, style: F.s(10.5, c: detailColor)),
                  const SizedBox(width: 5),
                  for (var i = 0; i < swatches.length; i++) ...[
                    if (i > 0) const SizedBox(width: 3),
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2.5),
                        color: swatches[i],
                      ),
                    ),
                  ],
                  const SizedBox(width: 5),
                  Text(c.advMore, style: F.s(10.5, c: detailColor)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _trendCard(Th th, Pal p, SpeakingCopy c, AdvStats adv, Color detailColor) {
    final maxTot = adv.trend14.fold<int>(0, (m, d) => math.max(m, d.total));
    final accTxt = adv.acc14Pct == null ? '–' : '${adv.acc14Pct}%';
    final spdTxt = adv.medianSec == null ? '–' : '${adv.medianSec!.toStringAsFixed(1)}s';
    final pickedBar = _pickedTrendIdx != null && _pickedTrendIdx! >= 0 && _pickedTrendIdx! < adv.trend14.length
        ? adv.trend14[_pickedTrendIdx!]
        : null;
    final pickedBarTxt = pickedBar == null
        ? null
        : '${c.advDate(pickedBar.day, adv.todayEpochDay)} · ${c.advAnswers(pickedBar.total)}'
            '${pickedBar.total > 0 ? ' · ${c.advAccShort} ${pickedBar.accPct}%' : ''}';

    return Glass(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(c.advTrend14, style: F.s(16.5, w: FontWeight.w800, c: p.fg))),
              const SizedBox(width: 8),
              Text('$accTxt · $spdTxt', style: F.s(12.5, w: FontWeight.w700, c: detailColor, feat: F.tab)),
            ],
          ),
          const SizedBox(height: 10),
          if (maxTot == 0)
            Text(c.advNoData, style: F.s(13, c: p.soft, h: 1.4))
          else ...[
            LayoutBuilder(
              builder: (_, bc) => Semantics(
                label: '${c.advTrend14} · ${pickedBarTxt ?? c.advTapBar}',
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (det) {
                    final w = math.max(1.0, bc.maxWidth);
                    final idx = ((det.localPosition.dx / w) * adv.trend14.length).floor().clamp(0, adv.trend14.length - 1);
                    setState(() => _pickedTrendIdx = _pickedTrendIdx == idx ? null : idx);
                  },
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < adv.trend14.length; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (adv.trend14[i].total > 0)
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${adv.trend14[i].total}',
                                    maxLines: 1,
                                    style: F.s(
                                      10,
                                      w: FontWeight.w700,
                                      c: _pickedTrendIdx == i ? p.fg : detailColor,
                                      feat: F.tab,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 2),
                              Container(
                                height: adv.trend14[i].total == 0
                                    ? 5
                                    : math.max(8, (adv.trend14[i].total / maxTot) * 58),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(5),
                                  border: _pickedTrendIdx == i ? Border.all(color: p.fg, width: 1.6) : null,
                                  color: adv.trend14[i].total == 0
                                      ? p.fgA(.08)
                                      : adv.trend14[i].accPct >= 80
                                      ? p.sGreen
                                      : adv.trend14[i].accPct >= 60
                                      ? p.sYellow
                                      : p.sRed,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            // Date axis markers (start, midpoint, today)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    c.advDate(adv.trend14.first.day, adv.todayEpochDay),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: F.s(10.5, c: detailColor, feat: F.tab),
                  ),
                ),
                Flexible(
                  child: Text(
                    c.advDate(adv.trend14[7].day, adv.todayEpochDay),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: F.s(10.5, c: detailColor, feat: F.tab),
                  ),
                ),
                Flexible(
                  child: Text(
                    c.advToday,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: F.s(10.5, w: FontWeight.w700, c: p.fg),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Tap detail + accuracy color legend
            Wrap(
              spacing: 10,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  pickedBarTxt ?? c.advTapBar,
                  style: F.s(
                    11.5,
                    w: pickedBarTxt != null ? FontWeight.w800 : FontWeight.w500,
                    c: pickedBarTxt != null ? p.fg : detailColor,
                    feat: F.tab,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Dot(p.sGreen, size: 7),
                        const SizedBox(width: 4),
                        Text('≥80%', style: F.s(10.5, c: detailColor, feat: F.tab)),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Dot(p.sYellow, size: 7),
                        const SizedBox(width: 4),
                        Text('60–79%', style: F.s(10.5, c: detailColor, feat: F.tab)),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Dot(p.sRed, size: 7),
                        const SizedBox(width: 4),
                        Text('<60%', style: F.s(10.5, c: detailColor, feat: F.tab)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _kpi(
                    p,
                    detailColor,
                    accTxt,
                    c.advAcc14,
                    dotColor: (adv.acc14Pct ?? 0) >= 80 ? p.sGreen : p.sYellow,
                  ),
                  const SizedBox(width: 8),
                  _kpi(p, detailColor, spdTxt, c.advSpeed),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _memoryCard(Th th, Pal p, SpeakingCopy c, AdvStats adv, Color detailColor) {
    final totalMem = adv.stabilityBuckets.fold<int>(0, (a, b) => a + b);
    final bucketLabels = const ['<1d', '1–7d', '7–30d', '30–90d', '90d+'];
    final bucketColors = [p.sRed, p.sYellow, th.acc, p.sGreen, p.gold];
    final maxFc = adv.forecast7.fold<int>(0, math.max);

    return Glass(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(c.advMemory, style: F.s(16.5, w: FontWeight.w800, c: p.fg)),
          const SizedBox(height: 10),
          Text(
            c.advStability,
            style: F.s(12.5, w: FontWeight.w700, c: detailColor),
          ),
          const SizedBox(height: 6),
          if (totalMem == 0)
            Text(c.advNoData, style: F.s(13, c: p.soft, h: 1.4))
          else ...[
            StackBar([
              for (var i = 0; i < 5; i++) (adv.stabilityBuckets[i] / totalMem, bucketColors[i]),
            ], height: 10),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              children: [
                for (var i = 0; i < 5; i++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Dot(bucketColors[i], size: 8),
                      const SizedBox(width: 5),
                      Text(
                        '${bucketLabels[i]}: ${app.fmt(adv.stabilityBuckets[i])}',
                        style: F.s(12, w: FontWeight.w600, c: detailColor, feat: F.tab),
                      ),
                    ],
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Text(
            c.advForecast,
            style: F.s(12.5, w: FontWeight.w700, c: detailColor),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${adv.forecast7[i]}',
                          maxLines: 1,
                          style: F.s(10.5, w: FontWeight.w700, c: i == 0 ? p.fg : detailColor, feat: F.tab),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        height: maxFc == 0 || adv.forecast7[i] == 0
                            ? 5
                            : math.max(8, (adv.forecast7[i] / maxFc) * 40),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          color: i == 0 ? th.acc : th.acc.withValues(alpha: .42),
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          i == 0 ? c.advToday : '+${i}d',
                          maxLines: 1,
                          style: F.s(10, w: i == 0 ? FontWeight.w800 : FontWeight.w600, c: i == 0 ? p.fg : detailColor),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _crossModeCard(Th th, Pal p, SpeakingCopy c, Color detailColor) {
    final gramTotal = app.gram?.pts.length ?? 451;
    final gramPracticed = app.gprog.j.length;
    final bctTotal = app.lm.bct?.words.length ?? 4579;
    final bctPracticed = app.bprog.j.length;
    final hskkCount = app.spkLog.countLevel(1) + app.spkLog.countLevel(2) + app.spkLog.countLevel(3);

    Widget barRow(String label, double ratio, String trailing, Color col) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 72, child: Text(label, style: F.s(13, w: FontWeight.w700, c: p.fg))),
          Expanded(child: StackBar([(ratio.clamp(0.0, 1.0), col)], height: 7)),
          const SizedBox(width: 8),
          SizedBox(
            width: 54,
            child: Text(trailing, textAlign: TextAlign.right, style: F.s(12, w: FontWeight.w700, c: detailColor, feat: F.tab)),
          ),
        ],
      ),
    );

    return Glass(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(c.advCrossMode, style: F.s(16.5, w: FontWeight.w800, c: p.fg)),
          const SizedBox(height: 10),
          for (var lv = 1; lv <= 6; lv++)
            Builder(
              builder: (_) {
                final s = app.summary(app.by(lv));
                return barRow('HSK $lv', s.p / 100.0, '${s.p.round()}%', p.l(lv));
              },
            ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _kpi(p, detailColor, '$gramPracticed/$gramTotal', c.advGrammar),
                const SizedBox(width: 8),
                _kpi(p, detailColor, '${app.fmt(bctPracticed)}/${app.fmt(bctTotal)}', c.advBctWords),
                const SizedBox(width: 8),
                _kpi(p, detailColor, app.fmt(hskkCount), c.advHskk),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
