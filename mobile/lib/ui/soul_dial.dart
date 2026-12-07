/// v14 Soul Sea (prototype "Kabut Hidup"): one dial. The word orb in the middle with the realm written in brush at its
/// heart, a thin ring of the five elements round it (each a badge with its value under it, the arc between two badges
/// filling with its value), a gold notch at the top. The chosen element turns to the notch: drag the ring or tap a
/// badge; the words that feed it light up in its colour. Under the dial the element's panel (swipe for the next one);
/// further down "Perjalananmu": three numbers, the practice of the last days, the mastery of the realm's level.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../data/words.dart';
import '../engine/learn.dart';
import '../i18n/l10.dart';
import 'flight.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'motion.dart';
import 'orb.dart';
import 'soul.dart' show elWheel, elColor, atz, weakStrongWheel;
import 'stage.dart';
import 'theme.dart';

/// which words feed an element (the dial's focus; an honest proxy of what each value is made of)
bool elFeeds(Word d, String el, {required int level, required double rec, required double sol}) => switch (el) {
  'earth' => d.l == level,
  'water' => rec >= .7,
  'wood' => sol >= .45,
  'fire' => sol < .45 && rec >= .5,
  _ => rec >= .85 && sol >= .3,
};

class SoulDial extends StatefulWidget {
  final Json s;
  final int realm, stage;
  final ValueChanged<int> onPick;
  final int sel;
  final void Function(Word? w)? onWord;
  const SoulDial({
    super.key,
    required this.s,
    required this.realm,
    required this.stage,
    required this.sel,
    required this.onPick,
    this.onWord,
  });
  @override
  State<SoulDial> createState() => _SoulDialState();
}

class _SoulDialState extends State<SoulDial> with SingleTickerProviderStateMixin {
  // the ring's turn, in fifths of a circle (the chosen element at the top: -sel)
  late final AnimationController _a = AnimationController.unbounded(vsync: this, value: -widget.sel.toDouble());
  double _drag0 = 0;

