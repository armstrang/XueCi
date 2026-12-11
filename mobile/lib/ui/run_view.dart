/// Cards, Quiz and today's session on screen (cards.js, quiz.js, summary.js, runner.js, mock.js): the card that turns
/// over, the question card, the end of a run, the rest break, the HSK simulation.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../app/app.dart';
import '../app/paper.dart' show paperPlan, paperShape;
import '../app/haptics.dart';
import '../data/pinyin.dart';
import '../app/runner.dart';
import '../data/words.dart';
import '../engine/learn.dart';
import '../engine/model.dart';
import '../i18n/l10.dart';
import 'art_img.dart';
import 'flight.dart' show SealFlight;
import 'focus.dart';
import 'bct_words.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'laoshi.dart';
import 'motion.dart' show lerpD, calmOf, inkSwap;
import 'theme.dart';
import 'tune.dart';
import 'widgets.dart';
import 'word_ui.dart';

const partHz = {'listen': ('听力', 'tīnglì'), 'read': ('阅读', 'yuèdú'), 'write': ('书写', 'shūxiě')};

String _mmss(num s) => '${s ~/ 60}:${(s.round() % 60).toString().padLeft(2, '0')}';

/// the icon of a quiz type (pill and menu): line icons, black or white
Widget qtIcon(String q, Color c, {double size = 22}) {
  final ic = switch (q) {
    'f' => I.qWrite,
    's' => I.qTones,
    'l' => I.speaker,
    'c' => I.qGap,
    'p' => I.qKeys,
    't' => I.qTrans,
    'u' => I.mic,
    'mock' => I.qExam,
    _ => I.qBox,
  };
  final icon = Icon2(ic, size: size, color: c);
  if (q != 'm') return icon;
  return SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        icon,
        Text(
          '汉',
          style: F.s(size * .5, w: FontWeight.w800, family: F.zh, c: c, h: 1),
        ),
      ],
    ),
  );
}

Map<String, (String, String, String)> qtNames() {
  final t = app.t;
  return {
    'm': (t.tMean, t.dMean, '汉→a'),
    'f': (t.tHz, t.dHz, 'a→汉'),
    's': (t.tTone, t.dTone, 'mā'),
    if (app.canSpeak()) 'l': (t.tListen, t.dListen, '♪→汉'),
    'c': (t.tCloze, t.dCloze, '汉＿'),
    't': (t.tTrans, t.dTrans, '句→a'),
  };
}

String tName(String q) => switch (q) {
  'm' => app.t.tMean,
  'f' => app.t.tHz,
  's' => app.t.tTone,
  'l' => app.t.tListen,
  'c' => app.t.tCloze,
  'p' => app.t.tPy,
  'u' => app.t.tSpeak,
  'ls' => app.t.qtLs,
  'lt' => app.t.qtLt,
  'lj' => app.t.qtLj,
  'wo' => app.t.qtWo,
  'wh' => app.t.qtWh,
  _ => app.t.tTrans,
};

/// how much help a sentence gap gets. The word's HSK level sets it: 1–2 the meaning and pinyin, 3–4 the meaning,
/// 5 up the sentence alone. In practice a word getting strong lets it go (pinyin from level 7, the meaning from 14).
/// Tests keep the level's help; the HSK simulation prints pinyin on HSK 1–2 papers only (the paper's level, not the
/// word's).
({bool py, bool tr}) clozeAid(Word d, String aid) {
  if (aid == 'mock') return (py: app.lm.mockL <= 2, tr: false);
  var py = d.l <= 2, tr = d.l <= 4;
  if (aid == 'practice') {
    final v = app.lvl(d);
    if (v >= 7) py = false;
    if (v >= 14) tr = false;
  }
  return (py: py, tr: tr);
}

final _pyOptAposRe = RegExp(r'^[aeoāáǎàēéěèōóǒò]', caseSensitive: false);
final _endPunctRe = RegExp(r'[。！？!?.]+$');

/// the word's picture on the card's back (art_img.dart)
const _artCard = 116.0;

/// pinyin syllables written as one word (an apostrophe before a, e, o)
String pyOpt(List<String> a) {
  final b = StringBuffer();
  for (var i = 0; i < a.length; i++) {
    if (i > 0 && _pyOptAposRe.hasMatch(a[i])) b.write("'");
    b.write(a[i]);
  }
  return b.toString();
}

class RunScreen extends StatefulWidget {
  final String mode;
  const RunScreen({super.key, required this.mode});
  @override
  State<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends State<RunScreen> {
  final _scroll = ScrollController();
  int _lastI = -1;
  String _prefetchKey = '';
  int _top = app.scrollTop;

  @override
  void dispose() {
    _scroll.dispose();
    if (app.backHook == _back) app.backHook = null;
    super.dispose();
  }

  void _prefetchUpcoming(Run r) {
    final key = '${r.hashCode}:${r.i}';
    if (_prefetchKey == key) return;
    _prefetchKey = key;
    if (r.cur == null || !app.ttsOK) return;
    final clips = <({String text, String? pinyin})>[];
    final end = math.min(r.items.length, r.i + 3);
    for (var j = r.i; j < end && clips.length < 4; j++) {
      final d = r.items[j].d;
      clips.add((text: d.h, pinyin: d.p));
      if (j == r.i && d.z.isNotEmpty) {
        clips.add((text: d.z, pinyin: null));
      }
    }
    app.prefetchSpeech(clips);
  }

  bool _back() {
    final r = app.runner.run;
    final m = r?.mock;
    if (app.screen == 'quiz' && m != null && m.started && m.r == null) {
      if (nowMs() - m.warned > 3500) {
        m.warned = nowMs();
        app.toast(app.t.mkLeave);
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (app.screen == widget.mode) app.backHook = _back;
    if (widget.mode == 'quiz' && app.mockMode && app.mockPick.isNotEmpty) return const _MockPick();
    final R = app.runner;
    final r = R.ensure(widget.mode);
    R.prepare();
    _prefetchUpcoming(r);
    final t = app.t;
    if (r.i != _lastI || _top != app.scrollTop) {
      _lastI = r.i;
      _top = app.scrollTop;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(0);
      });
    }
    final title = switch (widget.mode) {
      'card' => t.card,
      'quiz' => app.mockMode ? (app.mockBook.isNotEmpty ? t.mkBctT(app.mockBook.toUpperCase()) : t.tMock) : t.quiz,
      _ => t.session,
    };
    final it = r.cur;
    final m = r.mock;
    Widget body;
    if (m != null && !m.started) {
      body = _MockIntro(r);
    } else if (r.brk != null) {
      body = _BreakView(r);
    } else if (it == null) {
      body = m != null ? _MockResult(r) : _Summary(r);
    } else if (m != null && !m.shown.contains(it.part)) {
      body = _MockPart(r, it.part!);
    } else if (it.k == 'card') {
      body = _CardView(r, it, key: ValueKey(it));
    } else {
      body = _QView(r, it, key: ValueKey(it));
    }
    final tabs = !['session'].contains(widget.mode) && !app.inExam;
    // Cards and Quiz: the count sits at the right of the pill row, only the progress line below it
    final trail = (widget.mode == 'card' || widget.mode == 'quiz') && m == null && it != null && r.brk == null;
    return Stack(
      children: [
        SingleChildScrollView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 10,
            16,
            MediaQuery.paddingOf(context).bottom + (tabs ? 98 : 24),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // v14 · hidup: no level, unit or type pickers before a round: one line says what it is (a tap
                  // opens the Atur sheet), the count sits at its right
                  Capsule(
                    title: title,
                    sub: widget.mode == 'card' ? t.fcSub : null,
                    lead: [
                      if ((widget.mode == 'quiz' || widget.mode == 'card') && !app.mockMode)
                        ScopeChip(mode: widget.mode),
                    ],
                    pillTrail: trail ? _RunCount(r) : null,
                  ),
                  if (!trail) SizedBox(height: widget.mode == 'session' || it == null ? 12 : 4),
                  // the result card carries the count itself: no progress row above it
                  if (it != null || r.brk != null) _RunHead(r, barOnly: trail),
                  // the next card or question comes in alone (the old one leaves at once): one glass card drawn, not two
                  AnimatedSwitcher(
                    duration: motion(context, 180),
                    reverseDuration: Duration.zero,
                    layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
                    switchInCurve: Curves.easeOutCubic,
                    transitionBuilder: inkSwap,
                    child: RepaintBoundary(key: ValueKey('${r.hashCode}:${r.i}:${r.brk != null}'), child: body),
                  ),
                ],
              ),
            ),
          ),
        ),
        FloatTitle(controller: _scroll, title: title),
      ],
    );
  }
}

// ---------------------------------------------------------------- the head of a run
/// the count at the right of the pill row (Cards: 3 / 20; Quiz: 3 / 12 over Right 2/2)
class _RunCount extends StatelessWidget {
  final Run r;
  const _RunCount(this.r);
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final t = app.t;
    final n = r.items.length;
    final i = math.min(r.i + 1, n);
    final top = Text(
      '$i / $n',
      style: F.s(13.5, w: FontWeight.w700, c: p.soft, feat: F.tab),
    );
    if (r.mode == 'card') return Padding(padding: const EdgeInsets.only(left: 10), child: top);
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          top,
          Text(
            '${t.right} ${r.ok}/${r.tot}',
            style: F.s(13.5, w: FontWeight.w800, c: p.fg, feat: F.tab),
          ),
        ],
      ),
    );
  }
}

