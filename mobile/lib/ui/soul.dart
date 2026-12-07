/// Soul Sea (识海, soul.js + soul-page.js): the realm, the soul orb, the five elements (五行), today's trial,
/// cultivation days, rest numbers, the realm history. Every number comes from the memory model and the answer log on
/// this phone (LM.soul, LM.challenge, LM.streak, LM.restGain).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/speaking_i18n.dart';
import '../data/words.dart';
import '../engine/learn.dart';
import 'donate.dart';
import 'focus.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'soul_dial.dart';
import 'realm.dart';
import 'splash.dart' show Rise;
import 'stats.dart';
import 'theme.dart';
import 'widgets.dart';
import 'rewards.dart' show CollectionRow, openReward;
import '../data/reward_data.dart' show rwById;

// ---------------------------------------------------------------- the five elements
/// [element, hanzi, attribute] in the order of the rows (earth first: the realm's root)
const el5 = [
  ('earth', '土', 'root'),
  ('wood', '木', 'cult'),
  ('water', '水', 'sense'),
  ('metal', '金', 'dao'),
  ('fire', '火', 'insight'),
];

/// the wheel: clockwise from the top, along the generating cycle 木→火→土→金→水
const elWheel = [
  ('wood', '木', 'cult'),
  ('fire', '火', 'insight'),
  ('earth', '土', 'root'),
  ('metal', '金', 'dao'),
  ('water', '水', 'sense'),
];
const atz = {
  'root': ('根基', 'gēnjī'),
  'cult': ('修为', 'xiūwéi'),
  'sense': ('神识', 'shénshí'),
  'dao': ('道心', 'dàoxīn'),
  'insight': ('悟性', 'wùxìng'),
};
const ttl = {
  'root': ('磐石', 'pánshí'),
  'cult': ('苦修', 'kǔxiū'),
  'sense': ('明镜', 'míngjìng'),
  'dao': ('剑心', 'jiànxīn'),
  'insight': ('慧根', 'huìgēn'),
};
const elp = {'earth': 'tǔ', 'wood': 'mù', 'water': 'shuǐ', 'metal': 'jīn', 'fire': 'huǒ'};

Color elColor(Pal p, String k) => switch (k) {
  'wood' => p.elWood,
  'fire' => p.elFire,
  'earth' => p.elEarth,
  'metal' => p.elMetal,
  _ => p.elWater,
};

/// the weakest and the strongest element (none when fewer than two are known or all are equal)
(String?, String?) weakStrong(Json s) {
  final known = el5.where((e) => s[e.$3] != null).toList();
  if (known.length < 2) return (null, null);
  var lo = known[0], hi = known[0];
  for (final e in known.skip(1)) {
    if ((s[e.$3] as num) < (s[lo.$3] as num)) lo = e;
    if ((s[e.$3] as num) > (s[hi.$3] as num)) hi = e;
  }
  if (s[lo.$3] == s[hi.$3]) return (null, null);
  return (lo.$3, hi.$3);
}

/// the wheel's own order picks its weakest/strongest the same way (first found wins ties)
(String?, String?) weakStrongWheel(Json s) {
  final known = elWheel.where((e) => s[e.$3] != null).toList();
  if (known.length < 2) return (null, null);
  var lo = known[0], hi = known[0];
  for (final e in known.skip(1)) {
    if ((s[e.$3] as num) < (s[lo.$3] as num)) lo = e;
    if ((s[e.$3] as num) > (s[hi.$3] as num)) hi = e;
  }
  if (s[lo.$3] == s[hi.$3]) return (null, null);
  return (lo.$3, hi.$3);
}

// ---------------------------------------------------------------- the wheel
class WheelPainter extends CustomPainter {
  final Json s;
  final Pal p;

