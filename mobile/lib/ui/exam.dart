/// The Tests tab (v1.4): every test in one place. The HSK simulation (the written HSK 3.0 paper, run_view.dart),
/// the HSKK mock test (hskk.dart) and the realm tests (placement and the tribulation, behind the realm sheet).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/bct_rank.dart';
import '../app/hskk.dart' show hkPaper;
import '../app/paper.dart' show paperShape;
import 'hskk.dart' show hkMockMin, hkKindShort;
import '../engine/learn.dart';
import '../i18n/l10.dart';
import 'bct_tower.dart' show openRankPath;
import 'exam_date.dart' show bctExamPill, openBctExamSheet;
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'niaga.dart' show ledgerDays;
import 'splash.dart';
import 'theme.dart';
import 'widgets.dart';

class ExamScreen extends StatefulWidget {
  const ExamScreen({super.key});
  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  final _scroll = ScrollController();
  int _top = app.scrollTop;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final lm = app.lm;
    if (_top != app.scrollTop) {
      _top = app.scrollTop;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) scrollSoft(_scroll, 0, motion(context, 280), curve: Curves.easeOutCubic);
      });
    }
    final bottom = MediaQuery.paddingOf(context).bottom + 10 + 64 + 18;
    // the last written simulation at this level, and the last HSKK mock
    final hsk = [
      for (final m in lm.mocks)
        if (m.length > 3 && m[1] == app.level) m,
    ];
    final hskLast = hsk.isEmpty ? null : '${hsk.last[2]}/${hsk.last[3]}';
    final hk = app.spkLog.mocks;
    final hasBct = (app.lm.bct?.of('a').length ?? 0) >= 70 || (app.lm.bct?.of('b').length ?? 0) >= 150;
    // the latest results of both mock tests together, newest first
    final recent = <({num at, String name, String score})>[
      for (final m in lm.mocks)
        if (m.length > 3)
          (
            at: m[0] as num,
            name: m[1] >= 101 ? (m[1] == 101 ? t.exBctA : t.exBctB) : '${t.exHsk} · HSK ${m[1]}',
            score: '${m[2]}/${m[3]}',
          ),
      for (final m in hk)
        (at: m[0] as num, name: '${t.exHskk} · ${_hkName((m[1] as num).toInt())}', score: '${m[2]}/100'),
    ]..sort((a, b) => b.at.compareTo(a.at));
    final hskCard = _ExamCard(
      seal: '考',
      tone: Pastel.sky,
      title: t.exHsk,
      sub: '${t.exHskD} · HSK ${app.level}',
      foot: hskLast == null ? t.exNone : t.hkLast(hskLast),
      onTap: () {
        app.mockMode = true;
        app.mockPick = 'hsk';
        app.go('quiz');
      },
    );
    final bctCard = _ExamCard(
      seal: '商',
      tone: Pastel.mint,
      title: t.exBct,
      sub: t.exBctD,
      foot: _bctLast() ?? t.exNone,
      onTap: () {
        app.mockMode = true;
        app.mockPick = 'bct';
        app.mockSec = null;
        app.go('quiz');
      },
    );
    final hskWorld = !app.bctMode;
    // HSK world (Josh, alpha-64): one pill picks the test, the hero under it changes; BCT world: its own hero
    final Widget? hero = hskWorld
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegPill(
                items: [t.exHsk, t.exHskk, t.btT],
                selected: _exTab,
                height: 38,
                label: t.exPick,
                onSelect: (i) => setState(() => _exTab = i),
              ),
              const SizedBox(height: 12),
              AnimatedSwitcher(
                duration: motion(context, 220),
                reverseDuration: Duration.zero,
                layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
                child: KeyedSubtree(
                  key: ValueKey(_exTab),
                  child: switch (_exTab) {
                    1 => const _HskkHero(),
                    2 => const _BreakHero(),
                    _ => app.level <= 6 ? _MockHero(onStart: hskCard.onTap!) : hskCard,
                  },
                ),
              ),
            ],
          )
        : (hasBct ? _BctHero(onStart: bctCard.onTap!) : null);
    // v14 · hidup: the HSK side gets the progress card (solid words by week, simulations, accuracy by day)
    final Widget? chart = hskWorld ? const _ProgressCard() : (hasBct ? const _BctProgressCard() : null);
    final cards = <Widget>[
      ?hero,
      ?chart,
      if (!hskWorld) ...[if (hasBct) const _RankCard(), if (!hasBct) bctCard],
    ];
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(16, 30, 16, bottom),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ScreenTitle(title: hskWorld ? t.exTitle : t.exTitleBct, sub: hskWorld ? t.exSub : t.exSubBct),
                const SizedBox(height: 16),
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Rise(math.min(4, i + 1), child: cards[i]),
                ],
                if (recent.isNotEmpty) ...[
                  SecTitle(t.exHist),
                  Paper(
                    radius: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Column(
                      children: [
                        for (var i = 0; i < recent.length && i < 5; i++) ...[
                          if (i > 0) Divider(height: 1, thickness: 1, color: p.line),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        recent[i].name,
                                        style: F.s(14.5, w: FontWeight.w600, c: p.fg),
                                      ),
                                      Text(app.dateS(app.tDate(recent[i].at)), style: F.s(12.5, c: p.mute)),
                                    ],
                                  ),
                                ),
                                Text(
                                  recent[i].score,
                                  style: F.s(17, w: FontWeight.w300, c: p.fg, feat: F.tab),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// the latest BCT result, A or B
String? _bctLast() {
  final x = [
    for (final m in app.lm.mocks)
      if (m.length > 3 && m[1] >= 101) m,
  ]..sort((a, b) => (a[0] as num).compareTo(b[0] as num));
  return x.isEmpty ? null : app.t.hkLast('${x.last[2]}/${x.last[3]}');
}

String _hkName(int lv) => switch (lv) {
  1 => app.t.hkL1,
  2 => app.t.hkL2,
  _ => app.t.hkL3,
};

/// a test on paper (prototype): its hanzi on a pastel square, its name and line, a lock or a chevron, and under it,
/// when given, a bar with its two ends written
class _ExamCard extends StatelessWidget {
  final String seal, title, sub;
  final String? foot;
  final Pastel tone;
  final VoidCallback? onTap;
  final bool locked;
  final double? bar;
  final (String, String)? ends;
  final Color? barColor;
  const _ExamCard({
    required this.seal,
    required this.tone,
    required this.title,
    required this.sub,
    this.foot,
    this.onTap,
    this.locked = false,
    this.bar,
    this.ends,
    this.barColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final (bg, ink) = pastelOf(p, tone);
    return Press(
      onTap: onTap,
      scale: .97,
      ripple: 24,
      label: '$title. $sub${foot != null ? '. $foot' : ''}',
      child: Paper(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                  alignment: Alignment.center,
                  child: Text(
                    seal,
                    textScaler: TextScaler.noScaling,
                    style: F.s(18, family: F.hz, c: ink, w: FontWeight.w700, h: 1),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: F.s(15.5, w: FontWeight.w600, c: p.fg),
                      ),
                      const SizedBox(height: 2),
                      Text(sub, style: F.s(12.5, c: p.soft, h: 1.35)),
                      if (foot != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          foot!,
                          style: F.s(12, w: FontWeight.w600, c: p.mute),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (onTap != null || locked)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Icon2(locked ? I.lock : I.chevRight, size: 16, color: p.mute, width: 2.2),
                  ),
              ],
            ),
            if (bar != null) ...[
              const SizedBox(height: 14),
              FillBar(value: bar!, height: 7, color: barColor),
              if (ends != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      ends!.$1,
                      style: F.s(12, c: p.soft, feat: F.tab),
                    ),
                    const Spacer(),
                    Text(
                      ends!.$2,
                      style: F.s(12, c: p.soft, feat: F.tab),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// the breakthrough (雷劫): when it opens (圆满, 80 %) and where the realm stands now; the realm sheet holds the tests
int _exTab = 0; // the Ujian pill, kept while the app runs (not stored)

/// the BCT rank exam: its paper and its words, as a bar of the words
class _RankCard extends StatelessWidget {
  const _RankCard();
  @override
  Widget build(BuildContext context) {
    final t = app.t;
    final i = app.bctInfo;
    if (i.top) {
      return _ExamCard(seal: '升', tone: Pastel.sky, title: t.exRankTop, sub: t.brTop);
    }
    final next = i.rank + 1;
    final need = BctRank.thr[next];
    final book = BctRank.paper[next].isEmpty ? 'a' : BctRank.paper[next];
    final cut = (BctRank.cut[math.max(1, next)] * 100).round();
    return _ExamCard(
      seal: '升',
      tone: Pastel.sky,
      title: t.exRankT(BctRank.names[next]),
      sub: t.exRankNeed(app.fmt(need), book.toUpperCase(), cut),
      locked: i.solid < need,
      bar: (i.solid / math.max(1, need)).clamp(0.0, 1.0),
      barColor: bctSeal[0],
      ends: (t.bwCount(app.fmt(i.solid)), t.bwCount(app.fmt(need))),
      onTap: () => openRankPath(context),
    );
  }
}

/// the same card in the BCT world, from what is already kept: the rank tower as five pillars (where the solid words
/// stand), the practice papers against the next rank's pass line, and the ledger's 14 days
class _BctProgressCard extends StatefulWidget {
  const _BctProgressCard();
  @override
  State<_BctProgressCard> createState() => _BctProgressCardState();
}

int _bprgTab = 0;

class _BctProgressCardState extends State<_BctProgressCard> {
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final i = app.bctInfo;
    final next = i.top ? i.rank : i.rank + 1;
    final book = BctRank.paper[next].isEmpty ? 'a' : BctRank.paper[next];
    final cut = (BctRank.cut[math.max(1, next)] * 100).round();
    final lv = book == 'b' ? 102 : 101;
    final all = [
      for (final m in app.lm.mocks)
        if (m.length > 3 && m[1] == lv && !(m.length > 6 && m[6] == 1)) m,
    ];
    final mocks = all.length > 8 ? all.sublist(all.length - 8) : all;
    final mk = [for (final m in mocks) (m[2] as num) / math.max(1, m[3] as num) * 100];
    final days = ledgerDays();
    final ins = days.fold<int>(0, (a, d) => a + d.$1), outs = days.fold<int>(0, (a, d) => a + d.$2);
    final now = DateTime.now();
    final Widget chart;
    final String line;
    Widget empty(String s) => SizedBox(
      height: 150,
      child: Center(
        child: Text(
          s,
          textAlign: TextAlign.center,
          style: F.s(13, c: p.soft, h: 1.4),
        ),
      ),
    );
    switch (_bprgTab) {
      case 1:
        chart = mk.isEmpty
            ? empty(t.prgNoMock)
            : TrendChart(
                values: mk,
                labels: [for (final m in mocks) app.dateS(app.tDate(m[0] as num))],
                color: bctSeal[0],
                pass: cut.toDouble(),
                passLabel: t.exRankLine(cut),
                maxY: 100,
                fmt: (v) => '${v.round()}',
                semantics: '${t.prgMock} BCT ${book.toUpperCase()}: ${mk.map((v) => v.round()).join(', ')}',
              );
        line = mk.isEmpty ? '' : t.prgMockLine('${mk.last.round()}', all.length);
      case 2:
        chart = ins + outs == 0
            ? empty(t.prgNoLedger)
            : TrendChart(
                values: [for (final d in days) d.$1.toDouble()],
                labels: [
                  for (var k = 0; k < days.length; k++)
                    k == days.length - 1 ? t.prgNow : app.dateS(now.subtract(Duration(days: days.length - 1 - k))),
                ],
                color: p.good,
                bars: true,
                fmt: (v) => '+${v.round()}',
                semantics: '${t.ldT}: ${days.map((d) => '+${d.$1} −${d.$2}').join(', ')}',
              );
        line = ins + outs == 0 ? '' : t.prgLedgerLine(app.fmt(ins), app.fmt(outs));
      default:
        chart = const _RankPillars();
        line = i.top
            ? t.brTop
            : i.waitExam
            ? t.brExam(i.examBook.toUpperCase())
            : t.prgRankLine(app.fmt(i.toNext), BctRank.names[next]);
    }
    return Paper(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.prgT,
            style: F.s(20, family: F.news, w: FontWeight.w500, c: p.fg),
          ),
          const SizedBox(height: 12),
          SegPill(
            items: [t.prgRank, t.prgMock, t.prgLedger],
            selected: _bprgTab,
            height: 34,
            label: t.prgT,
            onSelect: (k) => setState(() => _bprgTab = k),
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: motion(context, 220),
            reverseDuration: Duration.zero,
            layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
            child: KeyedSubtree(key: ValueKey(_bprgTab), child: chart),
          ),
          if (line.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              line,
              style: F.s(12.5, c: p.soft, h: 1.4, feat: F.tab),
            ),
          ],
        ],
      ),
    );
  }
}

/// the five ranks as pillars that rise like the tower's floors: passed ranks full, the current one filled to where
/// its solid words stand, a later one shows words already gathered for it in a lighter fill
class _RankPillars extends StatelessWidget {
  const _RankPillars();
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final i = app.bctInfo;
    double fill(int r) {
      if (r < i.rank) return 1;
      final lo = BctRank.thr[r], hi = BctRank.thr[r + 1];
      return ((i.solid - lo) / math.max(1, hi - lo)).clamp(0.0, 1.0);
    }

    return Semantics(
      label:
          '${t.prgRank}: ${BctRank.names[i.rank]}, ${t.brWords(app.fmt(i.solid), app.fmt(BctRank.thr[math.min(i.rank + 1, BctRank.thr.length - 1)]))}',
      excludeSemantics: true,
      child: SizedBox(
        height: 150,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: motion(context, 900),
          curve: Curves.easeOutCubic,
          builder: (c, k, _) => Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var r = 0; r < BctRank.names.length; r++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (r == i.rank)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                app.fmt((i.solid * k).round()),
                                maxLines: 1,
                                style: F.s(12, w: FontWeight.w700, c: p.fg, feat: F.tab),
                              ),
                            ),
                          ),
                        SizedBox(
                          height: 46.0 + r * 15,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: p.sunk.withValues(alpha: .7),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: r == i.rank ? th.acc : p.line, width: r == i.rank ? 1.4 : 1),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: FractionallySizedBox(
                                  heightFactor: fill(r) * k,
                                  widthFactor: 1,
                                  child: ColoredBox(
                                    color: r < i.rank
                                        ? bctSeal[0]
                                        : r == i.rank
                                        ? th.acc
                                        : th.acc.withValues(alpha: .4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            BctRank.names[r],
                            maxLines: 1,
                            style: F.s(15, family: F.brush, c: r <= i.rank ? p.fg : p.soft, h: 1.1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// v14 · hidup (Josh: "the Tests tab lacks a picture of the progress"): one card, three charts that draw
/// themselves: the level's solid words week by week (with the next two weeks dashed at the current pace and when
/// 圆满 is expected), the simulations against the pass mark, and accuracy day by day
class _ProgressCard extends StatefulWidget {
  const _ProgressCard();
  @override
  State<_ProgressCard> createState() => _ProgressCardState();
}

int _prgTab = 0;

class _ProgressCardState extends State<_ProgressCard> {
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final lm = app.lm;
    final l = lm.progressLevel();
    final tr = app.memo('trend$l', () => lm.solidTrend(l));
    final total = app.by(l).length;
    final fc = app.memo('forecast', lm.forecast);
    final rate = (fc?['rate'] as num?)?.toDouble() ?? 0;
    final dFull = (fc?['dFull'] as num?)?.toInt();
    final now = DateTime.now();
    final wk = tr.length > 1 ? tr.last - tr[tr.length - 2] : 0;
    final mocks = [
      for (final m in lm.mocks)
        if (m.length > 3 && m[1] == app.level.clamp(1, 6)) m,
    ];
    final mk = [
      for (final m in mocks.length > 8 ? mocks.sublist(mocks.length - 8) : mocks)
        (m[2] as num) / math.max(1, m[3] as num) * 100,
    ];
    final acc = app.memo('acc14', lm.dailyAcc);
    final days = acc.where((d) => d.$2 > 0).length;
    final sumOk = acc.fold<int>(0, (a, d) => a + d.$1), sumAll = acc.fold<int>(0, (a, d) => a + d.$2);
    String wkLabel(int i) =>
        i == tr.length - 1 ? t.prgNow : app.dateS(now.subtract(Duration(days: 7 * (tr.length - 1 - i))));
    final Widget chart;
    final String line;
    switch (_prgTab) {
      case 1:
        chart = mk.isEmpty
            ? SizedBox(
                height: 150,
                child: Center(
                  child: Text(
                    t.prgNoMock,
                    textAlign: TextAlign.center,
                    style: F.s(13, c: p.soft, h: 1.4),
                  ),
                ),
              )
            : TrendChart(
                values: mk,
                labels: [
                  for (final m in mocks.length > 8 ? mocks.sublist(mocks.length - 8) : mocks)
                    app.dateS(app.tDate(m[0] as num)),
                ],
                color: th.acc,
                pass: 60,
                passLabel: t.exPassLine,
                maxY: 100,
                fmt: (v) => '${v.round()}',
                semantics: '${t.prgMock}: ${mk.map((v) => v.round()).join(', ')}',
              );
        line = mk.isEmpty ? '' : t.prgMockLine('${mk.last.round()}', mocks.length);
      case 2:
        chart = sumAll == 0
            ? SizedBox(
                height: 150,
                child: Center(
                  child: Text(t.prgNoAcc, style: F.s(13, c: p.soft)),
                ),
              )
            : TrendChart(
                values: [for (final d in acc) d.$2 == 0 ? 0.0 : 100.0 * d.$1 / d.$2],
                labels: [
                  for (var i = 0; i < acc.length; i++)
                    i == acc.length - 1 ? t.prgNow : app.dateS(now.subtract(Duration(days: acc.length - 1 - i))),
                ],
                color: p.good,
                bars: true,
                maxY: 100,
                fmt: (v) => '${v.round()}%',
                semantics:
                    '${t.prgAcc}: ${acc.map((d) => d.$2 == 0 ? '-' : '${(100 * d.$1 / d.$2).round()}%').join(', ')}',
              );
        line = sumAll == 0 ? '' : t.prgAccLine((100 * sumOk / sumAll).round(), days);
      default:
        chart = TrendChart(
          values: [for (final v in tr) v.toDouble()],
          labels: [for (var i = 0; i < tr.length; i++) wkLabel(i)],
          proj: rate > 0 ? [tr.last + rate * 7, tr.last + rate * 14] : const [],
          color: th.acc,
          fmt: (v) => app.fmt(v.round()),
          semantics: '${t.prgSolid}: ${tr.join(', ')}',
        );
        line =
            '${t.prgSolidLine(app.fmt(tr.last), app.fmt(total), l)}${dFull != null ? ' · ${t.prgEta(app.dateS(now.add(Duration(days: dFull))))}' : ''}';
    }
    return Paper(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t.prgT,
                  style: F.s(20, family: F.news, w: FontWeight.w500, c: p.fg),
                ),
              ),
              if (wk > 0) SoftPill('↑ ${t.prgWeek(app.fmt(wk))}', bg: p.sky.mint, ink: p.sky.mintInk),
            ],
          ),
          const SizedBox(height: 12),
          SegPill(
            items: [t.prgSolid, t.prgMock, t.prgAcc],
            selected: _prgTab,
            height: 34,
            label: t.prgT,
            onSelect: (i) => setState(() => _prgTab = i),
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: motion(context, 220),
            reverseDuration: Duration.zero,
            layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
            child: KeyedSubtree(key: ValueKey(_prgTab), child: chart),
          ),
          if (line.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              line,
              style: F.s(12.5, c: p.soft, h: 1.4, feat: F.tab),
            ),
          ],
        ],
      ),
    );
  }
}

