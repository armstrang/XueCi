/// The syllabus as a hand scroll (Josh, Dec 2026: "Gulungan Lukisan", replacing the stepping-stone path): one level
/// is one landscape that unrolls sideways between two wooden rollers. Its four phases are the four seasons
/// (初 spring · 中 summer · 后 autumn · 圆 winter), each chapter stands at a place in the painting that fits its topic
/// (`syllabus_content.dart`), a finished chapter is a red seal, the open one a square of wet ink, a chapter that can be
/// tested out shows 破, a locked one is a pencil outline. A culture note (题跋) closes each phase and the realm's gate
/// stands at the end. The painting is drawn once per level into its own layer; only the seals, labels and notes on
/// top are widgets.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/syllabus.dart' show ChapterState;
import '../app/syllabus_content.dart';
import 'glass.dart';
import 'stage.dart' show NoPager;
import 'theme.dart';

/// one chapter on the scroll
class ScrollStation {
  final String zh; // the seal's text: the chapter's number in hanzi
  final String label; // "4. Belanja baju" under the seal
  final String aria; // what TalkBack reads
  final ChapterState state;
  final int phase; // 0..3
  final Scene scene;
  final bool selected;
  final VoidCallback onTap;
  const ScrollStation({
    required this.zh,
    required this.label,
    required this.aria,
    required this.state,
    required this.phase,
    required this.scene,
    required this.selected,
    required this.onTap,
  });
}

/// the culture note at the end of a phase
class ScrollNote {
  final bool open; // the phase is finished
  final bool read; // opened before
  final String title;
  final VoidCallback onTap;
  const ScrollNote({required this.open, required this.read, required this.title, required this.onTap});
}

/// a level's numbers in hanzi (一 … 二十), for the seals
String hanNum(int n) {
  const d = ['', '一', '二', '三', '四', '五', '六', '七', '八', '九'];
  if (n <= 0) return '〇';
  if (n < 10) return d[n];
  if (n == 10) return '十';
  if (n < 20) return '十${d[n - 10]}';
  return '${d[n ~/ 10]}十${d[n % 10]}';
}

/// the scroll's colours, from the theme: warm silk by day, dark silk by night, the theme's own mountains
class ScrollPal {
  final bool dark;
  final Color silk, silkLo, ink, soft, plate, far, mid, river, accent, seal, sealHi, sealText, gold;
  final List<Color> season;
  const ScrollPal._({
    required this.dark,
    required this.silk,
    required this.silkLo,
    required this.ink,
    required this.soft,
    required this.plate,
    required this.far,
    required this.mid,
    required this.river,
    required this.accent,
    required this.seal,
    required this.sealHi,
    required this.sealText,
    required this.gold,
    required this.season,
  });
  factory ScrollPal.of(Pal p) {
    final dark = p.dark;
    final silk = dark ? Color.lerp(p.cardC, const Color(0xFF3B2F24), .45)! : const Color(0xFFF6ECDC);
    final silkLo = dark ? Color.lerp(silk, Colors.black, .18)! : const Color(0xFFEEDFC8);
    return ScrollPal._(
      dark: dark,
      silk: silk,
      silkLo: silkLo,
      ink: p.fg,
      soft: p.soft,
      plate: silk.withValues(alpha: .9),
      far: p.sky.far,
      mid: p.sky.mid,
      river: p.sky.sky1,
      accent: p.sky.primary,
      seal: Pal.sealRedB,
      sealHi: Pal.sealRedA,
      sealText: dark ? const Color(0xFFF2937F) : Pal.sealRedB, // red ink as text on the silk
      gold: p.sky.goldBar,
      season: dark
          ? const [Color(0xFFD98B85), Color(0xFF7FB27A), Color(0xFFD9964A), Color(0xFFA9BCD3)]
          : const [Color(0xFFE59A93), Color(0xFF8DBF7E), Color(0xFFD99A4E), Color(0xFFB9C8DA)],
    );
  }
}

/// where everything stands on a scroll of height [h]
class _Lay {
  final List<Offset> st = [];
  final Map<int, (double, double)> phases = {}; // phase → x range of its stretch
  final Map<int, double> noteX = {};
  late double gateX, width;
  final double h;
  _Lay(this.h);

  static const step = 108.0, padL = 66.0, gap = 18.0, noteW = 92.0, gateW = 196.0, padR = 36.0;
  static const wave = [-12.0, 8.0, -4.0, 12.0, -8.0];

  double get cy => h * .5;

