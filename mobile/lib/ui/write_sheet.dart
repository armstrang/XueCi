/// Interactive Hanzi stroke-order & writing practice sheet (田字格).
/// Opened from Daftar Kata (HSK & BCT) and Card Back (HSK & BCT); never modifies FSRS/quiz state.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app.dart';
import '../data/strokes.dart';
import 'glass.dart';
import 'icons.dart';
import 'sheet.dart';
import 'theme.dart';
import 'word_ui.dart';

final _hanziRe = RegExp(r'[\u3400-\u9FFF\uF900-\uFAFF]');

/// Extracts individual Hanzi characters from a word string in order.
List<String> hanziChars(String text) => [
  for (final m in _hanziRe.allMatches(text)) m.group(0)!,
];

/// Compact round pencil button matching [Spk] and [Mic], with ≥44×44 dp touch target.
class WriteBtn extends StatelessWidget {
  final String hanzi;
  final String? pinyin;
  final String? meaning;
  final double size;
  const WriteBtn(
    this.hanzi, {
    super.key,
    this.pinyin,
    this.meaning,
    this.size = 32,
  });

  @override
  Widget build(BuildContext context) {
    if (hanziChars(hanzi).isEmpty) return const SizedBox.shrink();
    final th = Th.themeOf(context);
    final hitW = math.max(44.0, size);
    final hitH = math.max(36.0, size);
    return Press(
      onTap: () => openWriteSheet(context, hanzi: hanzi, pinyin: pinyin, meaning: meaning),
      scale: .9,
      label: '${app.t.wrBtn}: $hanzi',
      child: SizedBox(
        width: hitW,
        height: hitH,
        child: Center(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: th.acc.withValues(alpha: .13),
            ),
            child: Center(child: Icon2(I.qWrite, size: size * .5, color: th.acc)),
          ),
        ),
      ),
    );
  }
}

/// Opens the interactive 田字格 writing practice sheet for [hanzi].
Future<void> openWriteSheet(
  BuildContext context, {
  required String hanzi,
  String? pinyin,
  String? meaning,
}) {
  final chars = hanziChars(hanzi);
  if (chars.isEmpty) return Future.value();
  return openSheet<void>(
    context,
    (_) => _WriteSheet(
      hanzi: hanzi,
      chars: chars,
      pinyin: pinyin ?? '',
      meaning: meaning ?? '',
    ),
    draggable: false,
    name: 'write',
  );
}

class _WriteSheet extends StatefulWidget {
  final String hanzi;
  final List<String> chars;
  final String pinyin;
  final String meaning;
  const _WriteSheet({
    required this.hanzi,
    required this.chars,
    required this.pinyin,
    required this.meaning,
  });

  @override
  State<_WriteSheet> createState() => _WriteSheetState();
}

class _WriteSheetState extends State<_WriteSheet> with TickerProviderStateMixin {
  StrokeBank? _bank;
  bool _loading = true;
  int _charIdx = 0;
  int _doneStrokes = 0;
  int _misses = 0;
  bool _showOutline = true;
  bool _drawing = false;
  int? _activePointer;
  List<Offset> _livePts = const [];
  List<double> _liveWidths = const [];
  int _lastPtMs = 0;
  List<Offset> _wrongPts = const [];
  final Set<int> _completedChars = {};

  // Playback animation state
  bool _playing = false;
  int _playStroke = 0;
  late final AnimationController _playCtrl;
  late final AnimationController _wrongCtrl;
  late final AnimationController _hintCtrl;
  late final AnimationController _sealCtrl;
  Timer? _advanceTimer;
  Timer? _reducedPlayTimer;

  // Cached scaled paths per (char, size)
  String _cacheChar = '';
  double _cacheSize = -1;
  List<Path> _cachedPaths = const [];

