/// Soul Sea (识海, soul.js + soul-page.js): the realm, the soul orb, the five elements (五行), today's trial,
/// cultivation days, rest numbers, the realm history. Every number comes from the memory model and the answer log on
/// this phone (LM.soul, LM.challenge, LM.streak, LM.restGain).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/runner.dart';
import '../app/speaking_i18n.dart';
import '../data/words.dart';
import '../engine/learn.dart';
import '../i18n/l10.dart';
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
      if (_scroll.hasClients) _scroll.animateTo(0, duration: motion(context, 300), curve: Curves.easeOut);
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
      _Card(
        children: [
          Shd('指点', 'zhǐdiǎn', t.advM, top: 0),
          Padding(padding: const EdgeInsets.only(bottom: 10), child: Rich(t.advIntro, style: F.s(13.5, c: p.soft, h: 1.45))),
          const AdviceList(max: 6),
        ],
      ),
      _challenge(context),
      _streak(context),
      _rest(context),
      _history(context, r),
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

  Widget _challenge(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final c = app.memo('challenge', app.lm.challenge);
    final n = (c['n'] as num).toInt(), cnt = (c['cnt'] as num).toInt();
    final done = c['done'] == true;
    final total = (c['total'] as num?) ?? 0;
    return _Card(
      children: [
        DefaultTextStyle.merge(
          style: TextStyle(color: done ? p.good : null),
          child: Shd('今日试炼', 'jīnrì shìliàn', t.chalM, top: 0),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Rich(t.chalTxt(app.skName(c['k'] as String), n, c['a']), style: F.s(14, w: FontWeight.w700, c: p.fg, h: 1.4)),
        ),
        SkRow(
          label: Text('${math.min(cnt, n)}/$n', style: F.s(12.5, c: p.fg, feat: F.tab)),
          frac: cnt / n,
          color: th.acc,
          value: cnt > 0 ? '${c['acc']}%' : '–',
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Rich('${done ? t.chalDone : t.chalWhy}${total != 0 ? ' · ${t.chalTot(total)}' : ''}', style: F.s(13.5, c: p.soft, h: 1.45)),
        ),
        if (!done) ...[
          const SizedBox(height: 10),
          GhostBtn(
            t.chalGo,
            wide: true,
            onTap: () {
              app.runner.pending = Pending('quiz', app.lm.quizRound(app.pool(), roundQ, c['k'] as String));
              app.go('quiz');
            },
          ),
        ],
      ],
    );
  }

  Widget _streak(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final lm = app.lm;
    final k = app.memo('streak', lm.streak);
    final days = app.memo('studyDays', lm.studyDays);
    final today = lm.dayOf(lm.now());
    final rest = lm.rest;
    return _Card(
      children: [
        Shd('修炼天数', 'xiūliàn tiānshù', t.strM, top: 0),
        Rich(t.strDays(k.days), style: F.s(22, w: FontWeight.w800, c: p.fg, feat: F.tab)),
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Row(
            children: [
              for (var d = today - 6; d <= today; d++)
                Expanded(child: _Day(lm.weekday(d), days.contains(d) ? 'on' : (lm.isRest(d) ? 'rest' : (d == today ? 'today' : 'off')))),
            ],
          ),
        ),
        Rich(t.strNote, style: F.s(13.5, c: p.soft, h: 1.45)),
        const SizedBox(height: 4),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              rest.isNotEmpty ? t.medDays(App.wk.where(rest.contains).map((w) => app.wkName(w, long: true)).join(', ')) : t.medNone,
              style: F.s(13.5, c: p.soft, h: 1.45),
            ),
            const SizedBox(width: 4),
            Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => app.openGoal?.call(context, false, 'rest'),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                      child: Text(
                        t.medSet,
                        style: F.s(12.5, w: FontWeight.w800, c: th.acc).copyWith(decoration: TextDecoration.underline, decorationColor: th.acc),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _rest(BuildContext context) {
    final p = Th.pal(context);
    final t = app.t;
    final g = app.memo('restGain', app.lm.restGain);
    String f(double x) => x < 10 ? app.fmt1(x) : app.fmt(x.round());
    if (g == null) {
      return _Card(children: [Shd('休息之道', 'xiūxi zhī dào', t.restM, top: 0), Rich(t.restEmpty, style: F.s(13.5, c: p.soft, h: 1.45))]);
    }
    final mx = [g.now, g.day, g.two].reduce(math.max);
    final m = mx == 0 ? 1.0 : mx;
    return _Card(
      children: [
        Shd('休息之道', 'xiūxi zhī dào', t.restM, top: 0),
        Rich(t.restWhy(f(g.S)), style: F.s(13, c: p.soft, h: 1.45)),
        const SizedBox(height: 8),
        for (final (n, v) in [(t.restNow, g.now), (t.restDay, g.day), (t.restTwo, g.two)])
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: SkRow(
              label: SizedBox(width: 92, child: Text(n, style: F.s(12.5, c: p.fg))),
              frac: math.max(.02, v / m),
              color: p.elWater,
              value: '+${f(v)}',
              valueW: 52,
            ),
          ),
        Rich(t.restNote, style: F.s(13.5, c: p.soft, h: 1.45)),
      ],
    );
  }

  Widget _history(BuildContext context, int r) {
    final p = Th.pal(context);
    final t = app.t;
    final info = app.lm.lvInfo;
    final h0 = info?['hist'];
    var hist = h0 is List ? h0.whereType<List>().toList() : <List>[];
    if (hist.isEmpty && info != null && info['src'] == 'test') {
      hist = [
        [r, info['at']],
      ];
    }
    hist = hist.reversed.toList();
    final per = info?['per'];
    return _Card(
      children: [
        Shd('境界历程', 'jìngjiè lìchéng', t.histM, top: 0),
        if (hist.isEmpty)
          Rich(t.histEmpty, style: F.s(13.5, c: p.soft, h: 1.45))
        else
          for (final e in hist)
            Builder(
              builder: (c) {
                final hr = (e[0] as num).toInt();
                final g = e.length > 3 && e[3] is num ? (e[3] as num).toInt() : 0;
                final how = e.length > 2 ? e[2] : null;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 42,
                        child: Text(app.rn[hr], style: F.s(17, w: FontWeight.w900, family: F.hz, c: rcol(c, hr))),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 5,
                          children: [
                            Text(app.rpy[hr], style: F.s(11.5, w: FontWeight.w600, c: p.soft)),
                            Text(L10.text(t.realmM[hr]), style: F.s(13, c: p.fg)),
                            if (g > 0) GradeBadge(g) else if (how == 'test') const Recog(),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(app.dateS(app.tDate(e[1] as num)), style: F.s(12, c: p.soft)),
                    ],
                  ),
                );
              },
            ),
        if (per is List) ...[
          const SizedBox(height: 8),
          Text(
            t.ptPer,
            style: F.s(13, w: FontWeight.w700, c: p.soft),
          ),
          const SizedBox(height: 6),
          PerBars(per),
        ],
      ],
    );
  }
}

/// the placement test's share known per HSK level
class PerBars extends StatelessWidget {
  final List per;
  const PerBars(this.per, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    return Column(
      children: [
        for (var i = 0; i < per.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: SkRow(
              label: Text('HSK ${i + 1}', style: F.s(12.5, c: p.fg)),
              frac: (per[i] as num) / 100,
              color: p.l(i + 1),
              value: '${per[i]}%',
            ),
          ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  final int w;
  final String c; // on rest today off
  const _Day(this.w, this.c);
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final circle = Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c == 'on' ? th.acc : (c == 'rest' ? p.elWater.withValues(alpha: .14) : null),
        border: c == 'today' ? null : Border.all(color: c == 'on' ? th.acc : (c == 'rest' ? p.elWater : p.line), width: 2),
      ),
      child: c == 'rest' ? Text('闭', style: F.s(11, w: FontWeight.w900, family: F.hz, c: p.elWater, h: 1)) : null,
    );
    return Column(
      children: [
        c == 'today' ? DashedBox(color: th.acc, radius: 12, width: 2, child: circle) : circle,
        const SizedBox(height: 3),
        Text(app.wkName(w), maxLines: 1, style: F.s(11, c: p.soft)),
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
