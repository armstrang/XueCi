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

class AdvStatsSection extends StatelessWidget {
  const AdvStatsSection({super.key});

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
    Color cellColor(int count) {
      if (count <= 0) return p.fgA(.07);
      if (maxDay <= 1) return th.acc.withValues(alpha: .55);
      final ratio = count / maxDay;
      if (ratio < .25) return th.acc.withValues(alpha: .28);
      if (ratio < .55) return th.acc.withValues(alpha: .52);
      if (ratio < .80) return th.acc.withValues(alpha: .78);
      return th.acc;
    }

    final peakTxt = adv.peakHour == null
        ? '–'
        : '${adv.peakHour!.toString().padLeft(2, '0')}:00';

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
          // 12 columns (weeks) × 7 rows (days)
          LayoutBuilder(
            builder: (_, bc) {
              const cols = 12;
              const rows = 7;
              const gap = 4.0;
              final cell = ((bc.maxWidth - gap * (cols - 1)) / cols).clamp(10.0, 22.0);
              return Center(
                child: SizedBox(
                  width: cell * cols + gap * (cols - 1),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var w = 0; w < cols; w++)
                        Column(
                          children: [
                            for (var d = 0; d < rows; d++) ...[
                              if (d > 0) const SizedBox(height: gap),
                              Container(
                                width: cell,
                                height: cell,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(4),
                                  color: cellColor(adv.heatmap84[w * 7 + d]),
                                  border: (w == cols - 1 && d == rows - 1)
                                      ? Border.all(color: p.fg.withValues(alpha: .55), width: 1.2)
                                      : null,
                                ),
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _trendCard(Th th, Pal p, SpeakingCopy c, AdvStats adv, Color detailColor) {
    final maxTot = adv.trend14.fold<int>(0, (m, d) => math.max(m, d.total));
    final accTxt = adv.acc14Pct == null ? '–' : '${adv.acc14Pct}%';
    final spdTxt = adv.medianSec == null ? '–' : '${adv.medianSec!.toStringAsFixed(1)}s';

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
            Row(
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
                              style: F.s(10, w: FontWeight.w700, c: detailColor, feat: F.tab),
                            ),
                          ),
                        const SizedBox(height: 2),
                        Container(
                          height: adv.trend14[i].total == 0
                              ? 4
                              : math.max(8, (adv.trend14[i].total / maxTot) * 58),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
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
          Text(c.advStability, style: F.s(11.5, w: FontWeight.w800, c: detailColor, ls: 1.0)),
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
          Text(c.advForecast, style: F.s(11.5, w: FontWeight.w800, c: detailColor, ls: 1.0)),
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
