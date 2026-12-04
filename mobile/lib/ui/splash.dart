/// The opening (v14, Josh: shorter, and it should flow into the orb): 画龙点睛. On paper, 学词 writes itself in .37 s,
/// stroke by stroke, the dot of 讠 left out; a brush drops in, adds that last dot (a few drops of ink) and is gone.
/// Then the ink lets go of the paper as the lights of your word orb: every point flies along its own curve to its
/// light on Home's orb, which takes over the moment they land; meanwhile the paper opens from the orb outwards, the
/// mountains rise and Home comes in. About 1.8 s the first time in a day, 1.3 s after that (no writing), a tap goes
/// straight to the flight; "remove animations" = a short fade.
/// Only on a cold start that opens on Home.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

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

/// the dot's moment and the end
const _dotAt = .67;
const _end = _dotAt + 1.15;

/// Home's orb during the opening: hidden until the flying ink lands on it (0 → 1)
final splashOrb = ValueNotifier<double>(1);

/// kept for the places that marked Home's wordmark (the greeting's line now)
final markKey = GlobalKey(debugLabel: 'mark');
final markSubKey = GlobalKey(debugLabel: 'markSub');

double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
double _eo(double x) => 1 - math.pow(1 - x.clamp(0.0, 1.0), 3).toDouble();
double _eio(double u) => .5 - .5 * math.cos(math.pi * u.clamp(0.0, 1.0));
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

