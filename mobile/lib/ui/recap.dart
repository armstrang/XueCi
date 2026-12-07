/// Kilas balik / the look back (app/wrap.dart): a few cards swiped one by one: the days, the words, how right the
/// answers were, the simulations, what was earned, and one or two things to do now. A pill on Home opens the one
/// waiting (Monday: the week; the 1st: the month; January's first week: the year); the Soul Sea keeps them all.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../app/wrap.dart';
import '../data/reward_data.dart';
import '../data/words.dart' show Word;
import '../engine/learn.dart' show Json;
import 'focus.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'realm.dart' show AdviceList;
import 'share.dart' show drawRecap, openPngShare;
import 'rewards.dart' show RwBadge, openReward;
import 'stage.dart' show NoPager;
import 'theme.dart';
import 'widgets.dart';

/// the period's name: "1–7 Des", "Desember 2026", "2026"
String wrapName(Recap w) {
  final a = app.lm.dayDate(w.from), b = app.lm.dayDate(w.to);
  return switch (w.kind) {
    'year' => '${a.year}',
    'month' => DateFormat.yMMMM(app.intlLoc).format(a),
    _ => '${DateFormat.MMMd(app.intlLoc).format(a)} – ${DateFormat.MMMd(app.intlLoc).format(b)}',
  };
}

/// the pill on Home in place of the date while a look back waits
class WrapPill extends StatelessWidget {
  final Recap w;
  const WrapPill(this.w, {super.key});
  @override
  Widget build(BuildContext context) {
    final t = app.t;
    final label = switch (w.kind) {
      'year' => t.wrPillY(app.lm.dayDate(w.from).year),
      'month' => t.wrPillM,
      _ => t.wrPillW,
    };
    return SoftPill(
      '$label ›',
      label: label,
      onTap: () {
        app.recapOpen = w;
        app.wraps.markSeen(w);
        app.go('recap');
      },
    );
  }
}

class RecapScreen extends StatefulWidget {
  const RecapScreen({super.key});
  @override
  State<RecapScreen> createState() => _RecapState();
}

class _RecapState extends State<RecapScreen> {
  final _scroll = ScrollController();
  final _pages = PageController(viewportFraction: .9);
  int _i = 0;
  Recap? w = app.recapOpen;

