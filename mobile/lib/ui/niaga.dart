/// v14 商海, read the way a merchant reads an abacus: the 算盘 of trade (two beads above the beam worth five each,
/// five below worth one; the counted beads sit against the beam) with five rods in a cycle of trade, 本 capital → 时
/// time → 利 profit → 信 trust → 通 reach. Every rod is a share counted to tenths, worked out from the BCT progress
/// (`xc_bct`) and the rank alone: nothing new is stored. When the card opens the rods count one after another with a
/// light tick; a tap on a rod explains it with one thing to do; a bead pushed by the finger slides back to the real
/// number (once a toast: the abacus can't be talked round).
///
/// Under it the ledger (buku besar): the last 14 days, words that are solid and were last practised that day going in
/// (gold, up) and solid words that started to fade that day going out (down); slide along it to read each day.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app.dart';
import '../app/bct_rank.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'motion.dart';
import 'stage.dart';
import 'theme.dart';
import 'word_city.dart' show CityLayout, CityB, needFor60;

/// the five rods: share 0–1 and the number written under each
class NiagaVals {
  final List<double> r;
  final List<String> v;
  final int debt;
  const NiagaVals(this.r, this.v, this.debt);

  static NiagaVals of() => app.memo('niaga', () {
    final t = app.t;
    final bp = app.bprog;
    final i = app.bctInfo;
    final words = [...?app.lm.bct?.wordsOf('a'), ...?app.lm.bct?.wordsOf('b')];
    // 本 capital: solid words towards the next rank
    final next = i.top ? BctRank.thr.last : BctRank.thr[i.rank + 1];
    final capital = i.top ? 1.0 : (i.solid / math.max(1, next)).clamp(0.0, 1.0);
    // 时 time: words practised and not past their review; the ones past it are debt
    var seen = 0, due = 0, p14 = 0, s14 = 0, ans = 0, right = 0;
    final now = app.lm.now(), from = now - 14 * 1440;
    for (final w in words) {
      final j = bp.j[w.h];
      if (j == null) continue;
      seen++;
      if (bp.due(w.h)) due++;
      if (j[2] >= from) {
        p14++;
        if (bp.held(w.h)) s14++;
      }
      ans += j[3].toInt();
      right += j[4].toInt();
    }
    final time = seen == 0 ? 0.0 : 1 - due / seen;
    // 利 profit: of the words practised in 14 days, the share now solid
    final profit = p14 == 0 ? 0.0 : s14 / p14;
    // 信 trust: answers that were right
    final trust = ans == 0 ? 0.0 : right / ans;
    // 通 reach: buildings (topics) with 60 % of their words solid
    final by = <String, (int, int)>{};
    for (final w in words) {
      final k = '${w.b}|${w.s}';
      final c = by[k] ?? (0, 0);
      by[k] = (c.$1 + (bp.held(w.h) ? 1 : 0), c.$2 + 1);
    }
    final lit = by.values.where((c) => c.$1 >= (c.$2 * .6).ceil() && c.$2 > 0).length;
    final reach = by.isEmpty ? 0.0 : lit / by.length;
    return NiagaVals(
      [capital, time, profit, trust, reach],
      [
        '${app.fmt(i.solid)}/${app.fmt(next)}',
        t.abDebt(app.fmt(due)),
        t.abWords(app.fmt(s14)),
        '${(trust * 100).round()}%',
        '${app.fmt(lit)}/${app.fmt(by.length)}',
      ],
      due,
    );
  });
}

const _rodHz = ['本', '时', '利', '信', '通'];

class NiagaAbacus extends StatefulWidget {
  const NiagaAbacus({super.key});
  @override
  State<NiagaAbacus> createState() => _NiagaAbacusState();
}

