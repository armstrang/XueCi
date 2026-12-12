/// The cultivation card (share.js): a picture of where the learner is, to share. 1080 × 1350 (4:5, shown whole by
/// most apps), always the dark ink look with the realm's colour and gold. Only the learner's own realm is drawn. The
/// picture is made on the phone and goes only to the app the learner picks (Android's share sheet).
/// The look back (Kilas balik, Dec 2026) shares the same way: `drawRecap` paints a week, month or year.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart' show DateFormat;

import '../app/app.dart';
import '../app/native.dart';
import '../app/wrap.dart' show Recap;
import '../data/reward_data.dart' show rwById;
import '../i18n/l10.dart';
import 'glass.dart';
import 'sheet.dart';
import 'soul.dart' show el5;
import 'theme.dart';
import 'widgets.dart';

Color _hex(String h) => Color(int.parse('ff${h.substring(1)}', radix: 16));

const _ink = Color(0xFFF4F6FA);
const _gold = Color(0xFFE6C36A);

/// paints the card; returns PNG bytes
Future<Uint8List> drawCard() async {
  const w = 1080.0, h = 1350.0;
  final t = app.t;
  final lm = app.lm;
  final r = lm.realm();
  final lv = r < 1 ? lm.baseLevel() : lm.realmLevel(r);
  final st = lm.stage(r < 1 ? lv : r);
  final s = lm.soul();
  final k = lm.streak();
  final p = app.realmPct(r);
  final col = _hex(app.cardColour(r));
  final rec = ui.PictureRecorder();
  final g = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));

  g.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(0, h), const [Color(0xFF121B29), Color(0xFF06090E)]),
  );
  void glow(double x, double y, double rad, Color c, double a) => g.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()..shader = ui.Gradient.radial(Offset(x, y), rad, [c.withValues(alpha: a), c.withValues(alpha: 0)]),
  );
  glow(540, 560, 620, col, .3);
  glow(120, 1240, 520, _gold, .12);
  final faint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = const Color.fromRGBO(255, 255, 255, .05);
  for (final rad in [330.0, 400.0, 480.0]) {
    g.drawCircle(const Offset(540, 560), rad, faint);
  }

  TextPainter tp(String s, TextStyle st) => TextPainter(text: TextSpan(text: s, style: st), textDirection: TextDirection.ltr)..layout();
  double measure(String s, TextStyle st) {
    final q = tp(s, st);
    final w0 = q.width;
    q.dispose();
    return w0;
  }

  /// draws text with its baseline at y; align: -1 left, 0 centre, 1 right; returns the width
  double text(String s, TextStyle st, double x, double y, {int align = 0}) {
    final q = tp(s, st);
    final base = q.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final w0 = q.width;
    final dx = align < 0 ? x : (align == 0 ? x - w0 / 2 : x - w0);
    q.paint(g, Offset(dx, y - base));
    q.dispose();
    return w0;
  }

  TextStyle tx(double size, FontWeight wt, Color c, {double? ls}) => F.s(size, w: wt, c: c, ls: ls, h: 1);
  TextStyle hz(double size, Color c, {List<Shadow>? sh}) =>
      F.s(size, w: FontWeight.w900, family: F.hz, c: c, h: 1).copyWith(shadows: sh);
  TextStyle fit(String s, FontWeight wt, double size, double max, Color c) {
    var z = size;
    var st = tx(z, wt, c);
    while (measure(s, st) > max && (z -= 2) > 24) {
      st = tx(z, wt, c);
    }
    return st;
  }

  // the wordmark and the date
  final xw = text('Huhu', tx(54, FontWeight.w800, _ink), 80, 120, align: -1);
  text('Chinese', tx(54, FontWeight.w800, const Color(0xFF6DBBEA)), 80 + xw + 15, 120, align: -1);
  text('MANDARIN', tx(20, FontWeight.w800, _gold, ls: 7), 82, 154, align: -1);
  final today = lm.dayDate(lm.today());
  text(DateFormat.yMMMd(app.intlLoc).format(today), tx(26, FontWeight.w500, _ink.withValues(alpha: .62)), w - 80, 120, align: 1);

  // the ring: track, then the realm's progress from gold into the realm's colour
  const cx = 540.0, cy = 560.0, rr = 250.0;
  final ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 22
    ..strokeCap = StrokeCap.round
    ..color = const Color.fromRGBO(255, 255, 255, .1);
  g.drawCircle(const Offset(cx, cy), rr, ring);
  if (r > 0 && p > 0) {
    final a1 = math.pi * 2 * math.min(100, p) / 100;
    final rect = Rect.fromCircle(center: const Offset(cx, cy), radius: rr);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round
      ..shader = ui.Gradient.linear(const Offset(cx - rr, cy + rr), const Offset(cx + rr, cy - rr), [_gold, col]);
    g.drawArc(
      rect,
      -math.pi / 2,
      a1,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22
        ..strokeCap = StrokeCap.round
        ..color = col.withValues(alpha: .7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    g.drawArc(rect, -math.pi / 2, a1, false, arc);
  }

  // inside the ring: the realm in hanzi, its pinyin, the progress
  final name = app.rn[r];
  text(name, hz(name.length > 2 ? 120 : 150, col, sh: [Shadow(color: col, blurRadius: 30)]), cx, cy + 20);
  text(app.rpy[r], tx(34, FontWeight.w500, _ink.withValues(alpha: .72)), cx, cy + 82);
  text(r > 0 ? '$p%' : t.chipTest, tx(58, FontWeight.w400, _ink), cx, cy + 160);

  // under the ring: what the realm means, its level and the stage
  final mean = L10.text(t.realmM[r]) + (r > 0 ? ' · ${app.realmHSK(r)}' : '');
  text(mean, fit(mean, FontWeight.w800, 54, w - 140, _ink), cx, 905);
  if (st != null && r > 0) {
    final sn = App.sn[st.i], nm = L10.text(t.stageM[st.i]);
    final w1 = measure(sn, hz(34, col));
    final nmSt = fit(nm, FontWeight.w500, 34, w - 220 - w1, _ink.withValues(alpha: .72));
    final w2 = measure(nm, nmSt);
    final x0 = cx - (w1 + 14 + w2) / 2;
    text(sn, hz(34, col), x0, 960, align: -1);
    text(nm, nmSt, x0 + w1 + 14, 960, align: -1);
  }

  // three numbers
  final nums = [
    (app.fmt(k.days), t.cardDays),
    (st != null ? '${app.fmt(st.solid)}/${app.fmt(st.total)}' : '–', t.cardSolid(lv)),
    (app.fmt(s['words'] as num), t.cardWords),
  ];
  for (var i = 0; i < 3; i++) {
    final x = 200.0 + i * 340;
    text(nums[i].$1, fit(nums[i].$1, FontWeight.w800, 64, 300, i == 1 ? col : _ink), x, 1105);
    text(nums[i].$2, fit(nums[i].$2, FontWeight.w500, 26, 300, _ink.withValues(alpha: .62)), x, 1148);
  }
  final sep = Paint()..color = const Color.fromRGBO(255, 255, 255, .08);
  g.drawRect(const Rect.fromLTWH(370, 1060, 2, 100), sep);
  g.drawRect(const Rect.fromLTWH(710, 1060, 2, 100), sep);

  // the five elements as five small seals along the bottom
  const ec = {'wood': '#62c983', 'fire': '#ff7a66', 'earth': '#e2b75a', 'metal': '#c3cad6', 'water': '#6aa8f0'};
  for (var i = 0; i < 5; i++) {
    final (k2, h2, a) = el5[i];
    final x = cx + (i - 2) * 76, y = 1250.0;
    final v = s[a] as num?;
    final al = v == null ? .35 : .35 + .65 * (v / 100);
    final c = _hex(ec[k2]!).withValues(alpha: al);
    g.drawCircle(
      Offset(x, y),
      26,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = c,
    );
    text(h2, hz(26, c), x, y + 9);
  }
  text('Huhu Chinese', tx(22, FontWeight.w500, _ink.withValues(alpha: .45)), cx, 1318);

  final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return bytes!.buffer.asUint8List();
}

void openShareSheet(BuildContext context) {
  final t = app.t;
  final r = app.lm.realm();
  openPngShare(
    context,
    title: t.shareT,
    png: drawCard(),
    text: t.shareTxt(app.rn[r], L10.text(t.realmM[r]), app.realmHSK(r)),
    label: '${app.rn[r]} ${app.rpy[r]} · ${L10.text(t.realmM[r])}',
  );
}

/// the preview sheet for a picture made on the phone, and its Share button
void openPngShare(
  BuildContext context, {
  required String title,
  required Future<Uint8List> png,
  required String text,
  required String label,
}) {
  openSheet(context, name: 'share', (c) {
    final p = Th.pal(c);
    final t = app.t;
    return SheetBody(
      title: title,
      children: [
        FutureBuilder<Uint8List>(
          future: png,
          builder: (c, snap) => AspectRatio(
            aspectRatio: 1080 / 1350,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: snap.hasData
                  ? Image.memory(snap.data!, fit: BoxFit.contain, semanticLabel: label)
                  : ColoredBox(color: const Color(0xFF0C121C), child: Center(child: CircularProgressIndicator(color: _gold.withValues(alpha: .7)))),
            ),
          ),
        ),
        const SizedBox(height: 14),
        MainBtn(
          t.shareGo,
          wide: true,
          onTap: () async {
            final bytes = await png;
            final ok = await Native.I.shareImage(bytes, text);
            if (!ok) app.toast(t.shareFail);
          },
        ),
        Padding(padding: const EdgeInsets.only(top: 10), child: Text(t.shareNote, style: F.s(13.5, c: p.soft, h: 1.45))),
      ],
    );
  });
}

