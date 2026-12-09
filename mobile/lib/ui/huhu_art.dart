/// 100% original XueCi vector artwork for the 3D Syllabus Path:
/// - [HuhuMascot]: original little tiger scholar (虎虎) in study & gate-guardian poses (HSK & BCT attire)
/// - [LacqueredChest]: classical red-gold lacquer gift box (closed, opened, locked)
/// - [PailouGate]: classical 牌楼 phase divider (初期 · 中期 · 后期 · 圆满)
/// - [Medallion3D]: tactile 3D-extruded stepping stone medallion with physical press depression
/// Zero external raster images (near-zero APK size impact), crisp at any DPI, and theme-adaptive.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'glass.dart' show Th;
import 'theme.dart';

enum HuhuPose { study, gate }

enum MedallionTone { jade, bctDone, gold, review, crack, locked, stacked }

/// Original XueCi companion mascot: Huhu (虎虎), a little scholarly tiger.
class HuhuMascot extends StatelessWidget {
  final HuhuPose pose;
  final bool bct;
  final double size;
  const HuhuMascot({super.key, required this.pose, this.bct = false, this.size = 78});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _HuhuPainter(pose: pose, bct: bct)),
    ),
  );
}

class _HuhuPainter extends CustomPainter {
  final HuhuPose pose;
  final bool bct;
  const _HuhuPainter({required this.pose, required this.bct});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 116.0;
    canvas.save();
    canvas.scale(s, s);

    final robeA = bct ? const Color(0xFF1F5482) : const Color(0xFFC93C2B);
    final robeB = bct ? const Color(0xFF133757) : const Color(0xFF962317);
    const accent = Color(0xFFF2C15A);
    const fur = Color(0xFFF7B259);
    const earOuter = Color(0xFFF5A94C);
    const earInner = Color(0xFFFFE4BC);
    const muzzle = Color(0xFFFFF3DE);
    const stripe = Color(0xFF7C3A0D);
    const eyeC = Color(0xFF23170D);
    const noseC = Color(0xFFC95D3E);

    final p = Paint()..isAntiAlias = true;

    // Ground shadow
    p.color = const Color(0x1F000000);
    canvas.drawOval(Rect.fromCenter(center: const Offset(58, 105), width: 70, height: 14), p);

