/// v14 "Kabut Hidup": the painted sky behind every screen. A three-colour sky, the sun (the moon at night) with its
/// halo, stars, two cranes, three mountain layers with drifting mist and pines, and the 商海 city that rises from
/// behind them in the BCT world; it fades into the page.
///
/// One state ([sky]) moves it, all on springs:
/// - [SkyCtl.m] the mode: 0 = Home (a tall painting), 1 = the other screens (a low one)
/// - [SkyCtl.pull] how far Home is pulled down (the layers follow at .20 / .36 / .58, the sun at .10)
/// - [SkyCtl.world] 0 = HSK (mountains), 1 = BCT (the city)
/// - [SkyCtl.rise] 0 → 1: the mountains come up from below (the opening)
/// - [SkyCtl.dip] 0 → 1 → 0: the sun or moon sets behind the mountains while the theme changes (time passes)
///
/// The painting is drawn in the prototype's 412 × 640 units, scaled to the screen's width. The static layers are
/// recorded once per theme as pictures and only moved; the mist, the halo, the cranes and the stars breathe with the
/// ambient clock (qiT), which sleeps 90 s after the last touch.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';


import 'glass.dart';
import 'motion.dart';
import 'qi.dart';
import 'theme.dart';

class SkyCtl {
  final m = SpringValue(0);
  final pull = SpringValue(0);
  final world = SpringValue(0);
  final rise = SpringValue(1);
  final dip = SpringValue(0);

  /// past the gate (above the clouds): 0 = the valley, 1 = the sea of clouds below, the moon beside the sun
  final gate = SpringValue(0);

  /// while the gate's rite plays, the screens step aside and only the sky shows
  final gating = ValueNotifier<bool>(false);

  /// the extra height a tall screen gives the painting on Home (dp, ≤ 200)
  final ex = ValueNotifier<double>(0);

  Listenable get all => Listenable.merge([m, pull, world, rise, dip, ex, gate]);

  /// the mode a screen asks for
  static double modeOf(String screen) => switch (screen) {
    'home' => 0,
    'soul' || 'stats' || 'bctstats' || 'laoshi' => .62,
    _ => 1,
  };

  /// where the mountains' base sits (dp from the top of the painting, before scaling)
  double baseAt(double mv) => lerpD(150, 64, mv) + ex.value * (1 - mv);

  /// the y (in painting units) where the painting has fully faded into the page
  double fadeEnd() => 410 + lerpD(0, -112, m.value) + pull.value * .58 + ex.value * (1 - m.value);
}

final sky = SkyCtl();

/// the painting, behind everything
class PaintedSky extends StatelessWidget {
  /// whether Home shows: only there the painting stirs
  final bool live;
  const PaintedSky({super.key, this.live = true});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // v14 · tinta: the painting only stirs (stars, cranes) on Home; elsewhere it is still and is drawn again only
    // when its mode moves, not 30 times a second
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: SkyPainter(th.p, low: th.low, still: calm || th.low || !live),
          size: Size.infinite,
          isComplex: true,
          willChange: true,
        ),
      ),
    );
  }
}

