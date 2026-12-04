/// v14 商海: the BCT world looks outward, at the city you build by the sea of trade. Each topic of the book is one
/// building and each word one window, always the same window: dark = not met yet, blue = met, orange = growing, gold
/// = solid, a gold lamp that breathes = solid but due again ("the lamp you owe"). The city lights up from left to
/// right when it opens, its lamps shine in the water, a trading junk with a lantern drifts past.
///
/// Touch: slide the city (it glides and stops at a building, the far shore moves at .4× of it); tap a window for its
/// word (the nearest one within 20 dp); hold 300 ms and slide to walk from window to window with a light tick; tap a
/// building to glide to it. The panel under the city tells the building's words, what is missing for 60 % of its
/// lamps, and starts practice on it; its row of word buttons lights a window and reads well with a screen reader.
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app/app.dart';
import '../app/bct_engine.dart' show BctEngine;
import '../data/bct.dart';
import '../data/bct_topics.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'motion.dart';
import 'stage.dart';
import 'theme.dart';
import 'widgets.dart';

// ---------------------------------------------------------------- layout (city space: x along the shore, y down)
class CityB {
  final String topic;
  final List<BctW> words;
  final List<int> st; // per word: 0 new, 1 met, 2 growing, 3 solid
  final List<bool> due;
  final Rect r;
  final int cols, rows;
  CityB(this.topic, this.words, this.st, this.due, this.r, this.cols, this.rows);
  int get solid => st.where((s) => s == 3).length;
  int count(int s) => st.where((x) => x == s).length;
  int get dueN => due.where((d) => d).length;
}

class CityLayout {
  static const px = 8.0, py = 10.0, ww = 5.4, wh = 6.4, gap = 12.0, ground = 200.0, height = 276.0, roof = 40.0;
  final List<CityB> b;
  final double width;
  CityLayout(this.b, this.width);

  /// the window of word [i] in building [k]: filled from the bottom row up, left to right
  Rect win(CityB k, int i) {
    final row = i ~/ k.cols, col = i % k.cols;
    return Rect.fromLTWH(k.r.left + 5 + col * px, ground - 7 - (row + 1) * py + (py - wh), ww, wh);
  }

  static int stateOf(String h) {
    final bp = app.bprog;
    if (bp.held(h)) return 3;
    if (!bp.seen(h)) return 0;
    return bp.n(h) >= 2 || bp.stab(h) >= 3 ? 2 : 1;
  }

  /// one building per topic, in the book's order of topics; cached until progress changes
  static CityLayout of(String book) => app.memo('city:$book', () {
    final words = app.lm.bct?.wordsOf(book) ?? const <BctW>[];
    final by = <String, List<BctW>>{};
    for (final w in words) {
      (by[w.s.isEmpty ? '—' : w.s] ??= []).add(w);
    }
    final out = <CityB>[];
    var x = 0.0;
    final maxRows = ((ground - roof - 10) / py).floor();
    for (final e in by.entries) {
      final n = e.value.length;
      final cols = math.max(3, math.max((n / maxRows).ceil(), math.sqrt(n / 2.2).ceil()));
      final rows = (n / cols).ceil();
      final w = cols * px + 10 - (px - ww);
      final h = rows * py + 16;
      out.add(
        CityB(
          e.key,
          e.value,
          [for (final w in e.value) stateOf(w.h)],
          [for (final w in e.value) app.bprog.held(w.h) && app.bprog.due(w.h)],
          Rect.fromLTWH(x, ground - h, w, h),
          cols,
          rows,
        ),
      );
      x += w + gap;
    }
    return CityLayout(out, math.max(0, x - gap));
  });

  int nearestBuilding(double x) {
    var best = 0;
    var bd = double.infinity;
    for (var k = 0; k < b.length; k++) {
      final d = (b[k].r.center.dx - x).abs();
      if (d < bd) {
        bd = d;
        best = k;
      }
    }
    return best;
  }

  /// the window nearest [p] within [reach] dp, as (building, word)
  (int, int)? hitWindow(Offset p, {double reach = 20}) {
    (int, int)? best;
    var bd = reach * reach;
    for (var k = 0; k < b.length; k++) {
      final r = b[k].r;
      if (p.dx < r.left - reach || p.dx > r.right + reach) continue;
      for (var i = 0; i < b[k].words.length; i++) {
        final d = (win(b[k], i).center - p).distanceSquared;
        if (d < bd) {
          bd = d;
          best = (k, i);
        }
      }
    }
    return best;
  }
}

