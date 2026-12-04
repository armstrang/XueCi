/// The living layer (Josh, Nov 2026: "like a cultivation game, many things move"): qi in the air behind every screen
/// (motes of light rising, mist drifting; storm clouds during a tribulation), the aura of the realm orb (it breathes,
/// qi spirals into it), sparks of qi from a right answer and an ink blot from a wrong one, a wash of ink when the
/// screen changes, a light that crosses the main button, smoke from the incense.
///
/// One clock ([qiT]) drives all of it: a single ticker in [QiField], 30 frames a second (every frame while a burst
/// plays), asleep 90 s after the last touch. Everything is drawn on canvases in their own repaint boundaries;
/// nothing is laid out again. With light effects, "remove animations" or [qiOn] false the clock stands still: the
/// air and the aura are then a still picture and the bursts are left out.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'fx.dart';
import 'glass.dart';
import 'theme.dart';

/// the ambient clock, in seconds (30 fps for mist/motes/drift glow)
final qiT = ValueNotifier<double>(0);

/// native-refresh clock for foreground micro-motion (QiSpin, QiAura), driven by the same single ticker
final qiFastT = ValueNotifier<double>(0);

/// dedicated notifier for QiOver sweep (0 idle repaints when no screen transition is running)
final _sweepT = ValueNotifier<double>(0);

/// false in the tests that measure pictures (contrast, secrets, speed)
bool qiOn = true;
bool _running = false;

class _Sweep {
  final double t0;
  final Color color;
  const _Sweep(this.t0, this.color);

  static const duration = .42;
}

_Sweep? _sweep;

/// Ink washes across as a new screen comes in.
void qiSweep(Color color) {
  if (_running) {
    _sweep = _Sweep(qiFastT.value, color);
    _sweepT.value = qiFastT.value;
  }
}

double _h(int i, int k) {
  final x = math.sin(i * 127.1 + k * 311.7) * 43758.5453;
  return x - x.floorToDouble();
}

double _eo(double x) => 1 - math.pow(1 - x, 3).toDouble();

/// The air behind a screen, and the one ticker. [storm]: a tribulation is on.
class QiField extends StatefulWidget {
  final bool storm;
  const QiField({super.key, this.storm = false});
  @override
  State<QiField> createState() => _QiFieldState();
}

class _QiFieldState extends State<QiField> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  double _base = qiT.value, _last = -1, _awake = 0;
  Duration _from = Duration.zero;

  @override
  void initState() {
    super.initState();
    fxWake.addListener(_wake);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wake();
  }

  bool get _may {
    if (!qiOn || !mounted) return false;
    if (Th.themeOf(context).low) return false;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return false;
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    return true;
  }

  void _wake() {
    if (!_may) {
      if (_ticker.isActive) _ticker.stop();
      _running = false;
      if (_sweep != null) {
        _sweep = null;
        _sweepT.value = -1;
      }
      return;
    }
    _awake = qiFastT.value + 90;
    if (!_ticker.isActive) {
      _base = qiFastT.value;
      _from = Duration.zero;
      _last = -1;
      _ticker.start();
      _running = true;
    }
  }

  void _tick(Duration d) {
    if (!_may) {
      _ticker.stop();
      _running = false;
      return;
    }
    if (_from == Duration.zero) _from = d;
    final now = _base + (d - _from).inMicroseconds / 1e6;
    qiFastT.value = now;
    if (_sweep case final sweep?) {
      if (now - sweep.t0 > _Sweep.duration) {
        _sweep = null;
        _sweepT.value = -1;
      } else if (blurLive.value) {
        _sweepT.value = now;
      }
    }
    // v14 · cepat: while pages move the painting and the mist hold still (the stage turns blur off then too), so
    // the phone draws only the page that moves
    if (now - _last >= 1 / 30 && blurLive.value) {
      qiT.value = now;
      _last = now;
    }
    if (now > _awake && _sweep == null) {
      _ticker.stop();
      _running = false;
    }
  }

  @override
  void dispose() {
    fxWake.removeListener(_wake);
    _ticker.dispose();
    _running = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(painter: _AirPainter(th.p, th.rc, widget.storm, th.low), size: Size.infinite),
      ),
    );
  }
}

