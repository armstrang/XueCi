/// v14 shared element: the thing you touch becomes the next screen. Tapping the orb on Home sends a copy of it along a
/// curve (bent 44 dp) into the Soul Sea's orb while the pages slide; the copy fades at .62–.9 of the way and the real
/// orb appears under it. The landing point is read again every frame, so it lands true while the page still moves.
/// One `OverlayEntry`, transform and opacity only; with light motion there is no flight (the page simply opens).
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import 'motion.dart';
import 'orb.dart';
import 'theme.dart' show F;

class Flight {
  Flight._();

  /// on the Soul Sea orb's box (the landing place)
  static final soulOrb = GlobalKey(debugLabel: 'soulOrb');

  /// on the Laoshi Huhu pavilion orb's box (the landing place)
  static final laoshiOrb = GlobalKey(debugLabel: 'laoshiOrb');

  /// 0 → 1 while a flight is under way (null: none); the landing orb shows `ss(.62, .9, t)` of itself, Home's orb
  /// hides while its copy flies
  static final t = ValueNotifier<double?>(null);

  static OverlayEntry? _entry;
  static final SpringValue _s = SpringValue(0)..addListener(_follow);

  // the spring ticks before the frame is built, so listeners rebuild in the same frame without a build-time notify
  static void _follow() {
    if (_entry != null) t.value = _s.value;
  }

  /// the destination's opacity for the current flight
  static double arriveOf(double? v) => v == null ? 1 : ss(.62, .9, v);

  static void orbToSoul(BuildContext context, {required int realm, required int stage, required int count}) =>
      _fly(context, route: 'soul', targetKey: soulOrb, realm: realm, stage: stage, count: count);

  static void orbToLaoshi(BuildContext context, {required int realm, required int stage, required int count}) =>
      _fly(context, route: 'laoshi', targetKey: laoshiOrb, realm: realm, stage: stage, count: count);

  static void _fly(
    BuildContext context, {
    required String route,
    required GlobalKey targetKey,
    required int realm,
    required int stage,
    required int count,
  }) {
    final box = context.findRenderObject() as RenderBox?;
    final ov = Overlay.maybeOf(context, rootOverlay: true);
    if (calmOf(context) || box == null || !box.hasSize || ov == null) {
      app.go(route);
      return;
    }
    final from = box.localToGlobal(Offset.zero) & box.size;
    _end();
    _s.jump(0);
    t.value = 0;
    _entry = OverlayEntry(
      builder: (_) => DefaultTextStyle(
        style: _noLine,
        child: _Shuttle(from: from, targetKey: targetKey, realm: realm, stage: stage, count: count),
      ),
    );
    ov.insert(_entry!);
    app.go(route);
    _s.to(1, const Spr(.62, .84), done: _end, eps: .002);
  }

  static void _end() {
    _entry?.remove();
    _entry = null;
    t.value = null;
  }
}

class _Shuttle extends StatefulWidget {
  final Rect from;
  final GlobalKey targetKey;
  final int realm, stage, count;
  const _Shuttle({required this.from, required this.targetKey, required this.realm, required this.stage, required this.count});
  @override
  State<_Shuttle> createState() => _ShuttleState();
}

class _ShuttleState extends State<_Shuttle> {
  Rect? _last;