class _RunHead extends StatelessWidget {
  final Run r;
  final bool barOnly;
  const _RunHead(this.r, {this.barOnly = false});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final n = r.items.length;
    final i = math.min(r.i + 1, n);
    final it = r.cur;
    final showCombo = !r.exam && r.combo >= 2 && it != null && r.brk == null;
    // a thin progress line across the whole width, under the row
    Widget withBar(Widget row) => Padding(
      padding: EdgeInsets.only(bottom: 14, top: barOnly ? 4 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!barOnly) ...[row, const SizedBox(height: 10)],
          // v14 (prototype): one segment per item, gold when right, red when wrong, filling on its own
          if (n <= 30 && r.mock == null)
            Builder(
              builder: (c) {
                // v14 · hidup: a segment fills the moment its item is answered
                bool done(int k) => k < r.i || r.items[k].done || r.items[k].st == 'back';
                bool good(int k) => r.items[k].k == 'card' || r.items[k].ok != false;
                // the run of right answers that ends at the newest one glows gold from three on
                final glow = <int>{};
                var last = -1;
                for (var k = n - 1; k >= 0; k--) {
                  if (done(k)) {
                    last = k;
                    break;
                  }
                }
                if (last >= 0) {
                  var j = last;
                  while (j >= 0 && done(j) && good(j) && r.items[j].k == 'q') {
                    j--;
                  }
                  if (last - j >= 3) {
                    for (var k = j + 1; k <= last; k++) {
                      glow.add(k);
                    }
                  }
                }
                final cur = r.cur;
                final plus = cur != null && cur.k == 'q' && cur.done && cur.ok == true && !r.exam ? r.i : -1;
                return LayoutBuilder(
                  builder: (c, bc) {
                    final w = (bc.maxWidth - 4 * (n - 1)) / n;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Row(
                          children: [
                            for (var k = 0; k < n; k++) ...[
                              if (k > 0) const SizedBox(width: 4),
                              Expanded(
                                child: _Seg(
                                  done: done(k),
                                  ok: done(k) && good(k),
                                  glow: glow.contains(k),
                                  track: p.fgA(.12),
                                  gold: p.sky.goldBar,
                                  bad: p.bad,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (plus >= 0 && plus < n)
                          Positioned(
                            left: plus * (w + 4) + w / 2 - 20,
                            width: 40,
                            top: -6,
                            child: IgnorePointer(
                              child: _PlusOne(key: ValueKey(cur), gold: p.sky.goldBar),
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            )
          else
            TweenAnimationBuilder<double>(
              tween: Tween(end: (r.i / math.max(1, n)).clamp(0, 1).toDouble()),
              duration: motion(context, 300),
              curve: Curves.easeOutCubic,
              builder: (c, v, _) => ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 4,
                  child: Stack(
                    children: [
                      Positioned.fill(child: ColoredBox(color: p.fgA(.10))),
                      FractionallySizedBox(
                        widthFactor: v,
                        heightFactor: 1,
                        child: ColoredBox(color: p.sky.goldBar),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (showCombo)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(alignment: Alignment.centerRight, child: ComboPill(r.combo)),
            ),
        ],
      ),
    );
    final small = F.s(12.5, c: p.soft, feat: F.tab);
    if (r.mode == 'card') {
      return withBar(Row(children: [Text(t.cardN(i, n), style: small)]));
    }
    if (r.mode == 'session') {
      return withBar(
        Row(
          children: [
            Text(t.qN(i, n), style: small),
            const Spacer(),
            if (it != null && it.k == 'q')
              Text(
                tName(it.q!),
                style: F.s(13, w: FontWeight.w800, c: th.acc),
              ),
          ],
        ),
      );
    }
    final m = r.mock;
    if (m != null && m.started && it != null) {
      final k = it.part!;
      final its = m.m.items.where((x) => x.part == k).toList();
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Text(
              partHz[k]!.$1,
              style: F.s(16, w: FontWeight.w900, family: F.hz, c: th.acc),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                L10.text(t.partN[k]),
                style: F.s(13, w: FontWeight.w700, c: p.fg),
              ),
            ),
            const SizedBox(width: 6),
            Text('${its.indexOf(it) + 1}/${its.length}', style: small),
            const Spacer(),
            if (m.sec == k) ...[const _Clock(), const SizedBox(width: 12)],
            Text(t.qN(r.i + 1, n), style: small),
          ],
        ),
      );
    }
    final clockOn = r.exam && !(m != null && (!m.started || m.r != null));
    return withBar(
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (m != null && !clockOn)
            Text(t.qN(m.r != null ? n : 0, n), style: small)
          else if (r.exam) ...[
            const _Clock(),
            const SizedBox(width: 12),
            Text(t.qN(i, n), style: small),
          ] else ...[
            Text(t.qN(i, n), style: small),
            const Spacer(),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${t.right} '),
                  TextSpan(
                    text: '${r.ok}',
                    style: F.s(14, w: FontWeight.w800, c: p.fg),
                  ),
                  TextSpan(text: '/${r.tot}'),
                ],
              ),
              style: small,
            ),
          ],
        ],
      ),
    );
  }
}

/// one segment of a run's progress: fills from the left (.55 s) once its item is done
/// v14 · hidup: "+1" rising from the segment of a right answer, once
class _PlusOne extends StatelessWidget {
  final Color gold;
  const _PlusOne({super.key, required this.gold});
  @override
  Widget build(BuildContext context) {
    if (calmOf(context)) return const SizedBox.shrink();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 750),
      curve: Curves.easeOutCubic,
      builder: (c, v, _) => Opacity(
        opacity: v < .2 ? v / .2 : ((1 - v) * 1.25).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, -22 * v),
          child: Text(
            '+1',
            textAlign: TextAlign.center,
            style: F.s(13, w: FontWeight.w800, c: gold, feat: F.tab),
          ),
        ),
      ),
    );
  }
}

class _Seg extends StatelessWidget {
  final bool done, ok, glow;
  final Color track, gold, bad;
  const _Seg({
    required this.done,
    required this.ok,
    required this.track,
    required this.gold,
    required this.bad,
    this.glow = false,
  });
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: motion(context, 300),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(3),
      boxShadow: glow ? [BoxShadow(color: gold.withValues(alpha: .75), blurRadius: 8, spreadRadius: .5)] : const [],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: SizedBox(
        height: glow ? 5 : 4,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: track)),
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: done ? 1 : 0),
                duration: motion(context, 550),
                curve: Curves.easeOutCubic,
                builder: (c, v, child) =>
                    FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: v, child: child),
                child: ColoredBox(color: ok ? (glow ? Color.lerp(gold, Colors.white, .18)! : gold) : bad),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Clock extends StatefulWidget {
  const _Clock();
  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 500), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = app.runner.secondsLeft();
    return Semantics(
      liveRegion: false,
      child: Text(
        _mmss(s),
        style: F.s(14, w: FontWeight.w800, c: s <= 30 ? Th.pal(context).bad : Th.pal(context).fg, feat: F.tab),
      ),
    );
  }
}

// ---------------------------------------------------------------- a card
class _CardView extends StatelessWidget {
  final Run r;
  final Item it;
  const _CardView(this.r, this.it, {super.key});
  @override
  Widget build(BuildContext context) {
    final R = app.runner;
    R.cardStart(it);
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final d = it.d;
    final back = it.st == 'back';
    final checking = it.st == 'check';
    // the card takes the room the screen has (head, pills, buttons and the tab bar around it)
    final mq = MediaQuery.of(context);
    final room = mq.size.height - mq.padding.vertical - 370 - 80 * (mq.textScaler.scale(1) - 1).clamp(0, 1);
    final h = checking ? 230.0 : room.clamp(228.0, 520.0);
    final front = _Face(
      child: Stack(
        children: [
          Positioned(
            top: 0,
            right: 0,
            left: 0,
            child: Align(
              alignment: Alignment.topRight,
              child: R.fresh(it)
                  ? Text(
                      t.newWord,
                      style: F.s(12.5, w: FontWeight.w800, c: th.acc),
                    )
                  : LevelLine(d),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  d.h,
                  style: F.s(
                    math.min(150, math.max(72, MediaQuery.sizeOf(context).width * (d.h.length > 2 ? .2 : .3))),
                    w: FontWeight.w500,
                    family: F.hz,
                    c: p.fg,
                    h: 1,
                  ),
                  locale: const Locale('zh', 'CN'),
                  textScaler: TextScaler.linear(th.fsd),
                ),
                const SizedBox(height: 10),
                Spk(
                  d.h,
                  size: 46,
                  onSpoken: () {
                    if (it.st == 'front') it.heard = true;
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final backFace = _Face(
      scroll: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // the word's picture (art_img.dart) on the back only: on the front it would give the meaning away
          if (ArtImg.hasWord(d)) ...[ArtImg.word(d, size: _artCard), const SizedBox(height: 10)],
          WordHead(d, hz: 56),
          const SizedBox(height: 8),
          WordBody(d, mean: 20),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedContainer(
          duration: motion(context, 260),
          curve: Curves.easeOutCubic,
          height: h,
          child: _Deck(
            behind: !checking && r.i + 1 < r.items.length && r.items[r.i + 1].k == 'card',
            child: CardSwipe(
              enabled: it.st == 'front',
              onLeft: () => app.runner.cardDont(it),
              onRight: () => app.runner.cardKnow(it),
              child: CardFlip(on: back, front: front, back: backFace),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _cardAct(context),
      ],
    );
  }

  Widget _cardAct(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final R = app.runner;
    if (it.st == 'front') {
      final row = Row(
        children: [
          Expanded(
            child: _BigBtn(t.fcDont, color: p.sky.badBg, fg: p.bad, onTap: () => R.cardDont(it)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _BigBtn(t.fcKnow, color: p.sky.okBg, fg: p.good, onTap: () => R.cardKnow(it)),
          ),
        ],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.fcHint,
            textAlign: TextAlign.center,
            style: F.s(15, c: p.soft, h: 1.35),
          ),
          const SizedBox(height: 12),
          row,
        ],
      );
    }
    if (it.st == 'check') {
      final c = it.check!;
      final tone = it.checkQ == 'cs';
      return Glass(
        radius: 24,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tone ? t.chkTone : t.chkMean,
              textAlign: TextAlign.center,
              style: F.s(13, w: FontWeight.w800, c: th.acc),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < (tone ? c.tones!.length : c.words!.length); i++) ...[
              if (i > 0) const SizedBox(height: 8),
              OptBtn(
                n: i + 1,
                label: Text(
                  tone ? pyOpt(c.tones![i]) : app.m1(c.words![i]),
                  style: F.s(15, w: FontWeight.w600, c: p.fg),
                ),
                onTap: () => R.cardCheck(it, i),
              ),
            ],
          ],
        ),
      );
    }
    final msg = switch (it.res) {
      'ok' => t.resOk,
      'over' => t.resOver,
      'no' => t.resNo,
      _ => t.resTrust,
    };
    final (bg, fg) = switch (it.res) {
      'ok' => (p.good.withValues(alpha: .13), p.good),
      'over' => (p.bad.withValues(alpha: .12), p.bad),
      _ => (p.fgA(.06), p.soft),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
            child: Rich(
              msg,
              style: F.s(13.5, w: FontWeight.w700, c: fg, h: 1.4),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (it.res == 'trust') ...[
              Expanded(
                child: _BigBtn(t.oops, color: p.sky.badBg, fg: p.bad, onTap: () => R.cardOops(it)),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: GoBtn(label: t.next, onTap: R.next, wide: true, icon: I.chevRight),
            ),
          ],
        ),
      ],
    );
  }
}

class _Face extends StatelessWidget {
  final Widget child;
  final bool scroll;
  const _Face({required this.child, this.scroll = false});
  @override
  Widget build(BuildContext context) => Glass(
    solid: true,
    radius: 32,
    padding: const EdgeInsets.all(22),
    // the back: centred in the card when it is short, scrolling when it is long (no empty half below the words)
    child: scroll
        ? LayoutBuilder(
            builder: (c, bc) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: bc.maxHeight),
                child: Align(alignment: Alignment.centerLeft, child: child),
              ),
            ),
          )
        : child,
  );
}

/// the card follows the finger sideways and tilts a little: let go far or fast to the right = I know it, to the left
/// = don't know (a tint and a word show which); otherwise it springs back
class CardSwipe extends StatefulWidget {
  final Widget child;
  final VoidCallback onLeft, onRight;
  final bool enabled;
  const CardSwipe({super.key, required this.child, required this.onLeft, required this.onRight, this.enabled = true});
  @override
  State<CardSwipe> createState() => _CardSwipeState();
}