  factory _Lay.of(List<ScrollStation> s, Map<int, ScrollNote> notes, double h) {
    final l = _Lay(h);
    var x = padL;
    var phase = -1;
    var start = x;
    void closePhase() {
      if (phase < 0) return;
      if (notes.containsKey(phase)) {
        l.noteX[phase] = x + noteW / 2;
        x += noteW;
      }
      l.phases[phase] = (start, x);
    }

    for (var i = 0; i < s.length; i++) {
      if (s[i].phase != phase) {
        closePhase();
        if (phase >= 0) x += gap;
        phase = s[i].phase;
        start = phase == s.first.phase ? 0 : x;
      }
      l.st.add(Offset(x + step / 2, l.cy + wave[i % wave.length]));
      x += step;
    }
    closePhase();
    l.gateX = x + gateW / 2;
    l.width = x + gateW + padR;
    // the last phase runs on under the gate
    if (phase >= 0) l.phases[phase] = (l.phases[phase]!.$1, l.width);
    return l;
  }
}

/// the scroll itself: rollers, the painting, the chapters on it
class HandScroll extends StatefulWidget {
  final String id; // a new id (another level) unrolls the scroll again at its open chapter
  final List<ScrollStation> stations;
  final Map<int, ScrollNote> notes;
  final List<String> phaseZh; // 初期 …, in the brush
  final List<String> phaseNames; // read by TalkBack
  final String gateZh, gateLabel;
  final bool gateReady;
  final VoidCallback onGate;
  final String label;
  final int focus;
  const HandScroll({
    super.key,
    required this.id,
    required this.stations,
    this.notes = const {},
    required this.phaseZh,
    required this.phaseNames,
    required this.gateZh,
    required this.gateLabel,
    required this.gateReady,
    required this.onGate,
    required this.label,
    required this.focus,
  });

  static const height = 300.0;

  @override
  State<HandScroll> createState() => HandScrollState();
}

class HandScrollState extends State<HandScroll> {
  ScrollController? _c;
  String? _for;
  _Lay? _lay;

