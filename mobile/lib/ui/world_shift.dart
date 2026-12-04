/// v14: going between the two worlds (HSK: the path of cultivation, mountains; BCT: the path of trade, the city) is
/// one full-screen moment. A wall of mist sweeps across from the side of the switch, a large brush sign (修 for the
/// cultivator's path, 商 for trade) shows in it, the world changes behind the mist, and the mist clears to the other
/// side while the new skyline rises (the mountains sink, the city comes up, or the other way round).
/// About 1 s, transform/opacity only; light motion: the world just changes.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app.dart';
import 'glass.dart';
import 'motion.dart';
import 'theme.dart';

class WorldShift {
  /// 0 → 1 the mist covers the screen, the world changes, 1 → 2 it clears
  static final cover = SpringValue(0);
  static bool toBct = true;
  static bool get busy => cover.moving || (cover.value > 0 && cover.value < 2);

  static void go(BuildContext context, bool bct) {
    if (bct == app.bctMode || busy) return;
    HapticFeedback.selectionClick();
    if (calmOf(context)) {
      app.setStudy(bct ? 'bct' : 'hsk');
      return;
    }
    toBct = bct;
    cover.jump(0);
    cover.to(
      1,
      const Spr(.46, 1),
      eps: .004,
      done: () {
        app.setStudy(bct ? 'bct' : 'hsk');
        HapticFeedback.lightImpact();
        cover.to(2, const Spr(.6, 1), eps: .004, done: () => cover.jump(0));
      },
    );
  }
}

/// the mist wall, over everything while it plays
class WorldShiftLayer extends StatelessWidget {
  const WorldShiftLayer({super.key});
  @override
  Widget build(BuildContext context) {
    final p = Th.themeOf(context).p;
    return IgnorePointer(
      ignoring: true,
      child: ValueListenableBuilder<double>(
        valueListenable: WorldShift.cover,
        builder: (c, v, _) {
          if (v <= .001 || v >= 1.999) return const SizedBox.shrink();
          return CustomPaint(size: Size.infinite, painter: _MistWall(v, WorldShift.toBct, p));
        },
      ),
    );
  }
}

class _MistWall extends CustomPainter {
  final double v;
  final bool toBct;
  final Pal p;
  _MistWall(this.v, this.toBct, this.p);

  @override
  void paint(Canvas c, Size size) {
    final W = size.width, H = size.height;
    final s = p.sky;
    // the wall's leading edge: from off-screen to past the other side; its body covers the screen at v = 1
    final dir = toBct ? 1.0 : -1.0;
    final x = v <= 1 ? lerpD(-.15, 1.35, v) : lerpD(1.35, 2.85, v - 1);
    final body = Color.lerp(p.bg, s.mist, p.dark ? .18 : .5)!;
    final lead = x * W, tail = (x - 1.5) * W;
    double sx(double px) => dir > 0 ? px : W - px;
    final l = math.min(sx(lead), sx(tail)), r = math.max(sx(lead), sx(tail));
    final soft = W * .32;
    final rect = Rect.fromLTRB(l - soft, -20, r + soft, H + 20);
    c.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [body.withValues(alpha: 0), body, body, body.withValues(alpha: 0)],
          stops: [0, soft / rect.width, 1 - soft / rect.width, 1],
        ).createShader(rect),
    );
    // swirls in the wall (they drift against the sweep)
    final sw = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22);
    for (var i = 0; i < 7; i++) {
      final cx = (l + r) / 2 + (i - 3) * W * .22 - dir * v * W * .1;
      final cy = H * (.12 + i * .13);
      sw.color = (i.isEven ? s.mist : p.bg).withValues(alpha: p.dark ? .16 : .34);
      c.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: W * .9, height: H * .1), sw);
    }
    // the sign of the world we are going to, large and soft in the mist
    final g = 1 - ((v - 1).abs() / .42).clamp(0.0, 1.0);
    if (g > 0) {
      final ink = toBct ? s.primary : p.fg;
      final tp = TextPainter(
        text: TextSpan(
          text: toBct ? '商' : '修',
          style: F.s(
            156,
            family: F.brush,
            c: ink.withValues(alpha: .82 * g),
            h: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final sc = .92 + .08 * g;
      c.save();
      c.translate(W / 2, H * .44);
      c.scale(sc);
      tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      c.restore();
      final sub = TextPainter(
        text: TextSpan(
          text: toBct ? app.t.worldBct : app.t.worldHsk,
          style: F.s(
            15,
            family: F.news,
            w: FontWeight.w500,
            c: p.fg.withValues(alpha: .9 * g),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: W - 48);
      sub.paint(c, Offset((W - sub.width) / 2, H * .44 + tp.height * sc / 2 + 10));
      tp.dispose();
      sub.dispose();
    }
  }

  @override
  bool shouldRepaint(_MistWall o) => o.v != v || o.p != p || o.toBct != toBct;
}
