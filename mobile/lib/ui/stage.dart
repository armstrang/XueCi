/// v14: the stage the screens play on. Everything moves on springs and can be held by the finger.
/// - Between the tab screens (Home, HSKK/Bicara, Ujian, the Soul Sea) you swipe: the screen follows the finger 1:1,
///   the first and last ends are elastic, the painting changes its mode under the finger, and the release hands the
///   finger's speed to the spring. A tap on a tab more than one away starts half-way (only the two screens involved
///   are drawn, the ones between never flash past).
/// - v14 · tinta (Josh: "make the motion one with the app"): a page (List, Cards, Quiz, …) rises like a sheet of paper
///   laid on the painting (56 dp, ≈450 ms, no bounce; v14 · sutra), the screen under it steps back to .94, dims 15 % and
///   rounds its corners like a card;
///   the tile's hanzi seal flies to the page's title as it rises and back into the tile when the page sinks (200 ms).
///   Tab screens cross-fade with a 16 dp shift. Drag from the left edge (≤ 30 dp) to close a page: it follows the
///   finger to the right; past 110 dp or faster than 750 dp/s it slides away with the finger's speed, otherwise it
///   springs back.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import 'frame_meter.dart';
import 'glass.dart';
import 'motion.dart';
import 'sky.dart';
import 'theme.dart';

/// the tab screens, in their order (the Soul Sea after Tests)
List<String> tabRoots() => ['home', app.bctMode ? 'talk' : 'hskk', 'exam', app.bctMode ? 'bctstats' : 'soul'];

int rootIndex(String s) => switch (s) {
  'home' => 0,
  'hskk' || 'talk' => 1,
  'exam' => 2,
  'soul' || 'stats' || 'bctstats' => 3,
  _ => -1,
};

/// the pager's position (0–3) while a finger holds it or a jump plays; the tab lens and the seal read it
final pagerPos = ValueNotifier<double>(-1);

/// Pieces that take horizontal drags themselves (the orb, a dial, a lens, the city) put this around them: a swipe that
/// starts on them never moves the pager.
class NoPager extends StatelessWidget {
  final Widget child;
  const NoPager({super.key, required this.child});
  static int _downs = 0;
  static bool get held => _downs > 0;
  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _downs++,
    onPointerUp: (_) => _downs = math.max(0, _downs - 1),
    onPointerCancel: (_) => _downs = math.max(0, _downs - 1),
    child: child,
  );
}

enum _Kind { none, fade, slide, rise, sink, edgeOut }

class ScreenStage extends StatefulWidget {
  final Widget Function(String s) build;
  final String Function(String s) keyOf;
  const ScreenStage({super.key, required this.build, required this.keyOf});
  @override
  State<ScreenStage> createState() => _StageState();
}

class _StageState extends State<ScreenStage> with TickerProviderStateMixin {
  late final AnimationController _t = AnimationController.unbounded(vsync: this, value: 1);
  late final AnimationController _drag = AnimationController.unbounded(vsync: this, value: 0);
  String _cur = app.screen;
  String? _prev;
  _Kind _kind = _Kind.none;
  int _dir = 1;
  // the seal each page's tile sent up, so it can fly back into the tile
  final _hops = <String, SealHop>{};
  SealHop? _hop;
  // a swipe between tab screens: the neighbour drawn beside the current one
  String? _nb;
  bool _paging = false;
  // a page held by its left edge
  bool _edging = false;
  final _vt = VTrack();

  bool get _calm => calmOf(context);

  void _slideTick() {
    if (_kind != _Kind.slide || _prev == null) return;
    final a = rootIndex(_prev!), b = rootIndex(_cur);
    if (a >= 0 && b >= 0) pagerPos.value = lerpD(a.toDouble(), b.toDouble(), _t.value.clamp(0.0, 1.05));
  }

  @override
  void initState() {
    super.initState();
    app.addListener(_onApp);
    SealHop.resting = () => _kind == _Kind.none && !_edging;
    _t.addListener(_slideTick);
    _t.addStatusListener((s) {
      if (s == AnimationStatus.completed || s == AnimationStatus.dismissed) {
        if (_kind != _Kind.none && !_t.isAnimating) _settle();
      }
    });
  }