/// the realm's way to the breakthrough as four stages (初 中 后 圆, wide as their share), filled to [pct] with a marker
/// where it stands, and when 圆满 is expected
class _StagePath extends StatelessWidget {
  final int pct;
  const _StagePath({required this.pct});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    const cuts = [0, 25, 50, 80, 100], names = ['初', '中', '后', '圆'];
    final fc = app.memo('forecast', app.lm.forecast);
    final dFull = (fc?['dFull'] as num?)?.toInt();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: pct.clamp(0, 100).toDouble()),
          duration: motion(context, 900),
          curve: Curves.easeOutCubic,
          builder: (c, v, _) => Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  flex: cuts[i + 1] - cuts[i],
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(
                          height: 8,
                          child: Stack(
                            children: [
                              Positioned.fill(child: ColoredBox(color: p.fgA(.10))),
                              FractionallySizedBox(
                                widthFactor: ((v - cuts[i]) / (cuts[i + 1] - cuts[i])).clamp(0.0, 1.0),
                                heightFactor: 1,
                                child: ColoredBox(color: i == 3 ? p.sky.goldBar : th.acc),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        names[i],
                        style: F.s(12.5, family: F.hz, w: FontWeight.w700, c: v >= cuts[i] ? p.fg : p.soft),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Text(
              '$pct%',
              style: F.s(12, w: FontWeight.w700, c: p.fg, feat: F.tab),
            ),
            const Spacer(),
            Text(
              dFull != null ? t.prgEta(app.dateS(DateTime.now().add(Duration(days: dFull)))) : '圆满 80%',
              style: F.s(12, c: p.soft, feat: F.tab),
            ),
          ],
        ),
      ],
    );
  }
}