class _AirPainter extends CustomPainter {
  final Pal p;
  final Color rc;
  final bool storm, low;
  final Paint _mistPaint = Paint();
  final Paint _corePaint = Paint();
  final Paint _haloPaint = Paint();
  _AirPainter(this.p, this.rc, this.storm, this.low) : super(repaint: qiT);

  @override
  void paint(Canvas c, Size s) {
    if (low || !qiOn) return;
    final t = qiT.value;
    final w = s.width, h = s.height;
    // mist: wide, flat veils that drift sideways
    final mistC = storm
        ? (p.dark ? const Color(0xff000000) : const Color(0xff39415a))
        : (p.dark ? Colors.white : Color.lerp(rc, Colors.white, .55)!);
    final mistA = storm ? (p.dark ? .25 : .12) : (p.dark ? .04 : .22);
    final n = storm ? 6 : 4;
    for (var i = 0; i < n; i++) {
      final sp = .005 * (.6 + _h(i, 1)) * (i.isEven ? 1 : -1);
      var x = (_h(i, 2) + t * sp) % 1.6;
      if (x < 0) x += 1.6;
      final ctr = Offset((x - .3) * w, storm ? h * (.02 + .16 * _h(i, 3)) : h * (.12 + .8 * _h(i, 3)));
      final rad = w * (.55 + .35 * _h(i, 4));
      c.save();
      c.translate(ctr.dx, ctr.dy);
      c.scale(1, storm ? .42 : .26);
      _mistPaint.shader = ui.Gradient.radial(Offset.zero, rad, [
        mistC.withValues(alpha: mistA),
        mistC.withValues(alpha: mistA * .5),
        mistC.withValues(alpha: 0),
      ], const [0, .5, 1]);
      c.drawCircle(Offset.zero, rad, _mistPaint);
      c.restore();
    }
    // motes of qi: they rise (in a storm they are driven slantwise), sway and glimmer
    final gold = p.dark ? p.gold : const Color(0xffb07a1e);
    final own = p.dark ? Color.lerp(rc, Colors.white, .35)! : Color.lerp(rc, Colors.black, .12)!;
    final spark = storm ? (p.dark ? const Color(0xffbcd4ff) : const Color(0xff4a63a8)) : gold;
    const count = 14; // Josh, Nov 2026: calm, not busy
    final mode = p.dark ? BlendMode.plus : BlendMode.srcOver;
    _corePaint.blendMode = mode;
    _haloPaint.blendMode = mode;
    for (var i = 0; i < count; i++) {
      final sp = .011 * (.5 + _h(i, 5));
      final u = (_h(i, 6) + t * sp) % 1; // 0 at the bottom, 1 at the top
      final sway = math.sin(t * (.25 + .3 * _h(i, 7)) + i) * .025;
      final x = ((_h(i, 8) + sway) % 1) * w;
      final y = (1.04 - 1.08 * u) * h;
      final tw = .6 + .4 * math.sin(t * (.35 + .4 * _h(i, 10)) + i * 2.3);
      final edge = math.min(1.0, math.min(u, 1 - u) * 8);
      final a = (p.dark ? .5 : .32) * tw * edge * (i % 3 == 0 ? 1 : .6);
      final r = (1.0 + 1.5 * _h(i, 11)) * (i % 7 == 0 ? 1.5 : 1);
      final col = i % 4 == 1 ? own : spark;
      _haloPaint.color = col.withValues(alpha: a * .16);
      c.drawCircle(Offset(x, y), r * 3.6, _haloPaint);
      _corePaint.color = col.withValues(alpha: a);
      c.drawCircle(Offset(x, y), r, _corePaint);
    }
  }

  @override
  bool shouldRepaint(_AirPainter o) => o.p != p || o.rc != rc || o.storm != storm || o.low != low;
}

/// The transition wash sits above the screen; repaints only while a sweep is active.
class QiOver extends StatelessWidget {
  const QiOver({super.key});
  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _OverPainter(), size: Size.infinite)));
}