    if (pose == HuhuPose.study) {
      // Stacked classical books
      p.color = bct ? const Color(0xFF285E8F) : const Color(0xFF268970);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(24, 88, 68, 13), const Radius.circular(5)), p);
      p.color = robeA;
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(30, 77, 58, 12), const Radius.circular(5)), p);
      // Body robe
      final body = Path()
        ..moveTo(36, 78)
        ..cubicTo(36, 58, 80, 58, 80, 78)
        ..close();
      p.color = robeA;
      canvas.drawPath(body, p);
      final collar = Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(Path()..moveTo(50, 62)..lineTo(58, 74)..lineTo(66, 62), collar);

      // Ears & head
      _drawTigerHead(canvas, p, cx: 58, cy: 49, fur: fur, earOuter: earOuter, earInner: earInner, muzzle: muzzle, stripe: stripe, eyeC: eyeC, noseC: noseC, glasses: bct);

      // Open scroll
      final scroll = Path()
        ..moveTo(36, 69)
        ..lineTo(58, 75)
        ..lineTo(80, 69)
        ..lineTo(77, 85)
        ..lineTo(58, 89)
        ..lineTo(39, 85)
        ..close();
      p.color = const Color(0xFFFFF7E6);
      canvas.drawPath(scroll, p);
      canvas.drawPath(scroll, Paint()..color = accent..style = PaintingStyle.stroke..strokeWidth = 2);
      canvas.drawLine(const Offset(58, 75), const Offset(58, 89), Paint()..color = const Color(0xFFD4A04A)..strokeWidth = 1.8);
      p.color = fur;
      canvas.drawCircle(const Offset(39, 75), 5, p);
      canvas.drawCircle(const Offset(77, 75), 5, p);
    } else {
      // Tail
      final tail = Paint()
        ..color = earOuter
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(Path()..moveTo(34, 94)..quadraticBezierTo(16, 88, 22, 72), tail);
      // Standing robe
      final robe = Path()
        ..moveTo(35, 104)
        ..lineTo(41, 66)
        ..lineTo(71, 66)
        ..lineTo(77, 104)
        ..quadraticBezierTo(56, 110, 35, 104)
        ..close();
      p.color = robeA;
      canvas.drawPath(robe, p);
      p.color = accent;
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(40, 86, 32, 5), const Radius.circular(2.5)), p);

      _drawTigerHead(canvas, p, cx: 56, cy: 50, fur: fur, earOuter: earOuter, earInner: earInner, muzzle: muzzle, stripe: stripe, eyeC: eyeC, noseC: noseC, glasses: bct);

      // Classical cap
      final cap = Path()
        ..moveTo(36, 32)
        ..quadraticBezierTo(56, 17, 76, 32)
        ..close();
      p.color = robeB;
      canvas.drawPath(cap, p);
      p.color = accent;
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(34, 30, 44, 5.5), const Radius.circular(2.7)), p);
      canvas.drawCircle(const Offset(56, 22), 4, p);

      // Jade lantern in paw
      canvas.drawLine(const Offset(79, 68), const Offset(95, 68), Paint()..color = const Color(0xFF8B5A1E)..strokeWidth = 3..strokeCap = StrokeCap.round);
      canvas.drawLine(const Offset(93, 68), const Offset(93, 75), Paint()..color = accent..strokeWidth = 2);
      final lanternRect = RRect.fromRectAndRadius(const Rect.fromLTWH(84, 75, 18, 22), const Radius.circular(7));
      p.color = const Color(0xFF2EB895);
      canvas.drawRRect(lanternRect, p);
      canvas.drawRRect(lanternRect, Paint()..color = accent..style = PaintingStyle.stroke..strokeWidth = 2);
      p.color = const Color(0xC4D7FFF3);
      canvas.drawOval(Rect.fromCenter(center: const Offset(93, 86), width: 9, height: 12), p);
      canvas.drawLine(const Offset(93, 97), const Offset(93, 104), Paint()..color = const Color(0xFFE24C38)..strokeWidth = 2.2..strokeCap = StrokeCap.round);
      p.color = fur;
      canvas.drawCircle(const Offset(78, 71), 5, p);
    }

    canvas.restore();
  }

  void _drawTigerHead(
    Canvas canvas,
    Paint p, {
    required double cx,
    required double cy,
    required Color fur,
    required Color earOuter,
    required Color earInner,
    required Color muzzle,
    required Color stripe,
    required Color eyeC,
    required Color noseC,
    required bool glasses,
  }) {
    // Ears
    for (final dx in const [-20.0, 20.0]) {
      p.color = earOuter;
      canvas.drawCircle(Offset(cx + dx, cy - 15), 9.5, p);
      p.color = earInner;
      canvas.drawCircle(Offset(cx + dx, cy - 15), 5.2, p);
    }
    // Head
    p.color = fur;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy), width: 50, height: 40), const Radius.circular(20)),
      p,
    );
    // Muzzle
    p.color = muzzle;
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy + 8), width: 32, height: 21), p);
    // 王 mark on forehead
    final sp = Paint()
      ..color = stripe
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(cx - 5, cy - 14), Offset(cx + 5, cy - 14), sp);
    canvas.drawLine(Offset(cx - 4, cy - 10.5), Offset(cx + 4, cy - 10.5), sp);
    canvas.drawLine(Offset(cx - 5, cy - 7), Offset(cx + 5, cy - 7), sp);
    canvas.drawLine(Offset(cx, cy - 14), Offset(cx, cy - 7), sp);
    // Eyes
    for (final dx in const [-10.5, 10.5]) {
      p.color = eyeC;
      canvas.drawCircle(Offset(cx + dx, cy + 1), 3.8, p);
      p.color = Colors.white;
      canvas.drawCircle(Offset(cx + dx + 1.2, cy - 0.2), 1.3, p);
    }
    if (glasses) {
      final gp = Paint()..color = const Color(0xFF182A3D)..style = PaintingStyle.stroke..strokeWidth = 1.8;
      canvas.drawCircle(Offset(cx - 10.5, cy + 1), 7.2, gp);
      canvas.drawCircle(Offset(cx + 10.5, cy + 1), 7.2, gp);
      canvas.drawLine(Offset(cx - 3.3, cy + 1), Offset(cx + 3.3, cy + 1), gp);
    }
    // Nose & smile
    p.color = noseC;
    canvas.drawPath(
      Path()
        ..moveTo(cx - 3, cy + 6)
        ..quadraticBezierTo(cx, cy + 4, cx + 3, cy + 6)
        ..lineTo(cx, cy + 9)
        ..close(),
      p,
    );
    canvas.drawPath(
      Path()..moveTo(cx - 4, cy + 11)..quadraticBezierTo(cx, cy + 14.5, cx + 4, cy + 11),
      Paint()..color = stripe..style = PaintingStyle.stroke..strokeWidth = 1.7..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_HuhuPainter o) => o.pose != pose || o.bct != bct;
}

