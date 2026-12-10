/// 100% original XueCi vector artwork: [HuhuMascot], the little tiger scholar (虎虎) in study and gate-guardian
/// poses (HSK and BCT attire), shown on the syllabus map's chapter card. No raster images, crisp at any DPI.
library;

import 'package:flutter/material.dart';


enum HuhuPose { study, gate }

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