  @override
  void dispose() {
    _scroll.dispose();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = app.t;
    final pad = MediaQuery.paddingOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final hp = math.max(16.0, (width - 680) / 2);
    final cur = w;
    if (cur == null) return _archive(context, hp, pad);
    final cards = _cards(context, cur);
    return Padding(
      padding: EdgeInsets.fromLTRB(0, pad.top + 10, 0, pad.bottom + 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: hp),
            child: Capsule(
              title: t.wrT,
              sub: wrapName(cur),
              onBack: app.recapOpen == null ? () => setState(() => w = null) : null,
              // share the look back as a picture (Josh, Dec 2026)
              trailing: [
                if (!cur.empty)
                  Press(
                    onTap: () => openPngShare(
                      context,
                      title: t.wrShareT,
                      png: drawRecap(cur, wrapName(cur)),
                      text: t.wrShareTxt(wrapName(cur)),
                      label: '${t.wrT} · ${wrapName(cur)}',
                    ),
                    scale: .92,
                    label: t.wrShareT,
                    child: SizedBox(
                      width: 46,
                      height: 46,
                      child: Center(child: Icon2(I.share, size: 21, color: Th.pal(context).skyInk().fg)),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: NoPager(
              child: PageView.builder(
                controller: _pages,
                itemCount: cards.length,
                onPageChanged: (i) {
                  Hx.tick();
                  setState(() => _i = i);
                },
                itemBuilder: (c, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Paper(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                    child: SingleChildScrollView(child: cards[i]),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            label: '${_i + 1} / ${cards.length}',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < cards.length; i++)
                  AnimatedContainer(
                    duration: motion(context, 220),
                    width: i == _i ? 18 : 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == _i ? Th.of(context).acc : Th.pal(context).skyInk().soft.withValues(alpha: .5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(t.wrSwipe, style: F.s(12, c: Th.pal(context).skyInk().soft)),
          ),
        ],
      ),
    );
  }

  Widget _archive(BuildContext context, double hp, EdgeInsets pad) {
    final p = Th.pal(context);
    final t = app.t;
    final all = app.memo('wrArch', app.wraps.archive);
    return Stack(
      children: [
        ListView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(hp, pad.top + 10, hp, pad.bottom + 96),
          children: [
            Capsule(title: t.wrArchive, sub: t.wrRowSub),
            if (all.isEmpty)
              Paper(
                child: Text(t.wrNoArch, style: F.s(14.5, c: p.soft, h: 1.45)),
              )
            else
              Paper(
                padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
                child: Column(
                  children: [
                    for (var i = 0; i < all.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: p.line),
                      Press(
                        onTap: () => setState(() {
                          w = all[i];
                          _i = 0;
                        }),
                        scale: .98,
                        label: '${_kindName(all[i])}, ${wrapName(all[i])}',
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      wrapName(all[i]),
                                      style: F.s(15.5, w: FontWeight.w700, c: p.fg),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${_kindName(all[i])} · ${t.wrLine(all[i].now['d'], all[i].now['a'])}',
                                      style: F.s(12.5, c: p.soft),
                                    ),
                                  ],
                                ),
                              ),
                              Icon2(I.chevRight, size: 17, color: p.soft),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
        FloatTitle(controller: _scroll, title: t.wrArchive),
      ],
    );
  }

  String _kindName(Recap w) => switch (w.kind) {
    'year' => app.t.wrYear,
    'month' => app.t.wrMonth,
    _ => app.t.wrWeek,
  };

  List<Widget> _cards(BuildContext context, Recap w) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final n = w.now, b = w.before;
    int v(Json? j, String k) => (j?[k] as num? ?? 0).toInt();
    Widget head(String zh, String title) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            zh,
            style: F.s(30, family: F.brush, c: th.acc, h: 1),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: F.s(21, family: F.news, w: FontWeight.w500, c: p.fg),
            ),
          ),
        ],
      ),
    );
    Widget big(String value, String unit) => Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value,
            style: F.s(52, w: FontWeight.w300, c: p.fg, feat: F.tab, ls: -1.5, h: 1),
          ),
          TextSpan(
            text: '  $unit',
            style: F.s(15, c: p.soft),
          ),
        ],
      ),
    );
    Widget line(String s) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Rich(s, style: F.s(15, c: p.fg, h: 1.4)),
    );
    Widget chart(List<Json> parts, String k) {
      if (parts.isEmpty) return const SizedBox.shrink();
      final vals = [for (final r in parts) (r[k] as num? ?? 0).toDouble()];
      final hi = vals.fold<double>(1, math.max);
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: SizedBox(
          height: 70,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final x in vals)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Container(
                      height: math.max(4, 66 * x / hi),
                      decoration: BoxDecoration(color: x > 0 ? th.acc : p.line, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    if (w.empty) {
      return [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            head('歇', t.wrEmptyT),
            Text(t.wrEmpty, style: F.s(15.5, c: p.fg, h: 1.45)),
            const SizedBox(height: 18),
            GoBtn(label: t.wrStart, wide: true, onTap: () => app.startSession(false, quick: true)),
          ],
        ),
      ];
    }
    final span = w.to - w.from + 1;
    final streak = app.memo('streak', app.lm.streak).days;
    final days = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        head('勤', t.wrDaysT),
        big(app.fmt(v(n, 'd')), t.wrOfDays(span)),
        line(t.wrMin(v(n, 'm'))),
        if (w.kind == 'week') line(t.wrStreak(streak)),
        if (b != null) line(t.wrVsDays(v(n, 'd') - v(b, 'd'))),
        chart(w.parts, 'd'),
      ],
    );
    final fd = [for (final id in (n['fd'] as List?) ?? const []) app.vocab.idx['$id']]
        .whereType<Word>()
        .take(3)
        .toList();
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        head('词', t.wrWordsT),
        big(app.fmt(v(n, 'so')), t.wrSolidU),
        line(t.wrNew(v(n, 'nw'))),
        if (fd.isNotEmpty) ...[
          line(t.wrFade((n['fd'] as List).length)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in fd)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: p.sunk, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    d.h,
                    style: F.s(18, family: F.hz, w: FontWeight.w600, c: p.fg),
                  ),
                ),
            ],
          ),
        ],
        chart(w.parts, 'so'),
      ],
    );
    int pct(Json? j) => v(j, 'a') == 0 ? -1 : (v(j, 'ok') / v(j, 'a') * 100).round();
    int skp(Json? j, String k) {
      final s = j?['sk'];
      if (s is! Map || s[k] is! List || ((s[k] as List)[1] as num) == 0) return -1;
      return (((s[k] as List)[0] as num) / ((s[k] as List)[1] as num) * 100).round();
    }

    final acc = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        head('准', t.wrAccT),
        big(pct(n) < 0 ? '–' : '${pct(n)}', '% · ${t.wrAnswers(v(n, 'a'))}'),
        if (b != null && pct(b) >= 0 && pct(n) >= 0) line(t.wrVsPts(pct(n) - pct(b))),
        const SizedBox(height: 12),
        for (final k in const ['m', 'f', 's'])
          if (skp(n, k) >= 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 82,
                    child: Text(app.skName(k), style: F.s(13.5, c: p.fg)),
                  ),
                  Expanded(
                    child: FillBar(value: skp(n, k) / 100, color: th.acc, height: 6),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 74,
                    child: Text(
                      '${skp(n, k)}%${b != null && skp(b, k) >= 0 ? ' (${skp(n, k) - skp(b, k) >= 0 ? '+' : ''}${skp(n, k) - skp(b, k)})' : ''}',
                      textAlign: TextAlign.right,
                      style: F.s(12.5, c: p.soft, feat: F.tab),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
    final sims = [
      for (final x in (n['sim'] as List?) ?? const [])
        if (x is List && x.length > 1) x,
    ];
    final bsims = [
      for (final x in (b?['sim'] as List?) ?? const [])
        if (x is List && x.length > 1) x,
    ];
    int best(List l) => l.isEmpty ? -1 : l.map((x) => (x[1] as num).toInt()).reduce(math.max);
    final sim = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        head('考', t.wrSimT),
        if (sims.isEmpty)
          Text(t.wrSimNone, style: F.s(15, c: p.soft, h: 1.45))
        else ...[
          big('${best(sims)}', '% · ${t.wrSimN(sims.length)}'),
          if (bsims.isNotEmpty) line(t.wrVsPts(best(sims) - best(bsims))),
        ],
      ],
    );
    final got = [
      for (final x in (n['rw'] as List?) ?? const [])
        if (rwById.containsKey('$x')) '$x',
    ];
    final ach = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        head('宝', t.wrRwT),
        if (got.isEmpty)
          Text(t.wrRwNone, style: F.s(15, c: p.soft, h: 1.45))
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final id in got)
                Press(
                  onTap: () => openReward(context, id),
                  scale: .95,
                  label: rwById[id]!.zh,
                  child: Column(
                    children: [
                      RwBadge(id, size: 74),
                      Text(
                        rwById[id]!.zh,
                        style: F.s(13, family: F.hz, w: FontWeight.w700, c: p.fg),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
    final adv = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        head('行', t.wrAdvT),
        const AdviceList(max: 2),
        const SizedBox(height: 16),
        Tonal(label: t.wrFinish, onTap: () => backFrom(context)),
      ],
    );
    return [days, words, acc, sim, ach, adv];
  }
}