/// what a building still needs for 60 % of its lamps
int needFor60(CityB k) => math.max(0, (k.words.length * .6).ceil() - k.solid);

/// what the BCT home's tower needs to turn into this city: where the card is and the buildings around the chosen one
/// (global rects), and the morph's progress (null: none) so the city stays dark until the tower has landed
class CityHooks {
  static final morph = ValueNotifier<double?>(null);
  static Rect? Function()? card;
  static List<Rect> Function()? near;
}

// ---------------------------------------------------------------- the city card
class WordCity extends StatefulWidget {
  const WordCity({super.key});
  @override
  State<WordCity> createState() => _WordCityState();
}

class _WordCityState extends State<WordCity> with TickerProviderStateMixin {
  String _book = app.bctBook == 'b' ? 'b' : 'a';
  late final AnimationController _off = AnimationController.unbounded(vsync: this);
  int _bi = 0; // the building in the middle
  (int, int)? _sel; // the window shown
  bool _holding = false;
  double _vw = 0;

  // the city's own clock: ripples, the junk, the light-up; asleep 12 s after the last touch
  late final Ticker _ticker = createTicker(_tick);
  final _clock = ValueNotifier<double>(0);
  Duration _last = Duration.zero;
  int _lastTouch = 0;
  double _t0 = 0;

  final _paintKey = GlobalKey();
  bool _wasMorph = false;

  @override
  void initState() {
    super.initState();
    CityHooks.card = _cardRect;
    CityHooks.near = _nearRects;
    _wasMorph = CityHooks.morph.value != null;
    CityHooks.morph.addListener(_morphed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _wake());
  }

  Rect? _cardRect() {
    final b = _paintKey.currentContext?.findRenderObject() as RenderBox?;
    if (b == null || !b.attached || !b.hasSize) return null;
    return b.localToGlobal(Offset.zero) & b.size;
  }

  /// up to five buildings around the one in the middle, in global coordinates
  List<Rect> _nearRects() {
    final card = _cardRect();
    final l = _lay;
    if (card == null || l.b.isEmpty) return const [];
    final int from = (_bi - 2).clamp(0, math.max(0, l.b.length - 5)).toInt();
    return [
      for (var k = from; k < math.min(l.b.length, from + 5); k++) l.b[k].r.shift(card.topLeft - Offset(_off.value, 0)),
    ];
  }

  // the tower has landed: now the city lights up from the left
  void _morphed() {
    final m = CityHooks.morph.value != null;
    if (_wasMorph && !m && mounted) {
      _ticker.stop();
      _clock.value = 0;
      _t0 = 0;
      _wake();
    }
    _wasMorph = m;
  }

  @override
  void dispose() {
    CityHooks.morph.removeListener(_morphed);
    if (CityHooks.card == _cardRect) CityHooks.card = null;
    if (CityHooks.near == _nearRects) CityHooks.near = null;
    _ticker.dispose();
    _off.dispose();
    _clock.dispose();
    super.dispose();
  }

  bool get _calm => calmOf(context);