  @override
  void dispose() {
    _shot?.dispose();
    app.removeListener(_onApp);
    _t.dispose();
    _drag.dispose();
    super.dispose();
  }

  /// v14 · cepat: the closing page as it last looked. Leaving a run clears it at once (Cards closed as an empty
  /// page), and a picture costs nothing to scale while the live page would be built and laid out every frame
  ui.Image? _shot;

  void _takeShot(String s) {
    _shot?.dispose();
    _shot = null;
    final rb = _keys[widget.keyOf(s)]?.currentContext?.findRenderObject();
    if (rb is! RenderRepaintBoundary || !rb.attached || !rb.hasSize) return;
    try {
      _shot = rb.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
    } catch (_) {
      _shot = null;
    }
  }

  void _settle() {
    FrameMeter.rest();
    _shot?.dispose();
    _shot = null;
    blurLive.value = true;
    if (!mounted) return;
    setState(() {
      _kind = _Kind.none;
      _prev = null;
      pagerPos.value = -1;
    });
  }

  void _onApp() {
    final s = app.screen;
    if (s == _cur || !mounted) return;
    final from = _cur;
    final a = rootIndex(from), b = rootIndex(s);
    TapOrigin.take(); // used once: a later change of screen never grows out of it
    FrameMeter.mark('$from→$s');
    // v14 · sutra: a move that is still running turns round where it is (Apple: every motion can be interrupted)
    final wasK = _kind, wasPrev = _prev, wasT = _t.value, wasV = _t.velocity, moving = _t.isAnimating;
    _prev = from;
    _cur = s;
    if (_paging) {
      // the swipe already moved it there
      _paging = false;
      _nb = null;
      _kind = _Kind.none;
      _prev = null;
      setState(() {});
      return;
    }
    final calm = _calm;
    _hop = null;
    if (calm) {
      _kind = _Kind.fade;
      _t.value = 0;
      springTo(_t, 1, Spr.calm, calm: true);
    } else if (a >= 0 && b >= 0 && a != b) {
      // tab screens: a cross-fade with a short shift
      _kind = _Kind.slide;
      _dir = b > a ? 1 : -1;
      _t.value = 0;
      pagerPos.value = a.toDouble();
      springTo(_t, 1, Spr.tab, eps: .004);
    } else if (_edging) {
      // let go from the edge: the page slides on to the right with the finger's speed
      _takeShot(from);
      _kind = _Kind.edgeOut;
      springTo(_t, 0, Spr.sink, v: _edgeV, eps: .004);
    } else if (b < 0 && (a >= 0 || app.cameFrom[from] != s)) {
      // (a page opened from a page rises too; going back to the page it came from sinks)
      // a page rises over the screen that opened it
      _kind = _Kind.rise;
      _hop = SealHop.take();
      if (_hop != null) _hops[s] = _hop!;
      final back = wasK == _Kind.sink && moving && wasPrev == s;
      _t.value = back ? wasT : 0;
      springTo(_t, 1, Spr.rise, v: back ? wasV : 0, eps: .004);
      Hx.open();
    } else if (a < 0) {
      // a page sinks back (to a tab screen or to the page that opened it)
      _takeShot(from);
      _kind = _Kind.sink;
      _hop = _hops.remove(from);
      final back = wasK == _Kind.rise && moving && wasPrev == s;
      _t.value = back ? wasT : 1;
      springTo(_t, 0, Spr.sink, v: back ? wasV : 0, eps: .004);
      Hx.close();
    } else {
      _kind = _Kind.fade;
      _t.value = 0;
      springTo(_t, 1, Spr.tab, eps: .004);
    }
    _edging = false;
    _edgeV = 0;
    blurLive.value = _kind == _Kind.none;
    setState(() {});
  }

  // ---------------------------------------------------------------- the pager
  void _pStart(DragStartDetails d) {
    if (NoPager.held || rootIndex(_cur) < 0 || _kind != _Kind.none) return;
    _drag.stop();
    _drag.value = 0;
    _vt.reset();
    _nb = null;
  }

