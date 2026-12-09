/// v14: the word orb, a trackball. Each light is a word you have met (brightness = how well you remember it now,
/// colour = its HSK level, size = how solid it is), lines join words that share a character, the realm glows in the
/// middle. Turned like a real ball under the finger, in any direction: the point you hold follows the finger
/// (never inverted); let go and it keeps the finger's speed and slows down (friction e^(−1.55 t)); once it has
/// stopped, the slow turn comes back over 1.4 s. Light motion: no momentum, no turning by itself.
///
/// On Home a small one (150 lights) sits where the sun was: drag to turn, tap to open the Soul Sea. On the Soul Sea a
/// large one (320 lights): a tap shows the word under the finger.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show DeviceGestureSettings;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../data/words.dart';
import '../engine/fsrs.dart' as fsrs;
import 'glass.dart';
import 'motion.dart';
import 'theme.dart';

/// one projected light, for the opening's dots that land on the Home orb
typedef OrbPt = ({double x, double y, double d, int lv, double b});

class WordOrb extends StatefulWidget {
  final int count;
  final bool home;

  /// a flying copy (`Flight`): drawn like the Home orb but never registered as it
  final bool copy;
  final VoidCallback? onTap;
  final void Function(Word? w, Offset at)? onPick;
  final int realm, stage;

  /// an element key: the words that feed it take its colour and grow (the Soul Sea's dial)
  final String? focus;

  /// v14: a word written in brush at the heart of the orb (the Soul Sea: the realm)
  final String? core;

  /// v14: the hanzi of a few bright words near the rim, on the front (the Soul Sea)
  final bool labels;

  /// v14: which words feed an element (with [focus]: they take its colour, the rest step back)
  final bool Function(Word d, String el)? feeds;
  final String? semanticsLabel;
  const WordOrb({
    super.key,
    this.count = 150,
    this.home = true,
    this.onTap,
    this.copy = false,
    this.onPick,
    required this.realm,
    this.stage = 0,
    this.focus,
    this.core,
    this.labels = false,
    this.feeds,
    this.semanticsLabel,
  });

  /// the Home orb on screen (the opening flies its dots to it)
  static WordOrbState? home$;

  @override
  State<WordOrb> createState() => WordOrbState();
}

class OrbLight {
  final Word? d;
  final double rec, sol; // recall now 0–1, solidity 0–1
  final int lv;
  OrbLight(this.d, this.rec, this.sol, this.lv);
}

class WordOrbState extends State<WordOrb> with SingleTickerProviderStateMixin {
  static const autoW = .16; // rad/s
  late final Ticker _ticker = createTicker(_frame);
  final repaint = ValueNotifier<int>(0);
  List<OrbLight> lights = [];
  Float32List x = Float32List(0), y = Float32List(0), z = Float32List(0);
  Float32List px = Float32List(0), py = Float32List(0), pz = Float32List(0);
  Int32List edges = Int32List(0);
  Float32List edgeBuf = Float32List(0);
  // the orientation: a 3×3 matrix, row-major
  final m = Float64List.fromList([1, 0, 0, 0, 1, 0, 0, 0, 1]);
  double vx = 0, vy = 0; // momentum, px/s
  double autoK = 1; // the slow turn's strength 0–1
  double sinceStop = 99;
  double idle = 0; // seconds since the last touch
  double time = 0;
  bool dragging = false;
  Duration? _last;
  final _track = VTrack();
  int _frames = 0;
  String _built = '';
  double radius = 60;

  /// past the gate, on the Soul Sea: a second, wider shell of the new sky's words turns the other way (no touch)
  Float32List sx = Float32List(0), sy = Float32List(0), sz = Float32List(0);
  List<int> slv = const [];
  double shellA = 0;

  bool get _calm => calmOf(context);

  @override
  void initState() {
    super.initState();
    if (widget.home && !widget.copy) WordOrb.home$ = this;
    // a slight tilt so the ball reads as round from the first frame
    _rot(0, -.38);
    WidgetsBinding.instance.addPostFrameCallback((_) => _wake());
  }

  @override
  void dispose() {
    if (WordOrb.home$ == this) WordOrb.home$ = null;
    _ticker.dispose();
    repaint.dispose();
    super.dispose();
  }