/// v14: the simulation of your level: a readiness ring (the share of the level's words you would recall now), the
/// weakest part of the last simulation, the parts with their minutes, a Start that grows into the simulation, and the
/// last simulations as a line that draws itself, with the pass mark at 60.
class _MockHero extends StatelessWidget {
  final VoidCallback onStart;
  const _MockHero({required this.onStart});

  static int ready(int L) => app.memo('ready$L', () {
    final lm = app.lm;
    final t = lm.now();
    final words = app.by(L);
    if (words.isEmpty) return 0;
    var sum = 0.0;
    for (final d in words) {
      final e = lm.mem[d.id];
      if (e != null) sum += lm.rEff(d.id, e, t);
    }
    return (100 * sum / words.length).round();
  });

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final L = app.level.clamp(1, 6);
    final paper = paperShape(L);
    final mocks = [
      for (final m in app.lm.mocks)
        if (m.length > 3 && m[1] == L) m,
    ];
    String? weak;
    if (mocks.isNotEmpty && mocks.last.length > 4 && mocks.last[4] is List) {
      final parts = mocks.last[4] as List;
      var lo = 101;
      for (var i = 0; i < parts.length && i < 3; i++) {
        final v = parts[i];
        if (v is num && v < lo && paper.n[i] > 0) {
          lo = v.toInt();
          weak = L10.text(t.partN[LM.mockSections[i]]);
        }
      }
    }
    final rd = ready(L);
    const tones = [Pastel.lav, Pastel.pea, Pastel.mint];
    const zh = {'listen': '听力', 'read': '阅读', 'write': '书写'};
    return Paper(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(18, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _ReadyRing(value: rd, color: th.acc, track: p.sunk, label: t.exReadyL),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        t.exSim(L),
                        style: F.s(17, w: FontWeight.w600, c: p.fg, h: 1.2),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Rich(weak != null ? t.exWeak2(rd, weak) : t.exReadyLine(rd), style: F.s(13, c: p.soft, h: 1.35)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // v14 · hidup: how ready each section is now (listening = sound, reading = meaning, writing = recall)
          Builder(
            builder: (c) {
              final sk = app.memo('skr$L', () => app.lm.skillReady(L));
              const key = {'listen': 's', 'read': 'm', 'write': 'f'};
              final secs = [
                for (var i = 0; i < 3; i++)
                  if (paper.n[i] > 0) i,
              ];
              int val(int i) => sk[key[LM.mockSections[i]]] ?? 0;
              var lo = secs.isEmpty ? -1 : secs.reduce((a, b) => val(b) < val(a) ? b : a);
              // the weakest is named only when it really trails (3 points or more behind the best)
              if (lo >= 0 && secs.map(val).reduce(math.max) - val(lo) < 3) lo = -1;
              return Row(
                children: [
                  for (final i in secs) ...[
                    if (i != secs.first) const SizedBox(width: 8),
                    Expanded(
                      child: Builder(
                        builder: (c) {
                          final (bg, ink) = pastelOf(p, tones[i]);
                          final sec = LM.mockSections[i];
                          final v = sk[key[sec]] ?? 0;
                          return Semantics(
                            label: '${L10.text(t.partN[sec])}: $v%, ${t.exQs(paper.n[i])}',
                            child: ExcludeSemantics(
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: i == lo && secs.length > 1
                                      ? Border.all(color: ink.withValues(alpha: .6), width: 1.4)
                                      : null,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // with large text the pair shrinks to fit instead of overflowing
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            zh[sec] ?? '',
                                            style: F.s(13, family: F.hz, w: FontWeight.w700, c: ink),
                                          ),
                                          const SizedBox(width: 8),
                                          RollNum(
                                            v,
                                            format: (x) => '$x%',
                                            style: F.s(14, w: FontWeight.w700, c: ink, feat: F.tab),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    FillBar(value: v / 100, color: ink, track: ink.withValues(alpha: .18), height: 4),
                                    const SizedBox(height: 5),
                                    Text(
                                      i == lo && secs.length > 1 ? t.elWeakTag : t.exQs(paper.n[i]),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: F.s(
                                        11.5,
                                        w: i == lo && secs.length > 1 ? FontWeight.w700 : FontWeight.w500,
                                        c: ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(t.exMin(paper.min.fold<int>(0, (a, b) => a + b)), style: F.s(12, c: p.soft)),
          ),
          const SizedBox(height: 10),
          GoBtn(label: t.exStart, onTap: onStart, wide: true, icon: I.chevRight),
        ],
      ),
    );
  }
}

/// one part of a hero's paper: its Chinese name, a number beside it, a short line under it
class _Part {
  final String zh, n, sub;
  final Pastel tone;
  const _Part(this.zh, this.n, this.sub, this.tone);
}

/// the frame the three Ujian heroes share (the HSK simulation's look): a ring and a title, the paper's parts as
/// pastel tiles, the minutes, one wide button
class _HeroFrame extends StatelessWidget {
  final Widget ring;
  final String title;
  final Widget line;
  final List<_Part> parts;
  final String? foot;
  final Widget? extra;
  final Widget button;
  const _HeroFrame({
    this.extra,
    required this.ring,
    required this.title,
    required this.line,
    required this.parts,
    this.foot,
    required this.button,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    Widget tile(_Part x) {
      final (bg, ink) = pastelOf(p, x.tone);
      return Semantics(
        label: '${x.zh} ${x.sub}, ${x.n}',
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        x.zh,
                        style: F.s(13, family: F.hz, w: FontWeight.w700, c: ink),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        x.n,
                        style: F.s(14, w: FontWeight.w700, c: ink, feat: F.tab),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  x.sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: F.s(11.5, w: FontWeight.w500, c: ink),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final rows = <List<_Part>>[
      for (var i = 0; i < parts.length; i += 3) parts.sublist(i, math.min(parts.length, i + 3)),
    ];
    return Paper(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(18, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ring,
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: F.s(17, w: FontWeight.w600, c: p.fg, h: 1.2),
                      ),
                    ),
                    const SizedBox(height: 4),
                    line,
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: i < rows[r].length ? tile(rows[r][i]) : const SizedBox.shrink()),
                ],
              ],
            ),
          ],
          if (extra != null) ...[const SizedBox(height: 14), extra!],
          if (foot != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Text(foot!, style: F.s(12, c: p.soft)),
            ),
          ],
          const SizedBox(height: 10),
          button,
        ],
      ),
    );
  }
}

/// the HSKK mock of the level you have opened: the last score as the ring, the real paper's parts
class _HskkHero extends StatelessWidget {
  const _HskkHero();
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final t = app.t;
    final lv = app.hkLv.clamp(1, app.hkOpenTo);
    final last = [
      for (final m in app.spkLog.mocks)
        if (m.length > 2 && m[1] == lv) (m[2] as num).toInt(),
    ];
    const zh = {'r': '听后重复', 'x': '听后重复', 'a': '听后回答', 's': '听后复述', 't': '朗读', 'q': '回答问题'};
    const tones = [Pastel.lav, Pastel.pea, Pastel.mint];
    final paper = hkPaper(lv);
    final p = th.p;
    return _HeroFrame(
      ring: _ReadyRing(
        value: last.isEmpty ? 0 : last.last,
        center: last.isEmpty ? '–' : null,
        color: th.acc,
        track: p.sunk,
        label: t.exScoreL,
      ),
      title: '${t.exHskk} ${_hkName(lv)}',
      line: Text(last.isEmpty ? t.exHkFirst : t.exHkLast(last.last), style: F.s(13, c: p.soft, h: 1.35)),
      parts: [
        for (var i = 0; i < paper.length; i++)
          _Part(zh[paper[i].$1] ?? '', '${paper[i].$2}', hkKindShort(paper[i].$1), tones[i % 3]),
      ],
      foot: t.exMin(hkMockMin(lv)),
      button: GoBtn(label: t.exStart, wide: true, icon: I.chevRight, onTap: () => app.startHk(lv, mock: true)),
    );
  }
}

/// the breakthrough (雷劫) of your realm: the way to 圆满 as the ring, its strikes as tiles; Start once it is open,
/// otherwise what it still needs. 凡人 gets the placement test the same way.
class _BreakHero extends StatelessWidget {
  const _BreakHero();
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final lm = app.lm;
    final r = lm.realm();
    final pct = app.realmPct(r);
    final mk = lm.makeupOpen();
    final open = r > 0 && lm.btOpen();
    final l = mk ? 6 : lm.realmLevel(math.max(1, r));
    const tones = [Pastel.lav, Pastel.pea, Pastel.mint, Pastel.sky];
    final strikes = LM.strikes.where((s) => (!s.band || l >= 7) && (!s.tts || app.ttsOK)).toList();
    void go() => app.openRealm?.call(context);
    return _HeroFrame(
      ring: _ReadyRing(value: pct, color: p.sky.goldBar, track: p.sunk, label: '圆满'),
      title: r == 0 ? t.exRealm : t.btT,
      line: Text(r == 0 ? t.exRealmD : (open ? t.stOpen : t.exBreakLine(pct)), style: F.s(13, c: p.soft, h: 1.35)),
      parts: [
        for (var i = 0; i < strikes.length; i++)
          _Part(strikes[i].hz, '${strikes[i].n}', L10.text(t.strike[strikes[i].k]), tones[i % 4]),
      ],
      extra: r == 0 ? null : _StagePath(pct: pct),
      foot: r == 0 ? null : '${t.exQs(strikes.fold<int>(0, (a, s) => a + s.n))} · ${(LM.cutOf(l) * 100).round()}%',
      button: r == 0 || open
          ? GoBtn(label: r == 0 ? t.exRealm : t.exBtGo, wide: true, icon: I.chevRight, onTap: go)
          : GoBtn(label: t.exBtSee, wide: true, icon: I.lock, color: p.sunk, onTap: go),
    );
  }
}

/// a ring that fills to the readiness, the number in the middle
class _ReadyRing extends StatelessWidget {
  final int value;
  final Color color, track;
  final String label;
  final String? center; // in place of the number (nothing measured yet)
  const _ReadyRing({required this.value, required this.color, required this.track, required this.label, this.center});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    return Semantics(
      label: '$value% $label',
      child: SizedBox.square(
        dimension: 90,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value / 100),
          duration: motion(context, 1100),
          curve: Curves.easeOutCubic,
          builder: (c, v, _) => CustomPaint(
            painter: _RingP(v, color, track),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    center ?? '${(v * 100).round()}',
                    textScaler: TextScaler.noScaling,
                    style: F.s(30, w: FontWeight.w300, c: p.fg, feat: F.tab, h: 1, ls: -1),
                  ),
                  Text(
                    label,
                    textScaler: TextScaler.noScaling,
                    style: F.s(11, w: FontWeight.w600, c: p.soft),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingP extends CustomPainter {
  final double v;
  final Color c, track;
  _RingP(this.v, this.c, this.track);
  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromCircle(center: s.center(Offset.zero), radius: s.width / 2 - 5);
    final pt = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, pt..color = track);
    if (v > 0) canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, pt..color = c);
  }

  @override
  bool shouldRepaint(_RingP o) => o.v != v || o.c != c;
}

/// v14 Ujian BCT: the practice paper the next rank asks for (BCT A up to 主管, B after), a readiness ring (the share of
/// that book's words you would recall now), the rank exam as two conditions (solid words, a passed paper), and the
/// last papers of that book as a line with its pass mark.
class _BctHero extends StatelessWidget {
  final VoidCallback onStart;
  const _BctHero({required this.onStart});

  static int ready(String book) => app.memo('bctready$book', () {
    final ws = app.lm.bct?.wordsOf(book) ?? const [];
    if (ws.isEmpty) return 0;
    var sum = 0.0;
    for (final w in ws) {
      sum += app.bprog.recall(w.h);
    }
    return (100 * sum / ws.length).round();
  });

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final i = app.bctInfo;
    final next = i.top ? i.rank : i.rank + 1;
    final book = BctRank.paper[next].isEmpty ? 'a' : BctRank.paper[next];
    final lv = book == 'b' ? 102 : 101;
    final mocks = [
      for (final m in app.lm.mocks)
        if (m.length > 3 && m[1] == lv && !(m.length > 6 && m[6] == 1)) m,
    ];
    final pts = [
      for (final m in mocks.length > 8 ? mocks.sublist(mocks.length - 8) : mocks)
        (m[2] as num) / math.max(1, m[3] as num) * 100,
    ];
    final best = pts.isEmpty ? null : pts.reduce(math.max).round();
    const zh = {'listen': ('听力', Pastel.lav), 'read': ('阅读', Pastel.pea), 'write': ('书写', Pastel.mint)};
    final paper = paperShape(lv);
    return Paper(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(18, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _ReadyRing(value: ready(book), color: th.acc, track: p.sunk, label: t.exReadyL),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        book == 'b' ? t.exBctB : t.exBctA,
                        style: F.s(17, w: FontWeight.w600, c: p.fg, h: 1.2),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(best == null ? t.exBctStyle : t.exRankBest(best), style: F.s(13, c: p.soft, h: 1.35)),
                  ],
                ),
              ),
            ],
          ),
          ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var k = 0; k < 3; k++)
                  if (paper.n[k] > 0)
                    Builder(
                      builder: (c) {
                        final z = zh[LM.mockSections[k]]!;
                        final (bg, ink) = pastelOf(p, z.$2);
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '${z.$1} ',
                                  style: F.s(12, family: F.hz, w: FontWeight.w700, c: ink),
                                ),
                                TextSpan(text: t.exQs(paper.n[k])),
                              ],
                            ),
                            style: F.s(12, w: FontWeight.w600, c: ink),
                          ),
                        );
                      },
                    ),
              ],
            ),
          ],
          // the real exam's date (Josh, Dec 2026): a countdown pill, or a quiet link to set one
          const SizedBox(height: 12),
          Builder(
            builder: (c) {
              final ex = bctExamPill(c);
              final s = ex != null ? '${ex.text} ›' : '+ ${t.bxSetL}';
              return Align(
                alignment: Alignment.centerLeft,
                child: Press(
                  onTap: () => openBctExamSheet(context),
                  scale: .96,
                  label: ex?.text ?? t.bxSetL,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: ex?.bg ?? p.sunk,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(s, style: F.s(13, w: FontWeight.w700, c: ex?.ink ?? p.fg)),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          GoBtn(label: t.exStartBct, onTap: onStart, wide: true, icon: I.chevRight),
        ],
      ),
    );
  }
}