/// the look back as a picture (Josh, Dec 2026): the period, four numbers (days, solid words, accuracy, the best
/// simulation or the new words), the weeks or months as bars, what was earned, the realm. 1080 × 1350, dark ink.
Future<Uint8List> drawRecap(Recap w, String period) async {
  const W = 1080.0, H = 1350.0;
  final t = app.t;
  final lm = app.lm;
  final r = lm.realm();
  final col = _hex(app.cardColour(r));
  final rec = ui.PictureRecorder();
  final g = Canvas(rec, const Rect.fromLTWH(0, 0, W, H));
  g.drawRect(
    const Rect.fromLTWH(0, 0, W, H),
    Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(0, H), const [Color(0xFF121B29), Color(0xFF06090E)]),
  );
  void glow(double x, double y, double rad, Color c, double a) => g.drawRect(
    const Rect.fromLTWH(0, 0, W, H),
    Paint()..shader = ui.Gradient.radial(Offset(x, y), rad, [c.withValues(alpha: a), c.withValues(alpha: 0)]),
  );
  glow(900, 200, 560, col, .22);
  glow(120, 1240, 520, _gold, .1);

  TextPainter tp(String s, TextStyle st) => TextPainter(text: TextSpan(text: s, style: st), textDirection: TextDirection.ltr)..layout();
  double text(String s, TextStyle st, double x, double y, {int align = -1}) {
    final q = tp(s, st);
    final base = q.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final w0 = q.width;
    q.paint(g, Offset(align < 0 ? x : (align == 0 ? x - w0 / 2 : x - w0), y - base));
    q.dispose();
    return w0;
  }

  TextStyle tx(double size, FontWeight wt, Color c, {String? family}) => F.s(size, w: wt, c: c, family: family ?? F.ui, h: 1);
  TextStyle fit(String s, double size, double max, FontWeight wt, Color c, {String? family}) {
    var z = size;
    var st = tx(z, wt, c, family: family);
    while (tp(s, st).width > max && (z -= 2) > 20) {
      st = tx(z, wt, c, family: family);
    }
    return st;
  }

  String plain(String s) => s.replaceAll(RegExp(r'<[^>]+>'), '');
  int v(String k) => (w.now[k] as num? ?? 0).toInt();

  // the wordmark, the kind of look back
  final xw = text('Huhu', tx(46, FontWeight.w800, _ink), 80, 112);
  text('Chinese', tx(46, FontWeight.w800, const Color(0xFF6DBBEA)), 80 + xw + 13, 112);
  final kind = switch (w.kind) {
    'year' => t.wrYear,
    'month' => t.wrMonth,
    _ => t.wrWeek,
  };
  text(kind, tx(26, FontWeight.w600, _ink.withValues(alpha: .62)), W - 80, 112, align: 1);

  // the seal 顾 and the title with the period
  const sealR = Color(0xFFC8372D);
  final seal = RRect.fromRectAndRadius(const Rect.fromLTWH(80, 176, 118, 118), const Radius.circular(16));
  g.drawRRect(seal, Paint()..color = sealR);
  g.drawRRect(
    seal.deflate(9),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFFFBEEE6).withValues(alpha: .6),
  );
  text('顾', tx(74, FontWeight.w400, const Color(0xFFFBEEE6), family: F.brush), 139, 262, align: 0);
  text(t.wrT, fit(t.wrT, 64, W - 330, FontWeight.w500, _ink, family: F.news), 230, 236);
  text(period, fit(period, 34, W - 330, FontWeight.w500, _gold), 230, 288);

  // four numbers on faint panels
  final sims = [
    for (final x in (w.now['sim'] as List?) ?? const [])
      if (x is List && x.length > 1 && x[1] is num) (x[1] as num).toInt(),
  ];
  final acc = v('a') == 0 ? '–' : '${(v('ok') / v('a') * 100).round()}%';
  final cells = <(String, String, String)>[
    ('勤', app.fmt(v('d')), '${t.wrDaysT} · ${t.wrOfDays(w.to - w.from + 1)}'),
    ('词', app.fmt(v('so')), t.wrSolidU),
    ('准', acc, '${t.wrAccT} · ${t.wrAnswers(app.fmt(v('a')))}'),
    sims.isNotEmpty
        ? ('考', '${sims.reduce(math.max)}%', t.wrSimN(sims.length))
        : ('新', app.fmt(v('nw')), plain(t.wrNew('')).trim()),
  ];
  final panel = Paint()..color = const Color.fromRGBO(255, 255, 255, .055);
  final rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = const Color.fromRGBO(255, 255, 255, .08);
  for (var i = 0; i < 4; i++) {
    final x = 80.0 + (i % 2) * 470, y = 350.0 + (i ~/ 2) * 250;
    final rr = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, 450, 228), const Radius.circular(28));
    g.drawRRect(rr, panel);
    g.drawRRect(rr, rim);
    final (zh, big, lab) = cells[i];
    text(zh, tx(40, FontWeight.w400, i == 1 ? col : _gold, family: F.brush), x + 34, y + 70);
    text(big, fit(big, 92, 380, FontWeight.w300, i == 1 ? col : _ink), x + 34, y + 168);
    text(lab, fit(lab, 26, 390, FontWeight.w500, _ink.withValues(alpha: .62)), x + 34, y + 206);
  }

  // the weeks (month) or months (year) as bars, else the realm's line
  var y = 900.0;
  if (w.parts.isNotEmpty) {
    final vals = [for (final p in w.parts) (p['d'] as num? ?? 0).toDouble()];
    final hi = vals.fold<double>(1, math.max);
    final n = vals.length;
    const left = 80.0, width = W - 160, top = 880.0, hgt = 110.0;
    final bw = width / n;
    for (var i = 0; i < n; i++) {
      final hh = math.max(8.0, hgt * vals[i] / hi);
      g.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(left + i * bw + bw * .18, top + hgt - hh, bw * .64, hh), const Radius.circular(8)),
        Paint()..color = vals[i] > 0 ? col.withValues(alpha: .85) : const Color.fromRGBO(255, 255, 255, .1),
      );
    }
    y = 1040;
  } else if (w.kind == 'week') {
    // the week's seven days: a filled seal for each day practised
    final on = <int>{...lm.days0.where((d) => d >= w.from && d <= w.to)};
    for (final list in [lm.logR, lm.logA]) {
      for (final e in list) {
        final d = lm.dayOf(e.t);
        if (d >= w.from && d <= w.to && e.f & 16 == 0) on.add(d);
      }
    }
    for (var i = 0; i < 7; i++) {
      final day = w.from + i;
      final x = 80 + 46 + i * ((W - 160 - 92) / 6), cy = 930.0;
      final hit = on.contains(day);
      g.drawCircle(
        Offset(x, cy),
        40,
        Paint()
          ..color = hit ? col.withValues(alpha: .9) : const Color.fromRGBO(255, 255, 255, .07)
          ..style = PaintingStyle.fill,
      );
      if (!hit) {
        g.drawCircle(
          Offset(x, cy),
          40,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color.fromRGBO(255, 255, 255, .14),
        );
      }
      final wd = DateFormat.E(app.intlLoc).format(lm.dayDate(day));
      text(wd.length > 3 ? wd.substring(0, 3) : wd, tx(24, FontWeight.w700, hit ? const Color(0xFF0C121C) : _ink.withValues(alpha: .55)), x, cy + 9, align: 0);
    }
    y = 1010;
  }

  // what was earned (up to five pictures)
  final got = [
    for (final x in (w.now['rw'] as List?) ?? const [])
      if (rwById.containsKey('$x')) '$x',
  ].take(5).toList();
  if (got.isNotEmpty) {
    text(t.wrRwT, tx(28, FontWeight.w700, _ink.withValues(alpha: .8)), 80, y + 30);
    for (var i = 0; i < got.length; i++) {
      try {
        final data = await rootBundle.load('assets/badges/${got[i]}.webp');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 150, targetHeight: 150);
        final img = (await codec.getNextFrame()).image;
        g.drawImage(img, Offset(80.0 + i * 170, y + 48), Paint()..filterQuality = FilterQuality.medium);
        img.dispose();
      } catch (_) {}
    }
  }

  // the realm at the bottom
  final name = app.rn[r];
  final nw = text(name, tx(44, FontWeight.w400, col, family: F.brush), 80, 1290);
  text(
    '${app.rpy[r]} · ${L10.text(t.realmM[r])}${r > 0 ? ' · ${app.realmHSK(r)}' : ''}',
    fit('${app.rpy[r]} · ${L10.text(t.realmM[r])}', 26, W - 200 - nw, FontWeight.w500, _ink.withValues(alpha: .62)),
    100 + nw,
    1286,
  );

  final img = await rec.endRecording().toImage(W.toInt(), H.toInt());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return bytes!.buffer.asUint8List();
}