  void _build() {
    final lm = app.lm;
    final t = lm.now();
    final list = <(Word, double, double)>[];
    for (final d in app.vocab.data) {
      final e = lm.mem[d.id];
      if (e == null) continue;
      final w = e.w;
      list.add((d, fsrs.rt((t - w[2]) / 1440, w[1], lm.decay), math.min(1.0, math.log(1 + w[1]) / math.log(121))));
    }
    list.sort((a, b) => b.$3.compareTo(a.$3));
    final keep = list.take(widget.count).toList()..sort((a, b) => a.$1.l != b.$1.l ? a.$1.l - b.$1.l : a.$1.n - b.$1.n);
    lights = [for (final (d, r, s) in keep) OrbLight(d, r, s, d.l)];
    // a new learner: the sea is still calm, a few lights only
    if (lights.length < 16) {
      for (var i = lights.length; i < 16; i++) {
        lights.add(OrbLight(null, .35, 0, 1));
      }
    }
    final n = lights.length;
    final ga = math.pi * (3 - math.sqrt(5));
    x = Float32List(n);
    y = Float32List(n);
    z = Float32List(n);
    px = Float32List(n);
    py = Float32List(n);
    pz = Float32List(n);
    for (var i = 0; i < n; i++) {
      final yy = n > 1 ? 1 - (2 * (i + .5)) / n : 0.0;
      final r = math.sqrt(1 - yy * yy);
      final th = i * ga;
      x[i] = math.cos(th) * r;
      y[i] = yy;
      z[i] = math.sin(th) * r;
    }
    // v14 (prototype): a wire mesh: each light to (most of) its two nearest neighbours, now and then a long thread
    // across; on the Fibonacci sphere the nearest ones sit at Fibonacci steps of the index
    var seed = 7;
    double rnd() => (seed = (seed * 16807) % 2147483647) / 2147483647;
    final e = <int>[];
    final fib = <int>[1, 2];
    while (fib.last < n) {
      fib.add(fib[fib.length - 1] + fib[fib.length - 2]);
    }
    for (var i = 0; i < n; i++) {
      var b1 = -1, b2 = -1;
      var d1 = 9.0, d2 = 9.0;
      for (final k in fib) {
        for (final j in [i - k, i + k]) {
          if (j < 0 || j >= n) continue;
          final dx = x[i] - x[j], dy = y[i] - y[j], dz = z[i] - z[j];
          final d = dx * dx + dy * dy + dz * dz;
          if (d < d1) {
            d2 = d1;
            b2 = b1;
            d1 = d;
            b1 = j;
          } else if (d < d2 && j != b1) {
            d2 = d;
            b2 = j;
          }
        }
      }
      for (final j in [b1, b2]) {
        if (j > i && rnd() < .75) {
          e
            ..add(i)
            ..add(j);
        }
      }
      if (rnd() < .06) {
        final j = (rnd() * n).floor();
        if (j != i) {
          e
            ..add(i)
            ..add(j);
        }
      }
    }
    edges = Int32List.fromList(e);
    edgeBuf = Float32List(edges.length * 2);
    // the shell: up to 120 words of the band past HSK 6, learned ones first
    if (!widget.home && app.band) {
      final band = [for (var l = 7; l <= 9; l++) ...app.by(l)];
      band.sort((a, b) => (lm.mem.containsKey(b.id) ? 1 : 0) - (lm.mem.containsKey(a.id) ? 1 : 0));
      final pick = <Word>[];
      final step = math.max(1, band.length ~/ 120);
      for (var i = 0; i < band.length && pick.length < 120; i += lm.mem.containsKey(band[i].id) ? 1 : step) {
        pick.add(band[i]);
      }
      final m = pick.length;
      sx = Float32List(m);
      sy = Float32List(m);
      sz = Float32List(m);
      slv = [for (final d in pick) d.l];
      for (var i = 0; i < m; i++) {
        final yy = m > 1 ? 1 - (2 * (i + .5)) / m : 0.0;
        final r = math.sqrt(1 - yy * yy);
        final th = i * ga + .7;
        sx[i] = math.cos(th) * r;
        sy[i] = yy;
        sz[i] = math.sin(th) * r;
      }
    } else {
      sx = sy = sz = Float32List(0);
      slv = const [];
    }
  }

