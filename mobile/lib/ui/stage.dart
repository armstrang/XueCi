/// v14: the stage the screens play on. Everything moves on springs and can be held by the finger.
/// - Between the tab screens (Home, HSKK/Bicara, Ujian, the Soul Sea) you swipe: the screen follows the finger 1:1,
///   the first and last ends are elastic, the painting changes its mode under the finger, and the release hands the
///   finger's speed to the spring. A tap on a tab more than one away starts half-way.
/// - v14 · sutra (Josh: "appear where the button is, out of it and back into it, extraordinarily smooth, at 60 Hz
///   too"): a page grows out of the control that was tapped (a container transform: a rounded rect that opens from
///   the button's rect to the screen, the page scaled to its width inside, fading in over its first fifth while it is
///   still small) and shrinks back into it when you go back, its picture fading out as it lands on the button. With no
///   button behind it (a page opened by the app) it rises from the bottom edge as one sheet of paper and falls away.
/// - **Pictures, not screens, move.** While anything moves, every screen on the stage and the painting behind are
///   drawn from a picture made once (`SnapshotWidget` with [stageSnap]); each frame only draws a few images, a clip
///   and a paint alpha ([_Look]: no offscreen layer), so it fits 16.7 ms at 60 Hz and 8.3 ms at 120 Hz. The clocks
///   inside the moving screens are held ([TickerMode]), so counters and rings start from the look of their picture
///   when the motion ends. Each move starts after the frame that builds and pictures its screens.
/// - Tab screens cross-fade from their pictures (old out, new in, overlapping, 12 dp drift). Drag from the left edge
///   (≤ 30 dp) to close a page: it follows the finger to the right; past 110 dp or faster than 750 dp/s it slides away
///   with the finger's speed, otherwise it springs back. Every move can be turned round half-way from where it is.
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
import 'qi.dart' show qiT;
import 'sky.dart';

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

enum _Kind { none, fade, slide, rise, sink, zoom, unzoom, edgeOut }

/// v14 · sutra: on while anything on the stage (or a sheet over it) moves: the screens and the painting are drawn
/// from pictures then
final stageSnap = SnapshotController();

/// v14 · sutra: a move waits for the frame that builds its screens and the one that pictures them. Tests that pump
/// in large steps turn this off (the move then starts at once, as before); the motion tests keep it on.
bool stagePrepare = true;

/// tests: each frame's look of the moving page (kind, the rect it fills, its alpha), when not null
List<(String, Rect, double)>? stageTrace;

