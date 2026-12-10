/// The opening (v14, Josh: shorter, and it should flow into the orb; Dec 2026 Huhu Chinese: the name big, MANDARIN small
/// under it, a red square seal under that). On paper the name rises in, MANDARIN follows, and a red seal with 学 over 词
/// drops onto the paper and lands with a few drops of red. Then the seal's ink lets go of the paper as the lights of
/// your word orb: every point flies along its own curve to its light on Home's orb, which takes over the moment they
/// land; meanwhile the paper opens from the orb outwards, the mountains rise and Home comes in. About 1.8 s the first
/// time in a day, 1.3 s after that (the seal alone, no name), a tap goes straight to the flight; "remove animations"
/// = a short fade.
/// Only on a cold start that opens on Home.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app/app.dart';
import '../data/strokes.dart' show parseStrokeSvg;
import 'glass.dart';
import 'motion.dart';
import 'opening_strokes.dart';
import 'orb.dart';
import 'sky.dart';
import 'theme.dart';

/// false in tests and when a start opens on another screen
bool splashOn = true;

/// Settings › Play the opening: the shell plays it again (`'full'` or `'short'`), without touching the day's note
final splashReplay = ValueNotifier<String?>(null);

/// the splash clock in seconds; [splashDone] once it is over (Home then draws as always)
final splashT = ValueNotifier<double>(splashDone);
final splashPlaying = ValueNotifier<bool>(false);
const splashDone = 99.0;

/// the moment the seal lands (once the dot of 讠, hence the name) and the end
const _dotAt = .67;
const _end = _dotAt + 1.15;

/// the seal: red, cream characters, turned a little as if stamped by hand
const _sealRed = Color(0xFFC8372D), _sealInk = Color(0xFFFBEEE6);
const _tilt = -4 * math.pi / 180;

/// Home's orb during the opening: hidden until the flying ink lands on it (0 → 1)
final splashOrb = ValueNotifier<double>(1);

/// kept for the places that marked Home's wordmark (the greeting's line now)
final markKey = GlobalKey(debugLabel: 'mark');
final markSubKey = GlobalKey(debugLabel: 'markSub');

double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
double _eo(double x) => 1 - math.pow(1 - x.clamp(0.0, 1.0), 3).toDouble();
double _eic(double u) {
  final x = u.clamp(0.0, 1.0);
  return x < .5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3) / 2;
}

double _sp(double x) => 1 - math.exp(-7 * x) * math.cos(6 * x); // a soft spring, a small overshoot

/// a piece of Home that rises in as the paper opens (index = its place in the order, 35 ms apart)
class Rise extends StatelessWidget {
  final int i;
  final Widget child;
  const Rise(this.i, {super.key, required this.child});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: splashT,
    child: child,
    builder: (c, t, child) {
      if (t >= _end) return child!;
      final a = _dotAt + .3 + i * .035;
      final o = _eo(_seg(t, a, a + .20));
      if (o <= 0) return Opacity(opacity: 0, child: child);
      return Opacity(
        opacity: o,
        child: Transform.translate(offset: Offset(0, (1 - _sp(_seg(t, a, a + .28))) * 16), child: child),
      );
    },
  );
}

/// what used to wait for the wordmark's flight: shown as it is now
class MarkSlot extends StatelessWidget {
  final Widget child;
  const MarkSlot({super.key, required this.child});
  @override
  Widget build(BuildContext context) => child;
}

class Splash extends StatefulWidget {
  final VoidCallback onDone;
  const Splash({super.key, required this.onDone});
  @override
  State<Splash> createState() => _SplashState();
}

class _Part {
  final Offset s; // where the ink was
  final double d, sw, r0; // delay, swing of the curve, size at the start
  _Part(this.s, this.d, this.sw, this.r0);
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  double _t = 0, _t0 = 0;
  bool _short = false, _calm = false, _rose = false, _done = false, _built = false;

