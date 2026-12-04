/// The rite past 飞升 (v14), about 5.6 s to the card; a tap goes straight to the card, light motion shows the card at
/// once. Everything it names comes from the sealed part (the door's two characters, the realm names past 飞升, the
/// texts); this file holds only the movement. No lightning anywhere: light only blooms and fades.
///
/// t (s) | what happens
/// 0–.55     the screen fades into a golden mist (indigo at night); the screens step aside, clouds drift up
/// .15–1.6   a small line: the tribulation passed, with its grade
/// .3–1.0    the two doors come up 30 dp: red lacquer, a double gold frame, a faint gold lattice, one big brush sign
///           on each leaf, ring knockers by the seam
/// 1.0–1.3   the gold 飞升 seal stamps on the seam (2.1 → 1 with a little overshoot, −12° → −5°), a firm tick
/// 1.55–2.55 the doors slide apart (±112 %), the view leans in (1 → 1.12), the seal grows and fades, the beam of light
///           in the seam widens over the screen
/// 2.35–3.7  behind the light the new sky rises: the mountains sink, three bands of cloud come up one after another
/// 2.7–3.4   the mist and the light fade: the new sky shows
/// 3.25–4.2  天外有天 writes itself, stroke by stroke, in gold ink
/// 4.25–4.5  a red 开 stamps under it, a tick
/// 4.55–5.6  the card rises: the path past 飞升 draws itself, then its seals one by one, and the way in
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app/app.dart';
import '../data/strokes.dart' show parseStrokeSvg;
import 'glass.dart';
import 'motion.dart';
import 'opening_strokes.dart';
import 'sky.dart';
import 'theme.dart';
import 'widgets.dart';

double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
double _eo(double x) => 1 - math.pow(1 - x.clamp(0.0, 1.0), 3).toDouble();
double _eio(double u) => .5 - .5 * math.cos(math.pi * u.clamp(0.0, 1.0));
double _back(double x) {
  // ease out with a small overshoot (the stamp)
  const c1 = 1.70158, c3 = c1 + 1;
  final u = x.clamp(0.0, 1.0) - 1;
  return 1 + c3 * u * u * u + c1 * u * u;
}

/// the seal colours of the realms past the mortal world: [top, bottom, ink, rim]
List<Color> realmSealColors(int r, {required bool open}) => switch (r) {
  7 when open => const [Color(0xFFF2D184), Color(0xFFB9852A), Color(0xFF3A2208), Color(0x00000000)],
  8 => const [Color(0xFFF4FAF6), Color(0xFFA9D3C2), Color(0xFF1E4A3C), Color(0x00000000)],
  9 => const [Color(0xFF3A3570), Color(0xFF141233), Color(0xFFF2CC74), Color(0xFFD9B866)],
  10 => const [Color(0xFFFFFDF5), Color(0xFFD9B866), Color(0xFF5A3E0E), Color(0xFFD9B866)],
  _ => const [Color(0xFFD14A37), Color(0xFF9A2217), Color(0xFFFBEBDA), Color(0x00000000)],
};

class GateRite extends StatefulWidget {
  const GateRite({super.key});
  @override
  State<GateRite> createState() => _GateRiteState();
}