/// Classical red-gold lacquered gift box (Kotak Pernis Giok).
class LacqueredChest extends StatelessWidget {
  final bool opened;
  final bool locked;
  final double width;
  const LacqueredChest({super.key, required this.opened, this.locked = false, this.width = 58});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox(
      width: width,
      height: width * 0.88,
      child: CustomPaint(painter: _ChestPainter(opened: opened, locked: locked)),
    ),
  );
}

class _ChestPainter extends CustomPainter {
  final bool opened;
  final bool locked;
  const _ChestPainter({required this.opened, required this.locked});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 76.0;
    canvas.save();
    canvas.scale(s, s);
    final p = Paint()..isAntiAlias = true;
    const gold = Color(0xFFF4C663);
    final goldStroke = Paint()..color = gold..style = PaintingStyle.stroke..strokeWidth = 2.1;

    if (locked) {
      p.color = const Color(0xFF9EA6B3);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(10, 29, 56, 29), const Radius.circular(8)), p);
      p.color = const Color(0xFFC7CDD6);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(10, 25, 56, 26), const Radius.circular(8)), p);
      p.color = const Color(0xFFD9DEE5);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(7, 14, 62, 16), const Radius.circular(6)), p);
      p.color = const Color(0xFF8B94A3);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(33, 22, 10, 14), const Radius.circular(3)), p);
    } else if (opened) {
      p.color = const Color(0x7AF4C663);
      canvas.drawOval(Rect.fromCenter(center: const Offset(38, 22), width: 44, height: 22), p);
      final lid = Path()..moveTo(11, 22)..lineTo(17, 7)..lineTo(59, 7)..lineTo(65, 22)..close();
      p.color = const Color(0xFFB3261B);
      canvas.drawPath(lid, p);
      canvas.drawPath(lid, goldStroke);
      p.color = const Color(0xFFFFF5DE);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(24, 14, 28, 12), const Radius.circular(4)), p);
      p.color = const Color(0xFF821911);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(10, 30, 56, 28), const Radius.circular(8)), p);
      final body = RRect.fromRectAndRadius(const Rect.fromLTWH(10, 26, 56, 26), const Radius.circular(8));
      p.color = const Color(0xFFD43D2C);
      canvas.drawRRect(body, p);
      canvas.drawRRect(body, goldStroke);
      p.color = gold;
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(33, 24, 10, 12), const Radius.circular(3)), p);
    } else {
      p.color = const Color(0xFF7F170F);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(10, 32, 56, 26), const Radius.circular(8)), p);
      p.color = const Color(0xFFCF3928);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(10, 27, 56, 26), const Radius.circular(8)), p);
      final lid = RRect.fromRectAndRadius(const Rect.fromLTWH(7, 14, 62, 17), const Radius.circular(7));
      p.color = const Color(0xFFE54D38);
      canvas.drawRRect(lid, p);
      canvas.drawRRect(lid, goldStroke);
      canvas.drawLine(const Offset(18, 27), const Offset(18, 53), goldStroke);
      canvas.drawLine(const Offset(58, 27), const Offset(58, 53), goldStroke);
      p.color = gold;
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(32, 24, 12, 15), const Radius.circular(4)), p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChestPainter o) => o.opened != opened || o.locked != locked;
}

/// Classical Pailou gate (牌楼) dividing curriculum phases (初期 → 中期 → 后期 → 圆满).
class PailouGate extends StatelessWidget {
  final String zhLabel;
  final String subLabel;
  final bool bct;
  const PailouGate({super.key, required this.zhLabel, required this.subLabel, this.bct = false});

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(
          child: SizedBox(
            width: 172,
            height: 68,
            child: CustomPaint(painter: _PailouPainter(zhLabel: zhLabel, bct: bct)),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: p.cardC,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: p.line),
          ),
          child: Text(
            subLabel,
            style: F.s(11.5, w: FontWeight.w700, c: p.soft),
          ),
        ),
      ],
    );
  }
}

class _PailouPainter extends CustomPainter {
  final String zhLabel;
  final bool bct;
  const _PailouPainter({required this.zhLabel, required this.bct});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 184.0;
    canvas.save();
    canvas.scale(s, s);
    final col = bct ? const Color(0xFF1F5A8C) : const Color(0xFFC93828);
    final roof = bct ? const Color(0xFF153D60) : const Color(0xFF942116);
    const gold = Color(0xFFF0C56E);
    final p = Paint()..isAntiAlias = true;