  void _wake() {
    if (!mounted) return;
    _lastTouch = DateTime.now().millisecondsSinceEpoch;
    if (_calm) {
      _clock.value = 99;
      return;
    }
    if (!_ticker.isActive) {
      _t0 = _clock.value;
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration el) {
    // ≤30 frames a second is plenty for water and a boat
    if (el - _last < const Duration(milliseconds: 33)) return;
    _last = el;
    if (CityHooks.morph.value != null) {
      _clock.value = 0;
      return;
    }
    _clock.value = _t0 + el.inMicroseconds / 1e6;
    if (DateTime.now().millisecondsSinceEpoch - _lastTouch > 12000 && _clock.value > 2) _ticker.stop();
  }

  CityLayout get _lay => CityLayout.of(_book);

  double _offFor(int k) {
    final l = _lay;
    if (l.b.isEmpty) return 0;
    return l.b[k.clamp(0, l.b.length - 1)].r.center.dx - _vw / 2;
  }

  double get _min => _offFor(0);
  double get _max => _offFor(_lay.b.length - 1);

  void _glideTo(int k, {double v = 0}) {
    final l = _lay;
    if (l.b.isEmpty) return;
    k = k.clamp(0, l.b.length - 1);
    if (k != _bi) {
      HapticFeedback.selectionClick();
      setState(() {
        _bi = k;
        if (_sel != null && _sel!.$1 != k) _sel = null;
      });
    }
    springTo(_off, _offFor(k), Spr.glide, v: v, calm: _calm);
    _wake();
  }

  void _setBook(String b) {
    if (b == _book) return;
    setState(() {
      _book = b;
      _sel = null;
      _bi = 0;
    });
    _off.value = _offFor(0);
    _ticker.stop();
    _clock.value = 0;
    _t0 = 0;
    _wake();
  }

  Offset _city(Offset local) => Offset(local.dx + _off.value, local.dy);

  void _pickAt(Offset local, {bool tick = true}) {
    final hit = _lay.hitWindow(_city(local));
    if (hit == null) return;
    if (hit != _sel) {
      if (tick) HapticFeedback.selectionClick();
      setState(() => _sel = hit);
    }
  }

  void _tap(Offset local) {
    _wake();
    final c = _city(local);
    final hit = _lay.hitWindow(c);
    if (hit != null) {
      HapticFeedback.selectionClick();
      setState(() => _sel = hit);
      if (hit.$1 != _bi) _glideTo(hit.$1);
      return;
    }
    // a building, not a window: glide to it
    final l = _lay;
    for (var k = 0; k < l.b.length; k++) {
      if (l.b[k].r.inflate(6).contains(c)) {
        setState(() => _sel = null);
        _glideTo(k);
        return;
      }
    }
    setState(() => _sel = null);
  }

  // slide: the finger moves the city, past the ends on a rubber band; letting go glides to the building it heads for
  void _dragStart(DragStartDetails d) {
    _off.stop();
    _wake();
  }

  void _dragUpdate(DragUpdateDetails d) {
    if (_holding) return;
    // the raw position follows the finger; past an end it only gives a little
    _raw = (_raw ?? _off.value) - d.delta.dx;
    final r = _raw!;
    final over = r < _min ? r - _min : (r > _max ? r - _max : 0.0);
    _off.value = over == 0 ? r : (over < 0 ? _min : _max) + rubber(over, _vw * .5);
    _lastTouch = DateTime.now().millisecondsSinceEpoch;
  }

  double? _raw;

  void _dragEnd(DragEndDetails d) {
    _raw = null;
    if (_holding) return;
    final v = -(d.primaryVelocity ?? 0);
    final aim = _off.value + v * .22 + _vw / 2;
    _glideTo(_lay.nearestBuilding(aim), v: v);
  }

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final cp = p.sky.city;
    final t = app.t;
    final l = _lay;
    if (_bi >= l.b.length) _bi = 0;
    if (_sel != null && (_sel!.$1 >= l.b.length || _sel!.$2 >= l.b[_sel!.$1].words.length)) _sel = null;
    final cur = l.b.isEmpty ? null : l.b[_bi];
    final solid = l.b.fold(0, (a, k) => a + k.solid), all = l.b.fold(0, (a, k) => a + k.words.length);
    return LayoutBuilder(
      builder: (c, bc) {
        final vw = bc.maxWidth;
        if (vw != _vw) {
          _vw = vw;
          if (!_off.isAnimating) _off.value = _offFor(_bi);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: SegPill(
                items: [t.bsBook('A'), t.bsBook('B')],
                selected: _book == 'b' ? 1 : 0,
                height: 34,
                onSky: true,
                label: t.bwBookL,
                onSelect: (i) => _setBook(i == 1 ? 'b' : 'a'),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: p.line),
                boxShadow: sh([
                  BoxShadow(
                    color: cp.sky.last.withValues(alpha: .55),
                    offset: const Offset(0, 22),
                    blurRadius: 40,
                    spreadRadius: -26,
                  ),
                ]),
              ),
              child: NoPager(
                child: RawGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  gestures: {
                    HorizontalDragGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
                          () => HorizontalDragGestureRecognizer(),
                          (r) => r
                            ..onStart = _dragStart
                            ..onUpdate = _dragUpdate
                            ..onEnd = _dragEnd,
                        ),
                    LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                      () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 300)),
                      (r) => r
                        ..onLongPressStart = (d) {
                          _holding = true;
                          _wake();
                          HapticFeedback.lightImpact();
                          _pickAt(d.localPosition, tick: false);
                        }
                        ..onLongPressMoveUpdate = (d) {
                          _lastTouch = DateTime.now().millisecondsSinceEpoch;
                          _pickAt(d.localPosition);
                        }
                        ..onLongPressEnd = ((_) {
                          _holding = false;
                        })
                        ..onLongPressCancel = () {
                          _holding = false;
                        },
                    ),
                    TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                      () => TapGestureRecognizer(),
                      (r) => r..onTapUp = (d) => _tap(d.localPosition),
                    ),
                  },
                  child: SizedBox(
                    height: CityLayout.height,
                    width: vw,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: Semantics(
                            label:
                                '${t.cityT}, ${t.bsBook(_book.toUpperCase())}: ${t.bstSolid(app.fmt(solid), app.fmt(all))}',
                            // the real city shows as the tower's floors land on it (TowerMorph)
                            child: ValueListenableBuilder<double?>(
                              key: _paintKey,
                              valueListenable: CityHooks.morph,
                              builder: (c, m, child) => Opacity(opacity: m == null ? 1 : ss(.84, .98, m), child: child),
                              child: AnimatedSwitcher(
                                duration: motion(context, 900),
                                child: RepaintBoundary(
                                  key: ValueKey(p.key),
                                  child: CustomPaint(
                                    key: const ValueKey('city-paint'),
                                    size: Size.infinite,
                                    painter: _MarketP(l, _off, _clock, _sel, cp, still: _calm),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // the chosen building's name, pinned over its roof
                        if (cur != null && _sel == null)
                          AnimatedBuilder(
                            animation: _off,
                            builder: (c, child) {
                              final r = cur.r.shift(Offset(-_off.value, 0));
                              return Positioned(
                                left: (r.center.dx - 110).clamp(6.0, math.max(6.0, vw - 226)).toDouble(),
                                width: 220,
                                top: math.max(10, r.top - 66),
                                child: child!,
                              );
                            },
                            child: IgnorePointer(
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(11, 5, 11, 5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xC40E1428),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: const Color(0x59F6D68C)),
                                  ),
                                  child: Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(
                                          text: '${bctTopicSeal(cur.topic)}  ',
                                          style: F.s(
                                            12.5,
                                            family: F.hz,
                                            w: FontWeight.w700,
                                            c: const Color(0xFFFFD98A),
                                          ),
                                        ),
                                        TextSpan(text: bctTopicName(cur.topic, app.lang)),
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: F.s(12.5, w: FontWeight.w600, c: const Color(0xFFF6E7C4)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (_sel != null) _tip(l, vw, p),
                        Positioned(
                          left: 10,
                          bottom: 12,
                          child: _Arrow(back: true, label: t.cityPrev, onTap: _bi > 0 ? () => _glideTo(_bi - 1) : null),
                        ),
                        Positioned(
                          right: 10,
                          bottom: 12,
                          child: _Arrow(
                            back: false,
                            label: t.cityNext,
                            onTap: _bi < l.b.length - 1 ? () => _glideTo(_bi + 1) : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                t.cityHint2,
                textAlign: TextAlign.center,
                style: F.s(12, c: p.mute),
              ),
            ),
            if (cur != null) ...[const SizedBox(height: 10), _panel(l, cur, p, cp)],
          ],
        );
      },
    );
  }

  String _stateName(int s, bool due) {
    final t = app.t;
    if (due) return t.cityDue;
    return [t.cityNew, t.cityMet, t.cityGrow, t.citySolid][s];
  }

  /// the word of the chosen window, above it (or under it when there is no room), following the city as it moves
  Widget _tip(CityLayout l, double vw, Pal p) {
    final (k, i) = _sel!;
    final b = l.b[k];
    final w = b.words[i];
    return AnimatedBuilder(
      animation: _off,
      builder: (c, child) {
        final r = l.win(b, i).shift(Offset(-_off.value, 0));
        const tw = 184.0, th = 70.0;
        final above = r.top - th - 10 > 4;
        final left = (r.center.dx - tw / 2).clamp(8.0, math.max(8.0, vw - tw - 8)).toDouble();
        return Positioned(left: left, top: above ? r.top - th - 10 : r.bottom + 10, width: tw, child: child!);
      },
      child: IgnorePointer(
        child: AnimatedSwitcher(
          duration: motion(context, 150),
          reverseDuration: Duration.zero,
          child: Container(
            key: ValueKey(w.h),
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
            decoration: BoxDecoration(
              color: p.cardC.withValues(alpha: .97),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.line),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 12, offset: const Offset(0, 4)),
              ],
            ),
            child: Row(
              children: [
                Text(
                  w.h,
                  locale: const Locale('zh', 'CN'),
                  style: F.s(22, family: F.hz, w: FontWeight.w800, c: p.fg),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        w.p,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: F.s(12, c: p.soft),
                      ),
                      Text(
                        BctEngine.meaningOf(w, app.lang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: F.s(13, w: FontWeight.w700, c: p.fg),
                      ),
                      Text(_stateName(b.st[i], b.due[i]), maxLines: 1, style: F.s(11.5, c: p.soft)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(CityLayout l, CityB b, Pal p, CityPal cp) {
    final t = app.t;
    final n = b.words.length;
    final need = needFor60(b);
    final dim = Color.lerp(cp.winSolid, cp.bodyA, .5)!;
    final parts = [(b.solid - b.dueN, cp.winSolid), (b.dueN, dim), (b.count(2), cp.winGrow), (b.count(1), cp.winKnown)];
    final seal = bctTopicSeal(b.topic);
    return Paper(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // the building's seal: its two characters in the trade world's blue
              Transform.rotate(
                angle: -.07,
                child: Container(
                  width: 46,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: bctSeal,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white.withValues(alpha: .22), width: 2),
                    boxShadow: sh([
                      const BoxShadow(
                        color: Color(0x88163A5E),
                        offset: Offset(0, 12),
                        blurRadius: 22,
                        spreadRadius: -12,
                      ),
                    ]),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final ch in seal.characters)
                        Text(
                          ch,
                          locale: const Locale('zh', 'CN'),
                          textScaler: TextScaler.noScaling,
                          style: F.s(20, family: F.brush, c: bctSealInk, h: 1.02),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bctTopicName(b.topic, app.lang),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: F.s(16, w: FontWeight.w600, c: p.fg, h: 1.2),
                    ),
                    Text(
                      t.cityBldN(_bi + 1, l.b.length, n),
                      style: F.s(12.5, c: p.soft, feat: F.tab),
                    ),
                  ],
                ),
              ),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: app.fmt(b.solid),
                      style: F.s(32, w: FontWeight.w300, c: p.fg, ls: -1),
                    ),
                    TextSpan(
                      text: '/${app.fmt(n)}',
                      style: F.s(12, c: p.soft),
                    ),
                  ],
                ),
                style: F.s(12, feat: F.tab),
              ),
            ],
          ),
          const SizedBox(height: 10),
          StackBar(
            [for (final (c, col) in parts) (n == 0 ? 0.0 : c / n, col)],
            height: 8,
            track: cp.winNew.withValues(alpha: .5),
          ),
          const SizedBox(height: 8),
          // what the bar's colours are, with their counts
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final (c, col, name) in [
                (b.solid - b.dueN, cp.winSolid, t.citySolid),
                (b.dueN, dim, t.cityDue),
                (b.count(2), cp.winGrow, t.cityGrow),
                (b.count(1), cp.winKnown, t.cityMet),
                (b.count(0), cp.winNew, t.cityNew),
              ])
                if (c > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: col,
                          borderRadius: BorderRadius.circular(2),
                          border: Border.all(color: p.line),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${name.toLowerCase()} ${app.fmt(c)}',
                        style: F.s(12, c: p.soft, feat: F.tab),
                      ),
                    ],
                  ),
            ],
          ),
          const SizedBox(height: 10),
          Text(need > 0 ? t.cityNeed(need) : t.cityLit, style: F.s(13.5, c: p.fg, h: 1.4)),
          const SizedBox(height: 10),
          // the building's words: one button each (44 dp), the window lights when chosen
          SizedBox(
            height: 48,
            child: NoPager(
              child: ListView.separated(
                key: PageStorageKey('city-words-$_book-$_bi'),
                scrollDirection: Axis.horizontal,
                itemCount: n,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (c, i) {
                  final on = _sel == (_bi, i);
                  final col = b.due[i] ? dim : cp.win[b.st[i]];
                  final w = b.words[i];
                  return Semantics(
                    button: true,
                    selected: on,
                    label: '${w.h}, ${w.p}, ${BctEngine.meaningOf(w, app.lang)}, ${_stateName(b.st[i], b.due[i])}',
                    child: ExcludeSemantics(
                      child: Press(
                        onTap: () {
                          setState(() => _sel = (_bi, i));
                          _wake();
                        },
                        scale: .94,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 48, minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: on ? p.sky.pc : p.sunk.withValues(alpha: .55),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: on ? p.sky.primary.withValues(alpha: .6) : p.line,
                              width: on ? 1.4 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: col,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: p.line),
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                w.h,
                                locale: const Locale('zh', 'CN'),
                                style: F.s(16, family: F.hz, w: FontWeight.w600, c: on ? p.sky.onPc : p.fg),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          GoBtn(
            label: t.cityPractice2(seal, bctTopicName(b.topic, app.lang)),
            wide: true,
            icon: I.chevRight,
            onTap: () {
              app.bctBook = _book;
              app.bctPendingTopic = b.topic;
              app.go('home');
            },
          ),
        ],
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  final bool back;
  final String label;
  final VoidCallback? onTap;
  const _Arrow({required this.back, required this.label, this.onTap});
  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    return AnimatedOpacity(
      opacity: off ? 0 : 1,
      duration: motion(context, 200),
      child: IgnorePointer(
        ignoring: off,
        child: Press(
          onTap: onTap ?? () {},
          label: label,
          ripple: 22,
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x8C1A2238),
              border: Border.all(color: Colors.white.withValues(alpha: .28)),
            ),
            child: Icon2(back ? I.back : I.chevRight, size: 18, color: Colors.white, width: 2.4),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- painting
class _MarketP extends CustomPainter {
  final CityLayout l;
  final AnimationController off;
  final ValueNotifier<double> clock;
  final (int, int)? sel;
  final CityPal cp;
  final bool still;
  _MarketP(this.l, this.off, this.clock, this.sel, this.cp, {required this.still})
    : super(repaint: Listenable.merge([off, clock]));

  static final _farCache = <int, List<Rect>>{};

  @override
  void paint(Canvas c, Size s) {
    final t = clock.value, o = off.value;
    const g = CityLayout.ground;
    final sky = Rect.fromLTWH(0, 0, s.width, g);
    c.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: cp.sky,
        ).createShader(sky),
    );
    // stars (none by day)
    if (cp.stars > 0) {
      final sp = Paint()..color = Colors.white.withValues(alpha: cp.stars);
      var seed = 7;
      double rnd() => (seed = (seed * 16807) % 2147483647) / 2147483647;
      for (var i = 0; i < 30; i++) {
        c.drawCircle(Offset(rnd() * s.width, rnd() * g * .5), .6 + rnd() * .5, sp);
      }
    }
    // the sun or the moon stays where it is while the city slides
    final sun = Offset(s.width * cp.sunX, g * cp.sunY);
    c.drawCircle(sun, cp.sunR * 2.2, Paint()..color = cp.sunGlow);
    c.drawCircle(sun, cp.sunR, Paint()..color = cp.sunDisc);
    // the far shore: blocks that move at .4× of the city
    final far = _farCache.putIfAbsent(l.width.round(), () {
      var seed = 19;
      double rnd() => (seed = (seed * 16807) % 2147483647) / 2147483647;
      final out = <Rect>[];
      var x = -40.0;
      while (x < l.width * .4 + 1200) {
        final w = 10 + rnd() * 22, h = 18 + rnd() * 46;
        out.add(Rect.fromLTWH(x, g - h, w, h));
        x += w + rnd() * 6;
      }
      return out;
    });
    final fp = Paint()..color = cp.far;
    final fd = Paint()..color = Colors.white.withValues(alpha: cp.farDot);
    final fo = o * .4;
    for (final r in far) {
      final rr = r.shift(Offset(-fo, 0));
      if (rr.right < 0 || rr.left > s.width) continue;
      c.drawRect(rr, fp);
      if (cp.farDot > 0) {
        for (var y = rr.top + 5; y < g - 4; y += 9) {
          c.drawRect(Rect.fromLTWH(rr.left + rr.width * .35, y, 1.6, 1.6), fd);
        }
      }
    }
    // the buildings in view, their windows lighting up from the left, floor by floor, when the card opens
    final light = still ? 1.0 : ss(.15, 1.45, t);
    final fa = Paint()..color = cp.bodyA, fb = Paint()..color = cp.bodyB;
    final ep = Paint()
      ..color = cp.edge
      ..strokeWidth = 1;
    final wp = Paint();
    final gp = Paint()..color = cp.winSolidGlow;
    final dim = Color.lerp(cp.winSolid, cp.bodyA, .5)!;
    final breath = still ? 0.0 : .5 + .5 * math.sin(t * 2.2);
    for (var k = 0; k < l.b.length; k++) {
      final b = l.b[k];
      final r = b.r.shift(Offset(-o, 0));
      if (r.right < -4 || r.left > s.width + 4) continue;
      _crown(c, r, k, k.isEven ? fa : fb, ep, t);
      c.drawRect(r, k.isEven ? fa : fb);
      // a soft light down the left face, a shade on the right
      c.drawRect(Rect.fromLTWH(r.left, r.top, 1.4, r.height), Paint()..color = cp.edge.withValues(alpha: .5));
      c.drawRect(
        Rect.fromLTWH(r.right - r.width * .22, r.top, r.width * .22, r.height),
        Paint()..color = Colors.black.withValues(alpha: .10),
      );
      c.drawLine(r.topLeft, r.topRight, ep);
      final vx = (r.left / math.max(1, s.width)).clamp(0.0, 1.0);
      for (var i = 0; i < b.words.length; i++) {
        final wr = l.win(b, i).shift(Offset(-o, 0));
        final floor = (i ~/ b.cols) / math.max(1, b.rows);
        final on = light >= vx * .65 + floor * .3;
        final st = on ? b.st[i] : 0;
        if (on && st == 3 && !b.due[i]) c.drawRect(wr.inflate(1), gp);
        wp.color = !on ? cp.winNew : (b.due[i] ? Color.lerp(dim, cp.blink, breath)! : cp.win[st]);
        c.drawRect(wr, wp);
      }
    }
    // the sea under the ground line
    final sea = Rect.fromLTWH(0, g, s.width, s.height - g);
    c.drawRect(
      sea,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: cp.water,
        ).createShader(sea),
    );
    c.drawLine(Offset(0, g), Offset(s.width, g), Paint()..color = cp.hline);
    // the path of light under the sun or the moon
    final pp = Paint()..color = cp.path;
    for (var y = g + 4.0; y < s.height - 4; y += 5) {
      final k = (y - g) / (s.height - g);
      final w = 8 + 26 * k + 6 * math.sin(t * 1.3 + y * .4);
      final x = sun.dx + 3 * math.sin(t * .9 + y * .25) - w / 2;
      c.drawRect(Rect.fromLTWH(x, y, w, 1.4), pp);
    }
    // reflections: the bodies short and dark, the lit windows as rippling strokes
    final rb = Paint()..color = cp.reflB;
    final ra = Paint()..color = cp.reflWA, rbw = Paint()..color = cp.reflWB;
    for (var k = 0; k < l.b.length; k++) {
      final b = l.b[k];
      final r = b.r.shift(Offset(-o, 0));
      if (r.right < -4 || r.left > s.width + 4) continue;
      c.drawRect(Rect.fromLTWH(r.left, g + 1, r.width, r.height * .42), rb);
      for (var i = 0; i < b.words.length; i++) {
        if (b.st[i] < 2) continue;
        final wr = l.win(b, i).shift(Offset(-o, 0));
        final y = g + (g - wr.center.dy) * .42 + 1;
        if (y > s.height - 2) continue;
        final dx = 1.4 * math.sin(t * 1.6 + y * .35);
        c.drawRect(Rect.fromLTWH(wr.left + dx, y, wr.width, 1.3), b.st[i] == 3 ? ra : rbw);
      }
    }
    // a trading junk with its lantern, crossing slowly
    final bx = ((t * 9) % (s.width + 80)) - 40;
    final by = g + (s.height - g) * .55 + 1.5 * math.sin(t * 1.1);
    final hull = Path()
      ..moveTo(bx - 14, by)
      ..lineTo(bx + 14, by)
      ..lineTo(bx + 10, by + 5)
      ..lineTo(bx - 11, by + 5)
      ..close();
    final sail = Path()
      ..moveTo(bx - 2, by - 1)
      ..lineTo(bx - 2, by - 17)
      ..quadraticBezierTo(bx + 7, by - 11, bx + 8, by - 2)
      ..close();
    final boat = Paint()..color = cp.boat;
    c.drawPath(hull, boat);
    c.drawPath(sail, boat);
    c.drawCircle(Offset(bx + 12, by - 3), 4.5, Paint()..color = cp.winSolidGlow);
    c.drawCircle(Offset(bx + 12, by - 3), 1.8, Paint()..color = cp.winSolid);
    // the chosen window
    final s0 = sel;
    if (s0 != null && s0.$1 < l.b.length && s0.$2 < l.b[s0.$1].words.length) {
      final r = l.win(l.b[s0.$1], s0.$2).shift(Offset(-o, 0));
      c.drawCircle(
        r.center,
        11,
        Paint()
          ..color = cp.glow.withValues(alpha: .5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      c.drawRRect(
        RRect.fromRectAndRadius(r.inflate(4), const Radius.circular(3)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = cp.sel,
      );
    }
  }

  /// the building's roof, drawn above its body
  void _crown(Canvas c, Rect r, int k, Paint body, Paint edge, double t) {
    final kind = (k * 7 + 3) % 5;
    final cx = r.center.dx;
    switch (kind) {
      case 0: // pagoda eaves with upturned corners and a small top
        final w = r.width + 10, h = 9.0;
        final eave = Path()
          ..moveTo(cx - w / 2 - 2, r.top - 1 - 3)
          ..quadraticBezierTo(cx - w / 2 + 6, r.top - 1, cx - w / 2 + 10, r.top - 1)
          ..lineTo(cx + w / 2 - 10, r.top - 1)
          ..quadraticBezierTo(cx + w / 2 - 6, r.top - 1, cx + w / 2 + 2, r.top - 1 - 3)
          ..lineTo(cx + w * .3, r.top - h)
          ..lineTo(cx - w * .3, r.top - h)
          ..close();
        c.drawPath(eave, body);
        c.drawPath(eave, Paint()..color = Colors.black.withValues(alpha: .12));
        c.drawRect(Rect.fromLTWH(cx - w * .18, r.top - h - 6, w * .36, 6), body);
        c.drawLine(Offset(cx - w * .3, r.top - h), Offset(cx + w * .3, r.top - h), edge);
      case 1: // a mast with a red lamp that breathes
        c.drawRect(Rect.fromLTWH(cx - w3(r) / 2, r.top - 6, w3(r), 6), body);
        c.drawRect(Rect.fromLTWH(cx - .7, r.top - 26, 1.4, 20), Paint()..color = cp.edge);
        final a = still ? .9 : .55 + .45 * math.sin(t * 2.4 + k);
        c.drawCircle(Offset(cx, r.top - 27), 4, Paint()..color = const Color(0xFFE0533A).withValues(alpha: .25 * a));
        c.drawCircle(Offset(cx, r.top - 27), 1.8, Paint()..color = const Color(0xFFE0533A).withValues(alpha: a));
      case 2: // a set-back with its own row of lamps
        final sr = Rect.fromLTWH(r.left + r.width * .2, r.top - 12, r.width * .6, 12);
        c.drawRect(sr, body);
        c.drawLine(sr.topLeft, sr.topRight, edge);
        final lp = Paint()..color = cp.winKnown;
        for (var x = sr.left + 4; x < sr.right - 5; x += 7) {
          c.drawRect(Rect.fromLTWH(x, sr.top + 4, 3.6, 4), lp);
        }
      case 3: // a parapet and a round water tank
        c.drawRect(Rect.fromLTWH(r.left - 1, r.top - 3, r.width + 2, 3), body);
        final tx = r.left + r.width * .7;
        c.drawRect(Rect.fromLTWH(tx - 4, r.top - 13, 8, 10), body);
        c.drawRect(Rect.fromLTWH(tx - 5, r.top - 15, 10, 3), Paint()..color = cp.edge);
      default: // a stepped crown with a gold finial
        c.drawRect(Rect.fromLTWH(cx - r.width * .3, r.top - 6, r.width * .6, 6), body);
        c.drawRect(Rect.fromLTWH(cx - r.width * .15, r.top - 11, r.width * .3, 5), body);
        c.drawCircle(Offset(cx, r.top - 13), 1.9, Paint()..color = cp.winSolid);
    }
  }

  static double w3(Rect r) => math.max(8, r.width * .34);

  @override
  bool shouldRepaint(_MarketP o) => o.l != l || o.sel != sel || o.cp != cp || o.still != still;
}