class _GateRiteState extends State<GateRite> with SingleTickerProviderStateMixin {
  static const card = 4.55, end = 5.6;
  late final Ticker _ticker = createTicker(_tick);
  final _clock = ValueNotifier<double>(0);
  double _t0 = 0;
  bool _calm = false, _stamped = false, _opened = false, _sky = false, _closing = false, _started = false;
  _Strokes? _st;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // once only: a theme or app change later calls this again
    if (_started) return;
    _started = true;
    _calm = calmOf(context);
    // the screens step aside after this frame (not while it is being built)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_closing) sky.gating.value = true;
      if (_calm) sky.gate.jump(1);
    });
    if (_calm) {
      _t0 = end;
      _sky = true;
    }
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    final sk = _sky;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      sky.gating.value = false;
      if (!sk) sky.gate.jump(1);
    });
    super.dispose();
  }

  void _tick(Duration el) {
    final t = _t0 + el.inMicroseconds / 1e6;
    if (!_stamped && t >= 1.12) {
      _stamped = true;
      HapticFeedback.mediumImpact();
    }
    if (!_sky && t >= 2.35) {
      _sky = true;
      sky.gate.to(1, const Spr(.9, .9));
    }
    if (!_opened && t >= 4.3) {
      _opened = true;
      HapticFeedback.mediumImpact();
    }
    _clock.value = math.min(t, end + 2);
    if (t > end + 2) _ticker.stop();
  }

  void _skip() {
    final t = _clock.value;
    if (t >= card) return;
    _t0 += card - t;
    if (!_sky) {
      _sky = true;
      sky.gate.jump(1);
    }
    _stamped = _opened = true;
  }

  Future<void> _enter() async {
    if (_closing) return;
    _closing = true;
    HapticFeedback.selectionClick();
    sky.gating.value = false;
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final g = (app.sealedX['gate'] as Map?) ?? const {};
    final door = (g['door'] as List?)?.cast<String>() ?? const ['', ''];
    final t = app.t;
    // the grade of the tribulation that opened it (the last breakthrough in the realm history)
    String? grade;
    final hist = app.lm.lvInfo?['hist'];
    if (hist is List && hist.isNotEmpty && hist.last is List && (hist.last as List).length > 3) {
      final gi = (hist.last as List)[3];
      if (gi is num && gi >= 1 && gi <= 4) grade = LMNames.grades[gi.toInt()];
    }
    // Back: to the card first, then in
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (did) return;
        if (_clock.value >= card) {
          _enter();
        } else {
          _skip();
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: '${g['hz'] ?? ''} ${g['py'] ?? ''}',
          child: Material(
            type: MaterialType.transparency,
            child: LayoutBuilder(
              builder: (c, bc) {
                final size = Size(bc.maxWidth, bc.maxHeight);
                _st ??= _Strokes.build(size);
                return ValueListenableBuilder<double>(
                  valueListenable: _clock,
                  builder: (c, tt, _) {
                    final cardK = _calm ? 1.0 : _eo(_seg(tt, card, card + .5));
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _RitePainter(
                              tt,
                              p,
                              door,
                              app.rn.length > 7 ? app.rn[7] : '',
                              grade == null ? t.gatePassed(null) : t.gatePassed(grade),
                              _st!,
                            ),
                          ),
                        ),
                        if (cardK > 0)
                          Positioned(
                            left: 16,
                            right: 16,
                            bottom: MediaQuery.paddingOf(c).bottom + 24,
                            child: Opacity(
                              opacity: cardK.clamp(0.0, 1.0),
                              child: Transform.translate(
                                offset: Offset(0, (1 - cardK) * 40),
                                child: _Card(t: tt, calm: _calm, onEnter: _enter),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 天外有天 in the middle of the screen, in screen coordinates
class _Strokes {
  final List<(Path, Path, double)> s; // outline, median, start time
  _Strokes(this.s);

  static _Strokes build(Size size) {
    final sz = math.min(78.0, size.width * .19);
    final k = sz / 1024;
    final y = size.height * .36 - sz / 2;
    final x0 = size.width / 2 - sz * 2 - 6;
    final out = <(Path, Path, double)>[];
    const chars = ['天', '外', '有', '天'];
    var n = 0;
    for (final ch in chars) {
      n += openingStrokes[ch]!.m.length;
    }
    var i = 0;
    for (var ci = 0; ci < 4; ci++) {
      final st = openingStrokes[chars[ci]]!;
      final x = x0 + ci * (sz + 4);
      for (var si = 0; si < st.m.length; si++) {
        final outline = parseStrokeSvg(st.s[si], sz).shift(Offset(x, y));
        final pts = [for (final pt in st.m[si]) Offset(x + pt[0] * k, y + (900 - pt[1]) * k)];
        final med = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (final q in pts.skip(1)) {
          med.lineTo(q.dx, q.dy);
        }
        out.add((outline, med, 3.25 + .95 * i / n));
        i++;
      }
    }
    return _Strokes(out);
  }
}

class _RitePainter extends CustomPainter {
  final double t;
  final Pal p;
  final List<String> door;
  final String seal, passed;
  final _Strokes st;
  _RitePainter(this.t, this.p, this.door, this.seal, this.passed, this.st);

  @override
  void paint(Canvas c, Size size) {
    final W = size.width, H = size.height;
    final night = p.dark;
    final mistC = night ? const Color(0xFF1E1B3A) : const Color(0xFFF3E4BF);
    final gold = night ? const Color(0xFFF2CC74) : const Color(0xFFA8761F);
    // the golden mist: in over .55 s, away from 2.7 to 3.4
    final mist = _seg(t, 0, .55) * (1 - _seg(t, 2.7, 3.4));
    if (mist > 0) {
      c.drawRect(Offset.zero & size, Paint()..color = mistC.withValues(alpha: mist));
      // clouds drifting up in it
      final cp = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30);
      for (var i = 0; i < 6; i++) {
        final y = H * (1.1 - ((t * .06 + i * .19) % 1.2));
        cp.color = (night ? const Color(0xFF3A3570) : Colors.white).withValues(alpha: .35 * mist);
        c.drawOval(Rect.fromCenter(center: Offset(W * (.15 + (i * .37) % .9), y), width: W * .8, height: 70), cp);
      }
    }
    // the line about the tribulation
    final la = _seg(t, .15, .4) * (1 - _seg(t, 1.35, 1.6));
    if (la > 0) {
      _text(
        c,
        passed,
        Offset(W / 2, H * .16),
        13,
        (night ? Colors.white : const Color(0xFF3A2208)).withValues(alpha: .8 * la),
        w: FontWeight.w700,
      );
    }
    // the doors and the view leaning in
    final lean = 1 + .12 * _eio(_seg(t, 1.55, 2.55));
    final dIn = _eo(_seg(t, .3, 1.0));
    final slide = _eio(_seg(t, 1.55, 2.55));
    final doorA = dIn * (1 - _seg(t, 2.3, 2.7));
    final dw = math.min(W * .4, 170.0), dh = math.min(H * .5, 380.0);
    final cx = W / 2, cy = H * .46;
    // the light in the seam, widening over the screen
    final beam = _seg(t, 1.45, 2.6);
    final beamA = _seg(t, 1.3, 1.6) * (1 - _seg(t, 2.75, 3.4));
    if (beamA > 0) {
      final bw = lerpD(6, W * 1.6, _eio(beam));
      final r = Rect.fromCenter(center: Offset(cx, cy), width: bw, height: H * 1.2);
      c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            colors: [
              const Color(0x00FFF4D6),
              const Color(0xFFFFF4D6).withValues(alpha: .95 * beamA),
              const Color(0x00FFF4D6),
            ],
          ).createShader(r),
      );
    }
    if (doorA > 0) {
      c.save();
      c.translate(cx, cy);
      c.scale(lean);
      c.translate(0, (1 - dIn) * 30);
      for (final side in [-1.0, 1.0]) {
        final dx = side * slide * dw * 1.12;
        final rect = side < 0 ? Rect.fromLTWH(-dw + dx, -dh / 2, dw, dh) : Rect.fromLTWH(dx, -dh / 2, dw, dh);
        _leaf(c, rect, side < 0 ? (door.isNotEmpty ? door[0] : '') : (door.length > 1 ? door[1] : ''), doorA, side);
      }
      c.restore();
    }
    // the 飞升 seal stamps on the seam, then grows and fades as the doors part
    final sIn = _seg(t, 1.0, 1.3);
    final sOut = _seg(t, 1.55, 2.2);
    if (sIn > 0 && sOut < 1 && seal.isNotEmpty) {
      final sc = lerpD(2.1, 1, _back(sIn)) * (1 + .6 * sOut);
      final rot = lerpD(-12, -5, sIn) * math.pi / 180;
      final a = _seg(t, 1.0, 1.08) * (1 - sOut);
      c.save();
      c.translate(cx, cy - dh * .08);
      c.rotate(rot);
      c.scale(sc);
      _seal(c, seal, realmSealColors(7, open: true), 56, a);
      c.restore();
    }
    // 天外有天 writes itself in gold, then the red 开
    final wa = _seg(t, 3.2, 3.3);
    if (t >= 3.2 && wa > 0) {
      final sp = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 150 * math.min(78.0, W * .19) / 1024
        ..color = gold;
      for (final (outline, med, t0) in st.s) {
        final pr = _eio((t - t0) / .14);
        if (pr <= 0) continue;
        c.save();
        c.clipPath(outline);
        if (pr >= 1) {
          c.drawPath(outline, Paint()..color = gold);
        } else {
          for (final m in med.computeMetrics()) {
            c.drawPath(m.extractPath(0, m.length * pr + 10), sp);
          }
        }
        c.restore();
      }
    }
    final ka = _seg(t, 4.25, 4.32);
    if (ka > 0) {
      final sc = lerpD(1.9, 1, _back(_seg(t, 4.25, 4.5)));
      c.save();
      c.translate(cx, H * .36 + 74);
      c.rotate(-.07);
      c.scale(sc);
      _seal(c, '开', realmSealColors(6, open: false), 40, ka);
      c.restore();
    }
  }

  void _leaf(Canvas c, Rect r, String ch, double a, double side) {
    final lac = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFB5341F).withValues(alpha: a),
          const Color(0xFF7E1B12).withValues(alpha: a),
        ],
      ).createShader(r);
    final rr = RRect.fromRectAndRadius(r, const Radius.circular(6));
    c.drawRRect(rr, lac);
    final gold = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFE2B04F).withValues(alpha: a);
    c.drawRRect(rr.deflate(6), gold..strokeWidth = 2.4);
    c.drawRRect(rr.deflate(12), gold..strokeWidth = 1);
    // a faint gold lattice
    final lat = Paint()
      ..color = const Color(0xFFE2B04F).withValues(alpha: .16 * a)
      ..strokeWidth = 1;
    final inner = r.deflate(18);
    for (var x = inner.left; x <= inner.right; x += inner.width / 6) {
      c.drawLine(Offset(x, inner.top), Offset(x, inner.bottom), lat);
    }
    for (var y = inner.top; y <= inner.bottom; y += inner.width / 6) {
      c.drawLine(Offset(inner.left, y), Offset(inner.right, y), lat);
    }
    // the sign on the leaf
    if (ch.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(
          text: ch,
          style: F.s(
            r.width * .52,
            family: F.brush,
            c: const Color(0xFFF2D184).withValues(alpha: a),
            h: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, r.center - Offset(tp.width / 2, tp.height / 2 + r.height * .08));
      tp.dispose();
    }
    // a ring knocker by the seam
    final kx = side < 0 ? r.right - 22 : r.left + 22;
    c.drawCircle(Offset(kx, r.center.dy + r.height * .16), 9, gold..strokeWidth = 2.2);
  }

  void _seal(Canvas c, String text, List<Color> col, double size, double a) {
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size * (text.length > 1 ? 1.1 : 1),
      height: size * (text.length > 1 ? 1.9 : 1),
    );
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(size * .12));
    c.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            col[0].withValues(alpha: a),
            col[1].withValues(alpha: a),
          ],
        ).createShader(rect),
    );
    if (col[3].a > 0) {
      c.drawRRect(
        rr.deflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = col[3].withValues(alpha: a),
      );
    }
    final chars = text.characters.toList();
    final fs = size * .62;
    for (var i = 0; i < chars.length; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: chars[i],
          style: F.s(
            fs,
            family: F.brush,
            c: col[2].withValues(alpha: a),
            h: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final y = chars.length == 1 ? -tp.height / 2 : -rect.height / 2 + size * .16 + i * (fs * 1.05);
      tp.paint(c, Offset(-tp.width / 2, y));
      tp.dispose();
    }
  }

  void _text(Canvas c, String s, Offset at, double fs, Color col, {FontWeight w = FontWeight.w500}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: F.s(fs, w: w, c: col),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: 360);
    tp.paint(c, at - Offset(tp.width / 2, 0));
    tp.dispose();
  }

  @override
  bool shouldRepaint(_RitePainter o) => o.t != t || o.p != p;
}