/// the painting a screen stands on in its picture (a page: the low painting; a tab screen: its own mode, stirring on
/// Home as it was the moment it left), made once and kept per mode: while a screen moves its picture is drawn over it,
/// so nothing under it shows through and the painting changes with the screen
final _grounds = <double, (Object, ui.Image)>{};
ui.Image? skyGround(BuildContext context, Size size, double mode) {
  if (size.isEmpty) return null;
  final th = Th.themeOf(context);
  final dpr = MediaQuery.devicePixelRatioOf(context);
  final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  final still = calm || th.low || mode != 0;
  final key = (th.p, th.low, size, dpr, sky.world.value, sky.gate.value, sky.ex.value, sky.pull.value, sky.rise.value, still ? 0.0 : qiT.value);
  final had = _grounds[mode];
  if (had != null && had.$1 == key) return had.$2;
  try {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..scale(dpr);
    SkyPainter(th.p, low: th.low, still: still, mode: mode, asShell: true).paint(c, size);
    final pic = rec.endRecording();
    final img = pic.toImageSync((size.width * dpr).ceil(), (size.height * dpr).ceil());
    pic.dispose();
    _grounds[mode] = (key, img);
    // (a look may still draw the old one this frame: let it go after it)
    if (had != null) WidgetsBinding.instance.addPostFrameCallback((_) => had.$2.dispose());
    return img;
  } catch (_) {
    return had?.$2;
  }
}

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
  // a swipe between tab screens: the neighbour drawn beside the current one
  String? _nb;
  bool _paging = false;
  // a page held by its left edge
  bool _edging = false;
  final _vt = VTrack();
  // the two places a screen can stand: under (low) and over (top)
  final _low = MoveLook(), _top = MoveLook();
  // an arriving page takes touches once it is nearly in place (85 %): it then stands where a finger lands
  final _topTouch = ValueNotifier<bool>(true);
  // where each open page grew from (the button), and the screen it was opened on
  final _origins = <String, (Rect, String)>{};
  Rect? _from;
  Size _size = Size.zero;
  // the screens of this move have been pictured (from the frame after the one that built them)
  bool _pictured = false;
  int _gen = 0;

  bool get _calm => calmOf(context);
  bool get _moving => _kind != _Kind.none || _nb != null || _edging;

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
    _t.addListener(_fallen);
    _t.addListener(_apply);
    _drag.addListener(_apply);
    sheetHold.addListener(_snapSync);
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
    sheetHold.removeListener(_snapSync);
    _t.dispose();
    _drag.dispose();
    _low.dispose();
    _top.dispose();
    _topTouch.dispose();
    super.dispose();
  }

  /// pictures on while the stage moves (once its screens are built and settled) or a sheet moves
  void _snapSync() => stageSnap.allowSnapshotting = (_moving && _pictured) || sheetHold.value > 0;

  /// picture the screens after the frame that builds them (anything measured after a first frame is in place by the
  /// second), then run [start] after the frame that takes the pictures
  void _prepare(void Function() start) {
    final gen = ++_gen;
    if (!stagePrepare) {
      _pictured = true;
      if (_kind == _Kind.slide) sky.m.jump(SkyCtl.modeOf(_cur));
      _snapSync();
      start();
      return;
    }
    _pictured = false;
    _snapSync();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || gen != _gen || !_moving) return;
      _pictured = true;
      // between tab screens each picture carries its own painting: the painting behind takes the new one's mode now
      // (under the pictures), not frozen in the old one until the end
      if (_kind == _Kind.slide) sky.m.jump(SkyCtl.modeOf(_cur));
      _snapSync();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && gen == _gen && _moving) start();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// every move aims a little past its end, so it arrives still moving (nothing creeps the last pixels); it is done
  /// the moment it gets there
  void _fallen() {
    if (!_t.isAnimating) return;
    final v = _t.value;
    final done = switch (_kind) {
      _Kind.sink || _Kind.edgeOut || _Kind.unzoom => v <= 0,
      _Kind.zoom || _Kind.rise || _Kind.slide => v >= 1,
      _ => false,
    };
    if (!done) return;
    _t.stop();
    _t.value = v <= 0 ? 0 : 1;
    _settle();
  }

  /// start a move once its screens are built and pictured (those frames may be long: the motion must not jump); [v]
  /// is its speed at the start, small enough that no frame steps more than ≈60–70 dp at 60 Hz
  void _startAfterFrame(String s, _Kind k, double to, Spr spr, {double v = 0}) {
    _prepare(() {
      if (_kind != k || _cur != s || _t.isAnimating) return;
      springTo(_t, to, spr, v: v, eps: .003);
    });
  }

  /// v14 · cepat: the closing page as it last looked. Leaving a run clears it at once (Cards closed as an empty
  /// page), so its picture is taken before the stage changes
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
    // a page that rose now covers the screen: the painting behind takes the page's mode out of sight (it was held
    // still under the rising page instead of being repainted every frame)
    if (rootIndex(_cur) < 0) {
      final m = SkyCtl.modeOf(_cur);
      if (sky.m.target != m || sky.m.value != m) sky.m.jump(m);
    }
    _shot?.dispose();
    _shot = null;
    blurLive.value = true;
    if (!mounted) return;
    setState(() {
      _kind = _Kind.none;
      _prev = null;
      pagerPos.value = -1;
    });
    _low.reset();
    _top.reset();
    _gen++;
    _pictured = false;
    _snapSync();
  }

  /// a usable button rect: on the screen, not tiny, not most of the screen
  Rect? _origin(Rect? r) {
    if (r == null || _size.isEmpty) return null;
    final full = Offset.zero & _size;
    if (r.width < 32 || r.height < 24 || !full.overlaps(r)) return null;
    if (r.width * r.height > full.width * full.height * .5) return null;
    return r.intersect(full);
  }

  void _onApp() {
    final s = app.screen;
    if (s == _cur || !mounted) return;
    final from = _cur;
    final a = rootIndex(from), b = rootIndex(s);
    final tap = _origin(TapOrigin.take()); // used once: a later change of screen never grows out of it
    FrameMeter.mark('$from→$s');
    // a move that is still running turns round where it is (Apple: every motion can be interrupted)
    final wasK = _kind, wasPrev = _prev, wasT = _t.value, wasV = _t.velocity, moving = _t.isAnimating;
    _prev = from;
    _cur = s;
    if (_paging) {
      // the swipe already moved it there (and its painting with it)
      sky.m.jump(SkyCtl.modeOf(s));
      _paging = false;
      _nb = null;
      _kind = _Kind.none;
      _prev = null;
      setState(() {});
      _low.reset();
      _top.reset();
      _snapSync();
      return;
    }
    final calm = _calm;
    SealHop.take(); // (the flying seal is gone: it read as jitter)
    bool turned(List<_Kind> ks) => ks.contains(wasK) && moving && wasPrev == s;
    if (calm) {
      _kind = _Kind.fade;
      _t.value = 0;
      springTo(_t, 1, Spr.calm, calm: true);
    } else if (a >= 0 && b >= 0 && a != b) {
      // tab screens: a cross-fade of their pictures, started once the new one is built
      _kind = _Kind.slide;
      _dir = b > a ? 1 : -1;
      _t.stop();
      _t.value = 0;
      pagerPos.value = a.toDouble();
      _startAfterFrame(s, _Kind.slide, 1.02, Spr.tab, v: 1.5);
    } else if (_edging) {
      // let go from the edge: the page slides on to the right with the finger's speed
      _takeShot(from);
      _kind = _Kind.edgeOut;
      _origins.remove(from);
      springTo(_t, -.06, Spr.sink, v: _edgeV, eps: .003);
    } else if (b < 0 && (a >= 0 || app.cameFrom[from] != s)) {
      // (a page opened from a page opens too; going back to the page it came from closes)
      final back = turned([_Kind.sink, _Kind.unzoom]);
      final o = back && wasK == _Kind.unzoom ? _from : tap;
      _from = o;
      _kind = o != null ? _Kind.zoom : _Kind.rise;
      if (o != null) _origins[s] = (o, from);
      if (back) {
        // caught while closing: it opens again from where it is, with its speed
        _t.value = wasT.clamp(0.0, 1.0);
        springTo(_t, 1.015, Spr.rise, v: wasV, eps: .003);
      } else {
        _t.stop();
        _t.value = 0;
        _startAfterFrame(s, _kind, 1.015, Spr.rise, v: 1.6);
      }
      Hx.open();
    } else if (a < 0) {
      // a page closes back (to a tab screen or to the page that opened it): into its button when it has one
      _takeShot(from);
      final back = turned([_Kind.rise, _Kind.zoom]);
      final og = _origins.remove(from);
      final o = back ? (wasK == _Kind.zoom ? _from : null) : (og != null && og.$2 == s ? og.$1 : null);
      _from = o;
      _kind = o != null ? _Kind.unzoom : _Kind.sink;
      if (back) {
        _t.value = wasT.clamp(0.0, 1.0);
        springTo(_t, _kind == _Kind.sink ? -.06 : -.04, _kind == _Kind.sink ? Spr.fall : Spr.sink, v: wasV, eps: .003);
      } else {
        _t.stop();
        _t.value = 1;
        _startAfterFrame(
          s,
          _kind,
          _kind == _Kind.sink ? -.06 : -.04,
          _kind == _Kind.sink ? Spr.fall : Spr.sink,
          v: _kind == _Kind.sink ? -.4 : -.6,
        );
      }
      Hx.close();
    } else {
      _kind = _Kind.fade;
      _t.value = 0;
      springTo(_t, 1, Spr.tab, eps: .003);
    }
    _edging = false;
    _edgeV = 0;
    blurLive.value = _kind == _Kind.none;
    // a page's picture stands on its painting (a tab screen's picture is drawn over the painting itself)
    if (_kind == _Kind.slide) {
      _low.ground = skyGround(context, _size, SkyCtl.modeOf(from));
      _top.ground = skyGround(context, _size, SkyCtl.modeOf(s));
    } else {
      _low.ground = null;
      _top.ground = const [_Kind.zoom, _Kind.unzoom, _Kind.rise, _Kind.sink, _Kind.edgeOut].contains(_kind)
          ? skyGround(context, _size, 1)
          : null;
    }
    setState(() {});
    _snapSync();
    _apply();
  }

  /// lays this frame's looks on the two places (no rebuild: only the two pictures are drawn again)
  void _apply() {
    _applyLook();
    _topTouch.value = !(_kind == _Kind.zoom || _kind == _Kind.rise) || _t.value >= .85;
    final tr = stageTrace;
    if (tr != null && _kind != _Kind.none) {
      tr.add((_kind.name, _top.clip?.outerRect ?? _top.dst ?? (Offset.zero & _size), _top.alpha));
    }
  }

  void _applyLook() {
    final size = _size;
    if (size.isEmpty) return;
    final full = Offset.zero & size;
    final k = _t.value.clamp(0.0, 1.0);
    final dark = Th.themeOf(context).p.dark;
    if (_nb != null && _kind == _Kind.none) {
      final x = _drag.value * size.width;
      final dir = rootIndex(_nb!) > rootIndex(_cur) ? 1 : -1;
      _top.set(dst: full.shift(Offset(x, 0)));
      _low.set(dst: full.shift(Offset(x + dir * size.width, 0)));
      return;
    }
    switch (_kind) {
      case _Kind.zoom || _Kind.unzoom:
        final r = _from ?? full;
        final c = Rect.lerp(r, full, k)!;
        final rad = lerpD(math.min(24.0, r.shortestSide / 2), 0, k);
        // the page fills the box's width; it shows while the box is still small, so it is seen coming out of the
        // button (and going back into it)
        _top.set(
          dst: Rect.fromLTWH(c.left, c.top, c.width, c.width * size.height / size.width),
          clip: RRect.fromRectAndRadius(c, Radius.circular(rad)),
          alpha: ss(0, .2, k),
          shadow: k < .995 ? (dark ? .42 : .24) * ss(0, .25, k) : 0,
        );
        // the screen under it leans a little towards the button and dims
        final f = r.center, sc = 1 + .03 * k;
        _low.set(
          dst: Rect.fromLTRB(f.dx * (1 - sc), f.dy * (1 - sc), f.dx + (size.width - f.dx) * sc, f.dy + (size.height - f.dy) * sc),
          dim: .14 * k,
        );
      case _Kind.rise || _Kind.sink:
        final y = (1 - k) * (size.height + 24);
        final pr = 20 * (1 - k);
        final d = full.shift(Offset(0, y));
        _top.set(
          dst: d,
          clip: RRect.fromRectAndCorners(d, topLeft: Radius.circular(pr), topRight: Radius.circular(pr)),
          shadow: k < .995 ? (dark ? .4 : .2) : 0,
        );
        _low.set(dim: .12 * k);
      case _Kind.edgeOut:
        final d = full.shift(Offset((1 - k) * size.width, 0));
        _top.set(dst: d, clip: RRect.fromRectAndRadius(d, Radius.zero), shadow: k < .995 ? (dark ? .4 : .2) : 0);
        _low.set(dim: .12 * k);
      case _Kind.slide:
        _low.set(alpha: 1 - ss(0, .55, k), dst: full.shift(Offset(-_dir * 12 * k, 0)));
        _top.set(alpha: ss(.12, .7, k), dst: full.shift(Offset(_dir * 12 * (1 - k), 0)));
      case _Kind.fade:
        _low.reset();
        _top.set(alpha: k);
      case _Kind.none:
        if (_edging) {
          final d = full.shift(Offset((1 - k) * size.width, 0));
          _top.set(dst: d, clip: RRect.fromRectAndRadius(d, Radius.zero), shadow: k < .995 ? (dark ? .4 : .2) : 0);
          _low.set(dim: .12 * k);
        } else {
          _top.reset();
          _low.reset();
        }
    }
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
    if (nb != _nb) {
      final first = _nb == null;
      setState(() => _nb = nb);
      blurLive.value = false;
      // each screen slides with its own painting
      _top.ground = skyGround(context, _size, SkyCtl.modeOf(_cur));
      _low.ground = nb == null ? null : skyGround(context, _size, SkyCtl.modeOf(nb));
      if (first) _prepare(() {});
      _apply();
    }
    pagerPos.value = i - x;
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
    void tick() => pagerPos.value = i - _drag.value;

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
        blurLive.value = true;
        _low.reset();
        _top.reset();
        _gen++;
        _pictured = false;
        _snapSync();
      }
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
        !const ['session', 'placement', 'bt', 'hkrun', 'paper'].contains(_cur);
    if (!_edgeOk) return;
    _edging = true;
    _vt.reset();
    _t.value = 1;
    blurLive.value = false;
    _top.ground = skyGround(context, _size, 1);
    _low.ground = skyGround(context, _size, SkyCtl.modeOf(app.backTarget()));
    setState(() {});
    _prepare(() {});
    _apply();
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
      springTo(_t, 1, Spr.bounce, v: -v / (w * .9), calm: _calm).whenCompleteOrCancel(() {
        if (!mounted) return;
        _edging = false;
        blurLive.value = true;
        setState(() {});
        _low.reset();
        _top.reset();
        _gen++;
        _pictured = false;
        _snapSync();
      });
    }
  }

  void _goBack() {
    if (app.backHook != null && app.backHook!()) {
      springTo(_t, 1, Spr.bounce).whenCompleteOrCancel(() {
        if (!mounted) return;
        _edging = false;
        blurLive.value = true;
        setState(() {});
        _low.reset();
        _top.reset();
        _gen++;
        _pictured = false;
        _snapSync();
      });
      return;
    }
    app.go(app.backTarget());
  }

  // ---------------------------------------------------------------- drawing
  // one global key per screen: a screen keeps its state while the stage puts it in another place (under, over, at
  // rest); its clocks are held while anything moves
  final _keys = <String, GlobalKey>{};
  Widget _page(String s) {
    final k = widget.keyOf(s);
    // v14 · cepat: always the full screen (inside moving stacks a page once got loose constraints and shrank)
    return SizedBox.expand(
      child: RepaintBoundary(
        key: _keys.putIfAbsent(k, () => GlobalKey(debugLabel: 'screen:$k')),
        child: TickerMode(
          enabled: !_moving,
          child: Arriving(moving: _moving, child: widget.build(s)),
        ),
      ),
    );
  }

  /// a place on the stage: a screen drawn from its picture while anything moves
  Widget _place(MoveLook look, Widget child) => RepaintBoundary(
    child: SnapshotWidget(controller: stageSnap, mode: SnapshotMode.permissive, painter: look, child: child),
  );

  @override
  Widget build(BuildContext context) {
    // blur rests while a swipe or the edge moves pages too
    final moving = _moving;
    if (blurLive.value == moving) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final m = _moving;
        if (mounted && blurLive.value == m) blurLive.value = !m;
      });
    }
    final size = MediaQuery.sizeOf(context);
    if (size != _size) {
      _size = size;
      WidgetsBinding.instance.addPostFrameCallback((_) => _apply());
    }
    // which screen stands where
    String? low;
    Widget top;
    var topTouch = true, lowTouch = true;
    if (_nb != null && _kind == _Kind.none) {
      low = _nb;
      top = _page(_cur);
    } else if (_kind == _Kind.slide && _prev != null) {
      low = _prev;
      top = _page(_cur);
      lowTouch = false;
    } else if ((_kind == _Kind.zoom || _kind == _Kind.rise) && _prev != null) {
      low = _prev;
      top = _page(_cur);
      lowTouch = false;
    } else if ((_kind == _Kind.sink || _kind == _Kind.unzoom || _kind == _Kind.edgeOut) && _prev != null) {
      // a closing page is only a picture: touches go to the screen under it
      low = _cur;
      final shot = _shot;
      top = shot != null
          ? CustomPaint(painter: ShotPainter(shot, _top), size: Size.infinite)
          : _page(_prev!);
      topTouch = false;
    } else if (_edging) {
      low = app.backTarget();
      top = _page(_cur);
      lowTouch = false;
    } else {
      top = _page(_cur);
    }
    final topIsShot = top is CustomPaint;
    final body = Stack(
      children: [
        if (low != null) IgnorePointer(ignoring: !lowTouch, child: _place(_low, _page(low))),
        ValueListenableBuilder<bool>(
          valueListenable: _topTouch,
          child: topIsShot ? RepaintBoundary(child: SizedBox.expand(child: top)) : _place(_top, top),
          builder: (c, on, child) => IgnorePointer(ignoring: !topTouch || !on, child: child),
        ),
      ],
    );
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