class _CardSwipeState extends State<CardSwipe> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController.unbounded(vsync: this);
  bool _gone = false, _buzzed = false;

  @override
  void didUpdateWidget(CardSwipe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !oldWidget.enabled) {
      _gone = false;
      _buzzed = false;
      _a.value = 0;
    } else if (!widget.enabled && oldWidget.enabled && _a.value != 0) {
      _a.value = 0;
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  void _end(double v, double w) {
    if (_gone || !widget.enabled) return;
    final x = _a.value;
    final go = x.abs() > w * .26 || (v.abs() > 650 && (v.sign == x.sign || x.abs() < 12));
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!go) {
      if (still) {
        _a.value = 0;
      } else {
        _a.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 380, damping: 26), x, 0, v));
      }
      return;
    }
    _gone = true;
    Hx.snap();
    final right = x != 0 ? x > 0 : v > 0;
    if (still) {
      _a.value = 0;
      right ? widget.onRight() : widget.onLeft();
      return;
    }
    _a.animateTo(right ? w * 1.25 : -w * 1.25, duration: const Duration(milliseconds: 190), curve: Curves.easeIn).then((
      _,
    ) {
      if (!mounted) return;
      _a.value = 0;
      _gone = false;
      right ? widget.onRight() : widget.onLeft();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    final t = app.t;
    return LayoutBuilder(
      builder: (c, bc) {
        final w = math.max(1.0, bc.maxWidth);
        return GestureDetector(
          onHorizontalDragUpdate: (!widget.enabled || _gone) ? null : (d) => _a.value += d.delta.dx,
          onHorizontalDragEnd: (!widget.enabled || _gone) ? null : (d) => _end(d.velocity.pixelsPerSecond.dx, w),
          onHorizontalDragCancel: (!widget.enabled || _gone) ? null : () => _end(0, w),
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _a,
              child: widget.child,
              builder: (c, card) {
                final x = _a.value;
                final k = (x.abs() / (w * .26)).clamp(0.0, 1.0);
                final right = x > 0;
                if (k >= 1 && !_buzzed) {
                  _buzzed = true;
                  Hx.tick();
                } else if (k < 1) {
                  _buzzed = false;
                }
                return Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.identity()
                    ..translateByDouble(x, -7.0 * k, 0, 1)
                    ..rotateZ(x / w * .12),
                  child: Stack(
                    children: [
                      Positioned.fill(child: card!),
                      if (k > 0)
                        Positioned(
                          top: 22,
                          left: right ? 22 : null,
                          right: right ? null : 22,
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: k,
                              child: Transform.rotate(
                                angle: right ? -.14 : .14,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: right ? p.sky.okBg : p.sky.badBg,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    right ? t.fcTagKnow : t.fcTagDont,
                                    style: F.s(14, w: FontWeight.w700, c: right ? p.good : p.bad),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// the next card waiting under the top one (a little lower, a little smaller), as a deck
class _Deck extends StatelessWidget {
  final Widget child;
  final bool behind;
  const _Deck({required this.child, required this.behind});
  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      if (behind)
        Positioned.fill(
          child: IgnorePointer(
            child: Transform.translate(
              offset: const Offset(0, 10),
              child: Transform.scale(
                scale: .955,
                alignment: Alignment.bottomCenter,
                child: const Glass(solid: true, radius: 32, child: SizedBox.expand()),
              ),
            ),
          ),
        ),
      Positioned.fill(child: child),
    ],
  );
}

/// the card turns over (a crisp 3D turn around the vertical axis with subtle depth lift and parchment flip cue)
class CardFlip extends StatefulWidget {
  final bool on;
  final Widget front, back;
  const CardFlip({super.key, required this.on, required this.front, required this.back});
  @override
  State<CardFlip> createState() => _CardFlipState();
}

class _CardFlipState extends State<CardFlip> {
  @override
  void didUpdateWidget(CardFlip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.on != oldWidget.on) {
      app.playSfx('flip');
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: widget.on ? 1 : 0),
        duration: motion(context, 300),
        curve: Curves.easeOutCubic,
        builder: (c, v, _) {
          final showBack = v > .5;
          final a = v * math.pi;
          final lift = 1.0 + 0.03 * math.sin(a);
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 1 / 1400)
              ..scaleByDouble(lift, lift, 1.0, 1.0)
              ..rotateY(a),
            child: showBack
                ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: widget.back)
                : widget.front,
          );
        },
      ),
    );
  }
}

class _BigBtn extends StatelessWidget {
  final String label;
  final Color color, fg;
  final VoidCallback onTap;
  const _BigBtn(this.label, {required this.color, required this.fg, required this.onTap});
  // v14 (prototype .cb): a soft pill of its colour, 54 tall, the word in the colour's ink
  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    scale: .96,
    ripple: 999,
    rippleColor: fg,
    label: label,
    child: Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
      alignment: Alignment.center,
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: F.s(15.5, w: FontWeight.w600, c: fg),
      ),
    ),
  );
}

/// an answer option (v14, prototype): a paper row (or a tile of the 2×2 grid). Judged: the right one turns green with a
/// ring of light growing out of it and a 对 seal stamped on it when it was the learner's pick; the wrong pick turns
/// red, shakes and gets a 错 seal; the rest step back ([dim]).
class OptBtn extends StatefulWidget {
  final int n;
  final Widget label;
  final VoidCallback? onTap;
  final bool? state; // true right, false the wrong pick, null neutral
  final bool selected;
  final bool tile; // a square-ish tile of the 2×2 grid (hanzi, tones)
  final bool picked; // the learner's own pick (a light tap of the phone when it was right)
  final bool dim; // answered, and this one neither the pick nor the answer
  const OptBtn({
    super.key,
    required this.n,
    required this.label,
    this.onTap,
    this.state,
    this.selected = false,
    this.tile = false,
    this.picked = false,
    this.dim = false,
  });
  @override
  State<OptBtn> createState() => _OptBtnState();
}