class _Stroke {
  final Path outline; // in screen coordinates
  final Path median;
  final double len;
  double t0 = 0, t1 = 0;
  _Stroke(this.outline, this.median, this.len);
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
  final _strokes = <_Stroke>[];
  late _Stroke _dot;
  final _parts = <_Part>[];
  Size _size = Size.zero;
  double _side = 120;
  Offset _dc = Offset.zero, _d0 = Offset.zero, _de = Offset.zero;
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
    _side = math.min(136.0, W * .33).roundToDouble();
    final k = _side / 1024, cy = (H * .42).roundToDouble(), Y = cy - _side / 2;
    final X = [(W / 2 - _side - 2).roundToDouble(), (W / 2 + 2).roundToDouble()];
    Offset p2(int ci, List<int> p) => Offset(X[ci] + p[0] * k, Y + (900 - p[1]) * k);
    final all = <(_Stroke, String, int)>[];
    for (final (ci, c) in [(0, '学'), (1, '词')]) {
      final st = openingStrokes[c]!;
      for (var si = 0; si < st.m.length; si++) {
        final outline = parseStrokeSvg(st.s[si], _side).shift(Offset(X[ci], Y));
        final pts = [for (final p in st.m[si]) p2(ci, p)];
        final med = Path()..moveTo(pts.first.dx, pts.first.dy);
        var len = 0.0;
        for (var j = 1; j < pts.length; j++) {
          med.lineTo(pts[j].dx, pts[j].dy);
          len += (pts[j] - pts[j - 1]).distance;
        }
        all.add((_Stroke(outline, med, len), c, si));
      }
    }
    // the dot of 讠 (词's first stroke) comes last, by the brush
    final di = all.indexWhere((e) => e.$2 == '词' && e.$3 == 0);
    _dot = all.removeAt(di).$1;
    _strokes
      ..clear()
      ..addAll(all.map((e) => e.$1));
    final tot = _strokes.fold<double>(0, (a, o) => a + o.len + 26);
    var t = .05;
    for (final o in _strokes) {
      final d = .37 * (o.len + 26) / tot;
      o.t0 = t;
      o.t1 = t + d * .82;
      t += d;
    }
    _dot.t0 = _dotAt;
    _dot.t1 = _dotAt + .06;
    final m0 = openingStrokes['词']!.m[0];
    _d0 = p2(1, m0.first);
    _de = p2(1, m0.last);
    _dc = Offset.lerp(_d0, _de, .5)!;
    // the ink becomes points: samples along every stroke, one for each light of the Home orb
    final src = <Offset>[];
    for (final o in [..._strokes, _dot]) {
      for (final m in o.median.computeMetrics()) {
        for (var L = 0.0; L <= m.length; L += 5) {
          final tg = m.getTangentForOffset(L);
          if (tg != null) src.add(tg.position);
        }
      }
    }
    final n = math.max(1, WordOrb.home$?.lights.length ?? 150);
    var sd = 29;
    double rnd() => (sd = (sd * 16807) % 2147483647) / 2147483647;
    _parts.clear();
    for (var i = 0; i < n; i++) {
      final s = src[(i * src.length / n).floor().clamp(0, src.length - 1)];
      final xn = (s.dx - X[0]) / (_side * 2 + 4);
      _parts.add(_Part(s, .03 + xn * .12 + rnd() * .07, 50 + rnd() * 90, 1.6 + rnd() * 1.2));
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
        label: 'XueCi',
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

  TextPainter? _en, _tw;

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
    // 学词: each stroke inked along its median inside its outline
    final fo = _seg(pt, .06, .34);
    final fi = s._short ? _seg(t - _dotAt + .08, 0, .14) : 1.0;
    final chA = (1 - fo) * fi;
    if (chA > 0 && !s._calm) {
      final k = s._side / 1024;
      final sp = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 150 * k
        ..color = ink.withValues(alpha: chA);
      c.save();
      // the characters grow a little as they let go
      final sc = 1 + .05 * fo;
      c.translate(W / 2, H * .42);
      c.scale(sc);
      c.translate(-W / 2, -H * .42);
      for (final o in [...s._strokes, s._dot]) {
        final pr = skip ? 1.0 : _eio((t - o.t0) / (o.t1 - o.t0));
        if (pr <= 0) continue;
        c.save();
        c.clipPath(o.outline);
        if (pr >= 1) {
          c.drawPath(o.outline, Paint()..color = ink.withValues(alpha: chA));
        } else {
          for (final m in o.median.computeMetrics()) {
            c.drawPath(m.extractPath(0, (m.length + 90 * k) * pr), sp);
          }
        }
        c.restore();
      }
      c.restore();
      // XueCi under the characters, 天外有天 small in the corner
      final enA = _seg(t, .28, .46) * (1 - fo) * (s._short ? 0 : 1);
      if (enA > 0) {
        _en ??= TextPainter(
          text: TextSpan(
            text: 'X U E C I',
            style: F.s(12, w: FontWeight.w700, c: ink, ls: 2),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final e = _en!;
        c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, enA));
        e.paint(c, Offset((W - e.width) / 2, H * .42 + s._side / 2 + 22));
        final lw = 72 * _eo(_seg(t, .28, .53));
        c.drawRect(
          Rect.fromCenter(center: Offset(W / 2, H * .42 + s._side / 2 + 46), width: lw, height: 1.2),
          Paint()..color = ink.withValues(alpha: .5),
        );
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
    // the brush, only for the dot: it drops in, dots, and lifts away
    if (!skip) _brush(c, t, ink, dark);
    // ink drops round the dot
    final dl = pt - .02;
    if (!skip && dl >= 0 && dl <= .4) {
      final dp = Paint()..color = ink.withValues(alpha: 1 - dl / .4);
      const rs = [3.4, 2.3, 1.6, 2.8, 1.9, 1.3], ds = [20.0, 28, 14, 24, 30, 11];
      for (var i = 0; i < 6; i++) {
        final a = -2.6 + i * .95, r = ds[i] * _eo(dl / .28);
        c.drawCircle(s._dc + Offset(math.cos(a) * r, math.sin(a) * r * .8), rs[i], dp);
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
          dp.color = ink.withValues(alpha: a * (1 - e));
          c.drawCircle(Offset(x, y), rr, dp);
          final lc = q.lv <= 1 ? p.sky.goldBar : p.l(q.lv);
          dp.color = lc.withValues(alpha: (a * e * at + (u > 0 && u < 1 ? .15 * (1 - e) : 0)).clamp(0.0, 1.0));
          c.drawCircle(Offset(x, y), rr, dp);
        }
      }
    }
  }

  /// the brush's pose: hop in from above, the dot, a short hold, hop away
  void _brush(Canvas c, double t, Color ink, bool dark) {
    final d0 = s._d0, de = s._de;
    final a0 = Offset(d0.dx + 70, -190), b1 = Offset(de.dx + 96, -240);
    Offset pos;
    double lift = 0, rot = 0;
    if (t < .4 || t > 1.02) return;
    if (t < _dotAt) {
      final u = (t - .4) / (_dotAt - .4), e = _eio(u);
      pos = Offset.lerp(a0, d0, e)!;
      lift = 26 * 4 * u * (1 - u);
      rot = 6 * (1 - u);
    } else if (t < _dotAt + .06) {
      pos = Offset.lerp(d0, de, _eio((t - _dotAt) / .06))!;
      rot = -7;
    } else if (t < _dotAt + .11) {
      pos = de;
      rot = -7;
    } else {
      final u = (t - _dotAt - .11) / .24, e = _eio(u);
      pos = Offset.lerp(de, b1, e)!;
      lift = 22 * 4 * u * (1 - u);
      rot = -7 + 12 * u;
    }
    // its shadow on the paper while it is near
    final sh = 1 - math.min(1.0, lift / 300);
    if (pos.dy > 0 && lift < 40) {
      c.drawOval(
        Rect.fromCenter(
          center: Offset(pos.dx + lift * .2, pos.dy + 3),
          width: 2 * (15 * sh + 2),
          height: 2 * (4.2 * sh + .6),
        ),
        Paint()..color = (dark ? Colors.black : const Color(0xFF4A3426)).withValues(alpha: (dark ? .38 : .2) * sh),
      );
    }
    c.save();
    c.translate(pos.dx, pos.dy - lift);
    c.rotate(rot * math.pi / 180);
    final sc = 1 + lift / 650;
    c.scale(sc);
    // the bamboo handle, its bands and cap, the ferrule, the hair (ink at the tip)
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-5.2, -148, 10.4, 108), const Radius.circular(4.5)),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(-5.2, 0),
          const Offset(5.2, 0),
          const [Color(0xFFE6C484), Color(0xFFC79A56), Color(0xFF9A6F37)],
          const [0, .55, 1],
        ),
    );
    final band = Paint()
      ..color = const Color(0xFF8B6430)
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    c.drawLine(const Offset(-5.4, -112), const Offset(5.4, -112), band);
    c.drawLine(const Offset(-5.4, -76), const Offset(5.4, -76), band);
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-6.2, -153, 12.4, 7.5), const Radius.circular(2.6)),
      Paint()..color = const Color(0xFF5A1A12),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-7.6, -42, 15.2, 11), const Radius.circular(2.4)),
      Paint()..color = const Color(0xFF7E2418),
    );
    c.drawLine(
      const Offset(-7.6, -35.2),
      const Offset(7.6, -35.2),
      Paint()
        ..color = const Color(0xFFE2B04F)
        ..strokeWidth = 1.3,
    );
    final hair = Path()
      ..moveTo(0, 0)
      ..cubicTo(-2.4, -7, -7.2, -17, -7.2, -31.5)
      ..lineTo(7.2, -31.5)
      ..cubicTo(7.2, -17, 2.4, -7, 0, 0)
      ..close();
    c.drawPath(
      hair,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 0),
          const Offset(0, -31.5),
          [ink, ink, dark ? const Color(0xFFC4A670) : const Color(0xFF6E5E52), const Color(0xFFF1E7D2)],
          const [0, .4, .62, 1],
        ),
    );
    c.restore();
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