/// the 412-wide painting's layers, in painting units
class _Layers {
  static final far = _path(
    'M0 168 C26 150 50 118 78 112 C98 108 110 130 128 136 C150 110 176 86 204 90 C228 94 240 124 262 130 C284 114 306 102 330 108 C352 114 366 130 380 136 V480 H0Z',
  );
  static final mid = _path(
    'M0 204 C40 186 70 158 104 162 C130 166 140 190 168 194 C196 174 224 150 256 156 C286 162 300 186 330 190 C350 186 366 180 380 182 V480 H0Z',
  );
  static final near = _path('M0 226 C50 210 92 200 136 210 C172 218 206 232 250 224 C296 214 340 208 380 216 V480 H0Z');
  static final pines = Path()
    ..addPolygon(const [Offset(28, 212), Offset(31.9, 200.3), Offset(35.8, 212)], true)
    ..addPolygon(const [Offset(28.8, 205.5), Offset(31.9, 195.1), Offset(35, 205.5)], true)
    ..addPolygon(const [Offset(42, 208), Offset(46.8, 193.6), Offset(51.6, 208)], true)
    ..addPolygon(const [Offset(43, 200), Offset(46.8, 187.2), Offset(50.6, 200)], true)
    ..addPolygon(const [Offset(58, 211), Offset(61.3, 201.1), Offset(64.6, 211)], true)
    ..addPolygon(const [Offset(336, 206), Offset(340.2, 193.4), Offset(344.4, 206)], true)
    ..addPolygon(const [Offset(337, 199), Offset(340.4, 187.8), Offset(343.8, 199)], true);
  static const stars = [
    (40.0, 34.0, 1.1, 0.0),
    (96.0, 22.0, .8, .6),
    (170.0, 58.0, 1.0, 1.2),
    (232.0, 30.0, .8, 1.8),
    (270.0, 86.0, 1.2, 2.4),
    (372.0, 40.0, .9, 3.0),
    (130.0, 96.0, .7, .3),
    (392.0, 112.0, .8, 1.5),
  ];

  /// the city's three rows of towers (same painting language as the mountains): seeded, so always the same skyline
  static final city = _city();
}

class _CityRow {
  final Path body;
  final double top;
  final List<Rect> wins;
  final List<double> wa; // each window's strength
  final List<double> rank; // when it lights (0–1)
  final List<Rect> masts;
  _CityRow(this.body, this.top, this.wins, this.wa, this.rank, this.masts);
}

List<_CityRow> _city() {
  var seed = 17;
  double rnd() => (seed = (seed * 16807) % 2147483647) / 2147483647;
  int ri(int a, int b) => a + (rnd() * (b - a + 1)).floor();
  _CityRow row(int y0, int y1, int wmin, int wmax, double win) {
    final body = Path();
    final wins = <Rect>[], wa = <double>[], rank = <double>[], masts = <Rect>[];
    var x = -6.0;
    var top0 = 999.0;
    while (x < 386) {
      final w = ri(wmin, wmax).toDouble();
      final top = ri(y0, y1).toDouble();
      top0 = math.min(top0, top);
      final kind = rnd();
      if (kind < .18) {
        body.addPolygon([
          Offset(x, 480),
          Offset(x, top + 10),
          Offset(x + w / 2, top),
          Offset(x + w, top + 10),
          Offset(x + w, 480),
        ], true);
      } else if (kind < .32) {
        body.addPolygon([
          Offset(x, 480),
          Offset(x, top + 8),
          Offset(x + 3, top + 8),
          Offset(x + 3, top),
          Offset(x + w - 3, top),
          Offset(x + w - 3, top + 8),
          Offset(x + w, top + 8),
          Offset(x + w, 480),
        ], true);
      } else {
        body.addRect(Rect.fromLTRB(x, top, x + w, 480));
      }
      if (rnd() < .12) masts.add(Rect.fromLTWH(x + w / 2 - .6, top - 14, 1.2, 14));
      if (win > 0) {
        for (var yy = top + 6; yy < math.min(top + 90, 330); yy += 7) {
          for (var xx = x + 3; xx < x + w - 3; xx += 5) {
            if (rnd() < win) {
              wins.add(Rect.fromLTWH(xx, yy, 2, 3));
              wa.add(const [.35, .55, .8][ri(0, 2)]);
              // left to right, a little shuffled
              rank.add(((xx + 6) / 392 * .8 + rnd() * .2).clamp(0, 1));
            }
          }
        }
      }
      x += w + ri(0, 3);
    }
    return _CityRow(body, top0, wins, wa, rank, masts);
  }

  return [row(92, 150, 12, 22, 0), row(130, 186, 14, 26, .16), row(176, 214, 18, 34, .24)];
}