class _OptBtnState extends State<OptBtn> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.state != null) _a.value = 1; // already judged: the mark stands
  }

  @override
  void didUpdateWidget(OptBtn o) {
    super.didUpdateWidget(o);
    if (o.state != null || widget.state == null) return;
    if (!widget.picked || MediaQuery.of(context).disableAnimations) {
      _a.value = 1;
    } else {
      _a.forward(from: 0);
    }
    if (widget.picked) {
      if (widget.state == true) {
        // the third right answer in a row: a little spin instead of the click (where the bar turns gold)
        final rc = app.runner.run?.recent ?? const <bool>[];
        final n = rc.length;
        final third = n >= 3 && rc[n - 1] && rc[n - 2] && rc[n - 3] && (n == 3 || !rc[n - 4]);
        (third ? Hx.streak : Hx.ok).play();
      } else {
        Hx.no();
      }
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final p = th.p;
    final s = p.sky;
    final state = widget.state;
    final Color? fill = state == true ? s.okBg : (state == false ? s.badBg : (widget.selected ? s.pc : null));
    final Color? border = state == true ? p.good : (state == false ? p.bad : null);
    final r = widget.tile ? 22.0 : 18.0;
    final stamp = state == null || !widget.picked ? null : _Stamp(ok: state, t: _a, size: widget.tile ? 32 : 40);
    final inkC = state == true ? p.good : (state == false ? p.bad : null);
    final label = inkC == null
        ? widget.label
        : DefaultTextStyle.merge(
            style: TextStyle(color: inkC, fontWeight: FontWeight.w600),
            child: widget.label,
          );
    final Widget content = widget.tile
        ? SizedBox(height: 84, child: Center(child: label))
        : ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 30),
            child: Row(
              children: [
                Expanded(child: label),
                if (stamp != null) const SizedBox(width: 44),
              ],
            ),
          );
    final body = Stack(
      clipBehavior: Clip.none,
      children: [
        // the ring of light round a right pick, growing out and fading (.9 s)
        if (state == true && widget.picked)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _a,
                builder: (c, _) {
                  final t = _a.value;
                  if (t <= 0 || t >= 1) return const SizedBox.shrink();
                  final e = Curves.easeOutCubic.transform(t);
                  return Transform.scale(
                    scale: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(r + 16 * e),
                        boxShadow: [
                          BoxShadow(
                            color: p.good.withValues(alpha: .5 * (1 - e)),
                            spreadRadius: 16 * e,
                            blurRadius: 0,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        Glass(
          solid: true,
          radius: r,
          color: fill,
          padding: widget.tile ? const EdgeInsets.all(10) : const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
          shadow: state == true && widget.picked
              ? sh([
                  BoxShadow(
                    color: p.good.withValues(alpha: .35),
                    offset: const Offset(0, 16),
                    blurRadius: 30,
                    spreadRadius: -14,
                  ),
                ])
              : null,
          child: content,
        ),
        if (border != null)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(r),
                  border: Border.all(color: border, width: 1.5, strokeAlign: BorderSide.strokeAlignInside),
                ),
              ),
            ),
          ),
        if (stamp != null)
          Positioned(
            right: widget.tile ? 8 : 10,
            top: widget.tile ? 8 : 0,
            bottom: widget.tile ? null : 0,
            child: Center(child: stamp),
          ),
      ],
    );
    final judgedHint = state == null ? null : (state ? app.t.ok : app.t.ng);
    return Semantics(
      liveRegion: widget.picked && state != null,
      hint: judgedHint,
      child: Press(
        onTap: widget.onTap,
        scale: .97,
        selected: widget.selected,
        child: RepaintBoundary(
          child: AnimatedOpacity(
            duration: motion(context, 300),
            opacity: widget.dim ? .45 : 1,
            child: AnimatedBuilder(
              animation: _a,
              child: body,
              builder: (c, child) {
                final t = (_a.value / .45).clamp(0.0, 1.0);
                if (widget.state != false || !widget.picked || t == 0 || t == 1) return child!;
                // the wrong pick shakes (.4 s)
                return Transform.translate(offset: Offset(7 * math.sin(t * math.pi * 3) * (1 - t), 0), child: child);
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// the seal stamped on a judged pick: 对 (green) or 错 (red), pressed down from big and turned, settling askew
class _Stamp extends StatelessWidget {
  final bool ok;
  final Animation<double> t;
  final double size;
  const _Stamp({required this.ok, required this.t, this.size = 40});
  @override
  Widget build(BuildContext context) {
    final seal = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: ok ? const Color(0xFF2F7A55) : const Color(0xFFB4321F),
        borderRadius: BorderRadius.circular(size * .2),
        border: Border.all(color: Colors.white.withValues(alpha: .4), width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        ok ? '对' : '错',
        textScaler: TextScaler.noScaling,
        style: F.s(size * .62, family: F.brush, c: const Color(0xFFF6F1EA), h: 1),
      ),
    );
    return AnimatedBuilder(
      animation: t,
      child: seal,
      builder: (c, child) {
        final v = (t.value / .5).clamp(0.0, 1.0);
        if (v >= 1) return Transform.rotate(angle: -.122, child: child);
        // 0 → .55: from ×2.1 at −22° down to ×.9 at −5°; then ×1 at −7°
        final double sc, an, op;
        if (v < .55) {
          final k = Curves.easeOut.transform(v / .55);
          sc = lerpD(2.1, .9, k);
          an = lerpD(-.384, -.087, k);
          op = k;
        } else {
          final k = Curves.easeOut.transform((v - .55) / .45);
          sc = lerpD(.9, 1, k);
          an = lerpD(-.087, -.122, k);
          op = 1;
        }
        return Opacity(
          opacity: op,
          child: Transform.rotate(
            angle: an,
            child: Transform.scale(scale: sc, child: child),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- a question
class _QView extends StatefulWidget {
  final Run r;
  final Item it;
  const _QView(this.r, this.it, {super.key});
  @override
  State<_QView> createState() => _QViewState();
}

class _QViewState extends State<_QView> {
  final _in = TextEditingController();
  final _focus = FocusNode();
  final _nextKey = GlobalKey();
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    final it = widget.it;
    if (it.q == 'l' && !it.heard && app.ttsOK && widget.r.mock == null) {
      it.heard = true;
      Timer(const Duration(milliseconds: 250), () {
        if (mounted && !it.done) speak(it.d.h);
      });
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _in.text;
    if (v.trim().isEmpty) return;
    app.runner.qTyped(widget.it, v);
  }

  @override
  Widget build(BuildContext context) {
    final R = app.runner;
    final it = widget.it;
    final r = widget.r;
    R.qPrepare(it);
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final q = it.q!;
    final ans = it.done && !r.exam;
    final ok = it.ok == true;
    // the prompt sits alone in its glass card; the answers come below it, near the thumb (typing and putting
    // pieces in order stay inside the card)
    if (q == 'u') return _speakQ(context, it);
    final card = <Widget>[];
    final below = <Widget>[];
    final aid = r.mock != null ? 'mock' : 'practice';
    card.add(qPrompt(context, it, aid: aid));
    if (q == 'wo') {
      card.add(const SizedBox(height: 14));
      card.add(OrderPad(it));
    } else if (q == 'p' || (q == 'wh' && it.typed)) {
      // typed pinyin; on the HSK simulation also the character for the pinyin (书写 根据拼音写汉字), typed with the
      // phone's own Chinese keyboard
      final hz = q == 'wh';
      card.add(const SizedBox(height: 14));
      if (it.done) {
        card.add(
          Glass(
            inner: true,
            radius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Text(
              it.typedText ?? '',
              textAlign: TextAlign.center,
              style: F
                  .s(18, w: FontWeight.w700, c: ok ? p.good : p.bad)
                  .copyWith(decoration: ok ? null : TextDecoration.lineThrough),
            ),
          ),
        );
      } else {
        if (!_focus.hasFocus) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !it.done) _focus.requestFocus();
          });
        }
        card.add(
          Row(
            children: [
              Expanded(
                child: Glass(
                  inner: true,
                  radius: 16,
                  child: TextField(
                    controller: _in,
                    focusNode: _focus,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    keyboardType: hz ? TextInputType.text : TextInputType.visiblePassword,
                    onSubmitted: (_) => _submit(),
                    style: F.s(18, w: FontWeight.w700, c: p.fg),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: hz ? t.hzPh : t.pyPh,
                      hintStyle: F.s(16, c: p.mute),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              MainBtn(
                t.pyCheck,
                onTap: _submit,
                radius: 16,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
              ),
            ],
          ),
        );
        card.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
            child: Rich(hz ? t.hzHelp : t.pyHelp, style: F.s(13.5, c: p.soft, h: 1.4)),
          ),
        );
        below.add(
          Press(
            onTap: () => R.qTyped(it, null),
            scale: .97,
            label: t.idk,
            child: DottedBox(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  t.idk,
                  textAlign: TextAlign.center,
                  style: F.s(15, w: FontWeight.w700, c: p.soft),
                ),
              ),
            ),
          ),
        );
      }
    } else {
      final n = q == 'lj' ? 2 : (it.words?.length ?? it.tones!.length);
      // hanzi and tones read best as big tiles in a 2×2 grid; meanings and sentences as rows
      final tile = n == 4 && !const ['m', 't', 'lt', 'lj'].contains(q);
      Widget opt(int i) => OptBtn(
        n: i + 1,
        tile: tile,
        label: tile
            ? qTileLabel(context, it, i, py: aid == 'mock' && app.lm.mockL <= 2)
            : qOptLabel(context, it, i, py: aid == 'mock' && app.lm.mockL <= 2),
        state: !ans ? null : (i == it.ans ? true : (i == it.pick ? false : null)),
        selected: r.exam && it.done && i == it.pick,
        picked: ans && i == it.pick,
        dim: ans && i != it.ans && i != it.pick,
        onTap: it.done ? null : () => R.qAnswer(it, i),
      );
      if (tile) {
        for (var i = 0; i < n; i += 2) {
          if (i > 0) below.add(const SizedBox(height: 10));
          below.add(
            Row(
              children: [
                Expanded(child: opt(i)),
                const SizedBox(width: 10),
                Expanded(child: opt(i + 1)),
              ],
            ),
          );
        }
      } else {
        for (var i = 0; i < n; i++) {
          if (i > 0) below.add(const SizedBox(height: 10));
          below.add(opt(i));
        }
      }
    }
    if (ans && !_shown) {
      _shown = true;
      _toEnd();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Glass(
          solid: true,
          radius: 32,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
          child: ConstrainedBox(
            // room for a big hanzi; a line of text gets a lower card (no empty half)
            constraints: BoxConstraints(
              minHeight: q == 'p' || q == 'wo' ? 0 : (const ['m', 's', 'l'].contains(q) ? 196 : 150),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: card,
            ),
          ),
        ),
        if (below.isNotEmpty) ...[const SizedBox(height: 16), ...below],
        if (ans) _feedback(context, it, ok),
      ],
    );
  }

  /// after an answer: scroll to the end, so Next sits above the tab bar (the page's bottom padding keeps it clear;
  /// ensureVisible would only bring it to the screen's edge, under the bar)
  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pos = Scrollable.maybeOf(context)?.position;
      if (pos == null || pos.maxScrollExtent <= pos.pixels) return;
      pos.animateTo(pos.maxScrollExtent, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    });
  }

  /// speaking: the word big in its card, the result under it, the microphone in the thumb zone; the first try is
  /// the answer, later tries only show
  Widget _speakQ(BuildContext context, Item it) {
    final p = Th.pal(context);
    final t = app.t;
    final d = it.d;
    final big = math.min(96.0, math.max(60.0, MediaQuery.sizeOf(context).width * .22));
    final ch = d.h.runes.map(String.fromCharCode).toList();
    return SpeakArea(
      target: d.h,
      onResult: (r) {
        app.runner.qSpoken(it, r);
        _toEnd();
      },
      top: (c, res, busy, heard) {
        // the pinyin, each syllable red when its hanzi was missed
        final py = res == null || ch.length != d.s.length
            ? Py(d, size: 18)
            : Text.rich(
                TextSpan(
                  children: [
                    for (var i = 0; i < d.s.length; i++)
                      TextSpan(
                        text: d.s[i],
                        style: TextStyle(color: res.ok[i] ? p.good : p.bad),
                      ),
                  ],
                ),
                style: F.s(18, w: FontWeight.w700, c: p.fg),
              );
        return Glass(
          solid: true,
          radius: 32,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 220),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  t.qSpeak,
                  textAlign: TextAlign.center,
                  style: F.s(15, c: p.soft),
                ),
                const SizedBox(height: 8),
                SpokenText(d.h, res?.ok, size: big),
                const SizedBox(height: 6),
                py,
                const SizedBox(height: 2),
                Text(
                  app.m1(d),
                  textAlign: TextAlign.center,
                  style: F.s(15, c: p.soft),
                ),
                if (busy) ...[
                  const SizedBox(height: 14),
                  Text(
                    heard.isEmpty ? t.spkListening : heard,
                    textAlign: TextAlign.center,
                    style: F.s(
                      heard.isEmpty ? 15 : 20,
                      w: FontWeight.w700,
                      c: p.soft,
                      family: heard.isEmpty ? F.ui : F.zh,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
      after: it.done
          ? KeyedSubtree(
              key: _nextKey,
              child: MainBtn(t.next, wide: true, radius: 28, big: true, onTap: app.runner.next),
            )
          : null,
    );
  }

  Widget _feedback(BuildContext context, Item it, bool ok) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final R = app.runner;
    final q = it.q;
    final picked = !ok && q != 's' && q != 'p' && q != 't' && it.words != null && (it.pick ?? -1) >= 0
        ? it.words![it.pick!]
        : null;
    final amb = q == 'c' && !ok && picked != null && !it.heard && R.ambLeft() > 0;
    // the options already show right and wrong; words are added only where the screen can't show it
    final note = <Widget>[
      if (q == 'p')
        Text(
          ok ? t.ok : t.ng,
          textAlign: TextAlign.center,
          style: F.s(17, w: FontWeight.w800, c: ok ? p.good : p.bad),
        ),
      if (q == 'p' && !ok) Center(child: Py(it.d, size: 18)),
      if (q == 'p' && !ok && it.timedOut)
        Text(
          t.pyToneless,
          textAlign: TextAlign.center,
          style: F.s(13.5, c: p.soft),
        ),
      if (q == 'p' && ok && it.alt is Word)
        Rich(
          t.pyAlt((it.alt as Word).h),
          style: F.s(13.5, c: p.soft),
          align: TextAlign.center,
        ),
      if (it.heard && q == 'c')
        Text(
          t.ambDone,
          textAlign: TextAlign.center,
          style: F.s(13.5, w: FontWeight.w700, c: p.soft),
        ),
      if (picked != null && !(it.heard && q == 'c'))
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${t.picked} '),
              TextSpan(
                text: picked.h,
                style: F.s(16, w: FontWeight.w900, family: F.hz, c: p.fg),
              ),
              TextSpan(text: ' ${picked.p} · ${app.m1(picked)}'),
            ],
          ),
          textAlign: TextAlign.center,
          style: F.s(13.5, c: p.soft),
        ),
      if (amb)
        Center(
          child: TextButton(
            onPressed: () => R.qAmbig(it),
            child: Text(
              t.ambBtn,
              style: F.s(14, w: FontWeight.w700, c: th.acc),
            ),
          ),
        ),
    ];
    final d = it.d;
    // the sentence shows the word at work (not for questions that were the sentence already)
    final showZ = d.z.isNotEmpty && const ['m', 'f', 's', 'l', 'p'].contains(q) && r.mock == null;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Paper(
        radius: 28,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  SoftPill(ok ? t.fbRight : t.fbNotYet, bg: ok ? p.sky.okBg : p.sky.badBg, ink: ok ? p.good : p.bad),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: d.h,
                            style: F.s(13, family: F.hz, w: FontWeight.w700, c: p.fg),
                          ),
                          TextSpan(text: ' ${t.fbMeans(app.m1(d))}'),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: F.s(12.5, c: p.soft),
                    ),
                  ),
                  if (app.canSpeak())
                    Press(
                      onTap: () => speak(d.h),
                      scale: .9,
                      label: t.listenAgain,
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Center(child: Icon2(I.speaker, size: 20, color: th.acc)),
                      ),
                    ),
                ],
              ),
            ),
            if (showZ) ...[
              const SizedBox(height: 10),
              _FbSentence(d: d),
              const SizedBox(height: 2),
              Text(app.tr(d), style: F.s(13, c: p.soft, h: 1.35)),
            ],
            if (note.isNotEmpty) ...[
              const SizedBox(height: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: note),
            ],
            const SizedBox(height: 14),
            KeyedSubtree(
              key: _nextKey,
              child: GoBtn(label: t.next, onTap: R.next, wide: true, icon: I.chevRight),
            ),
          ],
        ),
      ),
    );
  }

  Run get r => widget.r;
}

