/// v14 motion: everything that can be touched moves on springs (SwiftUI-style: response = period in seconds,
/// damping = ratio). A spring has a position and a velocity, so it can be stopped, reversed and handed the finger's
/// speed at any moment. Light motion (the phone's "remove animations" or low effects) turns every spring into a
/// critically damped .24 s one: no bounce, no inherited speed.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../app/app.dart';

class Spr {
  final double response, damping;
  const Spr(this.response, this.damping);

  /// press in (v14 · sutra: scale .965, the moment the finger lands)
  static const pin = Spr(.12, 1);

  /// press out: a soft spring back with a trace of give (was .36/.5, which read as jelly)
  static const pout = Spr(.34, .72);

  /// a question leaves, feedback comes down
  static const snap = Spr(.32, .92);

  /// tab change, summary comes in
  static const glide = Spr(.38, .86);

  /// a new question, a card coming back, the painting let go, a word peek
  static const bounce = Spr(.42, .68);

  /// segment lenses
  static const lens = Spr(.34, .72);

  /// sheets and feedback cards rising
  static const sheet = Spr(.44, .82);

  /// a page growing out of its button (v14 · mulus: quicker, no long tail; was .5/.86)
  static const zoom = Spr(.36, .92);

  /// a page shrinking back into its button, a sheet going down (v14 · mulus: was .42/.9)
  static const close = Spr(.3, 1);

  /// v14 · sutra (Josh: "too fast, a placebo; smooth like an Apple device"): a page rising the full height like paper
  /// (≈450 ms, no bounce), falling away (≈310 ms to out of sight, still moving), tab screens cross-fading (≈320 ms)
  static const rise = Spr(.5, 1);
  static const sink = Spr(.42, 1);
  static const tab = Spr(.38, 1);

  /// v14 · sutra: a page with no button behind it falling away the full height (no frame steps more than ~70 dp at
  /// 60 Hz over its ~970 dp way)
  static const fall = Spr(.56, 1);

  /// a calm, critically damped move
  static const soft = Spr(.5, 1);

  /// the HSK ↔ BCT world change (≈1 s)
  static const world = Spr(.92, .96);

  /// a card flipping in 3D
  static const flip = Spr(.55, .72);

  /// light motion
  static const calm = Spr(.24, 1);

  SpringDescription get desc => SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: math.pow(2 * math.pi / response, 2).toDouble(),
    ratio: damping,
  );
}

/// light motion: the phone asks for no animations, or the low-effects setting is on
bool calmOf(BuildContext c) => (MediaQuery.maybeDisableAnimationsOf(c) ?? false) || app.fx == 'low';

/// Runs [c] (an unbounded controller) to [to] on spring [s], starting with velocity [v] (value units per second).
/// Calm: the critically damped .24 s spring without the inherited velocity.
TickerFuture springTo(AnimationController c, double to, Spr s, {double v = 0, bool calm = false, double eps = .001}) {
  final sp = calm ? Spr.calm : s;
  final sim = SpringSimulation(
    sp.desc,
    c.value,
    to,
    calm ? 0 : v,
    tolerance: Tolerance(distance: eps, velocity: eps * 20),
  );
  return c.animateWith(sim);
}

/// rubber band past an edge: the further you pull, the less it moves (iOS feel)
double rubber(double over, double dim, {double k = .55}) {
  if (over == 0) return 0;
  final s = over.sign, x = over.abs();
  return s * (1 - 1 / (x * k / dim + 1)) * dim;
}