Path _path(String d) {
  // a small parser for the M / C / V / H / Z commands the painting uses
  final p = Path();
  final tok = RegExp(r'[MCVHLZ]|-?\d*\.?\d+').allMatches(d).map((m) => m.group(0)!).toList();
  var i = 0;
  var cx = 0.0, cy = 0.0;
  String cmd = 'M';
  double n() => double.parse(tok[i++]);
  while (i < tok.length) {
    final t = tok[i];
    if (RegExp(r'[A-Z]').hasMatch(t)) {
      cmd = t;
      i++;
      if (cmd == 'Z') {
        p.close();
        continue;
      }
    }
    switch (cmd) {
      case 'M':
        cx = n();
        cy = n();
        p.moveTo(cx, cy);
        cmd = 'L';
      case 'L':
        cx = n();
        cy = n();
        p.lineTo(cx, cy);
      case 'C':
        final x1 = n(), y1 = n(), x2 = n(), y2 = n();
        cx = n();
        cy = n();
        p.cubicTo(x1, y1, x2, y2, cx, cy);
      case 'V':
        cy = n();
        p.lineTo(cx, cy);
      case 'H':
        cx = n();
        p.lineTo(cx, cy);
    }
  }
  return p;
}

/// the overshooting ease of the city's rise (1 + 2.3(q−1)³ + 1.3(q−1)²)
double _bo(double q) => 1 + 2.3 * math.pow(q - 1, 3).toDouble() + 1.3 * math.pow(q - 1, 2).toDouble();

class _Pics {
  final String key;
  final ui.Picture far, mid, near;
  final List<ui.Picture> city;
  _Pics(this.key, this.far, this.mid, this.near, this.city);
}

_Pics? _pics;

ui.Picture _rec(void Function(Canvas c) f) {
  final r = ui.PictureRecorder();
  f(Canvas(r));
  return r.endRecording();
}

_Pics _picsFor(Pal p) {
  final key = '${p.key}|${p.sky.key}';
  if (_pics?.key == key) return _pics!;
  final s = p.sky;
  Paint grad(Color c, double a0, double a1, double top, {double stop = 1, double end = 480}) => Paint()
    ..shader = ui.Gradient.linear(
      Offset(0, top),
      Offset(0, end),
      [c.withValues(alpha: c.a * a0), c.withValues(alpha: c.a * a1)],
      [0, stop],
    );
  final pines = Paint()..color = s.near;
  final far = _rec((c) => c.drawPath(_Layers.far, grad(s.far, .95, 0, 86, stop: .75)));
  final mid = _rec((c) => c.drawPath(_Layers.mid, grad(s.mid, 1, .15, 150, stop: .8)));
  final near = _rec((c) {
    c.drawPath(_Layers.near, grad(s.near, 1, .85, 200));
    c.drawPath(_Layers.pines, pines);
  });
  final rows = _Layers.city;
  final cols = [(s.far, .95, 0.0, .75), (s.mid, 1.0, .15, .8), (s.near, 1.0, .85, 1.0)];
  final city = <ui.Picture>[
    for (var i = 0; i < 3; i++)
      _rec((c) {
        final (col, a0, a1, stop) = cols[i];
        c.drawPath(rows[i].body, grad(col, a0, a1, rows[i].top, stop: stop));
        final mp = Paint()..color = s.near.withValues(alpha: .6);
        for (final m in rows[i].masts) {
          c.drawRect(m, mp);
        }
      }),
  ];
  _pics?.far.dispose();
  _pics?.mid.dispose();
  _pics?.near.dispose();
  for (final x in _pics?.city ?? const <ui.Picture>[]) {
    x.dispose();
  }
  return _pics = _Pics(key, far, mid, near, city);
}

class SkyPainter extends CustomPainter {
  final Pal p;
  final bool low, still;

  /// a fixed mode (a page's own low painting while it grows out of its button), else the shared sky's
  final double? mode;