/// the feedback's sentence: the word in the theme's colour
class _FbSentence extends StatelessWidget {
  final Word d;
  const _FbSentence({required this.d});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final st = F.s(18, family: F.hz, w: FontWeight.w500, c: p.fg, h: 1.45);
    final i = d.z.indexOf(d.h);
    return Text.rich(
      TextSpan(
        children: i < 0
            ? [TextSpan(text: d.z)]
            : [
                TextSpan(text: d.z.substring(0, i)),
                TextSpan(
                  text: d.h,
                  style: st.copyWith(color: p.sky.primary, fontWeight: FontWeight.w700),
                ),
                TextSpan(text: d.z.substring(i + d.h.length)),
              ],
      ),
      style: st,
      locale: const Locale('zh', 'CN'),
    );
  }
}

/// an option's label: a meaning, a translation, tones, same/different or hanzi ([py]: with pinyin under it, as the
/// HSK 1–2 paper prints it)
Widget qOptLabel(BuildContext context, Item it, int i, {bool py = false}) {
  final p = Th.pal(context);
  final q = it.q;
  if (q == 'lj') {
    return Text(
      i == 0 ? app.t.jdSame : app.t.jdDiff,
      style: F.s(15, w: FontWeight.w700, c: p.fg),
    );
  }
  if (it.tones != null) {
    return Text(
      pyOpt(it.tones![i]),
      style: F.s(15, w: FontWeight.w700, c: p.fg),
    );
  }
  final o = it.words![i];
  if (q == 'm') return Text(app.m1(o), style: F.s(16, c: p.fg));
  if (q == 't' || q == 'lt') {
    return Text(
      app.tr(o),
      style: F.s(14, w: FontWeight.w600, c: p.fg, h: 1.4),
    );
  }
  final hz = Text(
    o.h,
    style: F.s(20, w: FontWeight.w600, family: F.hz, c: p.fg),
    locale: const Locale('zh', 'CN'),
  );
  if (!py || q == 'wh' || q == 'l') return hz;
  return Row(
    children: [
      hz,
      const SizedBox(width: 10),
      Text(o.p, style: F.s(13, c: p.soft)),
    ],
  );
}

/// an option as a tile of the 2×2 grid: big hanzi (pinyin under it when asked) or big tone marks
Widget qTileLabel(BuildContext context, Item it, int i, {bool py = false}) {
  final p = Th.pal(context);
  if (it.tones != null) {
    final syl = it.tones![i];
    final tn = syl.length == 1 ? tone(syl.first) : 0;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            pyOpt(syl),
            style: F.s(28, w: FontWeight.w800, c: p.fg, h: 1.1),
          ),
          if (tn > 0)
            Text(
              tn == 5 ? app.t.toneNeutral : app.t.toneN(tn),
              style: F.s(13, w: FontWeight.w600, c: p.soft),
            ),
        ],
      ),
    );
  }
  final o = it.words![i];
  final hz = Text(
    o.h,
    maxLines: 1,
    style: F.s(28, w: FontWeight.w600, family: F.hz, c: p.fg, h: 1.1),
    locale: const Locale('zh', 'CN'),
  );
  return FittedBox(
    fit: BoxFit.scaleDown,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        hz,
        if (py && it.q != 'wh' && it.q != 'l') Text(o.p, style: F.s(13, c: p.soft)),
      ],
    ),
  );
}

/// a question's prompt (shared by Quiz, the session, the placement test, the tribulation and the HSK simulation);
/// [aid]: practice, test or mock (how much a sentence gap is helped, see [clozeAid])
Widget qPrompt(BuildContext context, Item it, {String aid = 'practice'}) {
  final d = it.d;
  final q = it.q!;
  final th = Th.of(context);
  final p = th.p;
  final t = app.t;
  final big = math.min(80.0, math.max(56.0, MediaQuery.sizeOf(context).width * .185));
  Widget lead(String s) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      s,
      textAlign: TextAlign.center,
      style: F.s(13.5, c: p.soft),
    ),
  );
  Widget rest() {
    final m = app.m(d).split(';').skip(1).map((x) => x.trim()).where((x) => x.isNotEmpty).join('; ');
    return m.isEmpty
        ? const SizedBox.shrink()
        : Text(
            m,
            textAlign: TextAlign.center,
            style: F.s(12.5, c: p.soft, style: app.lang == 'th' ? FontStyle.normal : FontStyle.italic),
          );
  }

  Widget m1() => Text(
    app.m1(d),
    textAlign: TextAlign.center,
    style: F.s(22, w: FontWeight.w800, c: p.fg),
  );
  final c = <Widget>[];
  // placement: read the hanzi (type its pinyin; then, for pm, pick its meaning)
  if (aid == 'pt' && (q == 'p' || q == 'pm')) {
    c.addAll([
      lead(t.ptRead),
      Center(
        child: Hz(d, size: big, weight: FontWeight.w900, family: F.hz),
      ),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: c);
  }
  switch (q) {
    case 'p':
      c.addAll([lead(t.qPy), m1(), rest()]);
      if (it.d.z.contains(it.d.h)) {
        c.add(
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Center(child: ExampleText(d, gap: true)),
          ),
        );
      }
    case 't':
      c.addAll([
        lead(t.qTrans),
        Center(child: ExampleText(d, size: 24)),
        if (aid == 'mock' ? app.lm.mockL <= 2 : d.l <= 3) Center(child: ZpText(d, plainWord: true)),
      ]);
    case 'ls' || 'lt':
      c.addAll([lead(q == 'ls' ? t.qHeard : t.qHeardT), Center(child: _Play(it, d.z))]);
    case 'lj':
      final x = it.words?.first ?? d;
      c.addAll([
        lead(t.qJudge),
        Center(child: _Play(it, d.z)),
        const SizedBox(height: 10),
        Center(child: ExampleText(d, size: 20, fill: x.h, plainFill: true)),
        if (d.l <= 2) Center(child: ZpText(d, fill: x.p)),
      ]);
    case 'wh':
      c.addAll([lead(t.qPyHz), Center(child: ExampleText(d, size: 20, fill: '（${d.p}）'))]);
    case 'wo':
      c.add(lead(t.qOrder));
    case 'm':
      c.addAll([
        lead(t.qMean),
        Center(
          child: WriteIn(
            child: Hz(d, size: big, weight: FontWeight.w500, family: F.hz),
          ),
        ),
      ]);
    case 'f':
      c.addAll([lead(t.qHz), m1(), rest()]);
    case 's':
      c.addAll([
        lead(t.qTone),
        Center(
          child: WriteIn(
            child: Text(
              d.h,
              style: F.s(big, w: FontWeight.w500, family: F.hz, c: p.fg, h: 1.1),
              locale: const Locale('zh', 'CN'),
            ),
          ),
        ),
        Text(
          app.m1(d),
          textAlign: TextAlign.center,
          style: F.s(12.5, c: p.soft, style: app.lang == 'th' ? FontStyle.normal : FontStyle.italic),
        ),
      ]);
    case 'l':
      c.addAll([lead(t.qListen), Center(child: aid == 'mock' ? _Play(it, d.h) : Spk(d.h, size: 76))]);
    case 'lm':
      c.addAll([lead(t.ptListenM), Center(child: Spk(d.h, size: 76))]);
    default:
      final help = clozeAid(d, aid);
      c.addAll([
        lead(t.qCloze),
        Center(child: ExampleText(d, size: 24, gap: true)),
        if (help.py) Center(child: ZpText(d, gap: true)),
        if (help.tr || (it.hint && !it.done))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              app.tr(d),
              textAlign: TextAlign.center,
              style: F.s(13.5, c: p.soft, h: 1.4),
            ),
          )
        else if (aid == 'practice' && !it.done)
          Center(
            child: TextButton(
              onPressed: () {
                it.hint = true;
                app.changed();
              },
              child: Text(
                t.showTr,
                style: F.s(13, w: FontWeight.w700, c: th.acc),
              ),
            ),
          ),
      ]);
  }
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: c);
}

/// the simulation's listening: the sentence plays by itself, and once more on a tap (twice in all, like the paper)
class _Play extends StatefulWidget {
  final Item it;
  final String text;
  const _Play(this.it, this.text);
  @override
  State<_Play> createState() => _PlayState();
}

class _PlayState extends State<_Play> {
  String? _uttId;
  bool _speaking = false;
  Timer? _auto;

  @override
  void initState() {
    super.initState();
    app.activeTts.addListener(_onTts);
    final it = widget.it;
    if (it.plays == 0 && app.ttsOK) {
      _auto = Timer(const Duration(milliseconds: 300), () {
        if (mounted && !it.done && it.plays == 0 && app.ttsOK) _play();
      });
    }
  }

  void _onTts() {
    if (!mounted) return;
    final active = _uttId != null && app.activeTts.value == _uttId;
    if (_speaking && !active) {
      setState(() {
        _speaking = false;
        _uttId = null;
      });
    }
  }

  void _play() {
    final it = widget.it;
    if (_speaking || it.plays >= 2 || it.done || !app.ttsOK) return;
    final id = 'mock_${it.hashCode}_${it.plays + 1}';
    setState(() {
      it.plays++;
      _uttId = id;
      _speaking = true;
    });
    speak(widget.text, id: id);
  }

  @override
  void dispose() {
    _auto?.cancel();
    app.activeTts.removeListener(_onTts);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final it = widget.it;
    final left = math.max(0, 2 - it.plays);
    final on = left > 0 && !it.done && app.ttsOK && !_speaking;
    final lbl = !app.ttsOK ? t.ttsNo : (left > 0 ? t.playN(left) : t.playDone);
    return Column(
      children: [
        Press(
          onTap: on ? _play : null,
          scale: .9,
          label: lbl,
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: th.acc.withValues(alpha: _speaking ? .26 : (on ? .15 : .07)),
            ),
            child: Center(child: Icon2(I.speaker, size: 36, color: (on || _speaking) ? th.acc : p.mute)),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          lbl,
          textAlign: TextAlign.center,
          style: F.s(12.5, w: FontWeight.w700, c: (on || _speaking) ? p.soft : p.mute),
        ),
      ],
    );
  }
}