  /// 五行合一 (the last realm): the gaps close and a gold glow rings the wheel
  final bool unite;
  WheelPainter(this.s, this.p, {this.unite = false});
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, c = w / 2;
    final r = w * .405, tk = w * .09, gr = w * .056;
    final (lo, hi) = weakStrongWheel(s);
    final gap = unite ? .6 : math.asin((gr + w * .014) / r) * 180 / math.pi;
    if (unite) {
      canvas.drawCircle(
        Offset(c, c),
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = tk * 1.9
          ..color = p.sky.goldBar.withValues(alpha: .32)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    final span = 72 - 2 * gap;
    final ro = r + tk / 2, ri = r - tk / 2;
    Offset pt(double a, double rr) => Offset(c + math.cos(a * math.pi / 180) * rr, c + math.sin(a * math.pi / 180) * rr);
    Path sector(double a0, double a1) {
      final rad = math.pi / 180;
      return Path()
        ..arcTo(Rect.fromCircle(center: Offset(c, c), radius: ro), a0 * rad, (a1 - a0) * rad, true)
        ..arcTo(Rect.fromCircle(center: Offset(c, c), radius: ri), a1 * rad, -(a1 - a0) * rad, false)
        ..close();
    }

    final fillPaint = Paint();
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < 5; i++) {
      final e = elWheel[i];
      final ec = elColor(p, e.$1);
      final v = s[e.$3] as num?;
      final a0 = -90 + i * 72 + gap, mid = a0 + span / 2;
      final trk = sector(a0, a0 + span);
      fillPaint.color = ec.withValues(alpha: .13);
      canvas.drawPath(trk, fillPaint);
      if (v == null) {
        strokePaint
          ..color = ec.withValues(alpha: .45)
          ..strokeWidth = 1;
        _dashPath(canvas, trk, strokePaint, 3, 3);
      }
      if (v != null && v > 0) {
        final val = sector(a0, a0 + span * math.max(.03, v / 100));
        fillPaint.color = ec.withValues(alpha: .82);
        canvas.drawPath(val, fillPaint);
        strokePaint
          ..color = ec
          ..strokeWidth = 1.2;
        canvas.drawPath(val, strokePaint);
      }
      final at = pt(mid, r);
      final txt = v == null ? '–' : '$v';
      final st = F.s(w * .042, w: FontWeight.w800);
      final outline = TextPainter(
        text: TextSpan(
          text: txt,
          style: st.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..strokeJoin = StrokeJoin.round
              ..color = p.surface,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final fill = TextPainter(text: TextSpan(text: txt, style: st.copyWith(color: p.fg)), textDirection: TextDirection.ltr)..layout();
      final o = at - Offset(fill.width / 2, fill.height / 2);
      outline.paint(canvas, o);
      fill.paint(canvas, o);
      outline.dispose();
      fill.dispose();
    }
    for (var i = 0; i < 5; i++) {
      final e = elWheel[i];
      final ec = elColor(p, e.$1);
      final at = pt(-90.0 + i * 72, r);
      final weak = e.$3 == lo, strong = e.$3 == hi;
      final fillC = strong ? ec : (weak ? Color.alphaBlend(ec.withValues(alpha: .14), p.surface) : p.bg.withValues(alpha: .8));
      fillPaint.color = fillC;
      canvas.drawCircle(at, gr, fillPaint);
      strokePaint
        ..color = ec
        ..strokeWidth = weak ? 2.2 : 1.5;
      if (weak) {
        _dashPath(canvas, Path()..addOval(Rect.fromCircle(center: at, radius: gr)), strokePaint, 3, 2.5);
      } else {
        canvas.drawCircle(at, gr, strokePaint);
      }
      final tp = TextPainter(
        text: TextSpan(
          text: e.$2,
          style: F.s(w * .052, w: FontWeight.w900, family: F.hz, c: strong ? p.surface : ec, h: 1),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }
  }

  static void _dashPath(Canvas c, Path path, Paint paint, double on, double off) {
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += on + off) {
        c.drawPath(m.extractPath(d, math.min(d + on, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(WheelPainter o) => o.p != p || o.unite != unite || !_same(o.s, s);
  static bool _same(Json a, Json b) => el5.every((e) => a[e.$3] == b[e.$3]);
}

// ---------------------------------------------------------------- the page
class SoulScreen extends StatefulWidget {
  const SoulScreen({super.key});
  @override
  State<SoulScreen> createState() => _SoulScreenState();
}

class _SoulScreenState extends State<SoulScreen> {
  final _picked = ValueNotifier<Word?>(null);
  int? _sel;
  final _scroll = ScrollController();
  int _top = app.scrollTop;

  @override
  void dispose() {
    _picked.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final lm = app.lm;
    final spk = SpeakingCopy(app.lang);
    if (_top != app.scrollTop) {
      _top = app.scrollTop;
      if (_scroll.hasClients) scrollSoft(_scroll, 0, motion(context, 300), curve: Curves.easeOut);
    }
    final r = lm.realm();
    final st = app.memo('stage', () => lm.stage());
    final s = app.memo('soul', lm.soul);
    final pad = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 900 && size.height >= 540 && size.width > size.height;

    final words = (s['words'] as num?)?.toInt() ?? 0;
    // v14 (prototype): the title on the painting with how many words the sea holds; share and help as round mist
    // buttons (the Soul Sea is reached from the seal: no back arrow)
    final head = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: ScreenTitle(over: words > 0 ? t.soulOver(app.fmt(words)) : null, title: t.tabSoul, size: 29),
              ),
              const Padding(padding: EdgeInsets.only(left: 8, bottom: 6), child: PatronBadge()),
              // the title worn (称号, rewards.dart): a small seal-red tag beside the name
              if (app.rw.title case final id?)
                Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 8),
                  child: Press(
                    onTap: () => openReward(context, id),
                    scale: .94,
                    label: rwById[id]!.zh,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFFC8372D), borderRadius: BorderRadius.circular(6)),
                      child: Text(rwById[id]!.zh, style: F.s(13, family: F.brush, c: const Color(0xFFFBEEE6))),
                    ),
                  ),
                ),
            ],
          ),
        ),
        RoundBtn(icon: I.share, onTap: () => app.openShare?.call(context), label: t.shareL),
        const SizedBox(width: 8),
        RoundBtn(
          label: t.helpT,
          onTap: () => app.openInfo?.call(context, 'soul'),
          child: Text(
            '?',
            style: F.s(18, w: FontWeight.w700, c: p.skyInk().fg),
          ),
        ),
      ],
    );

    if (app.soulTab == 1) {
      final hp = math.max(16.0, (size.width - 680) / 2);
      return Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(hp, pad.top + 10, hp, 8),
            child: Capsule(title: t.tabSoul, sub: spk.segStats, onBack: () => setState(() => app.soulTab = 0)),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: const StatsScreen(embedded: true),
              ),
            ),
          ),
        ],
      );
    }

    final sel = _sel ?? defaultEl(s);
    final dial = Column(
      children: [
        SoulDial(
          s: s,
          realm: r,
          stage: st?.i ?? 0,
          sel: sel,
          onPick: (i) => setState(() => _sel = i),
          onWord: (w) => _picked.value = w,
        ),
        ValueListenableBuilder<Word?>(
          valueListenable: _picked,
          builder: (c, d, _) => Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 10),
              child: d != null
                  ? Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Hz(d, size: 18, weight: FontWeight.w700, family: F.hz),
                        Py(d, size: 13),
                        Text('· ${app.m1(d)}', style: F.s(13, c: p.soft)),
                      ],
                    )
                  : Text(
                      words > 0 ? t.soulHint : t.orbEmpty,
                      textAlign: TextAlign.center,
                      style: F.s(12, c: p.mute, h: 1.4),
                    ),
            ),
          ),
        ),
        ElPanel(s: s, sel: sel, onPick: (i) => setState(() => _sel = i)),
      ],
    );
    final cards = <Widget>[
      const Journey(),
      const SizedBox(height: 10),
      _Card(
        children: [
          Shd('修炼之路', 'xiūliàn zhī lù', t.pathM, top: 0),
          RealmPath(r),
          StageBox(r),
          const TestBtns(note: false),
        ],
      ),
      // the collection of rewards and the look backs (Josh, Dec 2026: the guidance, trial, days, rest and history
      // cards went; the guidance stays in the realm sheet, the days in the header's calendar)
      const CollectionRow(),
    ];
    final bottom = pad.bottom + 96;
    if (wide) {
      return Padding(
        padding: EdgeInsets.fromLTRB(22, pad.top + 14, 22, 0),
        child: Column(
          children: [
            head,
            const SizedBox(height: 12),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.only(bottom: bottom),
                      child: dial,
                    ),
                  ),
                  const SizedBox(width: 22),
                  Expanded(
                    child: ListView.separated(
                      controller: _scroll,
                      padding: EdgeInsets.only(bottom: bottom),
                      itemCount: cards.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => cards[i],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Stack(
      children: [
        ListView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(16, pad.top + 18, 16, bottom),
          children: [
            head,
            const SizedBox(height: 6),
            Rise(1, child: dial),
            for (final c in cards) ...[const SizedBox(height: 12), c],
          ],
        ),
        FloatTitle(controller: _scroll, title: t.tabSoul, onBack: () => app.go('home')),
      ],
    );
  }

}

class _Card extends StatelessWidget {
  final List<Widget> children;
  const _Card({required this.children});
  @override
  Widget build(BuildContext context) => Glass(
    radius: 26,
    padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}
