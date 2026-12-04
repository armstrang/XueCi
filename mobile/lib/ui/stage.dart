/// v14: the stage the screens play on. Everything moves on springs and can be held by the finger.
/// - Between the tab screens (Home, HSKK/Bicara, Ujian, the Soul Sea) you swipe: the screen follows the finger 1:1,
///   the first and last ends are elastic, the painting changes its mode under the finger, and the release hands the
///   finger's speed to the spring. A tap on a tab more than one away starts half-way (only the two screens involved
///   are drawn, the ones between never flash past).
/// - A page (List, Cards, Quiz, …) grows out of the button that opened it, Home shrinks to .945 and dims 24 %; it
///   shrinks back into that button when it closes. Drag from the left edge (≤ 30 dp) to close it: the page follows
///   the finger and shrinks towards .70; past 110 dp or faster than 750 dp/s it goes home with the finger's speed,
///   otherwise it springs back.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../app/app.dart';
import 'frame_meter.dart';
import 'glass.dart';
import 'motion.dart';
import 'qi.dart';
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

enum _Kind { none, fade, slide, zoom, unzoom }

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
  Rect? _origin;
  // the origin each page grew from, so it can shrink back into it
  final _origins = <String, Rect>{};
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
    final tapped = TapOrigin.take();
    FrameMeter.mark('$from→$s');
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
    if (a >= 0 && b >= 0 && a != b) {
      _kind = _Kind.slide;
      _dir = b > a ? 1 : -1;
      // a jump of more than one tab starts half-way
      _t.value = (b - a).abs() > 1 ? .5 : 0;
      pagerPos.value = a.toDouble();
      springTo(_t, 1, Spr.glide, calm: calm);
    } else if (b < 0 && a >= 0 && tapped != null && !calm) {
      _kind = _Kind.zoom;
      _origin = tapped;
      _origins[s] = _origin!;
      _t.value = 0;
      springTo(_t, 1, Spr.zoom, eps: .004);
      HapticFeedback.lightImpact();
    } else if (a >= 0 && b < 0 || a < 0 && b < 0 || calm) {
      _kind = _Kind.fade;
      _t.value = 0;
      springTo(_t, 1, Spr.glide, calm: calm);
    } else {
      // a page closing back to a tab screen: into the button it came from
      var o = _origins.remove(from);
      final size = context.size ?? const Size(400, 800);
      // let go from the edge: the page flies home to the right with the finger's speed
      if (_edging) o = Rect.fromLTWH(size.width * .95, size.height * .15, size.width * .7, size.height * .7);
      if (o != null && !calm) {
        if (!_edging) _takeShot(from);
        _kind = _Kind.unzoom;
        _origin = o;
        _t.value = _edging ? _t.value : 1;
        springTo(_t, 0, Spr.close, v: _edgeV, eps: .004);
      } else {
        _kind = _Kind.fade;
        _t.value = 0;
        springTo(_t, 1, Spr.glide, calm: calm);
      }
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
    if (target != 0) HapticFeedback.selectionClick();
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
        if (to == 'soul' || to == 'bctstats') HapticFeedback.lightImpact();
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
      HapticFeedback.selectionClick();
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
    final th = Th.themeOf(context);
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
      final prev = _page(_prev!);
      body = AnimatedBuilder(
        animation: _t,
        builder: (c, _) {
          final t = _t.value;
          return Stack(
            children: [
              Transform.translate(offset: Offset(-_dir * t * size.width, 0), child: prev),
              Transform.translate(offset: Offset(_dir * (1 - t) * size.width, 0), child: cur),
            ],
          );
        },
      );
    } else if ((_kind == _Kind.zoom || _kind == _Kind.unzoom || _edging) && (_prev != null || _edging)) {
      // the page grows out of its button (or shrinks back into it, or is held by its edge)
      final under = _kind == _Kind.unzoom
          ? _cur
          : (_edging ? app.backTarget() : _prev!);
      final page = _kind == _Kind.unzoom ? _prev! : _cur;
      final o =
          _origin ??
          _origins[page] ??
          Rect.fromCenter(center: size.center(Offset.zero), width: size.width * .7, height: size.height * .7);
      body = AnimatedBuilder(
        animation: _t,
        builder: (c, _) {
          final t = _t.value;
          final k = t.clamp(-.1, 1.1);
          final edge = _edging && _kind == _Kind.none;
          // held by the edge: towards .70 and rounder; otherwise the button's rect
          final Rect r;
          if (edge) {
            final s = lerpD(.7, 1, k);
            final w = size.width * s, h = size.height * s;
            final dx = (1 - k) * size.width * .9;
            r = Rect.fromLTWH(dx + (size.width - w) / 2 * .2, (size.height - h) / 2, w, h);
          } else {
            r = Rect.fromLTRB(
              lerpD(o.left, 0, k),
              lerpD(o.top, 0, k),
              lerpD(o.right, size.width, k),
              lerpD(o.bottom, size.height, k),
            );
          }
          final s = (r.width / size.width).clamp(.05, 1.2);
          final rad = lerpD(edge ? 34 : 22, 0, k.clamp(0, 1));
          final dim = .14 * k.clamp(0.0, 1.0);
          final homeS = lerpD(1, .945, k.clamp(0, 1));
          return Stack(
            children: [
              Transform.scale(scale: homeS, child: _page(under)),
              IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: dim),
                  child: const SizedBox.expand(),
                ),
              ),
              Positioned.fromRect(
                rect: r,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(rad),
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: size.width,
                    maxWidth: size.width,
                    minHeight: size.height,
                    maxHeight: size.height,
                    child: Transform.scale(
                      scale: s,
                      alignment: Alignment.topLeft,
                      child: SizedBox(
                        width: size.width,
                        height: size.height,
                        child: Stack(
                          children: [
                            // the page brings its own low painting while it moves
                            // closing, the page's own painting fades with it (it was the dark block over the tile)
                            Positioned.fill(
                              child: _kind == _Kind.unzoom
                                  ? Opacity(opacity: ss(.35, .7, k), child: _PageGround(p: th.p))
                                  : _PageGround(p: th.p),
                            ),
                            Opacity(
                              // closing, the page is gone before it is small, so no dark block reaches the tile
                              opacity: _kind == _Kind.unzoom ? ss(.42, .85, k) : ss(.08, .45, k),
                              child: _kind == _Kind.unzoom && _shot != null
                                  ? RawImage(image: _shot, width: size.width, height: size.height, fit: BoxFit.fill)
                                  : _page(page),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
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

/// a page's own background while it grows or shrinks: the page colour and a low painting
class _PageGround extends StatelessWidget {
  final Pal p;
  const _PageGround({required this.p});
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: SkyPainter(p, still: !qiOn, mode: 1),
    child: const SizedBox.expand(),
  );
}