    // Pedestals
    p.color = const Color(0xFF9CA6B5);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(34, 60, 18, 8), const Radius.circular(3)), p);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(132, 60, 18, 8), const Radius.circular(3)), p);
    // Pillars & crossbeam
    p.color = col;
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(39, 24, 8, 38), const Radius.circular(2)), p);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(137, 24, 8, 38), const Radius.circular(2)), p);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(28, 29, 128, 8), const Radius.circular(3)), p);
    p.color = gold;
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(34, 32, 116, 2.5), const Radius.circular(1.2)), p);
    // Curved roofs
    p.color = roof;
    canvas.drawPath(
      Path()
        ..moveTo(12, 26)
        ..quadraticBezierTo(32, 20, 48, 15)
        ..lineTo(136, 15)
        ..quadraticBezierTo(152, 20, 172, 26)
        ..lineTo(164, 31)
        ..lineTo(20, 31)
        ..close(),
      p,
    );
    final topRoof = Path()
      ..moveTo(36, 15)
      ..quadraticBezierTo(56, 8, 92, 6)
      ..quadraticBezierTo(128, 8, 148, 15)
      ..lineTo(142, 21)
      ..lineTo(42, 21)
      ..close();
    p.color = col;
    canvas.drawPath(topRoof, p);
    canvas.drawPath(topRoof, Paint()..color = gold..style = PaintingStyle.stroke..strokeWidth = 1.6);

    // Center plaque
    final plaque = RRect.fromRectAndRadius(const Rect.fromLTWH(64, 22, 56, 20), const Radius.circular(6));
    p.color = roof;
    canvas.drawRRect(plaque, p);
    canvas.drawRRect(plaque, Paint()..color = gold..style = PaintingStyle.stroke..strokeWidth = 1.8);

    final tp = TextPainter(
      text: TextSpan(
        text: zhLabel,
        style: const TextStyle(
          color: Color(0xFFFFF6E6),
          fontSize: 12,
          fontWeight: FontWeight.w800,
          fontFamily: F.ui,
          fontFamilyFallback: [F.zh, F.hz],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(92 - tp.width / 2, 32 - tp.height / 2));
    tp.dispose();

    canvas.restore();
  }

  @override
  bool shouldRepaint(_PailouPainter o) => o.zhLabel != zhLabel || o.bct != bct;
}

/// Tactile 3D extruded stepping stone medallion with physical depression on press.
class Medallion3D extends StatefulWidget {
  final MedallionTone tone;
  final Widget child;
  final VoidCallback? onTap;
  final String semanticLabel;
  final bool activeAura;
  const Medallion3D({
    super.key,
    required this.tone,
    required this.child,
    required this.semanticLabel,
    this.onTap,
    this.activeAura = false,
  });

  @override
  State<Medallion3D> createState() => _Medallion3DState();
}