/// a smoothstep between [a] and [b]
double ss(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

double lerpD(double a, double b, double t) => a + (b - a) * t;

/// A spring-driven value that is not tied to a widget's life: the sky's mode, the world, a pull. Listeners read
/// [value]; [to] springs it, [jump] sets it. One ticker, alive only while it moves.
class SpringValue extends ChangeNotifier implements ValueListenable<double> {
  double _x;
  double _v = 0;
  Simulation? _sim;
  Ticker? _ticker;
  Duration _t0 = Duration.zero;
  VoidCallback? _done;
  double _target = 0;
  SpringValue(this._x);

  double get target => _sim == null ? _x : _target;

  @override
  double get value => _x;
  double get velocity => _v;
  bool get moving => _sim != null;

  void jump(double x) {
    _stop();
    _x = x;
    _v = 0;
    notifyListeners();
  }

  void to(double target, Spr s, {double? v, bool calm = false, VoidCallback? done, double eps = .001}) {
    final sp = calm ? Spr.calm : s;
    _sim = SpringSimulation(
      sp.desc,
      _x,
      target,
      calm ? 0 : (v ?? _v),
      tolerance: Tolerance(distance: eps, velocity: eps * 20),
    );
    _done = done;
    _target = target;
    _ticker ??= Ticker(_tick, debugLabel: 'SpringValue');
    if (!_ticker!.isActive) {
      _t0 = Duration.zero;
      _ticker!.start();
    } else {
      // restart the clock for the new simulation
      _ticker!.stop();
      _t0 = Duration.zero;
      _ticker!.start();
    }
  }

  void _tick(Duration el) {
    final sim = _sim;
    if (sim == null) return;
    final t = (el - _t0).inMicroseconds / 1e6;
    _x = sim.x(t);
    _v = sim.dx(t);
    if (sim.isDone(t)) {
      _x = _target;
      _v = 0;
      final d = _done;
      _stop();
      notifyListeners();
      d?.call();
      return;
    }
    notifyListeners();
  }

  void _stop() {
    _sim = null;
    _done = null;
    _ticker?.stop();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }
}

/// A velocity tracker for pointer moves: the last 100 ms (like the prototype's tracker()).
class VTrack {
  final _pts = <(double, double, int)>[];
  void reset() => _pts.clear();
  void add(Offset p, Duration t) {
    final us = t.inMicroseconds;
    _pts.add((p.dx, p.dy, us));
    while (_pts.length > 2 && us - _pts.first.$3 > 100000) {
      _pts.removeAt(0);
    }
  }

  Offset get v {
    if (_pts.length < 2) return Offset.zero;
    final a = _pts.first, b = _pts.last;
    final dt = math.max(.008, (b.$3 - a.$3) / 1e6);
    return Offset((b.$1 - a.$1) / dt, (b.$2 - a.$2) / dt);
  }
}

/// Pressed buttons note where they are, so a page can grow out of the one that opened it.
/// v14 · tinta: the hanzi seal of the tile that opened a page (卡 问 列 语 …). The stage flies it from the tile to the
/// page's title as the page rises, and back into the tile when the page goes, so one thing moves clearly while the rest
/// stays calm.
class SealHop {
  final String han;
  final Color bg, ink;
  final Rect from;
  const SealHop(this.han, this.bg, this.ink, this.from);
  static SealHop? _armed;
  static int _at = 0;
  static void arm(SealHop h) {
    _armed = h;
    _at = DateTime.now().millisecondsSinceEpoch;
  }

  /// where the open page's back button stands (the seal lands on it: the way back); set by [HopTarget]
  static Rect? target;

  /// set by the stage: whether pages are standing still
  static bool Function() resting = () => true;

  static SealHop? take() {
    final h = _armed;
    _armed = null;
    return h != null && DateTime.now().millisecondsSinceEpoch - _at < 1200 ? h : null;
  }
}

class TapOrigin {
  static Rect? rect;
  static int at = 0;
  static void note(Rect r) {
    rect = r;
    at = DateTime.now().millisecondsSinceEpoch;
  }

  /// the rect of a press in the last moment (a tap that led to a new screen)
  static Rect? fresh() => rect != null && DateTime.now().millisecondsSinceEpoch - at < 1200 ? rect : null;

  /// the press that led to this change of screen, used once (a later change of screen never grows out of it)
  static Rect? take() {
    final r = fresh();
    rect = null;
    return r;
  }
}

/// marks the page's back button as the place the seal lands
class HopTarget extends StatelessWidget {
  final Widget child;
  const HopTarget({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final rb = context.findRenderObject();
      // only at rest: while the page moves its place is not yet its place
      if (rb is RenderBox && rb.attached && rb.hasSize && SealHop.resting()) {
        // the page may still be moving: the place it will rest at is its layout box, without the move
        final at = rb.localToGlobal(Offset.zero);
        SealHop.target = Rect.fromLTWH(at.dx, at.dy, rb.size.width, rb.size.height);
      }
    });
    return child;
  }
}

/// v14 · tinta: the one way content changes inside a page (the next question, the next card, a grammar view): it
/// rises 8 dp as it appears (180 ms); the old one leaves at once
Widget inkSwap(Widget w, Animation<double> a) => AnimatedBuilder(
  animation: a,
  child: w,
  builder: (c, child) => Opacity(
    opacity: a.value.clamp(0.0, 1.0),
    child: Transform.translate(offset: Offset(0, (1 - a.value) * 8), child: child),
  ),
);