/// v14 · sutra: a view that changes in place over the whole screen (the BCT study screen's home ↔ cards/quiz/words)
/// moves like a page of the stage: the new view grows out of the tile that was tapped and shrinks back into it (a
/// rising and falling sheet of paper when no tile is behind it), both drawn from pictures: the old view's last look
/// and the new one's first, over the painting
class ZoomSwap extends StatefulWidget {
  final String name;
  final Widget child;
  const ZoomSwap({super.key, required this.name, required this.child});
  @override
  State<ZoomSwap> createState() => _ZoomSwapState();
}

class _ZoomSwapState extends State<ZoomSwap> with SingleTickerProviderStateMixin {
  late final _t = AnimationController.unbounded(vsync: this, value: 1);
  final _key = GlobalKey();
  final _snap = SnapshotController();
  final _low = MoveLook(), _top = MoveLook();
  ui.Image? _old;
  Rect? _from;
  bool _open = true, _moving = false, _held = false;
  int _gen = 0;
  final _touch = ValueNotifier<bool>(true);
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _t.addListener(_apply);
    _t.addStatusListener((st) {
      if ((st == AnimationStatus.completed || st == AnimationStatus.dismissed) && _moving && !_t.isAnimating) _rest();
    });
  }

  @override
  void dispose() {
    _hold(false);
    _t.dispose();
    _touch.dispose();
    _old?.dispose();
    _snap.dispose();
    _low.dispose();
    _top.dispose();
    super.dispose();
  }

  void _hold(bool on) {
    if (on == _held) return;
    _held = on;
    blurHold.value += on ? 1 : -1;
  }

  @override
  void didUpdateWidget(ZoomSwap old) {
    super.didUpdateWidget(old);
    if (old.name == widget.name) return;
    final calm = calmOf(context);
    _open = widget.name != 'home';
    final box = context.findRenderObject();
    final size = box is RenderBox && box.hasSize ? box.size : Size.zero;
    if (_open) {
      // the tile it grows out of (kept for the way back)
      final r = TapOrigin.take();
      Rect? loc;
      if (r != null && box is RenderBox && box.hasSize) {
        loc = box.globalToLocal(r.topLeft) & r.size;
        final full = Offset.zero & size;
        if (loc.width < 32 ||
            loc.height < 24 ||
            !full.overlaps(loc) ||
            loc.width * loc.height > full.width * full.height * .5) {
          loc = null;
        }
      }
      _from = loc;
    }
    // the old view as it last looked
    _old?.dispose();
    _old = null;
    final rb = _key.currentContext?.findRenderObject();
    if (!calm && rb is RenderRepaintBoundary && rb.attached && rb.hasSize && !size.isEmpty) {
      try {
        _old = rb.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
      } catch (_) {
        _old = null;
      }
    }
    if (_old == null) {
      _rest();
      return;
    }
    _size = size;
    _moving = true;
    _low.ground = null;
    _top.ground = skyGround(context, size, sky.m.value);
    _t.stop();
    _t.value = _open ? 0 : 1;
    final to = _open ? 1.015 : (_from != null ? -.04 : -.06);
    final spr = _open ? Spr.rise : (_from != null ? Spr.sink : Spr.fall);
    // frame 1 builds the new view (unseen: it opens from nothing, or lies under the old picture); after it, blur
    // rests and the views are pictured (frame 2); after that the move starts
    final gen = ++_gen;
    if (!stagePrepare) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _moving && gen == _gen) _hold(true);
      });
      _snap.allowSnapshotting = true;
      springTo(_t, to, spr, v: _open ? 1.6 : -.4, eps: .003);
      _apply();
      _open ? Hx.open() : Hx.close();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_moving || gen != _gen) return;
      _hold(true);
      _snap.allowSnapshotting = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_moving || gen != _gen || _t.isAnimating) return;
        springTo(_t, to, spr, v: _open ? 1.6 : -.4, eps: .003);
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
    _apply();
    _open ? Hx.open() : Hx.close();
  }

  void _rest() {
    _moving = false;
    _touch.value = true;
    _hold(false);
    _snap.allowSnapshotting = false;
    _old?.dispose();
    _old = null;
    _low.reset();
    _top.reset();
    if (mounted) setState(() {});
  }

  void _apply() {
    _touch.value = !_moving || !_open || _t.value >= .85;
    if (!_moving || _size.isEmpty) return;
    final size = _size;
    final full = Offset.zero & size;
    final k = _t.value.clamp(0.0, 1.0);
    final dark = Th.themeOf(context).p.dark;
    final r = _from;
    if (_t.isAnimating && (_open ? _t.value >= 1 : _t.value <= 0)) {
      _t.stop();
      _rest();
      return;
    }
    if (r != null) {
      final c = Rect.lerp(r, full, k)!;
      final rad = lerpD(math.min(24.0, r.shortestSide / 2), 0, k);
      _top.set(
        dst: Rect.fromLTWH(c.left, c.top, c.width, c.width * size.height / size.width),
        clip: RRect.fromRectAndRadius(c, Radius.circular(rad)),
        alpha: ss(0, .2, k),
        shadow: k < .995 ? (dark ? .42 : .24) * ss(0, .25, k) : 0,
      );
      final f = r.center, sc = 1 + .03 * k;
      _low.set(
        dst: Rect.fromLTRB(f.dx * (1 - sc), f.dy * (1 - sc), f.dx + (size.width - f.dx) * sc, f.dy + (size.height - f.dy) * sc),
        dim: .14 * k,
      );
    } else {
      final d = full.shift(Offset(0, (1 - k) * (size.height + 24)));
      final pr = 20 * (1 - k);
      _top.set(
        dst: d,
        clip: RRect.fromRectAndCorners(d, topLeft: Radius.circular(pr), topRight: Radius.circular(pr)),
        shadow: k < .995 ? (dark ? .4 : .2) : 0,
      );
      _low.set(dim: .12 * k);
    }
  }

  @override
  Widget build(BuildContext context) {
    final old = _old;
    final moving = _moving && old != null;
    // the live view: over the old picture when it opens, under it when it closes
    final live = Positioned.fill(
      key: const ValueKey('live'),
      child: ValueListenableBuilder<bool>(
        valueListenable: _touch,
        builder: (c, on, child) => IgnorePointer(ignoring: !on, child: child),
        child: RepaintBoundary(
          child: SnapshotWidget(
            controller: _snap,
            mode: SnapshotMode.permissive,
            painter: moving && _open ? _top : _low,
            child: RepaintBoundary(
              key: _key,
              child: TickerMode(
                enabled: !moving,
                child: Arriving(moving: moving, child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
    return Stack(
      children: [
        if (moving && _open)
          Positioned.fill(
            key: const ValueKey('under'),
            child: IgnorePointer(child: CustomPaint(painter: ShotPainter(old, _low))),
          ),
        live,
        if (moving && !_open)
          Positioned.fill(
            key: const ValueKey('over'),
            child: IgnorePointer(child: CustomPaint(painter: ShotPainter(old, _top))),
          ),
      ],
    );
  }
}