  /// turn by a finger move (dx, dy) in px: the point under the finger goes with it
  void _rot(double dx, double dy) {
    final a = dx / math.max(20, radius), b = dy / math.max(20, radius);
    final ca = math.cos(a), sa = math.sin(a), cb = math.cos(b), sb = math.sin(b);
    // R = Rx(b) · Ry(a): Ry carries z into x (right), Rx carries z into y (down)
    final r = <double>[ca, 0, sa, -sb * sa, cb, sb * ca, -cb * sa, -sb, cb * ca];
    final out = List<double>.filled(9, 0);
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        out[i * 3 + j] = r[i * 3] * m[j] + r[i * 3 + 1] * m[3 + j] + r[i * 3 + 2] * m[6 + j];
      }
    }
    for (var i = 0; i < 9; i++) {
      m[i] = out[i];
    }
    if (++_frames % 60 == 0) _ortho();
  }

  /// Gram–Schmidt on the rows, so the ball never stretches
  void _ortho() {
    double dot(int a, int b) => m[a * 3] * m[b * 3] + m[a * 3 + 1] * m[b * 3 + 1] + m[a * 3 + 2] * m[b * 3 + 2];
    void norm(int a) {
      final l = math.sqrt(dot(a, a));
      for (var k = 0; k < 3; k++) {
        m[a * 3 + k] /= l;
      }
    }

    norm(0);
    final d1 = dot(1, 0);
    for (var k = 0; k < 3; k++) {
      m[3 + k] -= d1 * m[k];
    }
    norm(1);
    m[6] = m[1] * m[5] - m[2] * m[4];
    m[7] = m[2] * m[3] - m[0] * m[5];
    m[8] = m[0] * m[4] - m[1] * m[3];
  }

  void _wake() {
    idle = 0;
    if (!mounted || _ticker.isActive) return;
    if (_calm) {
      repaint.value++;
      return;
    }
    _last = null;
    _ticker.start();
  }

  void _frame(Duration el) {
    // v14 · tinta: while pages move the orb holds still (nothing to draw), and picks up where it was after
    if (!blurOn.value && !dragging) {
      _last = el;
      return;
    }
    final dt = _last == null ? 1 / 60 : math.min(.05, (el - _last!).inMicroseconds / 1e6);
    _last = el;
    time += dt;
    idle += dt;
    shellA -= .07 * dt * (1 - ((idle - 20) / 2).clamp(0.0, 1.0));
    if (!dragging) {
      final sp = math.sqrt(vx * vx + vy * vy);
      if (sp > 6) {
        _rot(vx * dt, vy * dt);
        final f = math.exp(-1.55 * dt);
        vx *= f;
        vy *= f;
        sinceStop = 0;
      } else {
        vx = vy = 0;
        sinceStop += dt;
      }
      // the slow turn comes back over 1.4 s after the ball stops (no jolt), and fades after 20 s without a touch
      final back = math.pow((sinceStop / 1.4).clamp(0.0, 1.0), 2).toDouble();
      final tire = (1 - (idle - 20) / 2).clamp(0.0, 1.0);
      autoK = back * tire;
      if (autoK > 0) _rot(autoW * radius * dt * autoK, 0);
    }
    repaint.value++;
    if (!dragging && vx == 0 && vy == 0 && autoK == 0 && idle > 22) {
      _ticker.stop();
      _last = null;
    }
  }

  /// the lights as they are on screen now (the opening's dots land on them)
  /// projected now (not from the last paint: the orb is hidden while the opening's dots fly to it), in the orb's own
  /// coordinates; with the orb's place on screen
  List<OrbPt> pts() {
    final side = _side;
    final cx = side / 2, cy = side / 2, r = radius;
    return [
      for (var i = 0; i < lights.length; i++)
        (
          x: cx + (m[0] * x[i] + m[1] * y[i] + m[2] * z[i]) * r,
          y: cy + (m[3] * x[i] + m[4] * y[i] + m[5] * z[i]) * r,
          d: m[6] * x[i] + m[7] * y[i] + m[8] * z[i],
          lv: lights[i].lv,
          b: lights[i].rec,
        ),
    ];
  }

  /// the orb's box on screen (global), or null before layout
  Rect? box() {
    final rb = context.findRenderObject();
    if (rb is! RenderBox || !rb.hasSize || !rb.attached) return null;
    return rb.localToGlobal(Offset.zero) & rb.size;
  }

  double _side = 0;

  /// the Soul Sea's word tip: the light it sticks to (-1: none); it turns with the orb
  int tipI = -1;

  /// the light colours of this palette (HSK 1 gold, the rest the theme's ink, as the prototype)
  Color colorOf(Pal p, int lv) => lv <= 1 ? p.sky.goldBar : p.sky.primary;

  TextPainter? _coreTp;
  String _coreKey = '';

  /// the realm in brush at the heart (laid out once per size and colour)
  TextPainter coreText(String t, double size, Color ink, Color glow) {
    final k = '$t|${size.toStringAsFixed(1)}|${ink.toARGB32()}';
    if (_coreTp != null && _coreKey == k) return _coreTp!;
    _coreKey = k;
    return _coreTp = TextPainter(
      text: TextSpan(
        text: t,
        style: F
            .s(size, family: F.brush, c: ink.withValues(alpha: .92), h: 1)
            .copyWith(shadows: [Shadow(color: glow.withValues(alpha: .95), blurRadius: 14)]),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  /// whether a word feeds an element (the Soul Sea's focus): set by the Soul Sea
  final _feedC = <String, bool>{};
  String _feedKey = '';
  bool feeds(Word d, String el) {
    final f = widget.feeds;
    if (f == null) return false;
    if (_feedKey != el) {
      _feedKey = el;
      _feedC.clear();
    }
    return _feedC[d.id] ??= f(d, el);
  }

  final _labelTp = <String, TextPainter>{};
  TextPainter labelOf(String h, Color ink) => _labelTp.putIfAbsent(
    '$h|${ink.toARGB32()}',
    () => TextPainter(
      text: TextSpan(
        text: h,
        style: F.s(12, family: F.hz, w: FontWeight.w500, c: ink),
      ),
      textDirection: TextDirection.ltr,
    )..layout(),
  );

  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final key = '${widget.count}|${widget.realm}|${app.lm.mem.length}|${app.band}';
    if (_built != key) {
      _built = key;
      _build();
    }
    final t = app.t;
    return LayoutBuilder(
      builder: (c, bc) {
        final s = math.min(bc.maxWidth, bc.maxHeight);
        radius = s * .42;
        _side = s;
        Offset? down;
        // v14 · sutra (Josh: "the orb is hard to spin, a swipe on it scrolls"): only the ball itself takes touches
        // (around it the page scrolls and pulls as usual), and on the ball it takes the drag after 8 px, before a
        // scroll or the Home pull (18 px) can
        return _BallHit(
          r: s * .47,
          child: MediaQuery(
            data: MediaQuery.of(c).copyWith(gestureSettings: const DeviceGestureSettings(touchSlop: 4)),
            child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (e) {
            dragging = true;
            down = e.localPosition;
            vx = vy = 0;
            _track.reset();
            _track.add(e.globalPosition, Duration(microseconds: (time * 1e6).round()));
            _wake();
          },
          onPanUpdate: (e) {
            _rot(e.delta.dx, e.delta.dy);
            _track.add(e.globalPosition, e.sourceTimeStamp ?? Duration(microseconds: (time * 1e6).round()));
            sinceStop = 0;
            autoK = 0;
            if (_calm) repaint.value++;
            _wake();
          },
          onPanEnd: (e) {
            dragging = false;
            if (!_calm) {
              final v = e.velocity.pixelsPerSecond;
              final sp = v.distance;
              final k = sp > 3200 ? 3200 / sp : 1.0;
              vx = v.dx * k;
              vy = v.dy * k;
            }
            _wake();
          },
          onPanCancel: () {
            dragging = false;
            _wake();
          },
          onTapUp: (e) {
            dragging = false;
            _wake();
            if (widget.home) {
              Hx.open();
              widget.onTap?.call();
              return;
            }
            var best = -1;
            var bd = 22.0 * 22;
            for (var i = 0; i < lights.length; i++) {
              if (pz[i] < 0 || lights[i].d == null) continue;
              final dx = px[i] - e.localPosition.dx, dy = py[i] - e.localPosition.dy;
              final q = dx * dx + dy * dy;
              if (q < bd) {
                bd = q;
                best = i;
              }
            }
            if (best >= 0) Hx.tick();
            if (best != tipI) setState(() => tipI = best);
            widget.onPick?.call(
              best >= 0 ? lights[best].d : null,
              best >= 0 ? Offset(px[best], py[best]) : (down ?? Offset.zero),
            );
          },
          child: Semantics(
            button: widget.home,
            label: widget.semanticsLabel ??
                (widget.home
                    ? '${t.tabSoul}, ${t.orbL(app.fmt(lights.where((l) => l.d != null).length))}'
                    : t.orbL(app.fmt(lights.length))),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    size: Size.square(s),
                    painter: _OrbPainter(this, th.p, th.rc, widget.realm, widget.focus, th.low),
                  ),
                ),
                // the tip sticks to its word and turns with the orb (faint while the word is behind)
                if (!widget.home && tipI >= 0 && tipI < lights.length && lights[tipI].d != null)
                  ValueListenableBuilder<int>(
                    valueListenable: repaint,
                    builder: (c, _, child) {
                      if (tipI >= px.length) return const SizedBox.shrink();
                      return Positioned(
                        left: px[tipI],
                        top: py[tipI],
                        child: IgnorePointer(
                          child: FractionalTranslation(
                            translation: const Offset(-.5, -1.25),
                            child: Opacity(opacity: pz[tipI] >= 0 ? 1 : .35, child: child),
                          ),
                        ),
                      );
                    },
                    child: _OrbTip(lights[tipI].d!),
                  ),
              ],
            ),
          ),
        ),
          ),
        );
      },
    );
  }
}