  /// the plain HSK painting whatever the app shows (the home-screen widget's skies): no city, nothing of the gate
  final bool plain;
  /// v14 · sutra: [asShell] draws the painting exactly as the screen shows it (its room on tall phones, the pull)
  /// with only the mode given: the picture a moving screen carries must match the live painting when it lands
  final bool asShell;
  SkyPainter(this.p, {this.low = false, this.still = false, this.mode, this.plain = false, this.asShell = false})
    : super(repaint: Listenable.merge([if (mode == null) sky.all, if (!still) qiT]));

  @override
  void paint(Canvas c, Size size) {
    final s = p.sky;
    final W = size.width;
    final sc = math.max(W / 412, 1.0);
    final x0 = (W - 412 * sc) / 2;
    final t = still ? 0.0 : qiT.value;
    final fixed = mode != null && !asShell;
    final m = (mode ?? sky.m.value).clamp(-.2, 1.2);
    final pl = fixed ? 0.0 : sky.pull.value;
    final kk = plain ? 0.0 : sky.world.value.clamp(0.0, 1.0);
    final rise = fixed ? 1.0 : sky.rise.value;
    final dip = fixed ? 0.0 : sky.dip.value;
    final ex = fixed ? 0.0 : sky.ex.value;
    final e = ex * (1 - m);
    final b = lerpD(150, 64, m) + e;
    final r = 1 - rise;
    final gt = plain ? 0.0 : sky.gate.value.clamp(0.0, 1.2);
    // the mountains sink for the city, and below the clouds past the gate
    final kg = math.max(kk, gt.clamp(0.0, 1.0));
    final sk = math.pow((kg / .52).clamp(0.0, 1.0), 2).toDouble();
    final mo = 1 - ss(.2, .5, kg);
    final fadeY = lerpD(0, -112, m) + pl * .58 + e;
    final pics = _picsFor(p);

    c.save();
    c.translate(x0, 0);
    c.scale(sc);
    // the sky: three stops down to the horizon, the page below the fade
    final fadeTop = 300 + fadeY;
    c.drawRect(
      Rect.fromLTWH(-2, 0, 416, fadeTop + 112),
      Paint()
        // the sky's colours come down with the scenery (the extra room on tall phones, the pull)
        ..shader = ui.Gradient.linear(
          const Offset(0, 0),
          Offset(0, 410 + fadeY),
          [s.sky1, s.sky2, s.sky3],
          [0, (205 + fadeY * .8) / (410 + fadeY), (336 + fadeY) / (410 + fadeY)],
        ),
    );
    // stars (night themes, and a few at dusk in the city)
    if (s.stars) {
      final sp = Paint()..color = const Color(0xFFF6EFE0);
      for (final (sx, sy, sr, dl) in _Layers.stars) {
        final tw = still ? .7 : .25 + .7 * (.5 + .5 * math.sin((t + dl) * math.pi / 2));
        c.drawCircle(Offset(sx, sy), sr, sp..color = const Color(0xFFF6EFE0).withValues(alpha: tw));
      }
    }
    // the sun or moon and its halo (on Home the word orb takes the disc's place; the halo stays behind it)
    // on the low painting the sun climbs to the top right corner, clear of the headers' pill rows
    final sx = -118 * ss(.5, 1, kk) + dip * 26 + 26 * m.clamp(0.0, 1.0);
    final sy = lerpD(0, -132, m) + pl * .1 + e + r * 40 + 14 * ss(.5, 1, kk) + dip * 170;
    // smaller on the low painting, so it never sits behind a header's text
    final sScale = (1 + pl / 650 - dip * .12) * lerpD(1, .66, m.clamp(0.0, 1.0));
    final sOp = 1 - dip * .35;
    final br = still ? .5 : .5 + .5 * math.sin(t * math.pi / 3);
    final ctr = Offset(336 + sx, 168 + sy);
    final hr = 72 * sScale * (1 + .09 * br);
    c.drawCircle(
      ctr,
      hr,
      Paint()
        ..shader = ui.Gradient.radial(ctr, hr, [
          s.halo.withValues(alpha: .9 * sOp * (.75 + .25 * br) * lerpD(1, .55, m.clamp(0.0, 1.0))),
          s.halo.withValues(alpha: 0),
        ]),
    );
    final disc = math.max(((m - .7) / .3).clamp(0.0, 1.0), kk) * sOp;
    if (disc > .01) c.drawCircle(ctr, 24 * sScale, Paint()..color = s.sun.withValues(alpha: disc));
    // two cranes gliding
    if (mo > .01 && !low) {
      final g = still ? 0.0 : (.5 - .5 * math.cos(t * math.pi / 16));
      final cp = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.3
        ..color = s.skyInk2.withValues(alpha: .55 * mo);
      c.save();
      c.translate(34 * g, -8 * g + e * .5 + lerpD(0, -40, m));
      c.drawPath(
        Path()
          ..moveTo(226, 148)
          ..relativeQuadraticBezierTo(6, -6, 11, 0)
          ..relativeQuadraticBezierTo(5, -6, 11, 0)
          ..moveTo(254, 136)
          ..relativeQuadraticBezierTo(4, -4, 8, 0)
          ..relativeQuadraticBezierTo(4, -4, 8, 0),
        cp,
      );
      c.restore();
    }
    // the mountains, each layer only moved; the mist drifts on the far and middle ones
    void layer(ui.Picture pic, double dy, double op, {void Function()? mist}) {
      if (op <= .001) return;
      c.save();
      c.translate(0, dy);
      c.scale(412 / 380, 1);
      if (op < .999) {
        c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, op));
        c.drawPicture(pic);
        mist?.call();
        c.restore();
      } else {
        c.drawPicture(pic);
        mist?.call();
      }
      c.restore();
    }

    final mistP = Paint()
      ..color = s.mist.withValues(alpha: s.mistOp)
      ..maskFilter = low ? null : const MaskFilter.blur(BlurStyle.normal, 9);
    final d1 = still ? -23.0 : -46 * (.5 - .5 * math.cos(t * math.pi / 26));
    final d2 = still ? -7.0 : -30 + 46 * (.5 - .5 * math.cos(t * math.pi / 34));
    layer(
      pics.far,
      b + pl * .2 + r * 70 + sk * 90,
      mo,
      mist: () {
        c.drawOval(Rect.fromCenter(center: Offset(120 + d1, 166), width: 300, height: 26), mistP);
        c.drawOval(
          Rect.fromCenter(center: Offset(360 + d1, 158), width: 240, height: 20),
          Paint()
            ..color = s.mist.withValues(alpha: s.mistOp * .8)
            ..maskFilter = mistP.maskFilter,
        );
      },
    );
    layer(
      pics.mid,
      b + pl * .36 + r * 100 + sk * 130,
      mo,
      mist: () => c.drawOval(
        Rect.fromCenter(center: Offset(250 + d2, 204), width: 340, height: 24),
        Paint()
          ..color = s.mist.withValues(alpha: s.mistOp * .9)
          ..maskFilter = mistP.maskFilter,
      ),
    );
    layer(pics.near, b + pl * .58 + r * 140 + sk * 180, mo);
    // past the gate: a sea of clouds rises below, three bands one after another, a crescent moon beside the sun
    if (gt > .001 && kk < .5) _cloudSea(c, s, gt.clamp(0.0, 1.0), b + pl * .3 + r * 80, t, still, 1 - kk * 2);
    // the city rises from the mist, far to near, each row a little after the one behind it
    if (kk > .45) {
      final lit = ((kk - .7) / .27).clamp(0.0, 1.0);
      final rows = _Layers.city;
      for (var i = 0; i < 3; i++) {
        final ci = ((kk - .5 - i * .07) / .3).clamp(0.0, 1.0);
        final op = (ci * 2.5).clamp(0.0, 1.0);
        final dy =
            b + pl * const [.2, .36, .58][i] + r * const [70, 100, 140][i] + (1 - _bo(ci)) * const [150, 190, 230][i];
        layer(pics.city[i], dy, op);
        if (lit > 0 && rows[i].wins.isNotEmpty && op > .01) {
          c.save();
          c.translate(0, dy);
          c.scale(412 / 380, 1);
          final wp = Paint();
          final wr = rows[i];
          final night = s.dark ? 1.0 : .8;
          for (var j = 0; j < wr.wins.length; j++) {
            final on = ((lit - wr.rank[j]) / .12).clamp(0.0, 1.0);
            if (on <= 0) continue;
            c.drawRect(wr.wins[j], wp..color = s.sun.withValues(alpha: wr.wa[j] * on * op * night));
          }
          c.restore();
        }
      }
    }
    // the painting fades into the page
    final page = p.bg;
    c.drawRect(
      Rect.fromLTWH(-2, fadeTop, 416, 110),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, fadeTop), Offset(0, fadeTop + 110), [page.withValues(alpha: 0), page]),
    );
    c.drawRect(Rect.fromLTWH(-2, fadeTop + 109, 416, math.max(0, size.height / sc - fadeTop)), Paint()..color = page);
    c.restore();
  }

  void _cloudSea(Canvas c, SkyPal s, double g, double base, double t, bool still, double op) {
    if (op <= 0) return;
    final cloud = s.dark ? Color.lerp(s.mist, s.sky3, .35)! : const Color(0xFFFFFAF2);
    final shade = s.dark ? s.sky2 : Color.lerp(const Color(0xFFFFFAF2), s.sky3, .55)!;
    // the crescent moon (the sun stays: a sky above the sky)
    final mo = Offset(178, 124 + (1 - g) * 40);
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: mo, radius: 15)),
      Path()..addOval(Rect.fromCircle(center: mo + const Offset(7, -4), radius: 13)),
    );
    c.drawPath(
      moon,
      Paint()..color = (s.dark ? const Color(0xFFF6E8CB) : const Color(0xFFFFF6E0)).withValues(alpha: .95 * g * op),
    );
    final blur = low ? null : const MaskFilter.blur(BlurStyle.normal, 6);
    for (var i = 0; i < 3; i++) {
      final ci = ((g - i * .09) / .82).clamp(0.0, 1.0);
      if (ci <= 0) continue;
      final dy = (1 - _bo(ci)) * const [120.0, 150, 180][i];
      final drift = still ? 0.0 : math.sin(t * 2 * math.pi / const [26.0, 30, 34][i] + i) * 10;
      final y0 = base + const [96.0, 128, 166][i] + dy;
      final a = (ci * 2).clamp(0.0, 1.0) * op;
      c.save();
      c.translate(drift, y0);
      if (i == 0) {
        // a few far peaks above the clouds
        final pk = Path()
          ..moveTo(-10, 40)
          ..lineTo(40, 4)
          ..lineTo(70, 22)
          ..lineTo(104, -8)
          ..lineTo(150, 30)
          ..lineTo(160, 40)
          ..close()
          ..moveTo(250, 40)
          ..lineTo(300, 0)
          ..lineTo(332, 18)
          ..lineTo(360, 6)
          ..lineTo(420, 40)
          ..close();
        c.drawPath(pk, Paint()..color = s.far.withValues(alpha: .7 * a));
      }
      final fill = Paint()
        ..color = (i == 2 ? cloud : Color.lerp(shade, cloud, .4 + i * .3)!).withValues(alpha: a * (i == 2 ? 1 : .9))
        ..maskFilter = blur;
      // a band of rounded cloud heads over a flat body
      final band = Path()..addRect(Rect.fromLTWH(-40, 22, 500, 400));
      for (var k = 0; k < 9; k++) {
        final x = -30 + k * 56.0 + (i * 23 % 40);
        final r = 26 + ((k * 7 + i * 5) % 4) * 6.0;
        band.addOval(Rect.fromCircle(center: Offset(x, 26 - r * .35), radius: r));
      }
      c.drawPath(band, fill);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(SkyPainter o) => o.p != p || o.low != low || o.still != still || o.mode != mode;
}
