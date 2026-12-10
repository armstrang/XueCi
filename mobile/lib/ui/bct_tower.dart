/// v14 BCT world: the rank tower stands where the orb stands in the HSK world. Five floors, 实习 at the bottom to 董事
/// at the top (`BctRank.names`): floors reached are built and lit, the current floor is lit as far as its solid words
/// go (`BctRankInfo.prog`), the floors above are faint panes, and a gold flag waits on the roof. Beside it the rank in
/// brush with its meaning and stage; under it a mist band with the four stage bars and what the next rank needs.
///
/// Motion:
/// - tapping the tower turns it into the city: its frame grows into the 商海 card while each floor flies on a bow
///   (28 dp) to one of the buildings around the chosen one, a step after the floor below, changing colour on the way;
///   the real city appears under them at .84–.98 and only then lights up from the left (`TowerMorph`);
/// - after a practice that made words solid, a chip "+n" rises from the tower, the floor fills on a spring with a
///   gold glow and the band's count runs up (`BctGain`);
/// - the band and the rank name open the "Jalan niaga" sheet: every rank and what it asks.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../app/bct_rank.dart';
import '../app/syllabus.dart';
import '../app/syllabus_i18n.dart';
import 'bct_stats.dart' show RankSeal, rankMeaning, stageName;
import 'glass.dart';
import 'icons.dart';
import 'motion.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';
import 'word_city.dart' show CityHooks;

/// what the BCT progress was when a practice began; the tower shows the gain when it comes back
class BctGain {
  static int? solid;
  static double? prog;
  static int? rank;
  static void mark() {
    final i = app.bctInfo;
    solid = i.solid;
    prog = i.prog;
    rank = i.rank;
  }
}

class BctTowerMark extends StatefulWidget {
  const BctTowerMark({super.key});
  @override
  State<BctTowerMark> createState() => _BctTowerMarkState();
}

class _BctTowerMarkState extends State<BctTowerMark> with TickerProviderStateMixin {
  late final AnimationController _g = AnimationController.unbounded(vsync: this, value: 1);
  late final AnimationController _chip = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  int _gain = 0;
  double _p0 = 0;
  final _towerKey = GlobalKey();
  Timer? _later;

  @override
  void dispose() {
    _later?.cancel();
    _g.dispose();
    _chip.dispose();
    super.dispose();
  }