/// v14 · sutra (Josh: "extraordinarily smooth, at 60 Hz too"): how a screen's picture is drawn this frame while it
/// moves: scaled into [dst], clipped to [clip], faded by [alpha], over a [ground] picture (the painting a page stands
/// on), with a soft shadow under the clip and a dim over everything. All straight onto the canvas (images, one clip,
/// a paint alpha): no offscreen layer, so a frame of a move costs a few textured rectangles.
class MoveLook extends SnapshotPainter {
  Rect? dst;
  RRect? clip;
  double alpha = 1, dim = 0, shadow = 0;
  ui.Image? ground;

  bool get plain => dst == null && clip == null && alpha >= 1 && dim <= 0 && shadow <= 0;

  void set({Rect? dst, RRect? clip, double alpha = 1, double dim = 0, double shadow = 0}) {
    if (dst == this.dst && clip == this.clip && alpha == this.alpha && dim == this.dim && shadow == this.shadow) return;
    this.dst = dst;
    this.clip = clip;
    this.alpha = alpha;
    this.dim = dim;
    this.shadow = shadow;
    notifyListeners();
  }

  void reset() {
    ground = null;
    set();
  }

  void draw(Canvas c, Offset o, Size size, ui.Image img, Size src) {
    final d = (dst ?? Offset.zero & size).shift(o);
    final cl = clip?.shift(o);
    if (shadow > .002 && cl != null) {
      // (one radius on all corners: the GPU draws a blurred rounded rect in one pass)
      c.drawRRect(
        RRect.fromRectAndRadius(cl.outerRect.shift(const Offset(0, 10)), Radius.circular(cl.tlRadiusX)),
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, shadow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
      );
    }
    final a = alpha.clamp(0.0, 1.0);
    if (a > .002) {
      if (cl != null) {
        c.save();
        c.clipRRect(cl);
      }
      final paint = Paint()
        ..filterQuality = FilterQuality.low
        ..color = Color.fromRGBO(255, 255, 255, a);
      final g = ground;
      if (g != null) {
        c.drawImageRect(g, Offset.zero & Size(g.width.toDouble(), g.height.toDouble()), d, paint);
      }
      c.drawImageRect(img, Offset.zero & src, d, paint);
      if (cl != null) c.restore();
    }
    if (dim > .002) c.drawRect(o & size, Paint()..color = Color.fromRGBO(0, 0, 0, dim));
  }

  @override
  void paintSnapshot(PaintingContext context, Offset offset, Size size, ui.Image image, Size sourceSize, double pr) =>
      draw(context.canvas, offset, size, image, sourceSize);

  @override
  void paint(PaintingContext context, Offset offset, Size size, PaintingContextCallback painter) {
    // the live view (at rest, and in the frame or two before its picture is taken): it can be moved and faded; a view
    // that is scaled or rounded is not drawn live (it is unseen then: opening from nothing, or under a closing page)
    final d = dst;
    final moved = d != null && (d.width - size.width).abs() < .5 && (d.height - size.height).abs() < .5;
    final rounded = clip != null && (clip!.tlRadiusX > .01 || clip!.trRadiusX > .01 || clip!.blRadiusX > .01);
    if ((d != null && !moved) || rounded) return;
    void draw(PaintingContext c, Offset o) {
      if (alpha >= 1) {
        painter(c, o);
      } else if (alpha > .002) {
        c.pushOpacity(o, (alpha * 255).round(), painter);
      }
    }

    if (moved && d.topLeft != Offset.zero) {
      context.pushTransform(true, offset, Matrix4.translationValues(d.left, d.top, 0), draw);
    } else {
      draw(context, offset);
    }
    if (dim > .002) context.canvas.drawRect(offset & size, Paint()..color = Color.fromRGBO(0, 0, 0, dim));
  }

  @override
  bool shouldRepaint(covariant MoveLook old) => old != this;
}

/// a view that is closing: its picture, taken before it was left, drawn with a [MoveLook]
class ShotPainter extends CustomPainter {
  final ui.Image img;
  final MoveLook look;
  ShotPainter(this.img, this.look) : super(repaint: look);
  @override
  void paint(Canvas c, Size s) => look.draw(c, Offset.zero, s, img, Size(img.width.toDouble(), img.height.toDouble()));
  @override
  bool shouldRepaint(ShotPainter o) => o.img != img || o.look != look;
}