class _OverPainter extends CustomPainter {
  final Paint _paint = Paint();
  _OverPainter() : super(repaint: _sweepT);
  @override
  void paint(Canvas c, Size s) {
    final sweep = _sweep;
    if (sweep == null) return;
    final u = ((qiFastT.value - sweep.t0) / _Sweep.duration).clamp(0.0, 1.0);
    final x = (-.5 + 2.0 * _eo(u)) * s.width;
    final alpha = math.sin(u * math.pi) * .1;
    c.save();
    c.translate(x, 0);
    c.transform(Matrix4.skewX(-.32).storage);
    _paint.shader = ui.Gradient.linear(Offset(-s.width * .45, 0), Offset(s.width * .45, 0), [
      sweep.color.withValues(alpha: 0),
      sweep.color.withValues(alpha: alpha),
      sweep.color.withValues(alpha: alpha * .5),
      sweep.color.withValues(alpha: 0),
    ], const [0, .55, .8, 1]);
    c.drawRect(Rect.fromLTWH(-s.width * .45, -20, s.width * .9, s.height + 40), _paint);
    c.restore();
  }

  @override
  bool shouldRepaint(_OverPainter o) => false;
}

/// The aura of the realm orb: a halo that breathes like a cultivator at rest, qi spiralling into the orb along
/// three arms, two thin arcs turning against each other. Painted around its child, beyond its box.
class QiAura extends StatelessWidget {
  final Color color;
  final bool strong; // a breakthrough is open: brighter, faster
  final bool dim; // not tested yet: only a faint breath
  final Widget child;
  const QiAura({super.key, required this.color, required this.child, this.strong = false, this.dim = false});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final off = th.low || !qiOn || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    return RepaintBoundary(
      child: CustomPaint(painter: off ? null : _AuraPainter(th.p, color, strong, dim), child: child),
    );
  }
}