  void _checkGain() {
    final s0 = BctGain.solid;
    if (s0 == null) return;
    final i = app.bctInfo;
    final sameRank = BctGain.rank == i.rank;
    final p0 = BctGain.prog ?? i.prog;
    BctGain.solid = null;
    if (i.solid <= s0) return;
    _gain = i.solid - s0;
    _p0 = sameRank ? p0 : 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final calm = calmOf(context);
      _g.value = 0;
      _later = Timer(const Duration(milliseconds: 260), () {
        if (!mounted) return;
        Hx.open();
        springTo(_g, 1, Spr.bounce, calm: calm);
      });
      _chip.forward(from: 0);
    });
  }

  void _openCity() {
    final box = _towerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      TowerMorph.go(context, box.localToGlobal(Offset.zero) & box.size);
    } else {
      app.go('bctstats');
    }
  }

  @override
  Widget build(BuildContext context) {
    _checkGain();
    final th = Th.of(context);
    final p = th.p;
    final pk = p.skyInk();
    final t = app.t;
    final i = app.bctInfo;
    // as on Home: a sky halo behind dark ink, a soft shade behind light ink (giok, night)
    final lightInk = pk.fg.computeLuminance() > .5;
    final halo = lightInk ? const Color(0x66000000) : p.sky.sky3.withValues(alpha: .7);
    final shadow = th.low
        ? null
        : [
            Shadow(color: halo, blurRadius: 16),
            Shadow(color: lightInk ? const Color(0x4D000000) : halo, blurRadius: lightInk ? 3 : 2),
          ];
    String line(int solid) {
      if (i.top) return t.brTop;
      if (i.waitExam) return t.brExam(i.examBook.toUpperCase());
      return t.brWords(app.fmt(solid), app.fmt(BctRank.thr[i.rank + 1]));
    }

    final label = '${t.brTitle}: ${rankMeaning(i.rank)}, ${stageName(i.stage)}. ${line(i.solid)}';

    const zh = ['初', '中', '后', '圆'];
    const seg = [(0.0, .25), (.25, .5), (.5, .8), (.8, 1.0)];
    return AnimatedBuilder(
      animation: Listenable.merge([_g, _chip]),
      builder: (c, _) {
        final g = _g.value;
        final growing = _g.value < 1 || _g.isAnimating;
        final prog = growing ? lerpD(_p0, i.prog, g.clamp(0.0, 1.1)) : i.prog;
        final ch = _chip.value;
        final chipOp = _chip.isAnimating ? ss(0, .12, ch) * (1 - ss(.78, 1, ch)) : 0.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // the rank, like the realm on Home: its name, the blue 商 seal, its meaning and book
                Expanded(
                  child: Press(
                    onTap: () => openRankPath(context),
                    scale: .97,
                    label: '${t.jnT}. $label',
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  BctRank.names[i.rank],
                                  textScaler: TextScaler.noScaling,
                                  locale: const Locale('zh', 'CN'),
                                  style: F
                                      .s(50, family: F.hz, w: FontWeight.w700, c: pk.fg, h: 1.05, ls: 2)
                                      .copyWith(shadows: shadow),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${rankMeaning(i.rank)}, ${t.bsBook(app.bctBook.toUpperCase())}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: F.s(14.5, w: FontWeight.w600, c: pk.fg, h: 1.25).copyWith(shadows: shadow),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        const _BizSeal(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Press(
                      onTap: _openCity,
                      scale: .96,
                      label: label,
                      child: SizedBox(
                        key: _towerKey,
                        width: 120,
                        height: 196,
                        child: ValueListenableBuilder<double?>(
                          valueListenable: CityHooks.morph,
                          builder: (c, m, child) => Opacity(opacity: m == null ? 1 : 0, child: child),
                          child: RepaintBoundary(
                            child: TweenAnimationBuilder<double>(
                              // the floors fill from the left the first time the tower is seen
                              tween: Tween(begin: 0, end: 1),
                              duration: motion(context, 1200),
                              curve: Curves.easeOutCubic,
                              builder: (c, v, _) => CustomPaint(
                                painter: TowerPainter(
                                  rank: i.rank,
                                  prog: prog,
                                  ink: pk.fg,
                                  sky: p.sky,
                                  glow: growing ? math.sin(math.pi * g.clamp(0.0, 1.0)) : 0,
                                  grow: v,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // +n solid words rising from the tower
                    if (chipOp > 0)
                      Positioned(
                        left: -20,
                        right: -20,
                        top: 118 - 34 * ss(0, .5, ch) - 30 * ss(.78, 1, ch),
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: chipOp,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                                decoration: BoxDecoration(
                                  color: p.cardC,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: p.line),
                                  boxShadow: sh(p.drop),
                                ),
                                child: Text(
                                  t.gainChip(app.fmt(_gain)),
                                  style: F.s(13, w: FontWeight.w700, c: p.fg),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            // the band: opens the 3D Business Syllabus Path (no duplicate openRankPath door)
            SkyZone(
              mist: true,
              child: Builder(
                builder: (ctx) {
                  final copy = SyllabusCopy(app.lang);
                  final snap = SyllabusEngine.activeSnapshot(app);
                  return Press(
                    onTap: () => app.go('syllabus'),
                    scale: .975,
                    label: '${copy.titleBct}. ${snap.chapterTag} ${snap.chapterTitle}',
                    child: Glass(
                      radius: 22,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          '${t.bsBook(app.bctBook.toUpperCase())} · ${snap.chapterTag}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: F.s(13.5, w: FontWeight.w800, c: pk.fg),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text('· ${copy.mapBtn} ›', style: F.s(11.5, w: FontWeight.w700, c: pk.fg)),
                                    ],
                                  ),
                                  Text(
                                    snap.chapterTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: F.s(12, c: pk.fg),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            for (var k = 0; k < 4; k++) ...[
                              if (k > 0) const SizedBox(width: 6),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                              SizedBox(
                                width: 28,
                                child: StackBar([
                                  (((prog - seg[k].$1) / (seg[k].$2 - seg[k].$1)).clamp(0.0, 1.0), p.sky.goldBar),
                                ], height: 4),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                zh[k],
                                textScaler: TextScaler.noScaling,
                                style: F.s(12, family: F.hz, w: FontWeight.w700, c: pk.fg),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// the small blue seal of the BCT world (商), top-aligned beside the rank like the stage seal beside the realm
class _BizSeal extends StatelessWidget {
  const _BizSeal();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Transform.rotate(
      angle: -.052,
      child: Container(
        width: 24,
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF1E4F7A),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: const Color(0x66EAF2FB), width: 1.5),
        ),
        child: Text(
          '商',
          textAlign: TextAlign.center,
          textScaler: TextScaler.noScaling,
          style: F.s(12, w: FontWeight.w700, family: F.hz, c: const Color(0xFFEAF2FB), h: 1.15),
        ),
      ),
    ),
  );
}

/// the tower itself (prototype): five floors stacked from 实习 at the bottom, the reached ones filled with the theme's
/// ink and lit windows, the current one filled as far as its words go, the ones above as outlines; each floor's name
/// beside it (the current one bold), a roof slab, a mast and a gold flag, a ground line
class TowerPainter extends CustomPainter {
  final int rank;
  final double prog;
  final Color ink;
  final SkyPal sky;
  final double glow; // 0–1: the current floor glowing gold (a gain)
  final double grow; // 0–1: the fill of the current floor coming in
  TowerPainter({
    required this.rank,
    required this.prog,
    required this.ink,
    required this.sky,
    this.glow = 0,
    this.grow = 1,
  });

  static const roof = 26.0;

  /// floor [f] (0 = the bottom one) in a tower of size [s] (the prototype's 120 × 196)
  static Rect floorRect(Size s, int f) {
    final kx = s.width / 120, ky = s.height / 196;
    return Rect.fromLTWH(0, (164 - 30 * f) * ky, 64 * kx, 26 * ky);
  }

  static final _tp = <String, TextPainter>{};

  @override
  void paint(Canvas c, Size s) {
    final floors = BctRank.names.length;
    final kx = s.width / 120, ky = s.height / 196;
    final pri = sky.primary;
    final rad = Radius.circular(4 * kx);
    for (var f = 0; f < floors; f++) {
      final r = floorRect(s, f);
      final rr = RRect.fromRectAndRadius(r, rad);
      final reached = f < rank || (f == rank && rank == floors - 1 && prog >= 1);
      final current = f == rank && !reached;
      final fill = reached ? 1.0 : (current ? (prog.clamp(0.0, 1.0) * grow) : 0.0);
      if (reached) {
        c.drawRRect(rr, Paint()..color = pri.withValues(alpha: .9));
      } else if (current) {
        c.drawRRect(rr, Paint()..color = pri.withValues(alpha: .18));
        if (glow > 0) {
          c.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(r.left, r.top, r.width * fill, r.height).inflate(4 * glow), rad),
            Paint()
              ..color = sky.goldBar.withValues(alpha: .55 * glow)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
          );
        }
        if (fill > 0) {
          c.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(r.left, r.top, r.width * fill, r.height), rad),
            Paint()..color = pri,
          );
        }
      } else {
        c.drawRRect(
          rr.deflate(.75),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = ink.withValues(alpha: .35),
        );
      }
      // seven windows across the floor, lit (the sun's colour) where the floor is filled
      for (var k = 0; k < 7; k++) {
        final wx = [6, 14, 23, 31, 40, 48, 57][k] * kx;
        final wr = RRect.fromRectAndRadius(
          Rect.fromLTWH(r.left + wx, r.top + 10 * ky, 4 * kx, 5 * ky),
          Radius.circular(kx),
        );
        final on = (wx + 2 * kx) / r.width <= fill;
        c.drawRRect(wr, Paint()..color = on ? sky.sun.withValues(alpha: .9) : ink.withValues(alpha: .18));
      }
      // the floor's name
      final name = BctRank.names[f];
      final key = '$name|$current|${f < rank}|${ink.toARGB32()}|$kx';
      final tp = _tp[key] ??= TextPainter(
        text: TextSpan(
          text: name,
          style: F.s(
            (current ? 13 : 11) * kx,
            family: F.hz,
            w: current ? FontWeight.w700 : FontWeight.w500,
            c: ink.withValues(alpha: f <= rank ? 1 : .55),
          ),
          locale: const Locale('zh', 'CN'),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(74 * kx, r.center.dy - tp.height / 2));
    }
    // the roof slab, the mast and the flag (gold), the ground
    final top = floorRect(s, floors - 1);
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(8 * kx, top.top - 20 * ky, 48 * kx, 12 * ky), Radius.circular(3 * kx)),
      Paint()..color = ink.withValues(alpha: .18),
    );
    final mx = 30 * kx;
    c.drawLine(
      Offset(mx, top.top - 20 * ky),
      Offset(mx, top.top - 32 * ky),
      Paint()
        ..color = ink.withValues(alpha: .5)
        ..strokeWidth = 1.5,
    );
    final fy = top.top - 40 * ky;
    c.drawPath(
      Path()
        ..moveTo(mx, fy)
        ..lineTo(mx + 9 * kx, fy + 4 * ky)
        ..lineTo(mx, fy + 8 * ky)
        ..close(),
      Paint()..color = sky.goldBar,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(-4 * kx, 192 * ky, 72 * kx, 3 * ky), Radius.circular(1.5 * kx)),
      Paint()..color = ink.withValues(alpha: .3),
    );
  }

  @override
  bool shouldRepaint(TowerPainter o) =>
      o.rank != rank || o.prog != prog || o.ink != ink || o.sky != sky || o.glow != glow || o.grow != grow;
}

// ---------------------------------------------------------------- the tower becomes the city
class TowerMorph {
  TowerMorph._();
  static OverlayEntry? _entry;
  static final SpringValue _s = SpringValue(0)..addListener(_follow);

  static void _follow() {
    if (_entry != null) CityHooks.morph.value = _s.value;
  }

  static void go(BuildContext context, Rect tower) {
    final ov = Overlay.maybeOf(context, rootOverlay: true);
    if (calmOf(context) || ov == null) {
      app.go('bctstats');
      return;
    }
    final p = Th.of(context).p;
    _end();
    _s.jump(0);
    CityHooks.morph.value = 0;
    _entry = OverlayEntry(
      builder: (_) => DefaultTextStyle(style: _noLine, child: _Morph(tower: tower, p: p)),
    );
    ov.insert(_entry!);
    app.go('bctstats');
    _s.to(1, const Spr(.62, .84), done: _end, eps: .002);
  }

  static void _end() {
    _entry?.remove();
    _entry = null;
    CityHooks.morph.value = null;
  }
}

class _Morph extends StatelessWidget {
  final Rect tower;
  final Pal p;
  const _Morph({required this.tower, required this.p});

  @override
  Widget build(BuildContext context) {
    final cp = p.sky.city;
    final i = app.bctInfo;
    final screen = MediaQuery.sizeOf(context);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: TowerMorph._s,
        builder: (c, _) {
          final v = TowerMorph._s.value;
          final op = 1 - ss(.84, .98, v);
          if (op <= 0) return const SizedBox.shrink();
          final card = CityHooks.card?.call() ?? Rect.fromLTWH(16, screen.height * .3, screen.width - 32, 236);
          final near = CityHooks.near?.call() ?? const <Rect>[];
          final k = v.clamp(0.0, 1.0);
          final frame = Rect.lerp(tower, card, k)!;
          final radius = lerpD(6, 26, k);
          final floors = <Widget>[];
          for (var f = 0; f < BctRank.names.length; f++) {
            final a = TowerPainter.floorRect(tower.size, f).shift(tower.topLeft);
            final b = f < near.length ? near[f] : Rect.fromCenter(center: card.center, width: 30, height: 60);
            // each floor leaves a step after the one below, on a bow of 28 dp
            final tf = ((v - .05 * f) / .8).clamp(0.0, 1.0);
            final r = Rect.lerp(a, b, tf)!;
            final bow = 28 * math.sin(math.pi * tf);
            final built = f <= i.rank;
            final from = built ? (f.isEven ? cp.bodyA : cp.bodyB) : p.fg.withValues(alpha: .12);
            final to = f.isEven ? cp.bodyA : cp.bodyB;
            floors.add(
              Positioned.fromRect(
                rect: r.shift(Offset(0, -bow)),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: Color.lerp(from, to, tf)),
                  // the dark windows of the building begin to show as it lands
                  child: Opacity(
                    opacity: ss(.5, 1, tf),
                    child: CustomPaint(painter: _DarkWindows(cp.winNew)),
                  ),
                ),
              ),
            );
          }
          return Opacity(
            opacity: op,
            child: Stack(
              children: [
                Positioned.fromRect(
                  rect: frame,
                  child: Opacity(
                    opacity: ss(0, .3, v),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [...cp.sky, cp.water.last],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                ...floors,
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DarkWindows extends CustomPainter {
  final Color c;
  _DarkWindows(this.c);
  @override
  void paint(Canvas canvas, Size s) {
    final pt = Paint()..color = c;
    for (var y = 4.0; y < s.height - 4; y += 9) {
      for (var x = 4.0; x < s.width - 4; x += 7) {
        canvas.drawRect(Rect.fromLTWH(x, y, 4.6, 5.6), pt);
      }
    }
  }

  @override
  bool shouldRepaint(_DarkWindows o) => o.c != c;
}

// ---------------------------------------------------------------- 商路 the rank path sheet
void openRankPath(BuildContext context) {
  openSheet(context, (c) => const _RankPath(), name: 'rankpath');
}

class _RankPath extends StatelessWidget {
  const _RankPath();
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final t = app.t;
    final i = app.bctInfo;
    return SheetBody(
      title: t.jnT,
      children: [
        Text(t.jnHint, style: F.s(13.5, c: p.soft, h: 1.4)),
        const SizedBox(height: 12),
        for (var r = BctRank.names.length - 1; r >= 0; r--)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              label:
                  '${BctRank.names[r]} ${rankMeaning(r)}. ${_need(r)}${r == i.rank ? '. ${t.jnHere}' : (r < i.rank ? '. ${t.jnDone}' : '')}',
              child: ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: r == i.rank ? p.sunk : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: r == i.rank ? const Color(0xFF2B5B8C) : p.line,
                      width: r == i.rank ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      RankSeal(rank: r, size: 46, locked: r > i.rank),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: rankMeaning(r),
                                    style: F.s(15.5, w: FontWeight.w800, c: p.fg),
                                  ),
                                  TextSpan(
                                    text: '  ${BctRank.pinyin[r]}',
                                    style: F.s(12.5, c: p.soft),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(_need(r), style: F.s(13, c: p.soft, h: 1.35)),
                          ],
                        ),
                      ),
                      if (r == i.rank) ...[
                        const SizedBox(width: 8),
                        Column(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(color: Color(0xFF2B5B8C), shape: BoxShape.circle),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              t.jnHere,
                              style: F.s(11.5, w: FontWeight.w700, c: p.fg),
                            ),
                          ],
                        ),
                      ] else if (r < i.rank)
                        Icon2(I.check, size: 18, color: p.good),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  static String _need(int r) {
    final t = app.t;
    if (r == 0) return t.jnStart;
    final w = t.jnWords(app.fmt(BctRank.thr[r]));
    final paper = BctRank.paper[r];
    if (paper.isEmpty) return w;
    return '$w · ${t.jnPaper(paper.toUpperCase(), (BctRank.cut[r] * 100).round())}';
  }
}

/// an overlay's own text style (without one Flutter underlines every line in yellow)
const _noLine = TextStyle(decoration: TextDecoration.none, color: Color(0xFFFFFFFF), fontSize: 14);