  void _pUpdate(DragUpdateDetails d) {
    if (rootIndex(_cur) < 0 || _kind != _Kind.none) return;
    if (NoPager.held && _drag.value == 0) return;
    final w = context.size?.width ?? 400;
    final i = rootIndex(_cur);
    var x = _drag.value + d.delta.dx / w;
    // the first and the last screen give way like rubber
    final roots = tabRoots();
    if ((i == 0 && x > 0) || (i == roots.length - 1 && x < 0)) {
      x = _drag.value + d.delta.dx / w * .35;
      x = x.clamp(-.18, .18);
    }
    _drag.value = x.clamp(-1.0, 1.0);
    final n = x < 0 ? i + 1 : i - 1;
    final nb = n >= 0 && n < roots.length ? roots[n] : null;
    if (nb != _nb) setState(() => _nb = nb);
    pagerPos.value = i - x;
    _skyFollow(i, x);
  }

  void _skyFollow(int i, double x) {
    final roots = tabRoots();
    final f = x.abs().clamp(0.0, 1.0);
    final n = (x < 0 ? i + 1 : i - 1).clamp(0, roots.length - 1);
    sky.m.jump(lerpD(SkyCtl.modeOf(roots[i]), SkyCtl.modeOf(roots[n]), f));
  }

  void _pEnd(DragEndDetails d) {
    if (rootIndex(_cur) < 0 || _kind != _Kind.none) return;
    if (_drag.value == 0) return;
    final w = context.size?.width ?? 400;
    final v = d.velocity.pixelsPerSecond.dx / w;
    final x = _drag.value;
    final roots = tabRoots();
    final i = rootIndex(_cur);
    var target = 0.0;
    if (_nb != null && (x.abs() > .5 || (v.abs() > .9 && v.sign == x.sign))) target = x.sign;
    final calm = _calm;
    if (target != 0) Hx.tick();
    final ctl = springTo(_drag, target, Spr.glide, v: v, calm: calm);
    void tick() {
      pagerPos.value = i - _drag.value;
      _skyFollow(i, _drag.value);
    }

    _drag.addListener(tick);
    ctl.whenCompleteOrCancel(() {
      _drag.removeListener(tick);
      if (!mounted) return;
      if (target != 0) {
        final to = roots[(i - target).round().clamp(0, roots.length - 1)];
        _paging = true;
        _drag.value = 0;
        app.go(to);
        if (to == 'soul' || to == 'bctstats') Hx.open();
      } else {
        setState(() => _nb = null);
        _drag.value = 0;
        pagerPos.value = -1;
        NoPager._downs = 0;
      }
      sky.m.to(SkyCtl.modeOf(app.screen), Spr.glide, calm: calm);
    });
  }

  // ---------------------------------------------------------------- a page held by its left edge
  double _edgeV = 0;
  bool _edgeOk = false;
  void _eStart(DragStartDetails d) {
    _edgeOk =
        rootIndex(_cur) < 0 &&
        d.globalPosition.dx <= 30 &&
        _kind == _Kind.none &&
        !const ['session', 'placement', 'bt', 'hkrun'].contains(_cur);
    if (!_edgeOk) return;
    _edging = true;
    _vt.reset();
    _t.value = 1;
    setState(() {});
  }

  void _eUpdate(DragUpdateDetails d) {
    if (!_edgeOk) return;
    final w = context.size?.width ?? 400;
    _t.value = (_t.value - d.delta.dx / (w * .9)).clamp(0.0, 1.0);
  }

  void _eEnd(DragEndDetails d) {
    if (!_edgeOk) return;
    _edgeOk = false;
    final w = context.size?.width ?? 400;
    final v = d.velocity.pixelsPerSecond.dx;
    final moved = (1 - _t.value) * w * .9;
    if (moved > 110 || v > 750) {
      _edgeV = -v / (w * .9);
      Hx.close();
      _goBack();
    } else {
      _edging = false;
      springTo(_t, 1, Spr.bounce, v: -v / (w * .9), calm: _calm).whenCompleteOrCancel(() {
        if (mounted) setState(() {});
      });
    }
  }