/// only the ball takes touches; around it they go to what lies under (the page's scroll, the Home pull)
class _BallHit extends SingleChildRenderObjectWidget {
  final double r;
  const _BallHit({required this.r, required super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _RBallHit(r);
  @override
  void updateRenderObject(BuildContext context, _RBallHit ro) => ro.r = r;
}

class _RBallHit extends RenderProxyBox {
  double r;
  _RBallHit(this.r);
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if ((position - size.center(Offset.zero)).distance > r) return false;
    return super.hitTest(result, position: position);
  }
}

class _OrbPainter extends CustomPainter {
  final WordOrbState s;
  final Pal p;
  final Color rc;
  final int realm;
  final String? focus;
  final bool low;
  _OrbPainter(this.s, this.p, this.rc, this.realm, this.focus, this.low) : super(repaint: s.repaint);

  static final _edge = Paint()..strokeWidth = .7;
  static final _dot = Paint();

  @override
  void paint(Canvas c, Size size) {
    size0 = size;
    final cx = size.width / 2, cy = size.height / 2, r = s.radius;
    final m = s.m;
    final n = s.lights.length;
    for (var i = 0; i < n; i++) {
      final X = s.x[i], Y = s.y[i], Z = s.z[i];
      final qx = m[0] * X + m[1] * Y + m[2] * Z;
      final qy = m[3] * X + m[4] * Y + m[5] * Z;
      final qz = m[6] * X + m[7] * Y + m[8] * Z;
      s.px[i] = cx + qx * r;
      s.py[i] = cy + qy * r;
      s.pz[i] = qz;
    }
    // the halo behind everything, breathing once in 6 s (prototype: the sky's halo colour)
    final br = .5 + .08 * math.sin(s.time * math.pi / 3);
    final glowC = p.sky.halo;
    final gr = r * .74;
    _half(c, false);
    c.drawCircle(
      Offset(cx, cy),
      gr,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(cx, cy),
          gr,
          [
            glowC.withValues(alpha: (.95 * (br + .3)).clamp(0.0, 1.0)),
            glowC.withValues(alpha: (.35 * (br + .3)).clamp(0.0, 1.0)),
            glowC.withValues(alpha: 0),
          ],
          const [0, .45, 1],
        ),
    );
    _shell(c, cx, cy, r, false);
    final core = s.widget.core;
    if (core != null) {
      final tp = s.coreText(core, r * .34, p.sky.skyInk, glowC);
      tp.paint(c, Offset(cx - tp.width / 2, cy - tp.height / 2 + 1));
    }
    _half(c, true);
    _shell(c, cx, cy, r, true);
  }