/// sentence building: tap the pieces in order; a placed piece goes back on a tap
/// sentence building: tap the pieces in order; [onDone] gets the order (the runner judges it when there is none)
class OrderPad extends StatefulWidget {
  final Item it;
  final void Function(List<String> order)? onDone;
  const OrderPad(this.it, {super.key, this.onDone});
  @override
  State<OrderPad> createState() => _OrderState();
}

class _OrderState extends State<OrderPad> {
  final List<int> _pick = [];

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final it = widget.it;
    final parts = it.parts ?? const <String>[];
    final end = _endPunctRe.firstMatch(it.d.z.trim())?.group(0) ?? '';
    final hz = F.s(19, w: FontWeight.w800, family: F.zh, c: p.fg);
    Widget piece(String s, VoidCallback? onTap, {bool placed = false}) => Press(
      onTap: onTap,
      scale: .94,
      label: s,
      child: Tile(
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        child: Text(
          s,
          style: placed ? hz.copyWith(color: th.acc) : hz,
          locale: const Locale('zh', 'CN'),
        ),
      ),
    );
    final done = _pick.length == parts.length && parts.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // the sentence so far
        Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.line, width: 1.5)),
          ),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (var k = 0; k < _pick.length; k++)
                piece(parts[_pick[k]], it.done ? null : () => setState(() => _pick.removeAt(k)), placed: true),
              if (done && end.isNotEmpty) Text(end, style: hz),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // the pieces left
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (var k = 0; k < parts.length; k++)
              if (!_pick.contains(k)) piece(parts[k], it.done ? null : () => setState(() => _pick.add(k))),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: GhostBtn(
                t.orderClear,
                wide: true,
                onTap: _pick.isEmpty || it.done ? null : () => setState(_pick.clear),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: MainBtn(
                t.orderDone,
                wide: true,
                radius: 16,
                onTap: done && !it.done
                    ? () => (widget.onDone ?? (o) => app.runner.qOrder(it, o))([for (final k in _pick) parts[k]])
                    : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// a dashed outline (the "Don't know" button)
class DottedBox extends StatelessWidget {
  final Widget child;
  const DottedBox({super.key, required this.child});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _Dash(Th.pal(context).line), child: child);
}

class _Dash extends CustomPainter {
  final Color c;
  _Dash(this.c);
  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(14)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = c;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dash o) => o.c != c;
}

// ---------------------------------------------------------------- the end of a run
/// v14 · hidup: the end of a round, measured: the score ring sweeps, a 好 seal lands on a good round, how it went
/// against the last round of the same kind and how long it took, what grew, what to repeat; then one tap for the
/// misses again or another round
class _Summary extends StatefulWidget {
  final Run r;
  const _Summary(this.r);
  @override
  State<_Summary> createState() => _SummaryState();
}

class _SummaryState extends State<_Summary> {
  final _upKey = GlobalKey();
  bool _flown = false;

  /// the words that grew fly into the Soul Sea seal once the ring has filled
  void _fly(List<String> hanzi) {
    if (_flown || hanzi.isEmpty) return;
    _flown = true;
    Future.delayed(const Duration(milliseconds: 950), () {
      if (!mounted) return;
      final b = _upKey.currentContext?.findRenderObject() as RenderBox?;
      if (b == null || !b.attached || !b.hasSize) return;
      final p = Th.of(context).p;
      SealFlight.fly(context, from: b.localToGlobal(Offset.zero) & b.size, hanzi: hanzi, ink: p.fg, paper: p.cardC);
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final R = app.runner;
    R.close();
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final n = r.tot, ok = r.ok;
    final pct = n > 0 ? (ok / n * 100).round() : 0;
    final grown = [
      for (final e in r.before.entries)
        if (app.vocab.idx[e.key] case final d? when app.lvl(d) > math.max(e.value, 0)) d.h,
    ];
    final up = grown.length;
    if (up > 0) _fly(grown);
    final wrong = r.wrong.values.toList();
    final seen = <String>{};
    final pairs = r.conf
        .where((c) {
          final k = c.$1.compareTo(c.$2) < 0 ? '${c.$1}${c.$2}' : '${c.$2}${c.$1}';
          return seen.add(k);
        })
        .take(3)
        .toList();
    final kind = r.quick ? 'quick' : r.mode;
    final notes = <String>[];
    if (r.over > 0) notes.add(t.sumOver(r.over));
    final secs = (((r.t1 ?? nowMs()) - r.t0) / 1000).round();
    final good = n > 0 && pct >= 80;
    final ringC = good ? p.good : th.acc;
    final prev = r.prevPct;
    final delta = prev == null || n == 0 ? null : pct - prev;
    final quizLike = r.mode == 'quiz' || r.mode == 'card';
    final more = r.mode == 'card' ? app.cN : app.qN;

    Widget tile(String label, int v, Pastel tone, {Key? key}) {
      final (bg, ink) = pastelOf(p, tone);
      return Expanded(
        child: Container(
          key: key,
          constraints: const BoxConstraints(minHeight: 70),
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: F.s(12, c: ink),
              ),
              const SizedBox(height: 4),
              RollNum(
                v,
                style: F.s(26, w: FontWeight.w300, c: p.fg, feat: F.tab, ls: -.5),
              ),
            ],
          ),
        ),
      );
    }

    void again() => R.redoMissed(r);
    void another() {
      if (r.quick) {
        app.sessionQuick = false;
      } else if (r.mode == 'session') {
        app.sessionExtra = true;
      }
      R.reset();
      app.changed();
    }