class _NiagaAbacusState extends State<NiagaAbacus> with TickerProviderStateMixin {
  late final List<AnimationController> _rod = [for (var i = 0; i < 5; i++) AnimationController.unbounded(vsync: this)];
  late final List<AnimationController> _nudge = [
    for (var i = 0; i < 5; i++) AnimationController.unbounded(vsync: this),
  ];
  final _timers = <Timer>[];
  int _sel = -1;
  bool _counted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _count());
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    for (final c in [..._rod, ..._nudge]) {
      c.dispose();
    }
    super.dispose();
  }

  // the rods count one after another, a light tick for each
  void _count() {
    if (!mounted || _counted) return;
    _counted = true;
    final calm = calmOf(context);
    for (var i = 0; i < 5; i++) {
      if (calm) {
        _rod[i].value = 1;
        continue;
      }
      _timers.add(
        Timer(Duration(milliseconds: 120 + i * 140), () {
          if (!mounted) return;
          HapticFeedback.selectionClick();
          springTo(_rod[i], 1, const Spr(.46, .8));
        }),
      );
    }
  }

  void _bribe(int i, double dy, double travel) {
    _nudge[i].value = (_nudge[i].value - dy / travel).clamp(-1.2, 1.2);
  }

  void _letGo(int i) {
    springTo(_nudge[i], 0, Spr.bounce, calm: calmOf(context));
    if (app.note['sempoa'] != 1) {
      app.note['sempoa'] = 1;
      app.saveNote();
      app.toast(app.t.abNoBribe, 2800);
    }
  }

  // the panel follows the chosen rod; a swipe on it moves along the five
  int _panelOf(NiagaVals v) =>
      _sel >= 0 ? _sel : [for (var i = 0; i < 5; i++) i].reduce((a, b) => v.r[b] < v.r[a] ? b : a);

  void _pick(int i) {
    HapticFeedback.selectionClick();
    setState(() => _sel = (i + 5) % 5);
  }

  // what each rod asks for: cards, words waiting, a quiz, or the building closest to its 60 %
  void _go(int i) {
    switch (i) {
      case 1 || 2:
        app.bctPendingAct = 'review';
      case 3:
        app.bctPendingAct = 'quiz';
      case 4:
        final l = CityLayout.of(app.bctBook == 'b' ? 'b' : 'a');
        CityB? best;
        for (final b in l.b) {
          final need = needFor60(b);
          if (need > 0 && (best == null || need < needFor60(best))) best = b;
        }
        if (best != null) {
          app.bctPendingTopic = best.topic;
        } else {
          app.bctPendingAct = 'new';
        }
      default:
        app.bctPendingAct = 'new';
    }
    app.go('home');
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final vals = NiagaVals.of();
    final names = [t.ab0, t.ab1, t.ab2, t.ab3, t.ab4];
    final desc = [t.abD0, t.abD1, t.abD2, t.abD3, t.abD4];
    final advice = [t.abA0, vals.debt > 0 ? t.abA1(app.fmt(vals.debt)) : t.abA1ok, t.abA2, t.abA3, t.abA4];
    final order = [for (var i = 0; i < 5; i++) i];
    final weakest = order.reduce((a, b) => vals.r[b] < vals.r[a] ? b : a);
    final strongest = order.reduce((a, b) => vals.r[b] > vals.r[a] ? b : a);
    final k = _panelOf(vals);
    final wood = _Wood.of(p);
    final pct = [for (final r in vals.r) (r * 100).round()];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SecTitle(t.abT),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Text(t.abHint2, style: F.s(13.5, c: p.soft, h: 1.45)),
        ),
        Paper(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // the frame: dark wood around a pale board, the beam across, five rods
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: wood.frame),
                  boxShadow: sh([
                    BoxShadow(
                      color: wood.frame.last.withValues(alpha: .45),
                      offset: const Offset(0, 10),
                      blurRadius: 18,
                      spreadRadius: -10,
                    ),
                  ]),
                ),
                child: Container(
                  decoration: BoxDecoration(color: wood.board, borderRadius: BorderRadius.circular(6)),
                  child: LayoutBuilder(
                    builder: (c, bc) {
                      final w = bc.maxWidth;
                      const h = 176.0;
                      return NoPager(
                        child: SizedBox(
                          width: w,
                          height: h,
                          child: Row(
                            children: [
                              for (var i = 0; i < 5; i++)
                                Expanded(
                                  child: Semantics(
                                    button: true,
                                    selected: k == i,
                                    label: '${_rodHz[i]} ${names[i]}: ${pct[i]}/100, ${vals.v[i]}',
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => _pick(i),
                                      onVerticalDragUpdate: (d) => _bribe(i, d.delta.dy, 40),
                                      onVerticalDragEnd: (_) => _letGo(i),
                                      onVerticalDragCancel: () => _letGo(i),
                                      child: CustomPaint(
                                        size: Size(w / 5, h),
                                        painter: _RodP(
                                          digit: (vals.r[i] * 10).round(),
                                          t: _rod[i],
                                          nudge: _nudge[i],
                                          wood: wood,
                                          on: k == i,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (var i = 0; i < 5; i++)
                    Expanded(
                      child: ExcludeSemantics(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _pick(i),
                          child: Column(
                            children: [
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: _rodHz[i],
                                      locale: const Locale('zh', 'CN'),
                                      style: F.s(
                                        19,
                                        family: F.hz,
                                        w: FontWeight.w700,
                                        c: k == i ? p.sky.primary : p.fg,
                                      ),
                                    ),
                                    TextSpan(
                                      text: ' ${pct[i]}',
                                      style: F.s(12.5, w: FontWeight.w600, c: p.soft),
                                    ),
                                  ],
                                ),
                                style: F.s(12, feat: F.tab),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(names[i], maxLines: 1, style: F.s(11.5, c: p.mute)),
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
        const SizedBox(height: 12),
        // the chosen rod: its seal, what it is, how far, one thing to do; swipe for the next
        NoPager(
          child: GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() > 150) _pick(k + (v < 0 ? 1 : -1));
            },
            child: Paper(
              radius: 26,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: AnimatedSwitcher(
                duration: motion(context, 240),
                reverseDuration: Duration.zero,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(.04, 0), end: Offset.zero).animate(a),
                    child: child,
                  ),
                ),
                layoutBuilder: (cur, prev) => cur ?? const SizedBox(),
                child: Column(
                  key: ValueKey(k),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        SealTile(ch: _rodHz[k], colors: wood.seal, size: 56),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    names[k],
                                    style: F.s(17, w: FontWeight.w600, c: p.fg),
                                  ),
                                  if (k == weakest && vals.r[k] < 1)
                                    SoftPill(t.elWeakTag, bg: p.sky.pea, ink: p.sky.peaInk)
                                  else if (k == strongest && vals.r[k] > 0)
                                    SoftPill(t.elStrongTag, bg: p.sky.mint, ink: p.sky.mintInk),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${t.abFeeds(_rodHz[k], _rodHz[(k + 1) % 5])} · ${vals.v[k]}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: F.s(12.5, c: p.soft, feat: F.tab),
                              ),
                            ],
                          ),
                        ),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${pct[k]}',
                                style: F.s(34, w: FontWeight.w300, c: p.fg, ls: -1),
                              ),
                              TextSpan(
                                text: '/100',
                                style: F.s(12, c: p.soft),
                              ),
                            ],
                          ),
                          style: F.s(12, feat: F.tab),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(desc[k], style: F.s(13.5, c: p.soft, h: 1.45)),
                    const SizedBox(height: 10),
                    FillBar(value: vals.r[k], color: wood.bead[k == weakest ? 0 : 1], height: 7),
                    const SizedBox(height: 10),
                    Text(
                      advice[k],
                      style: F.s(14, w: FontWeight.w500, c: p.fg, h: 1.45),
                    ),
                    const SizedBox(height: 12),
                    GoBtn(label: t.abGo(_rodHz[k], names[k]), wide: true, icon: I.chevRight, onTap: () => _go(k)),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 5; i++)
                          Semantics(
                            button: true,
                            selected: i == k,
                            label: names[i],
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _pick(i),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 10),
                                child: AnimatedContainer(
                                  duration: motion(context, 220),
                                  curve: Curves.easeOutCubic,
                                  width: i == k ? 22 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: i == k ? p.fg.withValues(alpha: .7) : p.line,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// the abacus's woods and beads for the page's ink (paper by day, dark lacquer at night)
class _Wood {
  final List<Color> frame, seal;
  final Color board, beam, rod, idle, idleEdge, dot;
  final List<Color> bead; // counted: terracotta, then gold for the chosen rod
  const _Wood({
    required this.frame,
    required this.seal,
    required this.board,
    required this.beam,
    required this.rod,
    required this.idle,
    required this.idleEdge,
    required this.dot,
    required this.bead,
  });
  static _Wood of(Pal p) => p.dark
      ? const _Wood(
          frame: [Color(0xFF5A3524), Color(0xFF2E1910)],
          seal: [Color(0xFF8E3B2A), Color(0xFF55200F)],
          board: Color(0xFF221A16),
          beam: Color(0xFF4A2A1C),
          rod: Color(0xFF8A6A4E),
          idle: Color(0xFF5B4B3F),
          idleEdge: Color(0xFF3B3029),
          dot: Color(0xFFE0B25C),
          bead: [Color(0xFFD98A6E), Color(0xFFE5B55E)],
        )
      : const _Wood(
          frame: [Color(0xFF7A4630), Color(0xFF4A2618)],
          seal: [Color(0xFF8E3B2A), Color(0xFF5A1F12)],
          board: Color(0xFFFBF7F0),
          beam: Color(0xFF5E3424),
          rod: Color(0xFFB48C64),
          idle: Color(0xFFE3D6C4),
          idleEdge: Color(0xFFB9A58C),
          dot: Color(0xFFE0B25C),
          bead: [Color(0xFFC9705A), Color(0xFFD9A441)],
        );
}

/// one rod: two beads above the beam, five below; the counted ones against the beam; diamond beads like a real 算盘
class _RodP extends CustomPainter {
  final int digit;
  final AnimationController t, nudge;
  final _Wood wood;
  final bool on;
  _RodP({required this.digit, required this.t, required this.nudge, required this.wood, required this.on})
    : super(repaint: Listenable.merge([t, nudge]));

  @override
  void paint(Canvas c, Size s) {
    final cx = s.width / 2;
    const top = 4.0, beamY = 52.0, bot = 4.0;
    final bh = 16.0, bw = math.min(s.width * .86, 54.0);
    // the rod
    c.drawRect(Rect.fromLTWH(cx - 1, top, 2, s.height - top - bot), Paint()..color = wood.rod);
    // the beam, with a brass dot where the rod passes
    c.drawRect(Rect.fromLTWH(0, beamY - 4, s.width, 8), Paint()..color = wood.beam);
    c.drawRect(Rect.fromLTWH(0, beamY - 4, s.width, 1.2), Paint()..color = Colors.white.withValues(alpha: .14));
    c.drawCircle(Offset(cx, beamY), 2.2, Paint()..color = wood.dot);
    final up = digit ~/ 5, lo = digit % 5;
    final k = t.value.clamp(0.0, 1.2);
    final counted = up + lo;
    var order = 0; // beads count from the beam outwards: upper first, then lower
    double prog(int idx) => (k * (counted + .8) - idx).clamp(0.0, 1.0);
    final lit = on ? wood.bead[1] : wood.bead[0];
    void bead(double y, bool isOn) {
      final r = Rect.fromCenter(center: Offset(cx, y), width: bw, height: bh);
      // a bicone seen from the side: points left and right, flat top and bottom
      final path = Path()
        ..moveTo(r.left, r.center.dy)
        ..lineTo(r.left + bw * .26, r.top)
        ..lineTo(r.right - bw * .26, r.top)
        ..lineTo(r.right, r.center.dy)
        ..lineTo(r.right - bw * .26, r.bottom)
        ..lineTo(r.left + bw * .26, r.bottom)
        ..close();
      final base = isOn ? lit : wood.idle;
      c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(base, Colors.white, .28)!, base, Color.lerp(base, Colors.black, .22)!],
            stops: const [0, .48, 1],
          ).createShader(r),
      );
      // the waist where the two cones meet
      c.drawLine(
        Offset(r.left + 2, r.center.dy),
        Offset(r.right - 2, r.center.dy),
        Paint()
          ..color = Colors.black.withValues(alpha: .12)
          ..strokeWidth = 1,
      );
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = isOn ? Color.lerp(lit, Colors.black, .3)! : wood.idleEdge,
      );
    }

    // upper beads (worth five): resting at the top, counted ones pulled down to the beam
    for (var j = 0; j < 2; j++) {
      final rest = top + 2 + bh / 2 + j * (bh + 1);
      final atBeam = beamY - 5 - bh / 2 - (1 - j) * (bh + 1);
      final isOn = j >= 2 - up;
      final f = isOn ? prog(order++) : 0.0;
      bead(lerpD(rest, atBeam, f), isOn && f > .5);
    }
    // lower beads (worth one): resting at the bottom, counted ones pushed up to the beam; a finger's push moves the
    // first one not counted (and it slides back)
    final nd = nudge.value;
    for (var j = 0; j < 5; j++) {
      final atBeam = beamY + 5 + bh / 2 + j * (bh + 1);
      final rest = s.height - bot - 2 - bh / 2 - (4 - j) * (bh + 1);
      final isOn = j < lo;
      var f = isOn ? prog(order++) : 0.0;
      if (j == lo && nd > 0) f = nd.clamp(0.0, 1.0);
      if (j == lo - 1 && nd < 0) f = (f + nd).clamp(0.0, 1.0);
      bead(lerpD(rest, atBeam, f), isOn && f > .5);
    }
  }

  @override
  bool shouldRepaint(_RodP o) => o.digit != digit || o.wood != wood || o.on != on;
}

