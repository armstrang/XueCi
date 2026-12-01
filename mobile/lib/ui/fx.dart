/// Visual effects (glass.js): the drifting light behind everything in "full" effects, and the frame watcher that
/// steps "automatic" down to light effects once when screen changes keep running slowly on this phone.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app/app.dart';
import 'glass.dart';
import 'qi.dart' show qiT;

/// a touch anywhere wakes the ambient qi clock (Shell's Listener bumps it)
final fxWake = ValueNotifier<int>(0);

/// Three soft lights (the level colour, the realm gold, a warm one) drifting slowly on the shared [qiT] clock.
class DriftGlow extends StatelessWidget {
  const DriftGlow({super.key});

  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final p = th.p;
    final k = p.black ? .32 : (p.dark ? .42 : .7);
    final c3 = p.dark ? p.l(5) : const Color(0xFFFFB07A);
    return IgnorePointer(
      child: RepaintBoundary(child: CustomPaint(painter: _GlowPainter(th.acc, p.gold, c3, k), size: Size.infinite)),
    );
  }
}

class _GlowPainter extends CustomPainter {
  final Color c1, c2, c3;
  final double k;
  final Paint _paint = Paint()..blendMode = BlendMode.plus;
  _GlowPainter(this.c1, this.c2, this.c3, this.k) : super(repaint: qiT);

  @override
  void paint(Canvas canvas, Size s) {
    final tt = qiT.value, a = s.width / s.height, h = s.height;
    // the shader's coordinates: x 0…aspect, y 0…1 from the bottom; a light's strength exp(−d²/σ)
    void blob(double x, double y, double sigma, Color c, double w) {
      final ctr = Offset(x / a * s.width, (1 - y) * h);
      final r = math.sqrt(sigma * 4.6) * h;
      final al = (w * k).clamp(0.0, 1.0);
      _paint.shader = ui.Gradient.radial(ctr, r, [
        for (final f in const [0.0, .25, .5, .75, 1.0]) c.withValues(alpha: al * math.exp(-4.6 * f * f)),
      ], const [0, .25, .5, .75, 1]);
      canvas.drawCircle(ctr, r, _paint);
    }

    blob(a * (.18 + .10 * math.sin(tt * .07)), .86 + .06 * math.cos(tt * .09), .16, c1, .62);
    blob(a * (.92 + .06 * math.cos(tt * .05 + 1)), .42 + .12 * math.sin(tt * .06 + 2), .12, c2, .42);
    blob(a * (.30 + .16 * math.sin(tt * .045 + 4)), .10 + .08 * math.cos(tt * .08 + 1), .14, c3, .40);
  }

  @override
  bool shouldRepaint(_GlowPainter o) => o.c1 != c1 || o.c2 != c2 || o.c3 != c3 || o.k != k;
}

// ---------------------------------------------------------------- the frame watcher
final _fw = (spans: <double>[], n: <int>[0], done: <bool>[false]);

/// called on every screen change: watches the frames of the next 320 ms
void watchFrames() {
  if (_fw.done[0] || app.fxPref != 'auto' || app.fx == 'low' || app.fxDown) return;
  final start = DateTime.now();
  late final TimingsCallback cb;
  cb = (List<FrameTiming> ts) {
    for (final f in ts) {
      _fw.spans.add(f.totalSpan.inMicroseconds / 1000);
    }
    if (DateTime.now().difference(start).inMilliseconds < 320) return;
    SchedulerBinding.instance.removeTimingsCallback(cb);
    if (++_fw.n[0] >= 4 && _fw.spans.length >= 30) {
      final s = [..._fw.spans]..sort();
      if (s[s.length >> 1] > 30) {
        _fw.done[0] = true;
        app.fxDown = true;
        app.store.set('xc_fxd', 1);
        app.changed();
        app.toast(app.t.fxDown);
      } else if (_fw.n[0] >= 12) {
        _fw.done[0] = true; // it ran well: stop watching for this session
      }
    }
  };
  SchedulerBinding.instance.addTimingsCallback(cb);
}