  /// the new sky round the orb: gold for its first and last levels, jade for the middle one, turning slowly the other way
  void _shell(Canvas c, double cx, double cy, double r, bool front) {
    final n = s.sx.length;
    if (n == 0) return;
    final ca = math.cos(s.shellA), sa = math.sin(s.shellA);
    const tilt = .32;
    final ct = math.cos(tilt), st = math.sin(tilt);
    final rr = r * 1.2;
    final gold = p.sky.goldBar, jade = const Color(0xFF7FD1BE);
    for (var i = 0; i < n; i++) {
      final x = s.sx[i] * ca + s.sz[i] * sa;
      final z0 = -s.sx[i] * sa + s.sz[i] * ca;
      final y = s.sy[i] * ct - z0 * st;
      final z = s.sy[i] * st + z0 * ct;
      if ((z >= 0) != front) continue;
      final dep = (z + 1) / 2;
      _dot.color = (s.slv[i] == 8 ? jade : gold).withValues(alpha: (.12 + .38 * dep) * (front ? 1 : .7));
      c.drawCircle(Offset(cx + x * rr, cy + y * rr), (.8 + .9 * dep) * (s.radius / 70).clamp(.8, 1.6), _dot);
    }
  }

  // the threads in four depth bands (each band one alpha: .04 + .22 · depth, the prototype's)
  static final _bands = List.generate(4, (_) => <double>[]);