    return Paper(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Row(
                children: [
                  ResultRing(
                    value: n == 0 ? 0 : ok / n,
                    color: ringC,
                    size: 118,
                    child: n == 0
                        ? Text(
                            '好',
                            style: F.s(40, family: F.hz, w: FontWeight.w700, c: p.fg),
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              RollNum(
                                ok,
                                format: (v) => '$v',
                                style: F.s(36, w: FontWeight.w300, c: p.fg, feat: F.tab, ls: -1, h: 1),
                              ),
                              Text(
                                '/ $n',
                                style: F.s(12.5, c: p.soft, feat: F.tab),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          L10.text(t.sumT[kind]),
                          style: F.s(22, family: F.news, w: FontWeight.w500, c: p.fg, h: 1.15),
                        ),
                        if (n > 0) ...[
                          const SizedBox(height: 6),
                          RollNum(
                            pct,
                            format: (v) => '$v%',
                            style: F.s(15, w: FontWeight.w700, c: ringC, feat: F.tab),
                          ),
                          if (delta != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                delta > 0
                                    ? '↑ ${t.sumDeltaUp(delta)}'
                                    : (delta < 0 ? '↓ ${t.sumDeltaDown(-delta)}' : t.sumDeltaSame),
                                style: F.s(12.5, w: FontWeight.w600, c: delta > 0 ? p.good : p.soft),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              t.sumTime(_mmss(secs)),
                              style: F.s(12.5, c: p.soft, feat: F.tab),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (good) const Positioned(right: -4, top: -6, child: Stamp(child: GoodSeal())),
            ],
          ),
          if (n > 0) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                tile(t.sumUp, up, Pastel.mint, key: _upKey),
                const SizedBox(width: 8),
                tile(t.sumCombo, r.bestCombo, Pastel.pea),
                const SizedBox(width: 8),
                tile(t.sumAgain, wrong.length, Pastel.lav),
              ],
            ),
          ] else
            _Note(t.sumEmpty),
          for (final x in notes) _Note(x),
          for (final x in r.notes) _Note(x, accent: true),
          if (pairs.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(t.sumConf, style: F.s(12.5, c: p.soft)),
                for (final (a, b) in pairs) SoftPill('${app.vocab.idx[a]?.h ?? ''} ↔ ${app.vocab.idx[b]?.h ?? ''}'),
              ],
            ),
          ],
          if (wrong.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              t.sumWrong,
              style: F.s(12.5, w: FontWeight.w600, c: p.soft),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final d in wrong.take(12)) WordChip(w: d, short: true)]),
          ],
          const SizedBox(height: 14),
          LaoshiClosingStrip(ok: ok, total: n, bct: false),
          const SizedBox(height: 14),
          if (quizLike && wrong.isNotEmpty) ...[
            GoBtn(label: t.sumAgainN(wrong.length), wide: true, icon: I.chevRight, onTap: again),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Tonal(label: t.sumMoreN(more), onTap: another),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Tonal(label: t.sumHome, onTap: () => app.go('home')),
                ),
              ],
            ),
          ] else ...[
            GoBtn(
              label: quizLike
                  ? t.sumMoreN(more)
                  : (r.quick ? t.quickMore : (r.mode == 'session' ? t.sumSessionMore : t.sumMore)),
              wide: true,
              icon: I.chevRight,
              onTap: another,
            ),
            const SizedBox(height: 10),
            Tonal(label: t.sumHome, onTap: () => app.go('home')),
          ],
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  final bool accent;
  const _Note(this.text, {this.accent = false});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    // a short line sits centred, a paragraph reads from the left
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        width: double.infinity,
        child: Rich(
          text,
          style: F.s(14.5, c: accent ? p.fg : p.soft, h: 1.45),
          align: plainText(text).length > 72 ? TextAlign.start : TextAlign.center,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- rest (调息)
class _BreakView extends StatefulWidget {
  final Run r;
  const _BreakView(this.r);
  @override
  State<_BreakView> createState() => _BreakViewState();
}

class _BreakViewState extends State<_BreakView> with SingleTickerProviderStateMixin {
  late final AnimationController _b = AnimationController(vsync: this, duration: const Duration(seconds: 8));
  Timer? _sec;

  @override
  void initState() {
    super.initState();
    // the countdown redraws only this view, once a second
    _sec = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.r.brk?.end != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _sec?.cancel();
    _b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final t = app.t;
    final R = app.runner;
    final b = widget.r.brk!;
    final f = b.f;
    final left = b.end != null ? math.max(0, ((b.end! - nowMs()) / 1000).ceil()) : 300;
    final done = b.end != null && left <= 0;
    if (b.end != null && !done && !MediaQuery.of(context).disableAnimations) {
      if (!_b.isAnimating) _b.repeat();
    } else {
      _b.stop();
    }
    final why = f['k'] == 'acc' ? t.brAcc(f['a'], f['b']) : (f['k'] == 'slow' ? t.brSlow : t.brTime(f['m']));
    final still = MediaQuery.of(context).disableAnimations;
    return Glass(
      solid: true,
      radius: 30,
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '调息',
            textAlign: TextAlign.center,
            style: F.s(52, w: FontWeight.w900, family: F.hz, c: p.t(4)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              b.end != null ? (done ? t.brDone : t.brT2) : t.brT,
              textAlign: TextAlign.center,
              style: F.s(18, w: FontWeight.w800, c: p.fg),
            ),
          ),
          if (b.end != null) ...[
            if (!done)
              RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _b,
                  builder: (c, _) {
                    final inhale = still ? true : _b.value < .5;
                    final v = inhale
                        ? Curves.easeInOut.transform(_b.value * 2)
                        : Curves.easeInOut.transform(2 - _b.value * 2);
                    return Column(
                      children: [
                        Center(
                          child: Transform.scale(
                            scale: still ? .82 : .62 + .38 * v,
                            child: Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [p.elWater.withValues(alpha: .42), p.elWater.withValues(alpha: .08)],
                                  stops: const [0, .72],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Text(
                          _mmss(left),
                          textAlign: TextAlign.center,
                          style: F.s(24, w: FontWeight.w800, c: p.fg, feat: F.tab),
                        ),
                        Text(
                          inhale ? t.brIn : t.brOut,
                          textAlign: TextAlign.center,
                          style: F.s(13.5, w: FontWeight.w700, c: p.soft),
                        ),
                      ],
                    );
                  },
                ),
              )
            else
              Text(
                _mmss(left),
                textAlign: TextAlign.center,
                style: F.s(24, w: FontWeight.w800, c: p.fg, feat: F.tab),
              ),
            if (!done) _Note(t.brHow),
          ] else ...[
            _Note(why),
            _Note(t.brWhy),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: GhostBtn(t.brStop, wide: true, fontSize: 13, onTap: () => R.breakEnd(true))),
              if (b.end == null) ...[
                const SizedBox(width: 8),
                Expanded(child: GhostBtn(t.brGo, wide: true, fontSize: 13, onTap: R.breakStart)),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: MainBtn(
                  b.end != null ? t.brCont : t.brSkip,
                  wide: true,
                  radius: 16,
                  fontSize: 13,
                  onTap: () => R.breakEnd(false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- HSK simulation
/// the first page of a simulation: which HSK level (1-6), or which BCT paper (A / B)
class _MockPick extends StatelessWidget {
  const _MockPick();
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final bct = app.mockPick == 'bct';
    final now = math.min(app.lm.realm() == 0 ? 1 : app.lm.realm(), 6);
    void pick(VoidCallback f) {
      f();
      app.mockPick = '';
      app.runner.reset();
      app.changed();
    }

    Widget big(String top, String sub, VoidCallback onTap, {bool mark = false}) => Press(
      onTap: onTap,
      label: '$top. $sub',
      child: Glass(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            Text(
              top,
              style: F.s(24, w: FontWeight.w900, c: th.acc),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(sub, style: F.s(14, c: p.soft, h: 1.35)),
            ),
          ],
        ),
      ),
    );

    Widget lvl(int l) {
      final on = l == now;
      return Expanded(
        child: Press(
          onTap: () {
            // levels the written bank covers sit the real paper (ui/paper.dart)
            if (paperPlan.containsKey(l)) {
              app.setLevel(l);
              app.startPaper(l);
              return;
            }
            pick(() => app.setLevel(l));
          },
          label: 'HSK $l${on ? ', ${t.mkPickNow}' : ''}',
          selected: on,
          child: Tile(
            radius: 22,
            color: on ? th.acc.withValues(alpha: .14) : null,
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'HSK',
                  style: F.s(12.5, w: FontWeight.w800, c: on ? th.acc : p.mute, ls: 1),
                ),
                Text(
                  '$l',
                  style: F.s(34, w: FontWeight.w900, c: on ? th.acc : p.fg, feat: F.tab),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    on ? t.mkPickNow : ' ',
                    maxLines: 1,
                    style: F.s(11.5, w: FontWeight.w700, c: th.acc),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final words = app.lm.bct?.words.length ?? 0;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 10,
        16,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Capsule(title: bct ? t.exBct : t.exHsk),
              const SizedBox(height: 18),
              Text(
                bct ? t.mkPickBct : t.mkPickHsk,
                style: F.s(24, w: FontWeight.w800, c: p.fg, ls: -.3, h: 1.2),
              ),
              if (!bct) ...[const SizedBox(height: 6), Text(t.mkPickHskD, style: F.s(14, c: p.soft, h: 1.4))],
              const SizedBox(height: 18),
              if (!bct) ...[
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [lvl(1), const SizedBox(width: 10), lvl(2), const SizedBox(width: 10), lvl(3)],
                  ),
                ),
                const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [lvl(4), const SizedBox(width: 10), lvl(5), const SizedBox(width: 10), lvl(6)],
                  ),
                ),
              ] else ...[
                if ((app.lm.bct?.of('a').length ?? 0) >= 70)
                  big(
                    'A',
                    t.mkPickBctA,
                    // the written BCT paper (ui/paper.dart) where the bank has it, else the older word-built one
                    () => paperPlan.containsKey(101) ? app.startPaper(101) : pick(() {
                      app.mockBook = 'a';
                      app.mockSec = null;
                    }),
                  ),
                if ((app.lm.bct?.of('b').length ?? 0) >= 150) ...[
                  const SizedBox(height: 10),
                  big(
                    'B',
                    t.mkPickBctB,
                    // the written BCT paper (ui/paper.dart) where the bank has it, else the older word-built one
                    () => paperPlan.containsKey(102) ? app.startPaper(102) : pick(() {
                      app.mockBook = 'b';
                      app.mockSec = null;
                    }),
                  ),
                ],
                if (words > 0) ...[
                  const SizedBox(height: 18),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GhostBtn(
                      t.mkPickWords(app.fmt(words)),
                      fontSize: 13.5,
                      onTap: () => openBctWords(context, 'a'),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MockIntro extends StatelessWidget {
  final Run r;
  const _MockIntro(this.r);
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final m = r.mock!.m;
    final prev = app.lm.mocks.where((x) => x[1] == m.L).toList();
    final bct = m.book.isNotEmpty;
    Widget secChip(String? k, String label) {
      final on = app.mockSec == k;
      return Press(
        onTap: () => app.runner.mockSection(k),
        scale: .96,
        selected: on,
        label: label,
        child: Tile(
          radius: 14,
          color: on ? th.acc.withValues(alpha: .14) : null,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: F.s(13.5, w: FontWeight.w800, c: on ? th.acc : p.fg),
          ),
        ),
      );
    }

    ({int n, int min}) size(bool short) {
      final pp = bct ? LM.bctPaper[m.L]! : paperShape(math.min(m.L, 6));
      var n = 0, sec = 0;
      for (var i = 0; i < 3; i++) {
        var k = pp.n[i], s = pp.min[i] * 60;
        if (k == 0 || (i == 0 && m.skipped)) continue;
        if (bct && app.mockSec != null && LM.mockSections[i] != app.mockSec) continue;
        if (short) {
          final j = math.max(3, (k / 3).round());
          s = math.max(180, (s * j / k / 60).round() * 60);
          k = j;
        }
        n += k;
        sec += s;
      }
      return (n: n, min: (sec / 60).round());
    }

    Widget len(bool short) {
      final z = size(short), on = m.short == short;
      return Expanded(
        child: Press(
          onTap: () => app.runner.mockLength(short),
          scale: .96,
          selected: on,
          label: '${short ? t.mkLenShort : t.mkLenFull}, ${t.mkRows(z.n, z.min)}',
          child: Tile(
            radius: 16,
            color: on ? th.acc.withValues(alpha: .14) : null,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Column(
              children: [
                Text(
                  short ? t.mkLenShort : t.mkLenFull,
                  style: F.s(14, w: FontWeight.w800, c: on ? th.acc : p.fg),
                ),
                Text(
                  t.mkRows(z.n, z.min),
                  textAlign: TextAlign.center,
                  style: F.s(12.5, c: p.soft),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Glass(
      solid: true,
      radius: 30,
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            bct ? '商务汉语' : '模拟考试',
            textAlign: TextAlign.center,
            style: F.s(15, w: FontWeight.w900, family: F.hz, c: p.gold, ls: 2),
          ),
          const SizedBox(height: 6),
          Text(
            bct ? t.mkBctT(m.book.toUpperCase()) : t.mkIntroT(m.L),
            textAlign: TextAlign.center,
            style: F.s(18, w: FontWeight.w800, c: p.fg),
          ),
          _Note(bct ? t.mkBctIntro : t.mkIntro),
          const SizedBox(height: 4),
          Row(children: [len(false), const SizedBox(width: 8), len(true)]),
          if (bct) ...[
            const SizedBox(height: 10),
            Text(
              t.mkBctSecL,
              style: F.s(12.5, w: FontWeight.w800, c: p.mute),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                secChip(null, t.mkBctSecAll),
                for (final k in LM.mockSections) secChip(k, L10.text(t.partN[k])),
              ],
            ),
          ],
          const SizedBox(height: 6),
          for (final pp in m.parts) ...[
            const SizedBox(height: 7),
            Row(
              children: [
                _Seal(partHz[pp.k]!.$1.substring(0, 1)),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${partHz[pp.k]!.$1} ${L10.text(t.partN[pp.k])}',
                        style: F.s(14, w: FontWeight.w700, c: p.fg),
                      ),
                      Text(t.mkRows(pp.n, (pp.sec / 60).round()), style: F.s(13.5, c: p.soft)),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          _Rules([
            '${t.mkTime((m.sec / 60).round())} · ${t.mkPass(m.parts.length * 60, m.parts.length * 100)}',
            if (!bct && m.L >= 5 && m.parts.any((x) => x.k == 'write')) t.mkWriteNote,
            if (m.skipped) t.mkNoTts,
            if (prev.isNotEmpty) t.mkLast(prev.last[2], prev.last[3], app.dateS(app.tDate(prev.last[0] as num))),
            bct ? t.mkBctNote : t.mkNote,
          ]),
          const SizedBox(height: 14),
          MainBtn(t.mkStart, wide: true, radius: 16, onTap: app.runner.mockStart),
        ],
      ),
    );
  }
}

class _Seal extends StatelessWidget {
  final String hz;
  const _Seal(this.hz);
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final c = th.acc;
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.withValues(alpha: .5), width: 1.5),
      ),
      child: Text(
        hz,
        style: F.s(17, w: FontWeight.w900, family: F.hz, c: c),
      ),
    );
  }
}

/// the rules of a test in one quiet box
class _Rules extends StatelessWidget {
  final List<String> lines;
  const _Rules(this.lines);
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    return Tile(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < lines.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
              child: Text(
                lines[i],
                style: F.s(
                  i == 0 ? 14.5 : 13.5,
                  w: i == 0 ? FontWeight.w700 : FontWeight.w400,
                  c: i == 0 ? p.fg : p.soft,
                  h: 1.45,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MockPart extends StatelessWidget {
  final Run r;
  final String k;
  const _MockPart(this.r, this.k);
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final t = app.t;
    final m = r.mock!;
    final i = m.m.parts.indexWhere((x) => x.k == k);
    final pp = m.m.parts[i];
    return Glass(
      solid: true,
      radius: 30,
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            partHz[k]!.$1,
            textAlign: TextAlign.center,
            style: F.s(56, w: FontWeight.w900, family: F.hz, c: p.t(1)),
          ),
          Text(
            partHz[k]!.$2,
            textAlign: TextAlign.center,
            style: F.s(14, c: p.soft),
          ),
          const SizedBox(height: 8),
          Text(
            '${t.mkPartT(i + 1, m.m.parts.length)} · ${L10.text(t.partN[k])}',
            textAlign: TextAlign.center,
            style: F.s(18, w: FontWeight.w800, c: p.fg),
          ),
          _Note(L10.text((m.m.book.isNotEmpty ? t.mkBctPartD : t.mkPartD)[k], [pp.n])),
          _Note(t.mkTime((pp.sec / 60).round())),
          const SizedBox(height: 10),
          MainBtn(t.mkPartGo, wide: true, radius: 16, onTap: () => app.runner.mockPart(k)),
        ],
      ),
    );
  }
}

class _MockResult extends StatelessWidget {
  final Run r;
  const _MockResult(this.r);
  @override
  Widget build(BuildContext context) {
    final R = app.runner;
    R.mockFinish();
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final m = r.mock!;
    final res = m.r!;
    final pass = res.pass;
    final vc = pass ? p.good : p.bad;
    var no = 0;
    final hist = app.lm.mocks.where((x) => x[1] == m.m.L).toList();
    final h6 = hist.length > 6 ? hist.sublist(hist.length - 6) : hist;
    return Glass(
      solid: true,
      radius: 30,
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            m.m.book.isNotEmpty ? '商务汉语 · BCT ${m.m.book.toUpperCase()}' : '模拟考试 · HSK ${m.m.L}',
            textAlign: TextAlign.center,
            style: F.s(14, w: FontWeight.w900, family: F.hz, c: p.gold, ls: 1),
          ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${res.total}',
                  style: F.s(52, w: FontWeight.w800, c: vc, feat: F.tab),
                ),
                TextSpan(
                  text: '/${res.max}',
                  style: F.s(18, c: p.soft),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          Text(
            pass ? t.mkPassY : t.mkPassN,
            textAlign: TextAlign.center,
            style: F.s(16, w: FontWeight.w800, c: vc),
          ),
          _Note(
            '${t.mkNeed(res.need, res.max)} · ${t.mkUsed(_mmss(m.used), _mmss(m.m.sec))}${r.timeUp ? ' · ${t.timeUp}' : ''}',
          ),
          for (final pp in res.parts) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Flexible(
                  flex: 3,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: partHz[pp.k]!.$1,
                          style: F.s(14, w: FontWeight.w900, family: F.hz),
                        ),
                        TextSpan(text: ' ${L10.text(t.partN[pp.k])}'),
                      ],
                    ),
                    style: F.s(13, c: p.fg),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(flex: 4, child: StackBar([(pp.score / 100, pp.score >= 60 ? p.good : p.bad)], height: 6)),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 36),
                  child: Text(
                    '${pp.score}',
                    textAlign: TextAlign.right,
                    style: F.s(14, w: FontWeight.w800, c: p.fg, feat: F.tab),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 2),
              child: Text(t.mkRight(pp.right, pp.n), style: F.s(11.5, c: p.soft)),
            ),
          ],
          if (m.prev != null)
            _Note(L10.text(t.mkA['cmp'], [res.total - (m.prev![2] as num), app.dateS(app.tDate(m.prev![0] as num))])),
          _H4(t.mkAdvT),
          for (var i = 0; i < m.adv.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: th.acc.withValues(alpha: .15), shape: BoxShape.circle),
                    child: Text(
                      '${i + 1}',
                      style: F.s(12, w: FontWeight.w800, c: th.acc),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.adv[i].t, style: F.s(13.5, c: p.fg, h: 1.45)),
                        if (m.adv[i].bk != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: GhostBtn(
                              m.adv[i].bl!,
                              fontSize: 13,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              onTap: () => _act(m.adv[i].bk!),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          _H4(t.mkRevT),
          for (final pp in m.m.parts)
            Builder(
              builder: (c) {
                final its = m.m.items.where((it) => it.part == pp.k).toList();
                final bad = its.where((it) => it.ok != true).length;
                return Theme(
                  data: Theme.of(c).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    initiallyExpanded: bad > 0,
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: EdgeInsets.zero,
                    title: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: partHz[pp.k]!.$1,
                            style: F.s(15, w: FontWeight.w900, family: F.hz),
                          ),
                          TextSpan(text: ' ${L10.text(t.partN[pp.k])} · ${bad > 0 ? t.mkWrongN(bad) : t.mkAllRight}'),
                        ],
                      ),
                      style: F.s(14, w: FontWeight.w700, c: p.fg),
                    ),
                    children: [for (final it in its) _MockRow(it, ++no)],
                  ),
                );
              },
            ),
          if (h6.isNotEmpty) ...[
            _H4(t.mkHistT),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final x in h6)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            height: math.max(6, (x[2] as num) / (x[3] as num) * 48).toDouble(),
                            decoration: BoxDecoration(
                              color: (x[2] as num) >= (x[3] as num) * .6 ? p.good : p.bad,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${x[2]}',
                              maxLines: 1,
                              style: F.s(11, c: p.soft, feat: F.tab),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
          _Note(m.m.book.isNotEmpty ? t.mkBctNote : t.mkNote),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(flex: 2, child: GhostBtn(t.sumHome, wide: true, onTap: () => app.go('home'))),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: MainBtn(
                  t.mkAgain,
                  wide: true,
                  radius: 16,
                  onTap: () {
                    R.reset();
                    app.changed();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _act(String k) {
    final R = app.runner;
    final m = r.mock!;
    final wrong = m.m.items.where((it) => it.ok != true).toList();
    if (m.m.book.isNotEmpty) {
      if (k.startsWith('part:')) R.mockSection(k.substring(5));
      return;
    }
    if (k == 'wrong') {
      R.mockPractice(wrong);
    } else if (k.startsWith('part:')) {
      R.mockPractice(wrong.where((it) => it.part == k.substring(5)).toList());
    } else if (k == 'next') {
      app.setLevel(m.m.L + 1);
      app.mockMode = true;
      R.reset();
      app.changed();
    } else if (k == 'plan') {
      app.go('home');
    } else if (k == 'gram') {
      app.gramLevel = m.m.L;
      app.go('grammar');
    }
  }
}

class _H4 extends StatelessWidget {
  final String t;
  const _H4(this.t);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Semantics(
      header: true,
      child: Text(
        t,
        style: F.s(14.5, w: FontWeight.w800, c: Th.pal(context).fg),
      ),
    ),
  );
}

class _MockRow extends StatelessWidget {
  final Item it;
  final int no;
  const _MockRow(this.it, this.no);
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final d = it.d;
    final q = it.q!;
    final ok = it.ok == true;
    final hz = F.s(15, w: FontWeight.w900, family: F.hz, c: p.fg);
    final shown = q == 'lj' ? (it.words?.first ?? d) : d;
    Widget ask = switch (q) {
      'l' => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Spk(d.h, size: 26),
          Text(t.tListen, style: F.s(12, c: p.soft)),
        ],
      ),
      'ls' || 'lt' => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Spk(d.z, size: 26),
          Flexible(child: ExampleText(d, size: 14)),
        ],
      ),
      'lj' => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Spk(d.z, size: 26),
          Flexible(child: ExampleText(d, size: 14, fill: shown.h)),
        ],
      ),
      'm' => Text(d.h, style: hz),
      'c' => ExampleText(d, size: 14, gap: true),
      'wh' => ExampleText(d, size: 14, fill: '（${d.p}）'),
      't' || 'wo' => ExampleText(d, size: 14),
      _ => Text(app.m1(d), style: F.s(13.5, c: p.fg)),
    };
    final right = switch (q) {
      'm' => app.m1(d),
      't' || 'lt' => app.tr(d),
      'p' => d.p,
      'lj' => shown == d ? t.jdSame : '${t.jdDiff} (${d.h} ≠ ${shown.h})',
      'wo' => d.z.trim().replaceAll(_endPunctRe, ''),
      _ => d.h,
    };
    String mine;
    if (q == 'p' || q == 'wo') {
      mine = (it.typedText ?? '').isNotEmpty
          ? it.typedText!
          : (it.pick == -3 && it.typedText == '' ? t.mkIdk : t.mkNone);
    } else if (q == 'lj') {
      mine = (it.pick ?? -1) < 0 ? t.mkNone : (it.pick == 0 ? t.jdSame : t.jdDiff);
    } else {
      final o = it.words != null && (it.pick ?? -1) >= 0 ? it.words![it.pick!] : null;
      mine = o == null
          ? (it.pick == -1 ? t.mkIdk : t.mkNone)
          : (q == 'm' ? app.m1(o) : (q == 't' || q == 'lt' ? app.tr(o) : o.h));
      if (it.tones != null && (it.pick ?? -1) >= 0) mine = pyOpt(it.tones![it.pick!]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 26,
            child: Text(
              '$no',
              style: F.s(12, w: FontWeight.w700, c: ok ? p.good : p.bad),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    Text(tName(q), style: F.s(11.5, c: p.soft)),
                    ask,
                  ],
                ),
                if (ok)
                  Text(
                    '✓ $right',
                    style: F.s(13, w: FontWeight.w700, c: Pal.mix(p.good, .8, p.fg)),
                  )
                else ...[
                  Text('${t.mkYour}: $mine', style: F.s(13, c: Pal.mix(p.bad, .8, p.fg))),
                  Text(
                    '${t.mkAns}: $right',
                    style: F.s(13, w: FontWeight.w700, c: Pal.mix(p.good, .8, p.fg)),
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      Hz(d, size: 16, weight: FontWeight.w900, family: F.hz),
                      Py(d, size: 12.5),
                      Text('· ${app.m1(d)}', style: F.s(12.5, c: p.soft)),
                      Spk(d.h, size: 26),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// keyboard: Android's hardware keys 1–4 pick an option (keys.js)
KeyEventResult runKey(KeyEvent e) {
  if (e is! KeyDownEvent) return KeyEventResult.ignored;
  final R = app.runner;
  final it = R.run?.cur;
  if (it == null) return KeyEventResult.ignored;
  final k = e.logicalKey;
  final n = k == LogicalKeyboardKey.digit1
      ? 0
      : k == LogicalKeyboardKey.digit2
      ? 1
      : k == LogicalKeyboardKey.digit3
      ? 2
      : k == LogicalKeyboardKey.digit4
      ? 3
      : -1;
  if (n >= 0 && it.k == 'q' && !it.done && it.q != 'p' && it.q != 'wo' && (it.q != 'lj' || n < 2)) {
    R.qAnswer(it, n);
    return KeyEventResult.handled;
  }
  return KeyEventResult.ignored;
}