  void _goBack() {
    if (app.backHook != null && app.backHook!()) {
      _edging = false;
      springTo(_t, 1, Spr.bounce);
      return;
    }
    app.go(app.backTarget());
  }

  // ---------------------------------------------------------------- drawing
  // one global key per screen: a screen keeps its state while the stage wraps it differently (a swipe, a zoom, a
  // fade, standing still)
  final _keys = <String, GlobalKey>{};
  Widget _page(String s) {
    final k = widget.keyOf(s);
    // v14 · cepat: always the full screen. Inside the moving stacks a page got loose constraints and Home shrank to
    // nothing, its content laid out far below the screen until the move ended (Josh's "lag" when going back Home)
    return SizedBox.expand(
      child: RepaintBoundary(
        key: _keys.putIfAbsent(k, () => GlobalKey(debugLabel: 'screen:$k')),
        child: widget.build(s),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // blur rests while a swipe or the edge moves pages too
    final moving = _kind != _Kind.none || _nb != null || _edging;
    if (blurLive.value == moving) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final m = _kind != _Kind.none || _nb != null || _edging;
        if (mounted && blurLive.value == m) blurLive.value = !m;
      });
    }
    final size = MediaQuery.sizeOf(context);
    final cur = _page(_cur);
    Widget body;
    if (_nb != null && _kind == _Kind.none) {
      // a swipe: the current screen and its neighbour side by side
      body = AnimatedBuilder(
        animation: _drag,
        builder: (c, _) {
          final x = _drag.value * size.width;
          final dir = rootIndex(_nb!) > rootIndex(_cur) ? 1 : -1;
          return Stack(
            children: [
              Transform.translate(offset: Offset(x + dir * size.width, 0), child: _page(_nb!)),
              Transform.translate(offset: Offset(x, 0), child: cur),
            ],
          );
        },
      );
    } else if (_kind == _Kind.slide && _prev != null) {
      // tab screens: the old one fades and drifts 16 dp away, the new one comes in from 16 dp
      final prev = _page(_prev!);
      body = AnimatedBuilder(
        animation: _t,
        builder: (c, _) {
          final t = _t.value.clamp(0.0, 1.0);
          return Stack(
            children: [
              if (t < .99)
                Opacity(
                  // the old one is mostly gone before the new one is strong (no double image), and the painting never shows bare
                  opacity: 1 - ss(0, .5, t),
                  child: Transform.translate(offset: Offset(-_dir * 16 * t, 0), child: prev),
                ),
              Opacity(
                opacity: ss(.15, .75, t),
                child: Transform.translate(offset: Offset(_dir * 16 * (1 - t), 0), child: cur),
              ),
            ],
          );
        },
      );
    } else if ((_kind == _Kind.rise || _kind == _Kind.sink || _kind == _Kind.edgeOut || _edging) &&
        (_prev != null || _edging)) {
      // a page lies over the screen under it like a sheet of paper on the painting
      final sinking = _kind == _Kind.sink || _kind == _Kind.edgeOut;
      final under = sinking ? _cur : (_edging ? app.backTarget() : _prev!);
      final page = sinking ? _prev! : _cur;
      final side = _kind == _Kind.edgeOut || (_edging && _kind == _Kind.none);
      final pageW = sinking && _shot != null
          ? RawImage(image: _shot, width: size.width, height: size.height, fit: BoxFit.fill)
          : _page(page);
      final sheet = Stack(
        children: [
          // the page brings its own low painting, so the screen under it never shows through
          const Positioned.fill(child: _PageGround()),
          Positioned.fill(child: pageW),
        ],
      );
      final hop = _hop;
      body = AnimatedBuilder(
        animation: _t,
        child: RepaintBoundary(child: sheet),
        builder: (c, child) {
          final k = _t.value.clamp(0.0, 1.0);
          final x = side ? (1 - k) * size.width : 0.0;
          final y = side ? 0.0 : (1 - k) * (sinking ? 40 : 56);
          // v14 · sutra: the page is there almost at once and then seen travelling the whole way (a fade that runs
          // with the move reads as a blink); it goes only at the very end of a sink
          final o = side ? 1.0 : (sinking ? ss(0, .3, k) : ss(0, .22, k));
          // the screen under it steps back like a card: smaller, darker, its corners rounding
          final r = 26 * k;
          final pr = side ? 0.0 : 26 * (1 - k);
          Widget moved = Transform.translate(offset: Offset(x, y), child: child);
          if (pr > .5) {
            moved = ClipRRect(borderRadius: BorderRadius.vertical(top: Radius.circular(pr)), child: moved);
          }
          return Stack(
            children: [
              const ColoredBox(color: Color(0xFF000000), child: SizedBox.expand()),
              Transform.scale(
                scale: lerpD(1, .94, k),
                child: r > .5
                    ? ClipRRect(borderRadius: BorderRadius.circular(r), child: _page(under))
                    : _page(under),
              ),
              IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: .15 * k),
                  child: const SizedBox.expand(),
                ),
              ),
              // a sinking page is only a picture: touches go to the screen under it
              IgnorePointer(
                ignoring: sinking,
                child: Opacity(opacity: o, child: moved),
              ),
              if (hop != null && !side) _Hop(hop: hop, k: k, top: MediaQuery.paddingOf(c).top, sinking: sinking),
            ],
          );
        },
      );
    } else if (_kind == _Kind.fade) {
      body = AnimatedBuilder(
        animation: _t,
        builder: (c, child) {
          final t = _t.value.clamp(0.0, 1.0);
          return Opacity(
            opacity: t,
            child: Transform.translate(offset: Offset(0, (1 - t) * 10), child: child),
          );
        },
        child: cur,
      );
    } else {
      body = cur;
    }
    final isRoot = rootIndex(_cur) >= 0;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (d) => isRoot ? _pStart(d) : _eStart(d),
      onHorizontalDragUpdate: (d) => isRoot ? _pUpdate(d) : _eUpdate(d),
      onHorizontalDragEnd: (d) => isRoot ? _pEnd(d) : _eEnd(d),
      child: body,
    );
  }
}