class _AuraPainter extends CustomPainter {
  final Pal p;
  final Color lc;
  final bool strong, dim;
  final Paint _haloPaint = Paint();
  final Paint _arcPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 1.3;
  final Paint _dotPaint = Paint();
  _AuraPainter(this.p, this.lc, this.strong, this.dim) : super(repaint: qiFastT);
  @override
  void paint(Canvas c, Size s) {
    final t = qiFastT.value;
    final o = s.center(Offset.zero);
    final R = s.width / 2;
    final breath = .5 + .5 * math.sin(t * math.pi * 2 / 6.0); // a calm breath
    final gold = p.dark ? p.gold : const Color(0xffb07a1e);
    final col = strong ? gold : lc;
    final k = dim ? .45 : 1.0;
    final plus = p.dark ? BlendMode.plus : BlendMode.srcOver;
    // the halo
    final hr = R * (1.28 + .12 * breath);
    _haloPaint
      ..blendMode = plus
      ..shader = ui.Gradient.radial(o, hr, [
        col.withValues(alpha: 0),
        col.withValues(alpha: (p.dark ? .30 : .22) * k * (.55 + .45 * breath)),
        col.withValues(alpha: 0),
      ], const [.62, .8, 1]);
    c.drawCircle(o, hr, _haloPaint);
    if (dim) return;
    // two arcs turning against each other
    for (var i = 0; i < 2; i++) {
      final rr = R * (1.13 + .11 * i);
      final a0 = t * (i == 0 ? .12 : -.08) + i * 1.3;
      _arcPaint.color = (i == 0 ? gold : col).withValues(alpha: (p.dark ? .55 : .5) * (.6 + .4 * breath));
      for (var j = 0; j < 3; j++) {
        c.drawArc(Rect.fromCircle(center: o, radius: rr), a0 + j * math.pi * 2 / 3, .5 - .12 * i, false, _arcPaint);
      }
    }
    // qi drawn in along three spiral arms
    _dotPaint.blendMode = plus;
    const sp = .08;
    for (var arm = 0; arm < 3; arm++) {
      for (var j = 0; j < 3; j++) {
        final u = (t * sp + j / 3 + arm * .11) % 1;
        final rad = R * (1.46 - .50 * u);
        final ang = arm * math.pi * 2 / 3 + u * 2.6 + t * .12;
        final a = math.sin(u * math.pi) * (p.dark ? .55 : .45);
        final r = 1.1 + 1.5 * (1 - u);
        for (var tail = 0; tail < 3; tail++) {
          final at = o + Offset(math.cos(ang - tail * .07), math.sin(ang - tail * .07)) * (rad + tail * 1.6);
          _dotPaint.color = (j.isEven ? gold : col).withValues(alpha: a * (1 - tail * .34));
          c.drawCircle(at, r * (1 - tail * .22), _dotPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_AuraPainter o) => o.p != p || o.lc != lc || o.strong != strong || o.dim != dim;
}

/// a light crosses the child (the main button) every few seconds
class QiShimmer extends StatelessWidget {
  final double radius;
  final Widget child;
  const QiShimmer({super.key, required this.child, this.radius = 999});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final off = th.low || !qiOn || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    return RepaintBoundary(
      child: CustomPaint(foregroundPainter: off ? null : _ShimmerPainter(radius), child: child),
    );
  }
}

class _ShimmerPainter extends CustomPainter {
  final double radius;
  final Paint _paint = Paint()..blendMode = BlendMode.plus;
  _ShimmerPainter(this.radius) : super(repaint: qiT);
  @override
  void paint(Canvas c, Size s) {
    final u = (qiT.value / 4.8) % 1;
    if (u > .2 || qiT.value == 0) return;
    final k = u / .2;
    final x = (-.35 + 1.7 * k) * s.width;
    final bw = math.max(46.0, s.width * .22);
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(math.min(radius, s.height / 2))));
    c.transform(Matrix4.skewX(-.4).storage);
    _paint.shader = ui.Gradient.linear(Offset(x, 0), Offset(x + bw, 0), [
      const Color(0x00ffffff),
      Colors.white.withValues(alpha: .28 * math.sin(k * math.pi)),
      const Color(0x00ffffff),
    ], const [0, .5, 1]);
    c.drawRect(Rect.fromLTWH(x, 0, bw, s.height), _paint);
    c.restore();
  }

  @override
  bool shouldRepaint(_ShimmerPainter o) => o.radius != radius;
}

/// smoke curling up from the lit incense (drawn above its box)
class QiSmoke extends StatelessWidget {
  final double size;
  const QiSmoke({super.key, required this.size});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final off = th.low || !qiOn || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (off) return SizedBox.square(dimension: size);
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(size: Size.square(size), painter: _SmokePainter(th.p.dark)),
      ),
    );
  }
}

class _SmokePainter extends CustomPainter {
  final bool dark;
  final Paint _paint = Paint();
  _SmokePainter(this.dark) : super(repaint: qiT);
  @override
  void paint(Canvas c, Size s) {
    final t = qiT.value;
    if (t == 0) return;
    final col = dark ? Colors.white : const Color(0xff6b5a4e);
    for (var i = 0; i < 5; i++) {
      final u = (t * .28 + i / 5) % 1;
      final x = s.width * .5 + math.sin(u * 5 + i + t * .6) * s.width * .16 * u;
      final y = s.height * .12 - u * s.height * .62;
      _paint.color = col.withValues(alpha: .34 * math.sin(u * math.pi) * (1 - u * .4));
      c.drawCircle(Offset(x, y), 1.2 + 2.6 * u, _paint);
    }
  }

  @override
  bool shouldRepaint(_SmokePainter o) => o.dark != dark;
}

/// turns its child slowly (the 太极 of the cultivation days, once lit)
class QiSpin extends StatelessWidget {
  final bool on;
  final double secs;
  final Widget child;
  const QiSpin({super.key, required this.child, this.on = true, this.secs = 14});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    if (!on || th.low || !qiOn || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) return child;
    // RepaintBoundary INSIDE Transform.rotate caches the vector child once and lets the GPU rotate the layer.
    return AnimatedBuilder(
      animation: qiFastT,
      child: RepaintBoundary(child: child),
      builder: (c, child) => Transform.rotate(angle: qiFastT.value * math.pi * 2 / secs, child: child),
    );
  }
}