  /// rolls the scroll to the start of [phase]
  void showPhase(int phase) {
    final c = _c, l = _lay;
    if (c == null || l == null || !c.hasClients) return;
    final r = l.phases[phase];
    if (r == null) return;
    c.animateTo(
      (r.$1 - 8).clamp(0.0, c.position.maxScrollExtent),
      duration: motion(context, 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final sp = ScrollPal.of(p);
    final lay = _lay = _Lay.of(widget.stations, widget.notes, HandScroll.height);
    return LayoutBuilder(
      builder: (context, box) {
        final view = box.maxWidth - 28;
        if (_for != widget.id || _c == null) {
          final old = _c;
          if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
          final f = widget.stations.isEmpty ? 0.0 : lay.st[widget.focus.clamp(0, widget.stations.length - 1)].dx;
          final max = math.max(0.0, lay.width - view);
          _c = ScrollController(initialScrollOffset: (f - view * .42).clamp(0.0, max));
          _for = widget.id;
        }
        return Semantics(
          container: true,
          label: widget.label,
          child: SizedBox(
            height: HandScroll.height + 12,
            child: Stack(
              children: [
                Positioned(
                  left: 14,
                  right: 14,
                  top: 6,
                  bottom: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: sp.silk,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: sp.dark ? .35 : .12),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRect(
                      child: NoPager(
                        child: SingleChildScrollView(
                          key: ValueKey(widget.id),
                          controller: _c,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: SizedBox(
                            width: lay.width,
                            height: HandScroll.height,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned.fill(
                                  child: RepaintBoundary(
                                    child: CustomPaint(
                                      isComplex: true,
                                      painter: _Painting(lay, widget.stations, sp, widget.id.hashCode),
                                    ),
                                  ),
                                ),
                                for (final e in lay.phases.entries) _phaseTitle(sp, e.key, e.value.$1),
                                for (var i = 0; i < widget.stations.length; i++)
                                  _station(sp, widget.stations[i], lay.st[i]),
                                for (final e in widget.notes.entries)
                                  if (lay.noteX[e.key] != null) _note(sp, e.value, lay.noteX[e.key]!),
                                _gate(sp, lay),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // the edges roll away into the rollers
                Positioned(left: 14, top: 6, bottom: 6, width: 22, child: _edge(sp, true)),
                Positioned(right: 14, top: 6, bottom: 6, width: 22, child: _edge(sp, false)),
                const Positioned(left: 4, top: 0, bottom: 0, width: 16, child: _Roller()),
                const Positioned(right: 4, top: 0, bottom: 0, width: 16, child: _Roller()),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _edge(ScrollPal sp, bool left) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: left ? Alignment.centerLeft : Alignment.centerRight,
          end: left ? Alignment.centerRight : Alignment.centerLeft,
          colors: [const Color(0xFF5A3428).withValues(alpha: sp.dark ? .45 : .22), const Color(0x005A3428)],
        ),
      ),
    ),
  );

  Widget _phaseTitle(ScrollPal sp, int phase, double x0) {
    const season = ['春', '夏', '秋', '冬'];
    final zh = widget.phaseZh[phase.clamp(0, widget.phaseZh.length - 1)];
    return Positioned(
      left: x0 + 14,
      top: 10,
      child: Semantics(
        header: true,
        label: widget.phaseNames[phase.clamp(0, widget.phaseNames.length - 1)],
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
            decoration: BoxDecoration(color: sp.plate, borderRadius: BorderRadius.circular(8)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(zh, style: TextStyle(fontFamily: F.brush, fontSize: 21, height: 1.15, color: sp.ink)),
                if (widget.phaseZh.length == 4) ...[
                  const SizedBox(width: 5),
                  Text(
                    season[phase.clamp(0, 3)],
                    style: TextStyle(
                      fontFamily: F.hz,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: sp.ink,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _station(ScrollPal sp, ScrollStation s, Offset c) => Positioned(
    left: c.dx - _Lay.step / 2,
    top: c.dy - 26,
    width: _Lay.step,
    child: Press(
      onTap: s.onTap,
      label: s.aria,
      scale: .94,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Seal(state: s.state, zh: s.zh, sp: sp, selected: s.selected),
          const SizedBox(height: 7),
          Compact(
            max: 1.15,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 96),
              padding: const EdgeInsets.fromLTRB(5, 2, 5, 3),
              decoration: BoxDecoration(
                color: sp.plate,
                borderRadius: BorderRadius.circular(6),
                border: s.selected ? Border(bottom: BorderSide(color: sp.accent, width: 3)) : null,
              ),
              child: Text(
                s.label,
                // up to four lines: a module title like "Dasar Perusahaan & Perkenalan" is read whole, also with
                // the phone's large text, not cut short
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: F.s(
                  11.5,
                  w: s.selected ? FontWeight.w800 : FontWeight.w700,
                  c: s.state == ChapterState.locked ? sp.soft : sp.ink,
                  h: 1.22,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _note(ScrollPal sp, ScrollNote n, double x) => Positioned(
    left: x - 43,
    top: HandScroll.height * .2,
    width: 86,
    child: Press(
      onTap: n.onTap,
      label: n.title,
      scale: .95,
      child: Container(
        constraints: const BoxConstraints(minHeight: 96),
        padding: const EdgeInsets.fromLTRB(8, 8, 7, 8),
        decoration: BoxDecoration(
          color: sp.plate,
          border: Border(left: BorderSide(color: n.open ? sp.seal : sp.soft.withValues(alpha: .6), width: 2.5)),
        ),
        child: Compact(
          max: 1.15,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: n.open ? sp.seal : null,
                  border: n.open ? null : Border.all(color: sp.soft, width: 1.2),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '记',
                  style: TextStyle(
                    fontFamily: F.hz,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                    height: 1.1,
                    color: n.open ? Pal.sealInk : sp.soft,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                n.title,
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: F.s(10.5, w: FontWeight.w700, c: n.open ? sp.ink : sp.soft, h: 1.3),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _gate(ScrollPal sp, _Lay l) => Positioned(
    left: l.gateX - 70,
    top: l.cy - 28,
    width: 140,
    child: Press(
      onTap: widget.onGate,
      label: widget.gateLabel,
      scale: .95,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 50,
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.gateReady ? sp.seal : sp.plate,
              borderRadius: BorderRadius.circular(8),
              border: widget.gateReady ? null : Border.all(color: sp.seal, width: 2),
              boxShadow: widget.gateReady
                  ? [BoxShadow(color: sp.gold.withValues(alpha: .55), blurRadius: 16, spreadRadius: 1)]
                  : null,
            ),
            child: Text(
              widget.gateZh,
              style: TextStyle(
                fontFamily: widget.gateZh.length == 1 ? F.brush : F.ui,
                fontWeight: FontWeight.w800,
                fontSize: widget.gateZh.length == 1 ? 30 : 13,
                height: 1.1,
                color: widget.gateReady ? Pal.sealInk : sp.sealText,
              ),
            ),
          ),
          const SizedBox(height: 30),
          Compact(
            max: 1.15,
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 2, 6, 3),
              decoration: BoxDecoration(color: sp.plate, borderRadius: BorderRadius.circular(6)),
              child: Text(
                widget.gateLabel,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: F.s(11.5, w: FontWeight.w800, c: sp.ink, h: 1.22),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// a chapter's seal: red and stamped once finished, wet ink while open, 破 to test out, pencil while locked
class _Seal extends StatelessWidget {
  final ChapterState state;
  final String zh;
  final ScrollPal sp;
  final bool selected;
  const _Seal({required this.state, required this.zh, required this.sp, required this.selected});
  @override
  Widget build(BuildContext context) {
    const size = 50.0;
    final two = zh.runes.length > 1;
    TextStyle han(Color c, {double? fs}) => TextStyle(
      fontFamily: F.hz,
      fontWeight: FontWeight.w900,
      fontSize: fs ?? (two ? 17 : 25),
      height: 1.05,
      color: c,
      letterSpacing: two ? -1 : 0,
    );
    final Widget seal = switch (state) {
      ChapterState.done || ChapterState.credited => Transform.rotate(
        angle: (zh.hashCode.isEven ? 4 : -5) * math.pi / 180,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [sp.sealHi, sp.seal],
            ),
            borderRadius: BorderRadius.circular(6),
            boxShadow: [BoxShadow(color: sp.seal.withValues(alpha: .3), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: Container(
            margin: const EdgeInsets.all(3),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: Pal.sealInk.withValues(alpha: .45), width: 1.2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(zh, style: han(Pal.sealInk)),
          ),
        ),
      ),
      ChapterState.active => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: sp.silk,
          border: Border.all(color: sp.ink, width: 2.6),
          borderRadius: BorderRadius.circular(6),
          boxShadow: [BoxShadow(color: sp.accent.withValues(alpha: .22), blurRadius: 8, spreadRadius: 2)],
        ),
        child: Text(zh, style: han(sp.ink)),
      ),
      ChapterState.testOut => CustomPaint(
        painter: _Dashed(sp.seal, 1.8),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          color: sp.plate,
          child: Text('破', style: han(sp.sealText, fs: 25)),
        ),
      ),
      ChapterState.locked => CustomPaint(
        painter: _Dashed(sp.soft, 1.4),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          color: sp.plate,
          child: Text(zh, style: han(sp.soft, fs: two ? 16 : 22)),
        ),
      ),
    };
    return SizedBox(width: size + 12, height: size + 4, child: Center(child: seal));
  }
}

class _Dashed extends CustomPainter {
  final Color c;
  final double w;
  _Dashed(this.c, this.w);
  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(6)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashed o) => o.c != c || o.w != w;
}

/// a wooden roller with brass caps
class _Roller extends StatelessWidget {
  const _Roller();
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Column(
      children: [
        _cap(),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              gradient: const LinearGradient(colors: [Color(0xFF4E2C22), Color(0xFF9C6648), Color(0xFF5B3428)]),
              boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 5, offset: Offset(0, 2))],
            ),
            child: const SizedBox.expand(),
          ),
        ),
        _cap(),
      ],
    ),
  );
  Widget _cap() => Container(
    height: 10,
    margin: const EdgeInsets.symmetric(horizontal: 2),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(3),
      gradient: const LinearGradient(colors: [Color(0xFF8C6A2E), Color(0xFFD9B66A), Color(0xFF8C6A2E)]),
    ),
  );
}

/// the painting: silk, two mountain ranges, the river, the seasons, the footpath, a place above each chapter, the gate
class _Painting extends CustomPainter {
  final _Lay l;
  final List<ScrollStation> s;
  final ScrollPal sp;
  final int seed;
  _Painting(this.l, this.s, this.sp, this.seed);

  double _ridge(double x, double base, double a, double k) {
    final r = (seed % 97) / 13.0;
    return base + a * math.sin(x / (83 * k) + r) + a * .55 * math.sin(x / (37 * k) + r * 2.3) + a * .3 * math.sin(x / (19 * k) + r * .7);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // silk
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sp.silk, sp.silkLo],
        ).createShader(Offset.zero & size),
    );
    final fibre = Paint()
      ..color = sp.ink.withValues(alpha: sp.dark ? .035 : .03)
      ..strokeWidth = 1;
    for (var y = 7.0; y < h; y += 9) {
      canvas.drawLine(Offset(0, y), Offset(w, y), fibre);
    }
    // the seasons, washed in
    for (final e in l.phases.entries) {
      final c = sp.season[e.key.clamp(0, 3)];
      canvas.drawRect(
        Rect.fromLTRB(e.value.$1, 0, e.value.$2, h),
        Paint()..color = c.withValues(alpha: sp.dark ? .10 : .13),
      );
    }
    // far and middle mountains
    Path range(double base, double a, double k, double bottom) {
      final p = Path()..moveTo(0, bottom);
      for (var x = 0.0; x <= w; x += 6) {
        p.lineTo(x, _ridge(x, base, a, k));
      }
      return p
        ..lineTo(w, bottom)
        ..close();
    }

    canvas.drawPath(range(h * .30, 22, 1.3, h * .72), Paint()..color = sp.far.withValues(alpha: sp.dark ? .30 : .26));
    canvas.drawPath(range(h * .46, 16, .8, h * .78), Paint()..color = sp.mid.withValues(alpha: sp.dark ? .26 : .2));
    // snow on the winter peaks
    final winter = l.phases[3];
    if (winter != null) {
      final snow = Paint()..color = Colors.white.withValues(alpha: sp.dark ? .35 : .75);
      for (var x = winter.$1 + 10; x < winter.$2; x += 6) {
        final y = _ridge(x, h * .30, 22, 1.3);
        if (y < h * .27) canvas.drawCircle(Offset(x, y + 2), 2.2, snow);
      }
    }
    // the river
    final river = Path()..moveTo(0, h);
    final bank = Path();
    for (var x = 0.0; x <= w; x += 8) {
      final y = h * .87 + 7 * math.sin(x / 61 + 1.3) + 4 * math.sin(x / 23);
      river.lineTo(x, y);
      x == 0 ? bank.moveTo(x, y) : bank.lineTo(x, y);
    }
    river
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(river, Paint()..color = sp.river.withValues(alpha: sp.dark ? .28 : .4));
    canvas.drawPath(
      bank,
      Paint()
        ..color = sp.ink.withValues(alpha: .35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    _seasonMarks(canvas, h);
    // the footpath from chapter to chapter
    if (l.st.length > 1) {
      final path = Path()..moveTo(l.st.first.dx, l.st.first.dy + 34);
      for (var i = 1; i < l.st.length; i++) {
        final a = l.st[i - 1], b = l.st[i];
        path.cubicTo(a.dx + 40, a.dy + 50, b.dx - 40, b.dy + 50, b.dx, b.dy + 34);
      }
      path.cubicTo(l.st.last.dx + 50, l.st.last.dy + 54, l.gateX - 50, l.cy + 60, l.gateX, l.cy + 40);
      final dot = Paint()
        ..color = sp.ink.withValues(alpha: .28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 8) {
          canvas.drawPath(m.extractPath(d, math.min(d + 2.5, m.length)), dot);
        }
      }
    }
    // a place above each chapter
    for (var i = 0; i < s.length; i++) {
      final c = l.st[i];
      final locked = s[i].state == ChapterState.locked;
      drawScene(canvas, s[i].scene, Offset(c.dx, c.dy - 38), sp, faint: locked);
    }
    _gate(canvas, Offset(l.gateX, l.cy + 46));
  }

  void _seasonMarks(Canvas canvas, double h) {
    final rnd = math.Random(seed);
    for (final e in l.phases.entries) {
      final (x0, x1) = e.value;
      switch (e.key) {
        case 0: // plum blossom on a branch
          for (var x = x0 + 120; x < x1 - 30; x += 230) {
            final br = Paint()
              ..color = sp.ink.withValues(alpha: .55)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..strokeCap = StrokeCap.round;
            final y = 52.0;
            canvas.drawPath(
              Path()
                ..moveTo(x - 26, y + 12)
                ..quadraticBezierTo(x - 6, y + 4, x + 6, y - 8)
                ..moveTo(x - 8, y + 4)
                ..quadraticBezierTo(x + 6, y + 6, x + 18, y + 2),
              br,
            );
            final f = Paint()..color = sp.sealHi.withValues(alpha: .75);
            for (final o in const [Offset(6, -8), Offset(-4, 2), Offset(18, 2), Offset(-16, 8), Offset(12, 4)]) {
              canvas.drawCircle(Offset(x, y) + o, 2.6, f);
            }
          }
        case 1: // lotus pads on the river
          final pad = Paint()..color = sp.season[1].withValues(alpha: .7);
          for (var x = x0 + 40; x < x1 - 20; x += 90 + rnd.nextDouble() * 40) {
            canvas.drawOval(Rect.fromCenter(center: Offset(x, h * .93), width: 22, height: 6), pad);
          }
        case 2: // falling leaves
          final leaf = Paint()..color = sp.season[2].withValues(alpha: .85);
          for (var i = 0; i < ((x1 - x0) / 60).floor(); i++) {
            final x = x0 + 20 + rnd.nextDouble() * (x1 - x0 - 40), y = 46 + rnd.nextDouble() * 40;
            canvas.save();
            canvas.translate(x, y);
            canvas.rotate(rnd.nextDouble() * math.pi);
            canvas.drawPath(
              Path()
                ..moveTo(0, -5)
                ..quadraticBezierTo(4, 0, 0, 5)
                ..quadraticBezierTo(-4, 0, 0, -5),
              leaf,
            );
            canvas.restore();
          }
        default: // snow
          final flake = Paint()..color = (sp.dark ? Colors.white.withValues(alpha: .5) : sp.season[3]);
          for (var i = 0; i < ((x1 - x0) / 14).floor(); i++) {
            canvas.drawCircle(
              Offset(x0 + rnd.nextDouble() * (x1 - x0), 40 + rnd.nextDouble() * (h * .55)),
              1 + rnd.nextDouble() * 1.4,
              flake,
            );
          }
      }
    }
  }

  void _gate(Canvas canvas, Offset b) {
    // a paifang: two posts, two beams with roofs; the seal and label stand on it as widgets
    final red = Paint()..color = sp.seal.withValues(alpha: .9);
    final dark = Paint()..color = sp.ink.withValues(alpha: .75);
    canvas.drawRect(Rect.fromLTWH(b.dx - 40, b.dy - 70, 7, 70), red);
    canvas.drawRect(Rect.fromLTWH(b.dx + 33, b.dy - 70, 7, 70), red);
    canvas.drawRect(Rect.fromLTWH(b.dx - 46, b.dy - 54, 92, 6), red);
    canvas.drawRect(Rect.fromLTWH(b.dx - 50, b.dy - 80, 100, 9), red);
    canvas.drawPath(
      Path()
        ..moveTo(b.dx - 60, b.dy - 80)
        ..quadraticBezierTo(b.dx - 40, b.dy - 88, b.dx - 30, b.dy - 92)
        ..lineTo(b.dx + 30, b.dy - 92)
        ..quadraticBezierTo(b.dx + 40, b.dy - 88, b.dx + 60, b.dy - 80)
        ..close(),
      dark,
    );
    canvas.drawRect(Rect.fromLTWH(b.dx - 50, b.dy - 2, 26, 4), dark);
    canvas.drawRect(Rect.fromLTWH(b.dx + 24, b.dy - 2, 26, 4), dark);
  }

  @override
  bool shouldRepaint(_Painting o) =>
      o.sp.silk != sp.silk || o.sp.ink != sp.ink || o.l.width != l.width || o.seed != seed || !_same(o.s, s);

  bool _same(List<ScrollStation> a, List<ScrollStation> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].state != b[i].state || a[i].scene != b[i].scene) return false;
    }
    return true;
  }
}

/// a place in ink, standing on [b] (bottom centre), about 60 × 48
void drawScene(Canvas canvas, Scene s, Offset b, ScrollPal sp, {bool faint = false}) {
  final a = faint ? .45 : 1.0;
  final ink = Paint()
    ..color = sp.ink.withValues(alpha: .78 * a)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final fill = Paint()..color = sp.ink.withValues(alpha: .62 * a);
  final wash = Paint()..color = sp.silk;
  final red = Paint()..color = sp.seal.withValues(alpha: .85 * a);
  canvas.save();
  canvas.translate(b.dx, b.dy);

  // an upturned roof from x0 to x1 at height y, t thick
  void roof(double x0, double x1, double y, double t) {
    final p = Path()
      ..moveTo(x0 - 5, y + 1)
      ..quadraticBezierTo(x0 + 2, y - 1, x0 + 6, y - t)
      ..lineTo(x1 - 6, y - t)
      ..quadraticBezierTo(x1 - 2, y - 1, x1 + 5, y + 1)
      ..close();
    canvas.drawPath(p, fill);
  }

  void box(Rect r) {
    canvas.drawRect(r, wash);
    canvas.drawRect(r, ink);
  }

  switch (s) {
    case Scene.teahouse:
      box(const Rect.fromLTWH(-20, -22, 40, 20));
      canvas.drawLine(const Offset(-6, -2), const Offset(-6, -14), ink);
      canvas.drawLine(const Offset(6, -2), const Offset(6, -14), ink);
      roof(-24, 24, -22, 8);
      roof(-12, 12, -32, 6);
      canvas.drawLine(const Offset(28, 0), const Offset(28, -40), ink);
      canvas.drawRect(const Rect.fromLTWH(28, -40, 11, 15), red);
    case Scene.market:
      box(const Rect.fromLTWH(-22, -14, 44, 12));
      canvas.drawLine(const Offset(-24, 0), const Offset(-24, -34), ink);
      canvas.drawLine(const Offset(24, 0), const Offset(24, -34), ink);
      final awn = Path()
        ..moveTo(-30, -26)
        ..lineTo(-20, -38)
        ..lineTo(20, -38)
        ..lineTo(30, -26)
        ..close();
      canvas.drawPath(awn, wash);
      for (var i = 0; i < 5; i++) {
        final x = -30.0 + i * 12;
        canvas.drawPath(
          Path()
            ..moveTo(x, -26)
            ..lineTo(x + 6, -26)
            ..lineTo(x + 8, -38)
            ..lineTo(x + 3, -38)
            ..close(),
          i.isEven ? red : fill,
        );
      }
      for (final o in const [Offset(-12, -18), Offset(-3, -18), Offset(7, -18), Offset(15, -18)]) {
        canvas.drawCircle(o, 3, fill);
      }
    case Scene.bridge:
      final arch = Path()
        ..moveTo(-32, 0)
        ..quadraticBezierTo(0, -40, 32, 0);
      canvas.drawPath(arch, ink..strokeWidth = 3);
      ink.strokeWidth = 1.5;
      canvas.drawPath(
        Path()
          ..moveTo(-16, 0)
          ..quadraticBezierTo(0, -20, 16, 0),
        ink,
      );
      canvas.drawPath(
        Path()
          ..moveTo(-28, -10)
          ..quadraticBezierTo(0, -46, 28, -10),
        ink,
      );
      for (final x in const [-18.0, -8.0, 2.0, 12.0]) {
        final y = -18 - (16 - (x + 3).abs() * .7);
        canvas.drawLine(Offset(x, y + 1), Offset(x, y + 8), ink);
      }
      canvas.drawLine(const Offset(-10, 4), const Offset(10, 4), ink);
    case Scene.boat:
      // a covered ferry: a full hull, a woven hood, the ferryman's pole, a lantern, ripples
      final hull = Path()
        ..moveTo(-32, -16)
        ..quadraticBezierTo(-22, -2, 0, -1)
        ..quadraticBezierTo(22, -2, 32, -18)
        ..lineTo(26, -14)
        ..quadraticBezierTo(0, -8, -26, -13)
        ..close();
      canvas.drawPath(hull, fill);
      final hood = Path()
        ..moveTo(-14, -12)
        ..quadraticBezierTo(-12, -32, 2, -33)
        ..quadraticBezierTo(16, -32, 16, -11)
        ..close();
      canvas.drawPath(hood, wash);
      canvas.drawPath(hood, ink);
      for (final x in const [-8.0, -2.0, 4.0, 10.0]) {
        canvas.drawLine(Offset(x, -12), Offset(x * .9 + .5, -30), ink..strokeWidth = .9);
      }
      ink.strokeWidth = 1.5;
      canvas.drawLine(const Offset(22, -14), const Offset(36, -46), ink..strokeWidth = 2);
      ink.strokeWidth = 1.5;
      canvas.drawLine(const Offset(-24, -14), const Offset(-24, -24), ink);
      canvas.drawOval(const Rect.fromLTWH(-28, -31, 8, 8), red);
      for (final (x0, y) in const [(-34.0, 4.0), (-6.0, 6.0), (18.0, 4.0)]) {
        canvas.drawLine(Offset(x0, y), Offset(x0 + 16, y), ink);
      }
    case Scene.house:
      canvas.drawLine(const Offset(-34, 0), const Offset(34, 0), ink);
      box(const Rect.fromLTWH(-18, -22, 36, 22));
      canvas.drawRect(const Rect.fromLTWH(-4, -12, 8, 12), fill);
      roof(-22, 22, -22, 9);
      box(const Rect.fromLTWH(20, -10, 14, 10));
      canvas.drawCircle(const Offset(-28, -20), 8, fill);
      canvas.drawLine(const Offset(-28, -12), const Offset(-28, 0), ink);
      canvas.drawCircle(const Offset(0, -28), 2.5, red);
    case Scene.academy:
      box(const Rect.fromLTWH(-22, -18, 44, 18));
      roof(-26, 26, -18, 7);
      box(const Rect.fromLTWH(-13, -34, 26, 10));
      roof(-16, 16, -34, 6);
      canvas.drawRect(const Rect.fromLTWH(-7, -14, 14, 5), red);
      canvas.drawLine(const Offset(-14, -9), const Offset(-14, 0), ink);
      canvas.drawLine(const Offset(14, -9), const Offset(14, 0), ink);
    case Scene.pine:
      final rock = Path()
        ..moveTo(-32, 0)
        ..lineTo(-24, -14)
        ..lineTo(-10, -18)
        ..lineTo(4, -8)
        ..lineTo(12, 0)
        ..close();
      canvas.drawPath(rock, wash);
      canvas.drawPath(rock, ink);
      final trunk = Path()
        ..moveTo(-12, -16)
        ..quadraticBezierTo(-2, -26, 6, -30)
        ..quadraticBezierTo(14, -34, 20, -42);
      canvas.drawPath(trunk, ink..strokeWidth = 2.6);
      ink.strokeWidth = 1.5;
      for (final r in const [
        Rect.fromLTWH(-4, -38, 26, 7),
        Rect.fromLTWH(10, -48, 24, 7),
        Rect.fromLTWH(-16, -30, 20, 6),
      ]) {
        canvas.drawOval(r, fill);
      }
      canvas.drawCircle(const Offset(24, -10), 3, red);
    case Scene.bank:
      box(const Rect.fromLTWH(-22, -24, 44, 24));
      roof(-26, 26, -24, 8);
      canvas.drawRect(const Rect.fromLTWH(-6, -14, 12, 14), fill);
      canvas.drawLine(const Offset(22, -20), const Offset(32, -20), ink);
      canvas.drawCircle(const Offset(32, -12), 6, red);
      canvas.drawRect(const Rect.fromLTWH(30, -14, 4, 4), wash);
      canvas.drawRect(const Rect.fromLTWH(-18, -18, 8, 5), wash);
      canvas.drawRect(const Rect.fromLTWH(-18, -18, 8, 5), ink);
    case Scene.moon:
      final wall = Rect.fromLTWH(-30, -34, 60, 34);
      canvas.drawRect(wall, wash);
      canvas.drawRect(wall, ink);
      canvas.drawCircle(const Offset(0, -15), 13, Paint()..color = sp.silkLo);
      canvas.drawCircle(const Offset(0, -15), 13, ink);
      roof(-32, 32, -34, 5);
      final leaf = Paint()..color = sp.season[1].withValues(alpha: .8 * a);
      canvas.drawOval(const Rect.fromLTWH(-6, -22, 10, 4), leaf);
      canvas.drawOval(const Rect.fromLTWH(-2, -16, 9, 3.5), leaf);
      canvas.drawCircle(const Offset(22, -26), 2.5, red);
    case Scene.mill:
      box(const Rect.fromLTWH(4, -26, 28, 26));
      roof(2, 34, -26, 7);
      canvas.drawCircle(const Offset(-14, -16), 15, wash);
      canvas.drawCircle(const Offset(-14, -16), 15, ink);
      canvas.drawCircle(const Offset(-14, -16), 4, fill);
      for (var i = 0; i < 8; i++) {
        final t = i * math.pi / 4;
        canvas.drawLine(
          Offset(-14 + 4 * math.cos(t), -16 + 4 * math.sin(t)),
          Offset(-14 + 15 * math.cos(t), -16 + 15 * math.sin(t)),
          ink,
        );
      }
      canvas.drawLine(const Offset(-34, 4), const Offset(-2, 4), ink);
      canvas.drawRect(const Rect.fromLTWH(14, -16, 8, 6), red);
    case Scene.stage:
      box(const Rect.fromLTWH(-28, -8, 56, 8));
      canvas.drawLine(const Offset(-22, -8), const Offset(-22, -32), ink);
      canvas.drawLine(const Offset(22, -8), const Offset(22, -32), ink);
      canvas.drawRect(const Rect.fromLTWH(-20, -30, 40, 7), red);
      roof(-30, 30, -32, 8);
      canvas.drawCircle(const Offset(0, -16), 4, fill);
      canvas.drawLine(const Offset(0, -12), const Offset(0, -8), ink);
    case Scene.bamboo:
      for (final x in const [-20.0, -8.0, 4.0, 16.0]) {
        final top = -44.0 + (x.abs() % 9);
        canvas.drawLine(Offset(x, 0), Offset(x + 2, top), ink..strokeWidth = 2.2);
        ink.strokeWidth = 1.5;
        for (var y = -10.0; y > top; y -= 11) {
          canvas.drawLine(Offset(x - 2, y), Offset(x + 4, y), ink);
        }
      }
      final leaf = Paint()..color = sp.season[1].withValues(alpha: .85 * a);
      for (final r in const [
        Rect.fromLTWH(-30, -40, 12, 4),
        Rect.fromLTWH(-6, -46, 12, 4),
        Rect.fromLTWH(18, -38, 13, 4),
        Rect.fromLTWH(6, -28, 12, 4),
      ]) {
        canvas.drawOval(r, leaf);
      }
    case Scene.hall:
      for (var i = 0; i < 3; i++) {
        canvas.drawLine(Offset(-30 + i * 4.0, -i * 3.0), Offset(30 - i * 4.0, -i * 3.0), ink);
      }
      box(const Rect.fromLTWH(-22, -26, 44, 18));
      for (final x in const [-14.0, -5.0, 5.0, 14.0]) {
        canvas.drawLine(Offset(x, -26), Offset(x, -8), ink);
      }
      roof(-28, 28, -26, 9);
      canvas.drawRect(const Rect.fromLTWH(-6, -34, 12, 5), red);
  }
  canvas.restore();
}