  /// the landing box now, in global coordinates (the page may still be sliding)
  Rect _to(Size screen) {
    final b = widget.targetKey.currentContext?.findRenderObject() as RenderBox?;
    if (b != null && b.attached && b.hasSize) {
      return _last = b.localToGlobal(Offset.zero) & b.size;
    }
    if (_last != null) return _last!;
    final d = screen.width * .54;
    return Rect.fromCenter(center: Offset(screen.width / 2, screen.height * .36), width: d, height: d);
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: Flight._s,
        child: WordOrb(count: widget.count, home: true, copy: true, realm: widget.realm, stage: widget.stage),
        builder: (c, child) {
          final v = Flight._s.value;
          final a = widget.from, b = _to(screen);
          final k = v.clamp(0.0, 1.05);
          // the centre moves along a bent path: straight lerp plus a bow to the left of the direction of travel
          final ca = a.center, cb = b.center;
          final dir = cb - ca;
          final len = dir.distance;
          final n = len < 1 ? Offset.zero : Offset(dir.dy, -dir.dx) / len;
          final c0 = Offset.lerp(ca, cb, k)! + n * (44 * math.sin(math.pi * k.clamp(0.0, 1.0)));
          final size = lerpD(a.width, b.width, k);
          final op = 1 - ss(.62, .9, v);
          if (op <= 0) return const SizedBox.shrink();
          return Stack(
            children: [
              Positioned(
                left: c0.dx - size / 2,
                top: c0.dy - size / 2,
                width: size,
                height: size,
                child: Opacity(opacity: op, child: child),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// v14 · hidup: the end of a round sends the words that grew (their hanzi on small paper chips) along a bow into the
/// Soul Sea seal; when the first lands the seal swells once (`sealPulse`). Transform and opacity only, one overlay;
/// with light motion only the seal's pulse.
class SealFlight {
  SealFlight._();

  /// on the Soul Sea seal of the tab bar
  static final seal = GlobalKey(debugLabel: 'seal');

  /// bumped when something lands in the seal
  static final pulse = ValueNotifier<int>(0);

  static OverlayEntry? _entry;

  static void fly(
    BuildContext context, {
    required Rect from,
    required List<String> hanzi,
    required Color ink,
    required Color paper,
  }) {
    final b = seal.currentContext?.findRenderObject() as RenderBox?;
    final ov = Overlay.maybeOf(context, rootOverlay: true);
    if (b == null || !b.attached || !b.hasSize || ov == null || hanzi.isEmpty) return;
    if (calmOf(context)) {
      pulse.value++;
      return;
    }
    final to = b.localToGlobal(Offset.zero) & b.size;
    _entry?.remove();
    _entry = OverlayEntry(
      builder: (_) => DefaultTextStyle(
        style: _noLine,
        child: _Chips(
        from: from,
        to: to,
        hanzi: hanzi.take(5).toList(),
        ink: ink,
        paper: paper,
        done: () {
          _entry?.remove();
          _entry = null;
        },
      ),
      ),
    );
    ov.insert(_entry!);
  }
}

class _Chips extends StatefulWidget {
  final Rect from, to;
  final List<String> hanzi;
  final Color ink, paper;
  final VoidCallback done;
  const _Chips({
    required this.from,
    required this.to,
    required this.hanzi,
    required this.ink,
    required this.paper,
    required this.done,
  });
  @override
  State<_Chips> createState() => _ChipsState();
}

class _ChipsState extends State<_Chips> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  bool _landed = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (!_landed && _c.value > .62) {
        _landed = true;
        SealFlight.pulse.value++;
      }
    });
    _c.forward().whenComplete(widget.done);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (c, _) {
        final n = widget.hanzi.length;
        return Stack(
          children: [
            for (var i = 0; i < n; i++)
              Builder(
                builder: (_) {
                  // each chip leaves a little after the one before it
                  final f = ((_c.value - i * .07) / .62).clamp(0.0, 1.0);
                  if (f <= 0 || f >= 1) return const SizedBox.shrink();
                  final e = Curves.easeInOutCubic.transform(f);
                  final a = widget.from.center + Offset((i - (n - 1) / 2) * 30, 0);
                  final b = widget.to.center;
                  // a bow above the straight way
                  final ctrl = Offset((a.dx + b.dx) / 2, math.min(a.dy, b.dy) - 70);
                  final pt = Offset(
                    (1 - e) * (1 - e) * a.dx + 2 * (1 - e) * e * ctrl.dx + e * e * b.dx,
                    (1 - e) * (1 - e) * a.dy + 2 * (1 - e) * e * ctrl.dy + e * e * b.dy,
                  );
                  final sc = 1 - .5 * e;
                  final op = f < .12 ? f / .12 : (f > .82 ? (1 - f) / .18 : 1.0);
                  return Positioned(
                    left: pt.dx - 18,
                    top: pt.dy - 18,
                    child: Opacity(
                      opacity: op.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: sc,
                        child: Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: widget.paper,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: const [
                              BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4)),
                            ],
                          ),
                          child: Text(
                            widget.hanzi[i],
                            maxLines: 1,
                            style: F
                                .s(
                                  widget.hanzi[i].length > 1 ? 13 : 19,
                                  family: F.hz,
                                  w: FontWeight.w700,
                                  c: widget.ink,
                                  h: 1,
                                )
                                .copyWith(decoration: TextDecoration.none),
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
  );
}

/// an overlay's own text style (without one Flutter underlines every line in yellow)
const _noLine = TextStyle(decoration: TextDecoration.none, color: Color(0xFFFFFFFF), fontSize: 14);