/// a page's own background while it moves: the page colour and the low painting, still (drawn once, then only moved)
class _PageGround extends StatelessWidget {
  const _PageGround();
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: SkyPainter(Th.themeOf(context).p, still: true, mode: 1),
      isComplex: true,
      child: const SizedBox.expand(),
    ),
  );
}

/// the tile's seal on its way to the page's title (rising) or back into the tile (sinking)
class _Hop extends StatelessWidget {
  final SealHop hop;
  final double k, top;
  final bool sinking;
  const _Hop({required this.hop, required this.k, required this.top, required this.sinking});
  @override
  Widget build(BuildContext context) {
    // where it lands: on the page's back button (the way back), else where that button usually stands
    final b = SealHop.target ?? Rect.fromLTWH(16, top + 8, 44, 44);
    final to = Rect.fromCenter(center: b.center, width: 30, height: 30);
    final f = Curves.easeInOutCubic.transform(k);
    final r = Rect.lerp(hop.from, to, f)!;
    // rising: seen from the tile, soaked into the back button as it lands; sinking: lifts off the button and is gone
    // as it settles into its tile
    final o = sinking ? ss(0, .1, k) * (1 - ss(.9, 1, k)) : 1 - ss(.82, .98, k);
    if (o <= .01) return const SizedBox.shrink();
    // a gentle arc: up and over, never a straight slide
    final lift = math.sin(math.pi * f) * 36;
    return Positioned.fromRect(
      rect: r.shift(Offset(0, -lift)),
      child: IgnorePointer(
        child: Opacity(
          opacity: o.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              color: hop.bg,
              borderRadius: BorderRadius.circular(r.width * .32),
              // lifted off the page while it flies
              boxShadow: [
                BoxShadow(
                  color: const Color(0x33000000),
                  blurRadius: 4 + 10 * math.sin(math.pi * f),
                  offset: Offset(0, 2 + 6 * math.sin(math.pi * f)),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  hop.han,
                  textScaler: TextScaler.noScaling,
                  locale: const Locale('zh', 'CN'),
                  style: F.s(16, family: F.hz, w: FontWeight.w700, c: hop.ink, h: 1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