  @override
  void didUpdateWidget(SoulDial o) {
    super.didUpdateWidget(o);
    if (o.sel != widget.sel) _turnTo(widget.sel);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  /// the shortest way round to [i]
  void _turnTo(int i) {
    final cur = _a.value;
    var target = -i.toDouble();
    while (target - cur > 2.5) {
      target -= 5;
    }
    while (target - cur < -2.5) {
      target += 5;
    }
    springTo(_a, target, Spr.lens, calm: calmOf(context));
  }

  int _nearest(double v) => ((-v).round() % 5 + 5) % 5;

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final s = widget.s;
    final (lo, hi) = weakStrongWheel(s);
    final L = (s['L'] as num?)?.toInt() ?? app.level;
    final focus = elWheel[widget.sel].$1;
    return LayoutBuilder(
      builder: (c, bc) {
        final w = math.min(bc.maxWidth, 360.0);
        final rr = w * .4; // the ring's radius
        return Center(
          child: SizedBox(
            width: w,
            height: w + 22,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (d) => _drag0 = _a.value,
              onPanUpdate: (d) {
                // turn with the finger along the ring (tangential part of the move)
                final cpt = Offset(w / 2, w / 2);
                final r = d.localPosition - cpt;
                final tang = Offset(-r.dy, r.dx) / math.max(1, r.distance);
                final along = d.delta.dx * tang.dx + d.delta.dy * tang.dy;
                _a.value += along / (2 * math.pi * rr) * 5;
              },
              onPanEnd: (d) {
                final i = _nearest(_a.value);
                if (i != widget.sel) {
                  Hx.tick();
                  widget.onPick(i);
                } else {
                  _turnTo(i);
                }
                if (_drag0 == _a.value) _turnTo(i);
              },
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // the halo behind the orb
                  Positioned(
                    left: w * .17,
                    top: w * .17,
                    width: w * .66,
                    height: w * .66,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              p.sky.halo.withValues(alpha: .75),
                              p.sky.halo.withValues(alpha: .25),
                              p.sky.halo.withValues(alpha: 0),
                            ],
                            stops: const [0, .6, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // the orb (it keeps its own drags: trackball and tap)
                  Positioned(
                    left: w * .16,
                    top: w * .16,
                    width: w * .68,
                    height: w * .68,
                    child: ValueListenableBuilder<double?>(
                      valueListenable: Flight.t,
                      builder: (c, v, child) => Opacity(opacity: Flight.arriveOf(v), child: child),
                      child: NoPager(
                        key: Flight.soulOrb,
                        child: WordOrb(
                          count: 320,
                          home: false,
                          realm: widget.realm,
                          stage: widget.stage,
                          core: widget.realm >= 0 && widget.realm < app.rn.length ? app.rn[widget.realm] : null,
                          labels: true,
                          focus: focus,
                          feeds: (d, el) {
                            final e = app.lm.mem[d.id];
                            if (e == null) return false;
                            final now = app.lm.now();
                            final rec = app.lm.rEff(d.id, e, now);
                            final sol = math.min(1.0, math.log(1 + e.w[1]) / math.log(121));
                            return elFeeds(d, el, level: L, rec: rec, sol: sol);
                          },
                          onPick: (wd, _) => widget.onWord?.call(wd),
                        ),
                      ),
                    ),
                  ),
                  // the ring and its badges, turning together
                  Positioned(
                    left: 0,
                    top: 0,
                    width: w,
                    height: w,
                    child: AnimatedBuilder(
                      animation: _a,
                      builder: (c, _) {
                        final turn = _a.value;
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(painter: _RingPainter(s, p, turn, widget.sel, rr)),
                              ),
                            ),
                            for (var i = 0; i < 5; i++)
                              Builder(
                                builder: (c) {
                                  final e = elWheel[i];
                                  final a = (-90 + (i + turn) * 72) * math.pi / 180;
                                  final at = Offset(w / 2 + math.cos(a) * rr, w / 2 + math.sin(a) * rr);
                                  final v = s[e.$3] as num?;
                                  final on = i == widget.sel;
                                  final ec = elColor(p, e.$1);
                                  final strong = e.$3 == hi, weak = e.$3 == lo;
                                  return Positioned(
                                    left: at.dx - 23,
                                    top: at.dy - 23,
                                    child: Press(
                                      onTap: () {
                                        if (i != widget.sel) widget.onPick(i);
                                      },
                                      scale: .9,
                                      label: '${L10.text(t.attrN[e.$3])} ${v ?? '–'}',
                                      selected: on,
                                      child: AnimatedScale(
                                        scale: on ? 1.2 : 1,
                                        duration: motion(context, 450),
                                        curve: const Cubic(.3, 1.7, .5, 1),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 46,
                                              height: 46,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: strong ? ec : p.cardC,
                                                border: weak ? null : Border.all(color: ec, width: 1.6),
                                                boxShadow: on
                                                    ? sh([
                                                        BoxShadow(
                                                          color: ec.withValues(alpha: .45),
                                                          blurRadius: 16,
                                                          spreadRadius: 1,
                                                        ),
                                                      ])
                                                    : null,
                                              ),
                                              foregroundDecoration: weak
                                                  ? ShapeDecoration(
                                                      shape: CircleBorder(side: BorderSide(color: ec, width: 2)),
                                                    )
                                                  : null,
                                              alignment: Alignment.center,
                                              child: Text(
                                                e.$2,
                                                textScaler: TextScaler.noScaling,
                                                style: F.s(
                                                  19,
                                                  family: F.hz,
                                                  w: FontWeight.w700,
                                                  c: strong ? Pal.on(ec) : ec,
                                                  h: 1,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            // the value pills, under their badges (they turn with them, never upside down)
                            for (var i = 0; i < 5; i++)
                              Builder(
                                builder: (c) {
                                  final e = elWheel[i];
                                  final a = (-90 + (i + turn) * 72) * math.pi / 180;
                                  final at = Offset(w / 2 + math.cos(a) * rr, w / 2 + math.sin(a) * rr);
                                  final v = s[e.$3] as num?;
                                  return Positioned(
                                    left: at.dx - 60,
                                    width: 120,
                                    top: at.dy + 27,
                                    child: IgnorePointer(
                                      child: Center(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: p.cardC.withValues(alpha: .82),
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(color: p.line),
                                          ),
                                          child: Text(
                                            '${L10.text(t.attrN[e.$3])} ${v ?? '–'}',
                                            maxLines: 1,
                                            textScaler: TextScaler.noScaling,
                                            style: F.s(11.5, w: FontWeight.w600, c: p.fg, feat: F.tab),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  // the gold notch at the top
                  Positioned(
                    left: w / 2 - 6,
                    top: w / 2 - rr - 40,
                    child: IgnorePointer(
                      child: Transform.rotate(
                        angle: math.pi / 4,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: p.sky.goldBar,
                            borderRadius: BorderRadius.circular(2),
                            boxShadow: sh([BoxShadow(color: p.sky.goldBar.withValues(alpha: .7), blurRadius: 10)]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// the ring: a thin track, each element's arc running clockwise from its badge to the next one, filled by its value;
/// the chosen one thicker with a glow, the others quieter
class _RingPainter extends CustomPainter {
  final Json s;
  final Pal p;
  final double turn;
  final int sel;
  final double r;
  _RingPainter(this.s, this.p, this.turn, this.sel, this.r);

  @override
  void paint(Canvas c, Size size) {
    final cp = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: cp, radius: r);
    final gap = math.asin(30 / r); // room for the badges
    final span = 2 * math.pi / 5 - 2 * gap;
    for (var i = 0; i < 5; i++) {
      final e = elWheel[i];
      final ec = elColor(p, e.$1);
      final a0 = (-90 + (i + turn) * 72) * math.pi / 180 + gap;
      final v = ((s[e.$3] as num?) ?? 0).toDouble().clamp(0, 100) / 100;
      final on = i == sel;
      c.drawArc(
        rect,
        a0,
        span,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round
          ..color = p.fg.withValues(alpha: .1),
      );
      if (v <= 0) continue;
      final sw = span * math.max(.04, v);
      c.drawArc(
        rect,
        a0,
        sw,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 22
          ..strokeCap = StrokeCap.round
          ..color = ec.withValues(alpha: on ? .3 : .08)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      c.drawArc(
        rect,
        a0,
        sw,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = on ? 15 : 11
          ..strokeCap = StrokeCap.round
          ..color = ec.withValues(alpha: on ? 1 : .55),
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.turn != turn || o.sel != sel || o.p != p || o.r != r || o.s != s;
}

/// the chosen element: its seal, name and value, what it is, a bar, what strengthens it and a button that starts that;
/// swipe sideways for the next element
class ElPanel extends StatelessWidget {
  final Json s;
  final int sel;
  final ValueChanged<int> onPick;
  const ElPanel({super.key, required this.s, required this.sel, required this.onPick});

  void _go(String a) {
    switch (a) {
      case 'insight':
        app.go('quiz');
      case 'dao' || 'sense':
        app.go('card');
      case 'cult':
        app.startSession(false, quick: true);
      default:
        app.startSession(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final t = app.t;
    final (lo, hi) = weakStrongWheel(s);
    final e = elWheel[sel];
    final a = e.$3;
    final ec = elColor(p, e.$1);
    final v = s[a] as num?;
    final name = L10.text(t.attrN[a]);
    final tag = a == lo ? t.elWeakTag : (a == hi ? t.elStrongTag : null);
    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final vx = d.velocity.pixelsPerSecond.dx;
        if (vx.abs() < 200) return;
        Hx.tick();
        onPick(((sel + (vx < 0 ? 1 : -1)) % 5 + 5) % 5);
      },
      child: Paper(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: AnimatedSwitcher(
          duration: motion(context, 260),
          reverseDuration: Duration.zero,
          layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
          transitionBuilder: (w, an) => FadeTransition(
            opacity: an,
            child: SlideTransition(
              position: Tween(begin: const Offset(.04, 0), end: Offset.zero).animate(an),
              child: w,
            ),
          ),
          child: Column(
            key: ValueKey(sel),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SealTile(ch: e.$2, colors: [Color.lerp(ec, Colors.white, .15)!, ec], size: 54, ink: Pal.on(ec)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          children: [
                            Text(
                              name,
                              style: F.s(17, w: FontWeight.w600, c: p.fg),
                            ),
                            if (tag != null)
                              SoftPill(
                                tag,
                                bg: a == lo ? p.sky.pea : p.sky.mint,
                                ink: a == lo ? p.sky.peaInk : p.sky.mintInk,
                              ),
                          ],
                        ),
                        Text('${atz[a]!.$1} ${atz[a]!.$2}', style: F.s(12, c: p.soft)),
                      ],
                    ),
                  ),
                  Count(
                    v?.round() ?? 0,
                    show: (n) => Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: v == null ? '–' : '$n',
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
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(L10.text(t.attrD[a]), style: F.s(14, c: p.soft, h: 1.5)),
              const SizedBox(height: 12),
              FillBar(value: (v ?? 0) / 100, color: ec, height: 6),
              const SizedBox(height: 12),
              Text(L10.text(t.attrTip[a]), style: F.s(14, c: p.fg, h: 1.5)),
              const SizedBox(height: 14),
              GoBtn(label: t.elGo(e.$2, name), onTap: () => _go(a), wide: true, icon: I.chevRight, color: ec),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 5; i++)
                    AnimatedContainer(
                      duration: motion(context, 350),
                      curve: const Cubic(.3, 1.5, .5, 1),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == sel ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == sel ? p.soft : p.sunk,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Perjalananmu": three numbers on paper (cultivation days, solid words, accuracy of the last 7 days), the practice
/// of the last 14 days as bars (scrub to read a day), the mastery of the realm's level
class Journey extends StatefulWidget {
  const Journey({super.key});
  @override
  State<Journey> createState() => _JourneyState();
}

class _JourneyState extends State<Journey> {
  int _pick = -1;

  /// answers per day for the last 14 days (oldest first)
  static List<int> _days() {
    final lm = app.lm;
    final now = lm.now();
    final day0 = (now ~/ 1440) - 13;
    final out = List<int>.filled(14, 0);
    for (final list in [lm.logR, lm.logA]) {
      for (var i = list.length - 1; i >= 0; i--) {
        final e = list[i];
        final d = e.t ~/ 1440 - day0;
        if (d < 0) break;
        if (d < 14 && e.f & (8 | 16) == 0) out[d]++;
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final streak = app.memo('streak', app.lm.streak);
    final live = app.memo('tileLive', app.tileLive);
    final r = app.lm.realm();
    final st = app.realmStage(r);
    final L = r < 1 ? app.level : app.lm.baseLevel();
    final S = app.memo('sum$L', () => app.summary(app.by(L)));
    final days = app.memo('days14', _days);
    final hi = days.fold<int>(1, math.max);
    // the three numbers in one short strip (Josh, Dec 2026: the three tiles merged and made compact), each with its
    // tile's colour as a dot so it is still found at a glance
    Widget cell(String label, String value, String? unit, Pastel tone) {
      final (_, ink) = pastelOf(p, tone);
      return Semantics(
        label: '$label: $value${unit == null ? '' : ' $unit'}',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: value, style: F.s(22, w: FontWeight.w600, c: p.fg, ls: -.5)),
                      if (unit != null) TextSpan(text: ' $unit', style: F.s(12, c: p.soft)),
                    ],
                  ),
                  maxLines: 1,
                  style: F.s(12, feat: F.tab),
                ),
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 5),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: F.s(12, c: p.soft, h: 1.25),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    Widget rule() => Container(width: 1, height: 34, color: p.line);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SecTitle(t.jrT),
        Paper(
          radius: 22,
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(child: cell(t.jrDays, app.fmt(streak.days), null, Pastel.lav)),
              rule(),
              Expanded(child: cell(t.jrSolid, app.fmt(st?.solid ?? 0), null, Pastel.mint)),
              rule(),
              Expanded(child: cell(t.jrAcc, live.acc >= 0 ? '${live.acc}' : '–', live.acc >= 0 ? '%' : null, Pastel.pea)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Paper(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.jrDaily,
                      style: F.s(15.5, w: FontWeight.w600, c: p.fg),
                    ),
                  ),
                  Text(
                    _pick >= 0 ? t.jrDayN(days[_pick]) : t.jrScrub,
                    style: F.s(12, c: p.soft, feat: F.tab),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (c, bc) {
                  void at(Offset o) {
                    final i = (o.dx / bc.maxWidth * 14).floor().clamp(0, 13);
                    if (i != _pick) {
                      Hx.tick();
                      setState(() => _pick = i);
                    }
                  }

                  return GestureDetector(
                    onTapDown: (d) => at(d.localPosition),
                    onHorizontalDragUpdate: (d) => at(d.localPosition),
                    child: SizedBox(
                      height: 92,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = 0; i < 14; i++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2.5),
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: days[i] / hi),
                                  duration: motion(context, 700 + 30 * i),
                                  curve: const Cubic(.3, 1.4, .5, 1),
                                  builder: (c, v, _) => Container(
                                    height: 6 + 80 * v.clamp(0.0, 1.2),
                                    decoration: BoxDecoration(
                                      color: i == 13 || i == _pick ? th.acc : p.sunk,
                                      borderRadius: BorderRadius.circular(5),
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
            ],
          ),
        ),
        const SizedBox(height: 12),
        Paper(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: p.sky.lav, borderRadius: BorderRadius.circular(12)),
                    alignment: Alignment.center,
                    child: Text(
                      '词',
                      style: F.s(17, family: F.hz, w: FontWeight.w700, c: p.sky.lavInk, h: 1),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.jrMastery(L),
                          style: F.s(15.5, w: FontWeight.w600, c: p.fg),
                        ),
                        Text(t.jrLevelN(app.fmt(S.n)), style: F.s(12.5, c: p.soft)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Count(
                S.green,
                show: (g) => Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: app.fmt(g),
                        style: F.s(40, w: FontWeight.w300, c: p.fg, ls: -1.4),
                      ),
                      TextSpan(
                        text: '  ${t.jrSolidU}',
                        style: F.s(14, c: p.soft),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  height: 10,
                  child: Row(
                    children: [
                      for (final (n, c) in [(S.none + S.red, p.sunk), (S.yellow, p.sYellow), (S.green, p.good)])
                        if (n > 0)
                          Expanded(
                            flex: n,
                            child: ColoredBox(color: c),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final (l, n) in [(t.jrNew, S.none + S.red), (t.jrGrow, S.yellow), (t.jrSolidL, S.green)])
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l, style: F.s(12, c: p.soft)),
                          Text(
                            app.fmt(n),
                            style: F.s(16, w: FontWeight.w600, c: p.fg, feat: F.tab),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Tonal(label: t.jrMore, onTap: () => app.openStatsFull()),
            ],
          ),
        ),
      ],
    );
  }
}

/// the default element on the dial: the weakest one (or the root)
int defaultEl(Json s) {
  final (lo, _) = weakStrongWheel(s);
  final i = elWheel.indexWhere((e) => e.$3 == lo);
  return i < 0 ? 2 : i;
}