  /// 学 and 词 in the seal (upright, in screen coordinates; the seal is turned when it is drawn)
  final _glyphs = <Path>[];
  final _parts = <_Part>[];
  Size _size = Size.zero;
  double _name = 44, _seal = 60, _top = 0;
  Offset _sc = Offset.zero;
  final _repaint = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    // a replay sets these before it builds the opening; only a cold start changes them here
    if (splashOrb.value != 0) splashOrb.value = 0;
    if (sky.rise.value != 0) sky.rise.jump(0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ticker.isActive || _done) return;
    _calm = calmOf(context);
    // the full opening once a day, the short one after that
    final day = app.lm.today();
    final want = splashReplay.value;
    if (want != null) {
      _short = want == 'short';
      splashReplay.value = null;
    } else {
      _short = app.note['spd'] == day;
      if (!_short) {
        app.note['spd'] = day;
        app.saveNote();
      }
    }
    _t0 = _calm ? _dotAt + .7 : (_short ? _dotAt - .12 : 0);
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    if (!_done) {
      splashOrb.value = 1;
      sky.rise.jump(1);
    }
    super.dispose();
  }

  void _build(Size size) {
    _built = true;
    _size = size;
    final W = size.width, H = size.height;
    // the name, MANDARIN under it and the seal under that, as one block round 42 % of the height
    _name = math.min(44.0, W * .1).roundToDouble();
    _seal = math.min(64.0, W * .16).roundToDouble();
    final below = _name * 1.2 + 12 + 16 + 26;
    _top = (H * .42 - (below + _seal) / 2).roundToDouble();
    _sc = Offset((W / 2).roundToDouble(), _top + below + _seal / 2);
    // 学 over 词, each in a box of g, centred in the seal
    final g = (_seal * .4).roundToDouble(), k = g / 1024;
    final turn = Matrix4.identity()
      ..translateByDouble(_sc.dx, _sc.dy, 0, 1)
      ..rotateZ(_tilt)
      ..translateByDouble(-_sc.dx, -_sc.dy, 0, 1);
    _glyphs.clear();
    // the ink becomes points: samples along every stroke of the seal, one for each light of the Home orb
    final src = <Offset>[];
    for (final (ci, c) in [(0, '学'), (1, '词')]) {
      final st = openingStrokes[c]!;
      final X = _sc.dx - g / 2, Y = _sc.dy - g * .98 + ci * g * .96;
      for (var si = 0; si < st.m.length; si++) {
        _glyphs.add(parseStrokeSvg(st.s[si], g).shift(Offset(X, Y)));
        final pts = [for (final p in st.m[si]) Offset(X + p[0] * k, Y + (900 - p[1]) * k)];
        final med = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (final q in pts.skip(1)) {
          med.lineTo(q.dx, q.dy);
        }
        for (final m in med.computeMetrics()) {
          for (var L = 0.0; L <= m.length; L += 1.2) {
            final tg = m.getTangentForOffset(L);
            if (tg != null) src.add(MatrixUtils.transformPoint(turn, tg.position));
          }
        }
      }
    }
    if (src.isEmpty) src.add(_sc);
    final n = math.max(1, WordOrb.home$?.lights.length ?? 150);
    var sd = 29;
    double rnd() => (sd = (sd * 16807) % 2147483647) / 2147483647;
    _parts.clear();
    for (var i = 0; i < n; i++) {
      final s = src[(i * src.length / n).floor().clamp(0, src.length - 1)];
      final yn = ((s.dy - _sc.dy) / _seal + .5).clamp(0.0, 1.0);
      _parts.add(_Part(s, .03 + yn * .12 + rnd() * .07, 50 + rnd() * 90, 1.6 + rnd() * 1.2));
    }
    for (var i = n - 1; i > 0; i--) {
      final j = (rnd() * (i + 1)).floor();
      final tmp = _parts[i];
      _parts[i] = _parts[j];
      _parts[j] = tmp;
    }
  }

  void _tick(Duration el) {
    _t = _t0 + el.inMicroseconds / 1e6;
    final pt = _t - _dotAt;
    // the paper opens and the mountains rise (once)
    if (!_rose && pt > .16) {
      _rose = true;
      sky.rise.to(1, const Spr(.9, .92), calm: _calm);
    }
    // Home's orb takes over as the points land
    splashOrb.value = _calm ? _seg(pt, .7, .9) : _seg(pt, .86, 1.06);
    splashT.value = _t >= _end ? splashDone : _t;
    _repaint.value++;
    if (_t >= _end) _finish();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _ticker.stop();
    splashT.value = splashDone;
    splashOrb.value = 1;
    if (!_rose) sky.rise.jump(1);
    widget.onDone();
  }

  /// a tap: straight to the flight
  void _skip() {
    if (_done || _t >= _dotAt + .7) return;
    _t0 += (_dotAt + .7) - _t;
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: Semantics(
        label: 'Huhu Chinese',
        child: LayoutBuilder(
          builder: (c, bc) {
            final size = Size(bc.maxWidth, bc.maxHeight);
            if (!_built || size != _size) _build(size);
            return CustomPaint(size: size, painter: _OpeningPainter(this, th.p));
          },
        ),
      ),
    );
  }
}