  Size size0 = Size.zero;

  void _half(Canvas c, bool front) {
    final e = s.edges;
    for (final b in _bands) {
      b.clear();
    }
    for (var k = 0; k < e.length; k += 2) {
      final i = e[k], j = e[k + 1];
      final d = (s.pz[i] + s.pz[j] + 2) / 4; // 0 back … 1 front
      if ((d >= .5) != front) continue;
      final band = (d * 4).floor().clamp(0, 3);
      _bands[band].addAll([s.px[i], s.py[i], s.px[j], s.py[j]]);
    }
    final ink = p.sky.skyInk;
    for (var b = 0; b < 4; b++) {
      if (_bands[b].isEmpty) continue;
      final d = (b + .5) / 4;
      _edge.color = ink.withValues(alpha: (.04 + .22 * d) * (p.dark ? 1.1 : 1));
      c.drawRawPoints(ui.PointMode.lines, Float32List.fromList(_bands[b]), _edge);
    }
    final sc = (s.radius / 88).clamp(.7, 1.3);
    final focusC = focus != null && s.widget.feeds != null ? p.element(focus!) : null;
    for (var i = 0; i < s.lights.length; i++) {
      final dep = (s.pz[i] + 1) / 2;
      if ((dep >= .5) != front) continue;
      final l = s.lights[i];
      final b = l.d == null ? .35 : (.18 + .82 * l.rec);
      final hit = focusC != null && l.d != null && s.feeds(l.d!, focus!);
      final k = focusC == null ? 1.0 : (hit ? 1.45 : .38);
      final a = ((.14 + .86 * dep) * (.3 + .7 * b) * k).clamp(0.0, 1.0);
      final rr = 1.9 * (.5 + .95 * dep) * (.55 + .55 * b) * sc * (hit ? 1.4 : 1) * (i == s.tipI ? 1.9 : 1);
      final col = hit ? focusC : (l.lv <= 1 ? p.sky.goldBar : p.sky.primary);
      _dot.color = col.withValues(alpha: a);
      c.drawCircle(Offset(s.px[i], s.py[i]), rr, _dot);
      if (front && s.widget.labels && l.d != null && i != s.tipI) {
        final far = (Offset(s.px[i], s.py[i]) - Offset(size0.width / 2, size0.height / 2)).distance > s.radius * .44;
        final show = focusC != null ? (hit && dep > .66 && b > .6) : (dep > .88 && b > .84);
        if (far && show) {
          final tp = s.labelOf(l.d!.h, p.sky.skyInk);
          final la = focusC != null ? ((dep - .66) / .2).clamp(0.0, 1.0) : (((dep - .88) / .08).clamp(0.0, 1.0) * .8);
          c.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: la));
          tp.paint(c, Offset(s.px[i] + 5, s.py[i] - tp.height / 2));
          c.restore();
        }
      }
      if (i == s.tipI) {
        c.drawCircle(
          Offset(s.px[i], s.py[i]),
          rr + 5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = p.sky.skyInk.withValues(alpha: .9),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_OrbPainter o) => o.p != p || o.rc != rc || o.realm != realm || o.focus != focus || o.low != low;
}

/// a small paper tip over a word of the orb: hanzi, pinyin, meaning
class _OrbTip extends StatelessWidget {
  final Word d;
  const _OrbTip(this.d);
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    return Container(
      constraints: const BoxConstraints(maxWidth: 200),
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 7),
      decoration: BoxDecoration(
        color: p.cardC.withValues(alpha: .97),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.line),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .16), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            d.h,
            locale: const Locale('zh', 'CN'),
            style: F.s(19, family: F.hz, w: FontWeight.w800, c: p.fg),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  d.p,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: F.s(11.5, c: p.soft),
                ),
                Text(
                  app.m1(d),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: F.s(12.5, w: FontWeight.w700, c: p.fg),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