// ---------------------------------------------------------------- the ledger
class NiagaLedger extends StatefulWidget {
  const NiagaLedger({super.key});
  @override
  State<NiagaLedger> createState() => _NiagaLedgerState();
}

class _NiagaLedgerState extends State<NiagaLedger> {
  int _sel = 13;

  static List<(int, int)> _days() => ledgerDays();

  void _pick(double x, double w) {
    final i = (x / w * 14).floor().clamp(0, 13);
    if (i != _sel) {
      HapticFeedback.selectionClick();
      setState(() => _sel = i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final t = app.t;
    final days = _days();
    final any = days.any((d) => d.$1 + d.$2 > 0);
    final day = app.lm.dayDate(app.lm.today() - (13 - _sel));
    final d = days[_sel];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SecTitle(t.ldT),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Text(t.ldHint, style: F.s(13.5, c: p.soft, h: 1.45)),
        ),
        Paper(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                any ? t.ldDay(app.dateS(day), app.fmt(d.$1), app.fmt(d.$2)) : t.ldEmpty,
                style: F.s(14, w: FontWeight.w600, c: p.fg, feat: F.tab),
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (c, bc) {
                  final w = bc.maxWidth;
                  return NoPager(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (e) => _pick(e.localPosition.dx, w),
                      onHorizontalDragUpdate: (e) => _pick(e.localPosition.dx, w),
                      child: Semantics(
                        label: '${t.ldT}: ${t.ldDay(app.dateS(day), app.fmt(d.$1), app.fmt(d.$2))}',
                        child: CustomPaint(size: Size(w, 104), painter: _LedgerP(days, _sel, p, p.sky.goldBar)),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LedgerP extends CustomPainter {
  final List<(int, int)> days;
  final int sel;
  final Pal p;
  final Color gold;
  _LedgerP(this.days, this.sel, this.p, this.gold);
  @override
  void paint(Canvas c, Size s) {
    final mid = s.height * .6;
    final top = days.fold(1, (a, d) => math.max(a, d.$1));
    final bot = days.fold(1, (a, d) => math.max(a, d.$2));
    final up = mid - 4, down = s.height - mid - 4;
    final bw = s.width / 14;
    c.drawLine(Offset(0, mid), Offset(s.width, mid), Paint()..color = p.line);
    for (var i = 0; i < 14; i++) {
      final x = i * bw + bw * .2, w = bw * .6;
      if (i == sel) {
        c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(i * bw + 1, 0, bw - 2, s.height), const Radius.circular(6)),
          Paint()..color = p.sunk,
        );
      }
      final hi = days[i].$1 / top * up, ho = days[i].$2 / bot * down;
      if (hi > 0) {
        c.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x, mid - math.max(2, hi), w, math.max(2, hi)),
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          Paint()..color = gold,
        );
      }
      if (ho > 0) {
        c.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x, mid, w, math.max(2, ho)),
            bottomLeft: const Radius.circular(3),
            bottomRight: const Radius.circular(3),
          ),
          Paint()..color = p.soft.withValues(alpha: .5),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LedgerP o) => o.days != days || o.sel != sel || o.p != p;
}

/// 14 days, oldest first: (solid words last practised that day, solid words that began to fade that day); also the
/// Tests tab's progress card in the BCT world
List<(int, int)> ledgerDays() => app.memo('ledger', () {
  final bp = app.bprog;
  final lm = app.lm;
  final today = lm.today();
  final ins = List<int>.filled(14, 0), outs = List<int>.filled(14, 0);
  final now = lm.now();
  for (final w in [...?lm.bct?.wordsOf('a'), ...?lm.bct?.wordsOf('b')]) {
    final j = bp.j[w.h];
    if (j == null || !bp.held(w.h)) continue;
    final d = 13 - (today - lm.dayOf(j[2]));
    if (d >= 0 && d < 14) ins[d]++;
    final at = bp.reviewAt(w.h);
    if (at != null && at <= now) {
      final e = 13 - (today - lm.dayOf(at));
      if (e >= 0 && e < 14) outs[e]++;
    }
  }
  return [for (var i = 0; i < 14; i++) (ins[i], outs[i])];
});