/// the card: a new sky, the path past 飞升 with its seals, and the way in
class _Card extends StatelessWidget {
  final double t;
  final bool calm;
  final VoidCallback onEnter;
  const _Card({required this.t, required this.calm, required this.onEnter});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final tx = app.t;
    final names = [for (var r = 7; r <= 10; r++) r < app.rn.length ? app.rn[r] : ''];
    final draw = calm ? 1.0 : _eio(_seg(t, 4.7, 5.25));
    return Glass(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              tx.gateTitle,
              style: F.s(24, family: F.news, w: FontWeight.w500, c: p.fg),
            ),
          ),
          const SizedBox(height: 6),
          Text(tx.gateLine, style: F.s(14, c: p.soft, h: 1.4)),
          const SizedBox(height: 16),
          SizedBox(
            height: 92,
            child: LayoutBuilder(
              builder: (c, bc) {
                final w = bc.maxWidth;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(child: CustomPaint(painter: _PathP(draw, p.soft))),
                    for (var i = 0; i < 4; i++)
                      Positioned(
                        left: (w - 48) * i / 3 - 16,
                        top: 4,
                        width: 80,
                        child: Builder(
                          builder: (c) {
                            final k = calm ? 1.0 : _back(_seg(t, 5.0 + i * .14, 5.3 + i * .14));
                            if (k <= 0) return const SizedBox(height: 84);
                            final col = realmSealColors(7 + i, open: true);
                            return Opacity(
                              opacity: k.clamp(0.0, 1.0),
                              child: Transform.scale(
                                scale: k,
                                child: Column(
                                  children: [
                                    Container(
                                      width: 40,
                                      padding: const EdgeInsets.symmetric(vertical: 4),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [col[0], col[1]],
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                        border: col[3].a > 0 ? Border.all(color: col[3], width: 1.5) : null,
                                      ),
                                      child: Column(
                                        children: [
                                          for (final ch in names[i].characters)
                                            Text(
                                              ch,
                                              textScaler: TextScaler.noScaling,
                                              style: F.s(17, family: F.brush, c: col[2], h: 1.1),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (i == 0) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        tx.gateHere,
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        style: F.s(11, w: FontWeight.w700, c: p.soft, h: 1.1),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          MainBtn(tx.gateIn, big: true, wide: true, onTap: onEnter),
        ],
      ),
    );
  }
}

/// the dotted path, drawn from left to right
class _PathP extends CustomPainter {
  final double k;
  final Color c;
  _PathP(this.k, this.c);
  @override
  void paint(Canvas canvas, Size s) {
    const y = 28.0;
    final pt = Paint()
      ..color = c.withValues(alpha: .7)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var x = 0.0; x < s.width * k; x += 9) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 3, s.width * k), y), pt);
    }
  }

  @override
  bool shouldRepaint(_PathP o) => o.k != k || o.c != c;
}