class _OpeningPainter extends CustomPainter {
  final _SplashState s;
  final Pal p;
  _OpeningPainter(this.s, this.p) : super(repaint: s._repaint);

  TextPainter? _en, _by, _tw;

  @override
  void paint(Canvas c, Size size) {
    final t = s._t, pt = t - _dotAt;
    final dark = p.dark;
    final ink = dark ? const Color(0xFFE8C67E) : const Color(0xFF1E1715);
    final skip = s._short || s._calm;
    final W = size.width, H = size.height;
    // the orb on Home: where the paper opens from and where the points land
    final orb = WordOrb.home$;
    final box = orb?.box();
    final oc = box?.center ?? Offset(W * .78, H * .3);
    // the paper, with a hole that grows from the orb (calm: the paper fades instead)
    final ru = (pt - .16) / .55;
    final paper = p.bg;
    if (s._calm) {
      c.drawRect(Offset.zero & size, Paint()..color = paper.withValues(alpha: 1 - _seg(pt, .7, .95)));
    } else {
      final rr = -170 + (ru <= 0 ? 0 : math.pow(ru.clamp(0.0, 1.0), 2).toDouble()) * (math.sqrt(W * W + H * H) + 330);
      final path = Path()..addRect(Offset.zero & size);
      if (rr > 0) {
        path
          ..addOval(Rect.fromCircle(center: oc, radius: rr))
          ..fillType = PathFillType.evenOdd;
      }
      c.drawPath(path, Paint()..color = paper);
      if (rr > 0) {
        // a soft rim of ink round the opening
        c.drawCircle(
          oc,
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 10
            ..color = ink.withValues(alpha: .05 * (1 - ru.clamp(0.0, 1.0)))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
    }
    // the name, MANDARIN and the seal; they let go of the paper as it opens
    final fo = _seg(pt, .06, .34);
    if (!s._calm) {
      final cx = W / 2;
      final nA = (s._short ? 0.0 : _eo(_seg(t, .05, .32))) * (1 - fo);
      if (nA > 0) {
        _en ??= TextPainter(
          text: TextSpan(
            text: 'Huhu Chinese',
            style: F.s(s._name, w: FontWeight.w800, c: ink, ls: -.4),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final e = _en!;
        final rise = (1 - _sp(_seg(t, .05, .4))) * 10;
        c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, nA));
        e.paint(c, Offset(cx - e.width / 2, s._top + (s._name * 1.2 - e.height) / 2 + rise));
        c.restore();
      }
      final bA = (s._short ? 0.0 : _eo(_seg(t, .2, .42))) * (1 - fo);
      if (bA > 0) {
        _by ??= TextPainter(
          text: TextSpan(
            text: 'MANDARIN',
            style: F.s(13, w: FontWeight.w700, c: dark ? ink.withValues(alpha: .78) : p.soft, ls: 3),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final e = _by!;
        c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, bA));
        e.paint(c, Offset(cx - (e.width - 3) / 2, s._top + s._name * 1.2 + 12));
        c.restore();
      }
      // the seal drops onto the paper, lands at _dotAt with a small squash, grows a little as it lets go
      final fi = s._short ? _seg(t - _dotAt + .08, 0, .14) : _seg(t, _dotAt - .16, _dotAt - .1);
      final sA = fi * (1 - fo);
      if (sA > 0) {
        final u = s._short ? 1.0 : _seg(t, _dotAt - .16, _dotAt);
        var sc = 1 + .55 * (1 - u * u);
        if (!s._short && t > _dotAt) sc = 1 - .05 * math.sin(math.pi * _seg(t, _dotAt, _dotAt + .12));
        sc *= 1 + .05 * fo;
        final o = s._sc, S = s._seal;
        c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, sA));
        c.translate(o.dx, o.dy);
        c.rotate(_tilt);
        c.scale(sc);
        c.translate(-o.dx, -o.dy);
        final r = Rect.fromCenter(center: o, width: S, height: S);
        c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(S * .1)), Paint()..color = _sealRed);
        c.drawRRect(
          RRect.fromRectAndRadius(r.deflate(S * .07), Radius.circular(S * .05)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = _sealInk.withValues(alpha: .75),
        );
        // the characters a little bolder than the brush font, as a carved seal
        final gp = Paint()..color = _sealInk;
        final gs = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = S * .018
          ..strokeJoin = StrokeJoin.round
          ..color = _sealInk;
        for (final g in s._glyphs) {
          c.drawPath(g, gp);
          c.drawPath(g, gs);
        }
        c.restore();
      }
      final twA = _seg(t, .2, .45) * (1 - _seg(pt, .3, .6)) * .6;
      if (twA > 0) {
        _tw ??= TextPainter(
          text: TextSpan(
            text: '天外有天',
            style: F.s(12, family: F.hz, w: FontWeight.w700, c: ink, ls: 3),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, twA));
        _tw!.paint(c, Offset(W - _tw!.width - 22, H - _tw!.height - 34));
        c.restore();
      }
    }
    // a few drops of red round the seal as it lands
    final dl = pt - .01;
    if (!skip && dl >= 0 && dl <= .4) {
      final dp = Paint()..color = _sealRed.withValues(alpha: 1 - dl / .4);
      const rs = [3.0, 2.1, 1.5, 2.6, 1.8, 1.2], ds = [16.0, 22, 11, 19, 24, 9];
      for (var i = 0; i < 6; i++) {
        final a = -2.6 + i * .95, r = s._seal * .56 + ds[i] * _eo(dl / .28);
        c.drawCircle(s._sc + Offset(math.cos(a) * r, math.sin(a) * r), rs[i], dp);
      }
    }
    // ...and the ink flies as points into the orb on Home
    final hand = _seg(pt, .86, 1.06);
    if (!s._calm && orb != null && box != null && pt > 0 && hand < 1) {
      final pts = orb.pts();
      if (pts.isNotEmpty) {
        final dp = Paint();
        for (var i = 0; i < s._parts.length; i++) {
          final q = pts[i % pts.length], sp = s._parts[i];
          final u = ((pt - sp.d) / .68).clamp(0.0, 1.0), e = _eic(u);
          final tx = box.left + q.x, ty = box.top + q.y;
          final mx = (sp.s.dx + tx) / 2, my = (sp.s.dy + ty) / 2;
          final dx = tx - sp.s.dx, dy = ty - sp.s.dy;
          final dl2 = math.max(1.0, math.sqrt(dx * dx + dy * dy));
          final c1x = mx - dy / dl2 * sp.sw, c1y = my + dx / dl2 * sp.sw;
          final x = (1 - e) * (1 - e) * sp.s.dx + 2 * (1 - e) * e * c1x + e * e * tx;
          final y = (1 - e) * (1 - e) * sp.s.dy + 2 * (1 - e) * e * c1y + e * e * ty;
          final dep = (q.d + 1) / 2;
          final rt = 1.6 * (.65 + .55 * dep) * (.55 + .55 * q.b);
          final rr = sp.r0 + (rt - sp.r0) * e;
          final at = math.min(1.0, (.28 + .72 * dep) * (.22 + .78 * q.b));
          final a = (u > 0 || fo > 0 ? 1.0 : 0.0) * (1 - hand);
          if (a <= 0) continue;
          dp.color = _sealRed.withValues(alpha: a * (1 - e));
          c.drawCircle(Offset(x, y), rr, dp);
          final lc = q.lv <= 1 ? p.sky.goldBar : p.l(q.lv);
          dp.color = lc.withValues(alpha: (a * e * at + (u > 0 && u < 1 ? .15 * (1 - e) : 0)).clamp(0.0, 1.0));
          c.drawCircle(Offset(x, y), rr, dp);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_OpeningPainter o) => o.p != p;
}

/// a number that counts up as Home comes in
class CountUp extends StatelessWidget {
  final double value;
  final String Function(double) text;
  final TextStyle style;
  const CountUp(this.value, {super.key, required this.text, required this.style});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: splashT,
    builder: (c, t, _) {
      final k = t >= _end ? 1.0 : _eo(_seg(t, _dotAt + .4, _end - .05));
      return Text(text(value * k), style: style);
    },
  );
}