class _Medallion3DState extends State<Medallion3D> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final dark = p.dark;

    late Color topA, topB, rim, ink;
    switch (widget.tone) {
      case MedallionTone.jade:
        topA = const Color(0xFF42CFA8);
        topB = const Color(0xFF178066);
        rim = const Color(0xFF0D5846);
        ink = Colors.white;
      case MedallionTone.bctDone:
        topA = const Color(0xFF4EA8EA);
        topB = const Color(0xFF1B5B91);
        rim = const Color(0xFF0E3658);
        ink = Colors.white;
      case MedallionTone.gold:
        topA = const Color(0xFFFFEEB8);
        topB = const Color(0xFFD69324);
        rim = const Color(0xFF8C5A0B);
        ink = const Color(0xFF2B1904);
      case MedallionTone.review:
        topA = const Color(0xFFFFDF8E);
        topB = const Color(0xFFC77F16);
        rim = const Color(0xFF7D4B07);
        ink = const Color(0xFF2B1904);
      case MedallionTone.crack:
        topA = dark ? const Color(0xFF474A5A) : const Color(0xFFF3E7C9);
        topB = dark ? const Color(0xFF2C3448) : const Color(0xFFDDD5C0);
        rim = const Color(0xFF8C5A0B);
        ink = dark ? const Color(0xFFF0C56E) : const Color(0xFF845A0F);
      case MedallionTone.locked || MedallionTone.stacked:
        topA = dark ? const Color(0xFF39445C) : const Color(0xFFE7E4DC);
        topB = dark ? const Color(0xFF293245) : const Color(0xFFD4CFC4);
        rim = dark ? const Color(0xFF1A202E) : const Color(0xFFB5B0A4);
        ink = dark ? const Color(0xFF9AA8C2) : const Color(0xFF4C5361);
    }

    final dy = _down ? 4.5 : 0.0;
    final depth = _down ? 2.0 : 6.5;

    final disc = SizedBox(
      width: 68,
      height: widget.tone == MedallionTone.stacked ? 74 : 66,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          if (widget.tone == MedallionTone.stacked) ...[
            Positioned(
              top: 14,
              child: Container(
                width: 64,
                height: 54,
                decoration: BoxDecoration(
                  color: rim,
                  borderRadius: const BorderRadius.all(Radius.elliptical(32, 27)),
                ),
              ),
            ),
            Positioned(
              top: 8,
              child: Container(
                width: 64,
                height: 54,
                decoration: BoxDecoration(
                  color: topB,
                  borderRadius: const BorderRadius.all(Radius.elliptical(32, 27)),
                  border: Border.all(color: rim, width: 1.5),
                ),
              ),
            ),
          ],
          AnimatedContainer(
            duration: const Duration(milliseconds: 95),
            curve: Curves.easeOut,
            margin: EdgeInsets.only(top: dy),
            width: 66,
            height: 56,
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.35, -0.45),
                radius: 0.95,
                colors: [topA, topB],
              ),
              borderRadius: const BorderRadius.all(Radius.elliptical(33, 28)),
              boxShadow: [
                BoxShadow(color: rim, offset: Offset(0, depth), blurRadius: 0),
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.34 : 0.16),
                  offset: Offset(0, depth + 4),
                  blurRadius: 10,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: IconTheme(
              data: IconThemeData(color: ink, size: 26),
              child: DefaultTextStyle.merge(
                style: F.s(18, family: F.hz, w: FontWeight.w800, c: ink, h: 1),
                child: widget.child,
              ),
            ),
          ),
        ],
      ),
    );

    final wrapped = widget.activeAura
        ? Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: p.gold, width: 2.5),
              boxShadow: [BoxShadow(color: p.gold.withValues(alpha: 0.24), blurRadius: 12, spreadRadius: 1)],
            ),
            child: disc,
          )
        : disc;

    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
        onTapUp: widget.onTap == null
            ? null
            : (_) {
                setState(() => _down = false);
                widget.onTap!();
              },
        onTapCancel: () => setState(() => _down = false),
        child: Padding(padding: const EdgeInsets.all(2), child: wrapped),
      ),
    );
  }
}

/// Paints the gentle atmospheric S-curve stepping trail behind the syllabus nodes.
/// The dashed trail through every [Medallion3D] in [child], measured after layout, so it meets each
/// node whatever the rows' heights (start tags, title pills, phase gates, banners).
class MedallionTrail extends StatefulWidget {
  final Color color;
  final Widget child;
  const MedallionTrail({super.key, required this.color, required this.child});
  @override
  State<MedallionTrail> createState() => _MedallionTrailState();
}

class _MedallionTrailState extends State<MedallionTrail> {
  final _pts = ValueNotifier<List<Offset>>(const []);

  @override
  void dispose() {
    _pts.dispose();
    super.dispose();
  }

  void _measure(Duration _) {
    if (!mounted) return;
    final root = context.findRenderObject();
    if (root is! RenderBox || !root.hasSize) return;
    final pts = <Offset>[];
    void visit(Element e) {
      if (e.widget is Medallion3D) {
        final r = e.findRenderObject();
        if (r is RenderBox && r.attached && r.hasSize) {
          pts.add(r.localToGlobal(r.size.center(Offset.zero), ancestor: root));
        }
        return;
      }
      e.visitChildElements(visit);
    }

    context.visitChildElements(visit);
    if (!_samePts(pts, _pts.value)) _pts.value = pts;
  }

  static bool _samePts(List<Offset> a, List<Offset> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).distanceSquared > .25) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback(_measure);
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(child: CustomPaint(painter: _TrailPainter(_pts, widget.color))),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _TrailPainter extends CustomPainter {
  final ValueNotifier<List<Offset>> pts;
  final Color color;
  _TrailPainter(this.pts, this.color) : super(repaint: pts);

  @override
  void paint(Canvas canvas, Size size) {
    final p = pts.value;
    if (p.length < 2) return;
    final path = Path()..moveTo(p[0].dx, p[0].dy);
    for (var i = 0; i < p.length - 1; i++) {
      final a = p[i], b = p[i + 1];
      final midY = (a.dy + b.dy) / 2;
      path.cubicTo(a.dx, midY, b.dx, midY, b.dx, b.dy);
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 18) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 9.5, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_TrailPainter o) => o.color != color || o.pts != pts;
}