  @override
  void initState() {
    super.initState();
    _playCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 520))
      ..addStatusListener(_onPlayTick);
    _wrongCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))
      ..addStatusListener((st) {
        if (st == AnimationStatus.completed && mounted) {
          setState(() => _wrongPts = const []);
        }
      });
    _hintCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
    _sealCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

    final existing = app.strokes;
    if (existing != null) {
      _bank = existing;
      _loading = false;
    } else {
      app.loadStrokes().then((b) {
        if (!mounted) return;
        setState(() {
          _bank = b;
          _loading = false;
        });
      });
    }
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _reducedPlayTimer?.cancel();
    _playCtrl.dispose();
    _wrongCtrl.dispose();
    _hintCtrl.dispose();
    _sealCtrl.dispose();
    super.dispose();
  }

  StrokeChar? get _cur => _bank?[widget.chars[_charIdx]];

  void _ensurePaths(StrokeChar sc, double size) {
    if (_cacheChar == sc.char && (_cacheSize - size).abs() < 0.5) return;
    _cacheChar = sc.char;
    _cacheSize = size;
    _cachedPaths = [for (var i = 0; i < sc.count; i++) sc.buildPath(i, size)];
  }

  void _stopPlay() {
    _reducedPlayTimer?.cancel();
    _playCtrl.stop();
    _playing = false;
  }

  void _selectChar(int idx) {
    _advanceTimer?.cancel();
    _stopPlay();
    _hintCtrl.stop();
    _sealCtrl.value = 0;
    setState(() {
      _charIdx = idx;
      _doneStrokes = 0;
      _misses = 0;
      _livePts = const [];
      _liveWidths = const [];
      _wrongPts = const [];
      _drawing = false;
      _activePointer = null;
    });
  }

  void _resetChar() {
    _advanceTimer?.cancel();
    _stopPlay();
    _hintCtrl.stop();
    _sealCtrl.value = 0;
    setState(() {
      _doneStrokes = 0;
      _misses = 0;
      _livePts = const [];
      _liveWidths = const [];
      _wrongPts = const [];
      _completedChars.remove(_charIdx);
    });
  }

  void _togglePlay() {
    final sc = _cur;
    if (sc == null || sc.count == 0) return;
    _advanceTimer?.cancel();
    if (_playing) {
      setState(_stopPlay);
      return;
    }
    _hintCtrl.stop();
    final reduced = MediaQuery.disableAnimationsOf(context);
    setState(() {
      _playing = true;
      _playStroke = 0;
      _livePts = const [];
      _liveWidths = const [];
      _wrongPts = const [];
    });
    if (reduced) {
      _playCtrl.value = 1.0;
      _reducedPlayTimer?.cancel();
      _reducedPlayTimer = Timer.periodic(const Duration(milliseconds: 520), (timer) {
        if (!mounted || !_playing) {
          timer.cancel();
          return;
        }
        final cur = _cur;
        if (cur == null || _playStroke + 1 >= cur.count) {
          timer.cancel();
          setState(() => _playing = false);
        } else {
          setState(() => _playStroke++);
        }
      });
    } else {
      _playCtrl.forward(from: 0);
    }
  }

  void _onPlayTick(AnimationStatus status) {
    if (status != AnimationStatus.completed || !_playing || !mounted) return;
    final sc = _cur;
    if (sc == null || _playStroke + 1 >= sc.count) {
      setState(() => _playing = false);
      return;
    }
    setState(() => _playStroke++);
    _playCtrl.forward(from: 0);
  }

  void _onDown(PointerDownEvent ev, double size) {
    final sc = _cur;
    if (sc == null || _doneStrokes >= sc.count) return;
    if (_activePointer != null) return;
    if (_playing) _stopPlay();
    _advanceTimer?.cancel();
    final norm = Offset(
      (ev.localPosition.dx / size).clamp(0.0, 1.0),
      (ev.localPosition.dy / size).clamp(0.0, 1.0),
    );
    _lastPtMs = ev.timeStamp.inMilliseconds;
    setState(() {
      _activePointer = ev.pointer;
      _drawing = true;
      _livePts = [norm];
      _liveWidths = const [0.064];
      _wrongPts = const [];
    });
  }

  void _onMove(PointerMoveEvent ev, double size) {
    if (ev.pointer != _activePointer || !_drawing) return;
    final norm = Offset(
      (ev.localPosition.dx / size).clamp(0.0, 1.0),
      (ev.localPosition.dy / size).clamp(0.0, 1.0),
    );
    final dist = _livePts.isNotEmpty ? (norm - _livePts.last).distance : 1.0;
    if (dist < 0.008) return;
    final nowMs = ev.timeStamp.inMilliseconds;
    final dtSec = math.max(0.008, (nowMs - _lastPtMs) / 1000.0);
    _lastPtMs = nowMs;
    // Velocity-sensitive calligraphy brush: slower stroke = fuller ink (0.070), faster flick = fine taper (0.034).
    final speed = (dist / dtSec).clamp(0.0, 4.5);
    final targetW = (0.070 - (speed / 4.5) * 0.036).clamp(0.034, 0.070);
    final prevW = _liveWidths.isNotEmpty ? _liveWidths.last : 0.064;
    final smoothW = prevW * 0.65 + targetW * 0.35;
    setState(() {
      _livePts = [..._livePts, norm];
      _liveWidths = [..._liveWidths, smoothW];
    });
  }

  void _onUp(PointerEvent ev) {
    if (ev.pointer != _activePointer) return;
    final pts = _livePts;
    final sc = _cur;
    _activePointer = null;
    if (sc == null || _doneStrokes >= sc.count || pts.length < 2) {
      setState(() {
        _drawing = false;
        _livePts = const [];
        _liveWidths = const [];
      });
      return;
    }

    final expected = sc.medians[_doneStrokes];
    if (matchStroke(pts, expected)) {
      final nextDone = _doneStrokes + 1;
      final finishedChar = nextDone >= sc.count;
      _hintCtrl.stop();
      if (finishedChar) {
        HapticFeedback.mediumImpact();
        app.playSfx('done');
        if (MediaQuery.disableAnimationsOf(context)) {
          _sealCtrl.value = 1.0;
        } else {
          _sealCtrl.forward(from: 0);
        }
      } else {
        HapticFeedback.selectionClick();
        app.playSfx('tick');
      }
      setState(() {
        _drawing = false;
        _livePts = const [];
        _liveWidths = const [];
        _doneStrokes = nextDone;
        _misses = 0;
        if (finishedChar) _completedChars.add(_charIdx);
      });
      if (finishedChar && widget.chars.length > 1) {
        final nextChar = _nextUnfinishedChar();
        if (nextChar != null) {
          _advanceTimer?.cancel();
          _advanceTimer = Timer(const Duration(milliseconds: 780), () {
            if (mounted) _selectChar(nextChar);
          });
        }
      }
    } else {
      HapticFeedback.lightImpact();
      final nextMisses = _misses + 1;
      final reduced = MediaQuery.disableAnimationsOf(context);
      setState(() {
        _drawing = false;
        _livePts = const [];
        _liveWidths = const [];
        _wrongPts = pts;
        _misses = nextMisses;
      });
      if (reduced) {
        _wrongCtrl.value = 1.0;
        Future<void>.delayed(const Duration(milliseconds: 220), () {
          if (mounted) setState(() => _wrongPts = const []);
        });
      } else {
        _wrongCtrl.forward(from: 0);
      }
      if (nextMisses >= 2 && !reduced && !_hintCtrl.isAnimating) {
        _hintCtrl.repeat();
      }
    }
  }

  int? _nextUnfinishedChar() {
    for (var step = 1; step < widget.chars.length; step++) {
      final idx = (_charIdx + step) % widget.chars.length;
      if (!_completedChars.contains(idx)) return idx;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final sc = _cur;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final mq = MediaQuery.of(context);
    final doneAll = sc != null && _doneStrokes >= sc.count;
    final showArrow = sc != null && !_playing && !doneAll && _misses >= 2;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Semantics(
                            header: true,
                            child: Text(
                              '${t.wrTitle} · ${widget.hanzi}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: F.s(18, w: FontWeight.w800, c: p.fg, h: 1.2),
                            ),
                          ),
                        ),
                        if (widget.pinyin.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            widget.pinyin,
                            style: F.s(13.5, w: FontWeight.w600, c: p.soft),
                          ),
                        ],
                      ],
                    ),
                    if (widget.meaning.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.meaning,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: F.s(13, c: p.soft),
                      ),
                    ],
                  ],
                ),
              ),
              Spk(widget.hanzi, pinyin: widget.pinyin.isEmpty ? null : widget.pinyin, size: 34),
              CloseBtn(onTap: () => Navigator.of(context).maybePop()),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            physics: _drawing ? const NeverScrollableScrollPhysics() : null,
            padding: EdgeInsets.fromLTRB(20, 6, 20, 18 + bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.chars.length > 1) ...[
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < widget.chars.length; i++)
                        _CharTab(
                          char: widget.chars[i],
                          active: i == _charIdx,
                          done: _completedChars.contains(i),
                          onTap: () => _selectChar(i),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 64),
                    child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))),
                  )
                else if (sc == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Text(t.wrNone, textAlign: TextAlign.center, style: F.s(14, c: p.soft)),
                  )
                else ...[
                  Center(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final maxSide = math.min(constraints.maxWidth, mq.size.height * 0.42);
                        final side = maxSide.clamp(192.0, 276.0);
                        _ensurePaths(sc, side);
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onVerticalDragStart: (_) {},
                          onVerticalDragUpdate: (_) {},
                          onVerticalDragEnd: (_) {},
                          child: Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: (e) => _onDown(e, side),
                            onPointerMove: (e) => _onMove(e, side),
                            onPointerUp: _onUp,
                            onPointerCancel: _onUp,
                            child: Semantics(
                              label: '${t.wrTitle} ${sc.char}, ${doneAll ? t.wrDone : t.wrStep(_doneStrokes + 1, sc.count)}',
                              child: RepaintBoundary(
                                child: AnimatedBuilder(
                                  animation: Listenable.merge([_playCtrl, _wrongCtrl, _hintCtrl, _sealCtrl]),
                                  builder: (_, _) => CustomPaint(
                                    size: Size.square(side),
                                    painter: _TianZiGePainter(
                                      p: p,
                                      acc: th.acc,
                                      sc: sc,
                                      paths: _cachedPaths,
                                      doneStrokes: _doneStrokes,
                                      showOutline: _showOutline,
                                      playing: _playing,
                                      playStroke: _playStroke,
                                      playT: _playCtrl.value,
                                      livePts: _livePts,
                                      liveWidths: _liveWidths,
                                      wrongPts: _wrongPts,
                                      wrongT: _wrongCtrl.value,
                                      showArrow: showArrow,
                                      hintT: _hintCtrl.value,
                                      sealT: doneAll ? _sealCtrl.value : 0.0,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      doneAll
                          ? t.wrDone
                          : showArrow
                          ? t.wrHint
                          : t.wrStep(_doneStrokes + 1, sc.count),
                      textAlign: TextAlign.center,
                      style: F.s(
                        13.5,
                        w: FontWeight.w700,
                        c: doneAll
                            ? p.good
                            : showArrow
                            ? th.acc
                            : p.soft,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ToolBtn(
                          icon: _playing ? I.pause : I.play,
                          label: t.wrPlay,
                          active: _playing,
                          onTap: _togglePlay,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ToolBtn(
                          icon: I.eyeOff,
                          label: t.wrOutline,
                          active: _showOutline,
                          onTap: () => setState(() => _showOutline = !_showOutline),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ToolBtn(
                          icon: I.replay,
                          label: t.wrClear,
                          active: false,
                          onTap: _resetChar,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CharTab extends StatelessWidget {
  final String char;
  final bool active;
  final bool done;
  final VoidCallback onTap;
  const _CharTab({required this.char, required this.active, required this.done, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final fg = active ? th.acc : (done ? p.good : p.fg);
    return Press(
      onTap: onTap,
      scale: .94,
      selected: active,
      label: char,
      child: Container(
        constraints: const BoxConstraints(minWidth: 46, minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: active ? th.acc.withValues(alpha: .15) : p.fgA(.05),
          border: Border.all(
            color: active ? th.acc : (done ? p.good.withValues(alpha: .45) : p.line),
            width: active ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              char,
              locale: const Locale('zh', 'CN'),
              style: F.s(20, w: FontWeight.w800, family: F.hz, c: fg, h: 1.1),
            ),
            if (done) ...[
              const SizedBox(width: 4),
              Icon2(I.check, size: 13, color: p.good),
            ],
          ],
        ),
      ),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  final Ic icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _ToolBtn({required this.icon, required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final fg = active ? th.acc : p.fg;
    return Press(
      onTap: onTap,
      scale: .95,
      selected: active,
      label: label,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: active ? th.acc.withValues(alpha: .14) : p.fgA(.06),
          border: active ? Border.all(color: th.acc.withValues(alpha: .5)) : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon2(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: F.s(13, w: FontWeight.w700, c: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TianZiGePainter extends CustomPainter {
  final Pal p;
  final Color acc;
  final StrokeChar sc;
  final List<Path> paths;
  final int doneStrokes;
  final bool showOutline;
  final bool playing;
  final int playStroke;
  final double playT;
  final List<Offset> livePts;
  final List<double> liveWidths;
  final List<Offset> wrongPts;
  final double wrongT;
  final bool showArrow;
  final double hintT;
  final double sealT;

  const _TianZiGePainter({
    required this.p,
    required this.acc,
    required this.sc,
    required this.paths,
    required this.doneStrokes,
    required this.showOutline,
    required this.playing,
    required this.playStroke,
    required this.playT,
    required this.livePts,
    required this.liveWidths,
    required this.wrongPts,
    required this.wrongT,
    required this.showArrow,
    required this.hintT,
    required this.sealT,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(22));

    // Paper surface
    canvas.drawRRect(rrect, Paint()..color = p.cardC);

    // Clip grid + ink to rounded canvas
    canvas.save();
    canvas.clipRRect(rrect);

    // 田字格 guides (center cross + subtle diagonals)
    final crossPaint = Paint()
      ..color = p.line
      ..strokeWidth = 1.1;
    final diagPaint = Paint()
      ..color = p.line.withValues(alpha: .55)
      ..strokeWidth = 0.9;
    _drawDashed(canvas, Offset(s / 2, 0), Offset(s / 2, s), crossPaint);
    _drawDashed(canvas, Offset(0, s / 2), Offset(s, s / 2), crossPaint);
    _drawDashed(canvas, Offset.zero, Offset(s, s), diagPaint, dash: 5, gap: 6);
    _drawDashed(canvas, Offset(s, 0), Offset(0, s), diagPaint, dash: 5, gap: 6);

    // Ghost outline (Bayangan)
    if (showOutline) {
      final ghost = Paint()..color = p.fgA(p.dark ? .15 : .11);
      for (final path in paths) {
        canvas.drawPath(path, ghost);
      }
    }

    if (playing) {
      // Completed strokes in playback
      final donePaint = Paint()..color = p.fg;
      for (var i = 0; i < playStroke && i < paths.length; i++) {
        canvas.drawPath(paths[i], donePaint);
      }
      // Active sweeping stroke clipped to real calligraphic stroke silhouette
      if (playStroke < paths.length && playStroke < sc.medians.length) {
        _paintRevealedStroke(canvas, paths[playStroke], sc.medians[playStroke], s, playT, acc);
      }
    } else {
      // Completed user strokes
      final inkPaint = Paint()..color = p.fg;
      for (var i = 0; i < doneStrokes && i < paths.length; i++) {
        canvas.drawPath(paths[i], inkPaint);
      }
      // Directional hint arrow after 2 misses
      if (showArrow && doneStrokes < sc.medians.length) {
        _paintHintArrow(canvas, sc.medians[doneStrokes], s, acc, hintT);
      }
    }

    // Wrong stroke flash
    if (wrongPts.length >= 2) {
      final a = (1.0 - wrongT).clamp(0.0, 1.0);
      _paintPolyline(canvas, wrongPts, s, p.bad.withValues(alpha: .72 * a), s * 0.048);
    }

    // Active live calligraphic brush ink (velocity-sensitive tapered stroke)
    if (livePts.length >= 2) {
      _paintCalligraphicStroke(canvas, livePts, liveWidths, s, acc.withValues(alpha: .90));
    }

    // Serene vermilion calligraphic seal stamp (成) blooming in bottom-right on character completion
    if (sealT > 0.01 && !playing) {
      _paintSealStamp(canvas, s, sealT);
    }

    canvas.restore();

    // Crisp outer border
    canvas.drawRRect(
      rrect.deflate(0.6),
      Paint()
        ..color = p.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  void _paintCalligraphicStroke(Canvas canvas, List<Offset> pts, List<double> widths, double s, Color color) {
    if (widths.length != pts.length) {
      _paintPolyline(canvas, pts, s, color, s * 0.056);
      return;
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 1; i < pts.length; i++) {
      final a = Offset(pts[i - 1].dx * s, pts[i - 1].dy * s);
      final b = Offset(pts[i].dx * s, pts[i].dy * s);
      final w = ((widths[i - 1] + widths[i]) * 0.5) * s;
      paint.strokeWidth = w;
      canvas.drawLine(a, b, paint);
    }
  }

  void _paintSealStamp(Canvas canvas, double s, double t) {
    final eased = Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
    final alpha = t.clamp(0.0, 1.0);
    final side = (s * 0.145).clamp(28.0, 38.0);
    final pad = s * 0.055;
    final center = Offset(s - pad - side / 2, s - pad - side / 2);
    final scale = 1.32 - 0.32 * eased;
    final sealColor = Color.lerp(const Color(0xFFC0392B), p.bad, 0.25)!.withValues(alpha: 0.88 * alpha);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.07);
    canvas.scale(scale, scale);

    final rect = Rect.fromCenter(center: Offset.zero, width: side, height: side);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(5));
    canvas.drawRRect(rr, Paint()..color = sealColor.withValues(alpha: 0.12 * alpha));
    canvas.drawRRect(
      rr,
      Paint()
        ..color = sealColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: '成',
        style: F.s(side * 0.58, w: FontWeight.w900, family: F.hz, c: sealColor, h: 1.0),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    tp.dispose();
    canvas.restore();
  }

  void _drawDashed(Canvas canvas, Offset a, Offset b, Paint paint, {double dash = 6, double gap = 5}) {
    final total = (b - a).distance;
    if (total <= 0) return;
    final dir = (b - a) / total;
    var d = 0.0;
    while (d < total) {
      final end = math.min(total, d + dash);
      canvas.drawLine(a + dir * d, a + dir * end, paint);
      d += dash + gap;
    }
  }

  void _paintRevealedStroke(
    Canvas canvas,
    Path strokePath,
    List<Offset> median,
    double s,
    double t,
    Color color,
  ) {
    if (median.isEmpty) return;
    final clamped = t.clamp(0.0, 1.0);
    if (clamped >= 0.99 || median.length < 2) {
      canvas.drawPath(strokePath, Paint()..color = color);
      return;
    }
    final medPath = Path()..moveTo(median.first.dx * s, median.first.dy * s);
    for (var i = 1; i < median.length; i++) {
      medPath.lineTo(median[i].dx * s, median[i].dy * s);
    }
    final metrics = medPath.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final m = metrics.first;
    final partial = m.extractPath(0, math.max(1.0, m.length * clamped));

    canvas.save();
    canvas.clipPath(strokePath);
    canvas.drawPath(
      partial,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.24
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  void _paintHintArrow(Canvas canvas, List<Offset> median, double s, Color color, double t) {
    if (median.length < 2) return;
    final path = Path()..moveTo(median.first.dx * s, median.first.dy * s);
    for (var i = 1; i < median.length; i++) {
      path.lineTo(median[i].dx * s, median[i].dy * s);
    }
    final pulse = 0.55 + 0.35 * math.sin(t * math.pi * 2);
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    // Start dot
    canvas.drawCircle(
      Offset(median.first.dx * s, median.first.dy * s),
      5.0,
      Paint()..color = color,
    );
    // Arrowhead at end
    final tip = Offset(median.last.dx * s, median.last.dy * s);
    final prev = Offset(median[median.length - 2].dx * s, median[median.length - 2].dy * s);
    final dir = tip - prev;
    if (dir.distance > 1e-3) {
      final ang = math.atan2(dir.dy, dir.dx);
      const len = 11.0;
      const spread = 0.52;
      final a1 = Offset(tip.dx - len * math.cos(ang - spread), tip.dy - len * math.sin(ang - spread));
      final a2 = Offset(tip.dx - len * math.cos(ang + spread), tip.dy - len * math.sin(ang + spread));
      final head = Path()
        ..moveTo(a1.dx, a1.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(a2.dx, a2.dy);
      canvas.drawPath(
        head,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  void _paintPolyline(Canvas canvas, List<Offset> pts, double s, Color color, double width) {
    final path = Path()..moveTo(pts.first.dx * s, pts.first.dy * s);
    for (var i = 1; i < pts.length; i++) {
      final p0 = Offset(pts[i - 1].dx * s, pts[i - 1].dy * s);
      final p1 = Offset(pts[i].dx * s, pts[i].dy * s);
      final mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
      path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx * s, pts.last.dy * s);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TianZiGePainter old) =>
      old.p != p ||
      old.acc != acc ||
      old.sc != sc ||
      old.doneStrokes != doneStrokes ||
      old.showOutline != showOutline ||
      old.playing != playing ||
      old.playStroke != playStroke ||
      old.playT != playT ||
      old.livePts != livePts ||
      old.liveWidths != liveWidths ||
      old.wrongPts != wrongPts ||
      old.wrongT != wrongT ||
      old.showArrow != showArrow ||
      old.hintT != hintT ||
      old.sealT != sealT;
}
