/// How a word is shown (list, card back, quiz feedback): hanzi in tone colours, pinyin, meaning, the example
/// sentence with the word marked, its pinyin, its translation; speaker buttons.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../app/mastery.dart';
import '../app/native.dart';
import '../app/speech.dart';
import '../app/voice_pack.dart';
import '../data/words.dart';
import '../i18n/l10.dart';
import 'glass.dart';
import 'motion.dart';
import 'icons.dart';
import 'sheet.dart';
import 'shell.dart' show navKey;
import 'theme.dart';
import 'widgets.dart';
import 'write_sheet.dart' show WriteBtn;

final _braceRe = RegExp(r'\{([^}]*)\}');
final _braceStripRe = RegExp(r'[{}]');

/// speak a word or sentence (Android TextToSpeech, zh-CN); routes through [app.speakText] for normalization,
/// polyphonic disambiguation, multi-segment pauses, and user speech rate.
Future<bool> speak(String text, {String? pinyin, double? rate, bool slow = false, String? id}) async {
  final st = await Native.I.ttsStatus();
  if (st == 'missing' || st == 'unsupported') {
    final c = navKey.currentContext;
    if (c != null && c.mounted && st == 'missing' && !ttsAskedRun) {
      askTts(c);
    } else if (st == 'missing') {
      app.toast(app.t.ttsMissing);
    } else {
      app.toast(app.t.ttsMissing);
      Future.delayed(const Duration(milliseconds: 1200), Native.I.openTtsSettings);
    }
    return false;
  }
  if (st == 'none') {
    app.toast(app.t.ttsNone);
    return false;
  }
  return app.speakText(text, pinyin: pinyin, rate: rate, slow: slow, id: id);
}

/// a round speaker button (sm 26, normal 32, lg 46, xl 76): tap speaks (or stops if already speaking this item),
/// long-press speaks slowly (0.65×), ≥44×44 dp touch target. With [voice] (a chapter dialogue line) it plays the
/// line's recorded clip when the voice pack has it, else the phone's TTS as always.
class Spk extends StatelessWidget {
  final String text;
  final String? pinyin;
  final String? id;
  final double size;
  final VoidCallback? onSpoken;
  final VoiceLine? voice;
  const Spk(this.text, {super.key, this.pinyin, this.id, this.size = 32, this.onSpoken, this.voice});

  void _say(String key, {bool slow = false}) {
    final v = voice;
    if (v == null || !v.available) {
      speak(text, pinyin: pinyin, slow: slow, id: key);
      return;
    }
    app.activeTts.value = key;
    v.play(slow: slow).then((ok) {
      if (!ok) {
        speak(text, pinyin: pinyin, slow: slow, id: key);
      } else if (app.activeTts.value == key) {
        app.activeTts.value = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!app.canSpeak()) return const SizedBox.shrink();
    final th = Th.themeOf(context);
    final key = id ?? text.trim();
    final hit = math.max(44.0, size);
    return ValueListenableBuilder<String?>(
      valueListenable: app.activeTts,
      builder: (c, active, _) {
        final on = active == key && key.isNotEmpty;
        return Press(
          onTap: () {
            if (on) {
              app.stopSpeaking();
              return;
            }
            if (app.ttsOK) onSpoken?.call();
            _say(key);
          },
          onLongPress: () {
            Hx.grab();
            if (app.ttsOK) onSpoken?.call();
            _say(key, slow: true);
          },
          scale: .9,
          label: app.t.listen,
          selected: on,
          child: SizedBox(
            width: hit,
            height: hit,
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: th.acc.withValues(alpha: on ? .28 : .13),
                  border: on ? Border.all(color: th.acc, width: 1.5) : null,
                ),
                child: Center(child: Icon2(I.speaker, size: size * .48, color: th.acc)),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// the meaning: the first sense bold, the others after a dot
class MeanText extends StatelessWidget {
  final String m;
  final double size;
  const MeanText(this.m, {super.key, this.size = 14});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    final parts = m.split(';').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    if (parts.isEmpty) return const SizedBox.shrink();
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: parts[0], style: const TextStyle(fontWeight: FontWeight.w700)),
          for (final x in parts.skip(1)) TextSpan(text: ' · $x', style: TextStyle(color: p.soft)),
        ],
      ),
      style: F.s(size, c: p.fg, h: 1.4),
    );
  }
}

/// the example sentence with the learned word marked (or as a gap, or with other text in its place: [fill])
class ExampleText extends StatelessWidget {
  final Word d;
  final double size;
  final bool gap;
  final String? fill;
  final bool plainFill;
  const ExampleText(this.d, {super.key, this.size = 15, this.gap = false, this.fill, this.plainFill = false});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final p = th.p;
    final z = d.z, w = d.h;
    final i = z.indexOf(w);
    final st = F.s(size, c: p.fg, h: 1.6, family: F.zh);
    if (i < 0) return Text(z, style: st, locale: const Locale('zh', 'CN'));
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: z.substring(0, i)),
          fill != null
              ? TextSpan(text: fill, style: plainFill ? null : TextStyle(color: th.acc, fontWeight: FontWeight.w700))
              : gap
              ? TextSpan(text: '＿＿', style: TextStyle(color: th.acc, fontWeight: FontWeight.w700))
              : TextSpan(text: w, style: TextStyle(fontWeight: FontWeight.w700, backgroundColor: p.mark)),
          TextSpan(text: z.substring(i + w.length)),
        ],
      ),
      style: st,
      locale: const Locale('zh', 'CN'),
    );
  }
}

/// the sentence's pinyin (zp), the learned word {in braces} in the level's colour (or as a gap, or [fill] instead)
class ZpText extends StatelessWidget {
  final Word d;
  final bool gap;
  final bool plainWord;
  final String? fill;
  const ZpText(this.d, {super.key, this.gap = false, this.plainWord = false, this.fill});
  @override
  Widget build(BuildContext context) {
    final zp = d.zp;
    if (zp == null || zp.isEmpty) return const SizedBox.shrink();
    final th = Th.themeOf(context);
    final p = th.p;
    final m = _braceRe.firstMatch(zp);
    final st = F.s(13.5, c: p.soft, h: 1.45);
    if (m != null && fill != null) return Text(zp.substring(0, m.start) + fill! + zp.substring(m.end), style: st);
    if (m == null || plainWord) return Text(zp.replaceAll(_braceStripRe, ''), style: st);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: zp.substring(0, m.start)),
          TextSpan(
            text: gap ? '＿＿' : m.group(1),
            style: TextStyle(color: Pal.mix(th.acc, .82, p.fg), fontWeight: FontWeight.w700),
          ),
          TextSpan(text: zp.substring(m.end)),
        ],
      ),
      style: st,
    );
  }
}

/// a word's mastery: dot + "Level 7/20 · 10 right, 2 wrong"
class LevelLine extends StatelessWidget {
  final Word d;
  const LevelLine(this.d, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final s = app.lvl(d);
    final e = app.lm.stats[d.id];
    final txt = s < 0 ? L10.text(app.t.band['none']) : app.t.stTxt(s, e![0], e[1]);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Dot(levelColor(p, s)),
        const SizedBox(width: 6),
        Flexible(child: Text(txt, style: F.s(12.5, c: p.soft))),
      ],
    );
  }
}

/// the head of a word: hanzi, pinyin, speaker, writing practice
class WordHead extends StatelessWidget {
  final Word d;
  final double hz;
  const WordHead(this.d, {super.key, this.hz = 26});
  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 10,
    runSpacing: 2,
    children: [
      Hz(d, size: hz, weight: FontWeight.w900, family: F.hz),
      Py(d, size: 14, weight: FontWeight.w700),
      Spk(d.h, pinyin: d.p),
      WriteBtn(d.h, pinyin: d.p, meaning: app.m1(d)),
    ],
  );
}

/// everything about a word below its head: meaning, the sentence, its pinyin and translation
class WordBody extends StatelessWidget {
  final Word d;
  final double mean;
  final bool hide;
  const WordBody(this.d, {super.key, this.mean = 14, this.hide = false});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final blur = hide;
    Widget veil(Widget w) => blur ? _Veil(child: w) : w;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        veil(MeanText(app.m(d), size: mean)),
        if (d.z.isNotEmpty) ...[
          const SizedBox(height: 7),
          Container(height: 1, color: p.line),
          const SizedBox(height: 7),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(child: ExampleText(d)),
              Spk(d.z, size: 26),
              const SizedBox(width: 4),
              Mic(d, size: 26),
            ],
          ),
          ZpText(d),
          veil(
            Text(
              app.tr(d),
              style: F.s(12.5, c: p.soft, style: app.lang == 'th' ? FontStyle.normal : FontStyle.italic, h: 1.4),
            ),
          ),
        ],
      ],
    );
  }
}

/// hidden meanings (List › hide): veiled bar until tapped, accessible as a TalkBack button
class _Veil extends StatefulWidget {
  final Widget child;
  const _Veil({required this.child});
  @override
  State<_Veil> createState() => _VeilState();
}

class _VeilState extends State<_Veil> {
  bool open = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => open = !open),
    // a hidden meaning is a soft bar of its own size (no blur: a list of blurred rows would cost every frame)
    child: open
        ? widget.child
        : Semantics(
            button: true,
            label: app.t.hide_,
            excludeSemantics: true,
            child: Stack(
              children: [
                Opacity(opacity: 0, child: widget.child),
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: Th.themePal(context).fgA(.10), borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            ),
          ),
  );
}

/// a word as a card in the list
class WordCard extends StatelessWidget {
  final Word d;
  final bool showLevel;
  final bool hide;
  const WordCard(this.d, {super.key, this.showLevel = false, this.hide = false});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final s = app.lvl(d);
    return Glass(
      solid: true,
      radius: 20,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: WordHead(d)),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showLevel) ...[LvChip(d.l), const SizedBox(width: 6)],
                    Semantics(label: s < 0 ? L10.text(app.t.band['none']) : app.t.stTxt(s, app.lm.stats[d.id]![0], app.lm.stats[d.id]![1]), child: Dot(levelColor(p, s))),
                    const SizedBox(width: 6),
                    Text(d.n.toString().padLeft(4, '0'), style: F.s(11.5, c: p.mute, feat: F.tab)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          WordBody(d, hide: hide),
        ],
      ),
    );
  }
}

/// "HSK 3" in the level's colour
class LvChip extends StatelessWidget {
  final int l;
  const LvChip(this.l, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: p.l(l), borderRadius: BorderRadius.circular(999)),
      child: Text('HSK $l', style: F.s(10.5, w: FontWeight.w800, c: p.onAcc)),
    );
  }
}

/// a round microphone button: opens the speaking sheet for the word's sentence (or the word), ≥44×44 dp touch target
class Mic extends StatelessWidget {
  final Word d;
  final double size;
  final bool sentence;
  const Mic(this.d, {super.key, this.size = 32, this.sentence = true});
  @override
  Widget build(BuildContext context) {
    if (!app.canListen) return const SizedBox.shrink();
    final th = Th.themeOf(context);
    final hit = math.max(44.0, size);
    return Press(
      onTap: () => openSpeak(context, d, sentence: sentence),
      scale: .9,
      label: app.t.spkMic,
      child: SizedBox(
        width: hit,
        height: hit,
        child: Center(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(shape: BoxShape.circle, color: th.acc.withValues(alpha: .13)),
            child: Center(child: Icon2(I.mic, size: size * .5, color: th.acc)),
          ),
        ),
      ),
    );
  }
}

/// Round microphone button for any Mandarin word or sentence (BCT words/cards, grammar examples, shadowing).
class PhraseMic extends StatelessWidget {
  final String target;
  final String? pinyin, translation;
  final double size;
  final bool sentence;
  const PhraseMic({
    super.key,
    required this.target,
    this.pinyin,
    this.translation,
    this.size = 32,
    this.sentence = true,
  });
  @override
  Widget build(BuildContext context) {
    if (!app.canListen || target.trim().isEmpty) return const SizedBox.shrink();
    final th = Th.themeOf(context);
    final hit = math.max(44.0, size);
    return Press(
      onTap: () => openSpeakPhrase(
        context,
        target: target,
        pinyin: pinyin,
        translation: translation,
        sentence: sentence,
      ),
      scale: .9,
      label: app.t.spkMic,
      child: SizedBox(
        width: hit,
        height: hit,
        child: Center(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(shape: BoxShape.circle, color: th.acc.withValues(alpha: .13)),
            child: Center(child: Icon2(I.mic, size: size * .5, color: th.acc)),
          ),
        ),
      ),
    );
  }
}

/// hanzi coloured by what was said: green right, red (underlined) wrong; plain before any try. A tap on a hanzi
/// resolves the enclosing vocabulary word when possible so polyphonic characters read in context.
class SpokenText extends StatelessWidget {
  final String text;
  final List<bool>? ok;
  final double size;
  const SpokenText(this.text, this.ok, {super.key, this.size = 26});

  void _tapChar(List<String> ch, int idx) {
    for (var len = 4; len >= 2; len--) {
      final startMin = math.max(0, idx - len + 1);
      final startMax = math.min(idx, ch.length - len);
      for (var s = startMin; s <= startMax; s++) {
        final sub = ch.sublist(s, s + len).join();
        final w = app.vocab.wordOf(sub);
        if (w != null) {
          speak(w.h, pinyin: w.p);
          return;
        }
      }
    }
    final single = ch[idx];
    final w = app.vocab.wordOf(single);
    speak(single, pinyin: w?.p);
  }

  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    final ch = text.runes.map(String.fromCharCode).toList();
    final base = F.s(size, w: FontWeight.w800, family: F.hz, c: p.fg, h: 1.3);
    final tap = app.canSpeak();
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Wrap(
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < ch.length; i++)
              () {
                final mark = ok != null && isHan(ch[i]) && i < ok!.length;
                final t = Text(
                  ch[i],
                  locale: const Locale('zh', 'CN'),
                  style: !mark
                      ? base
                      : base.copyWith(
                          color: ok![i] ? p.good : p.bad,
                          decoration: ok![i] ? null : TextDecoration.underline,
                          decorationColor: p.bad,
                          decorationThickness: 2.4,
                        ),
                );
                return tap && isHan(ch[i]) ? GestureDetector(onTap: () => _tapChar(ch, i), child: t) : t;
              }(),
          ],
        ),
      ),
    );
  }
}

/// the big round microphone: tinted liquid glass. While the app listens it breathes with your voice ([levelListenable]
/// or [level] 0–1), rings of light go out from it and a thin arc counts down the listening window; tapping it again stops.
/// v14: the record button. Still, a round microphone; listening, the circle opens into a pill (a spring, ≈ .6 s) that
/// holds a stop square, the voice as a live wave and the clock running down. Tap again to stop.
class BigMic extends StatefulWidget {
  final VoidCallback? onTap;
  final bool busy;
  final double level;
  final ValueListenable<double>? levelListenable;

  /// how long one listening may last (the clock runs down with it)
  final int seconds;
  const BigMic({super.key, this.onTap, this.busy = false, this.level = 0, this.levelListenable, this.seconds = 15});
  @override
  State<BigMic> createState() => _BigMicState();
}

class _BigMicState extends State<BigMic> with TickerProviderStateMixin {
  late final AnimationController _open = AnimationController.unbounded(vsync: this, value: widget.busy ? 1 : 0);
  late final AnimationController _count = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
  );
  // the last levels heard, newest last (the wave)
  final _hist = List<double>.filled(18, 0);
  final _wave = ValueNotifier<int>(0);
  bool _was = false;

  @override
  void didUpdateWidget(BigMic o) {
    super.didUpdateWidget(o);
    if (o.levelListenable != widget.levelListenable) {
      o.levelListenable?.removeListener(_onLevel);
      widget.levelListenable?.addListener(_onLevel);
    }
    _sync();
  }

  @override
  void initState() {
    super.initState();
    widget.levelListenable?.addListener(_onLevel);
    _was = !widget.busy;
    _sync();
  }

  void _onLevel() {
    _hist
      ..removeAt(0)
      ..add((widget.levelListenable?.value ?? 0).clamp(0.0, 1.0));
    _wave.value++;
  }

  void _sync() {
    if (widget.busy == _was) return;
    _was = widget.busy;
    final calm = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (widget.busy) {
      springTo(_open, 1, const Spr(.6, .8), calm: calm);
      _count.duration = Duration(seconds: widget.seconds);
      _count.forward(from: 0);
    } else {
      springTo(_open, 0, Spr.close, calm: calm);
      _count.stop();
      _count.value = 0;
      _hist.fillRange(0, _hist.length, 0);
    }
  }

  @override
  void dispose() {
    widget.levelListenable?.removeListener(_onLevel);
    _open.dispose();
    _count.dispose();
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final c = th.acc;
    final busy = widget.busy;
    final on = c == th.p.sky.primary ? th.p.sky.onPrimary : Pal.on(c);
    final stopC = Color.lerp(c, th.p.bad, .55)!;
    return Semantics(
      button: true,
      label: busy ? app.t.spkStop : app.t.spkMic,
      child: Press(
        onTap: widget.onTap,
        scale: .94,
        label: busy ? app.t.spkStop : app.t.spkMic,
        child: SizedBox(
          height: 104,
          child: Center(
            child: AnimatedBuilder(
              animation: _open,
              builder: (ctx, _) {
                final o = _open.value;
                final oc = o.clamp(0.0, 1.0);
                final w = lerpD(88, 264, o).clamp(60.0, 320.0);
                final col = Color.lerp(c, stopC, oc)!;
                return Container(
                  width: w,
                  height: 88,
                  decoration: BoxDecoration(
                    color: col,
                    borderRadius: BorderRadius.circular(44),
                    boxShadow: th.low
                        ? null
                        : sh([
                            BoxShadow(
                              color: col.withValues(alpha: .5),
                              offset: const Offset(0, 12),
                              blurRadius: 28,
                              spreadRadius: -10,
                            ),
                          ]),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: OverflowBox(
                    maxWidth: 264,
                    minWidth: 264,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // the microphone, while round
                        Opacity(
                          opacity: (1 - oc * 2.5).clamp(0.0, 1.0),
                          child: Icon2(I.mic, size: 40, color: on, width: 2.2),
                        ),
                        // the stop square, the wave and the clock, as it opens
                        if (oc > .3)
                          Opacity(
                            opacity: ((oc - .3) / .5).clamp(0.0, 1.0),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 26),
                              child: Row(
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(color: on, borderRadius: BorderRadius.circular(7)),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: SizedBox(
                                      height: 40,
                                      child: RepaintBoundary(
                                        child: CustomPaint(painter: _WavePainter(_hist, _wave, on)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  AnimatedBuilder(
                                    animation: _count,
                                    builder: (c2, _) {
                                      final left = (widget.seconds * (1 - _count.value)).ceil();
                                      return Text(
                                        '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}',
                                        textScaler: TextScaler.noScaling,
                                        style: F.s(17, w: FontWeight.w700, c: on, feat: F.tab),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// the voice as a row of bars, newest on the right
class _WavePainter extends CustomPainter {
  final List<double> h;
  final Color c;
  _WavePainter(this.h, Listenable rep, this.c) : super(repaint: rep);
  @override
  void paint(Canvas canvas, Size s) {
    final n = h.length;
    final gap = s.width / n;
    final bw = math.max(2.0, gap * .45);
    final p = Paint()
      ..color = c
      ..strokeCap = StrokeCap.round
      ..strokeWidth = bw;
    for (var i = 0; i < n; i++) {
      final v = .12 + .88 * h[i];
      final x = gap * (i + .5), half = s.height / 2 * v;
      p.color = c.withValues(alpha: .45 + .55 * (i / n));
      canvas.drawLine(Offset(x, s.height / 2 - half), Offset(x, s.height / 2 + half), p);
    }
  }

  @override
  bool shouldRepaint(_WavePainter o) => o.c != c;
}

/// the score: a ring that fills to 0–100 with the number counting up; the colour and the word say the band
class ScoreRing extends StatelessWidget {
  final int score;
  const ScoreRing(this.score, {super.key});
  static int band(int s) => s <= 50 ? 0 : (s <= 75 ? 1 : (s < 100 ? 2 : 3));
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    final b = band(score);
    final col = [p.bad, p.sYellow, p.good, p.gold][b];
    final words = app.t.spkBand;
    final word = words.length > b ? L10.text(words[b]) : '';
    return Semantics(
      label: '$score. $word',
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: score / 100),
              duration: motion(context, 750),
              curve: Curves.easeOutCubic,
              builder: (c, v, _) => SizedBox(
                width: 92,
                height: 92,
                child: CustomPaint(
                  painter: _ScorePainter(v, col, p.fgA(.12)),
                  child: Center(
                    child: Text('${(v * 100).round()}', style: F.s(30, w: FontWeight.w800, c: p.fg, feat: F.tab, h: 1)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(word, style: F.s(16, w: FontWeight.w800, c: b == 3 ? p.gold : p.fg)),
          ],
        ),
      ),
    );
  }
}

class _ScorePainter extends CustomPainter {
  final double v;
  final Color c, track;
  _ScorePainter(this.v, this.c, this.track);
  @override
  void paint(Canvas canvas, Size s) {
    final r = s.width / 2 - 4;
    final ctr = s.center(Offset.zero);
    canvas.drawCircle(ctr, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 6..color = track);
    if (v <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: ctr, radius: r),
      -math.pi / 2,
      math.pi * 2 * v,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..color = c,
    );
  }

  @override
  bool shouldRepaint(_ScorePainter o) => o.v != v || o.c != c;
}

/// the score of a try: the share of the target's hanzi said right, 0–100
int speakScore(SpeakResult r, String target) => (r.share(target) * 100).round();

/// Localized human-readable message for Android SpeechRecognizer error codes.
String speakErrText(String err) {
  final t = app.t;
  return switch (err) {
    'network' || 'network_timeout' => t.spkErrNet,
    'audio' => t.spkErrAudio,
    'busy' => t.spkErrBusy,
    'permission' => t.spkErrPerm,
    _ => t.spkNothing,
  };
}

/// Speaking, shared by the quiz and the List's sheet: [top] shows the target (coloured once tried), then the
/// result (score, what you said, hear the right one), then the microphone: one tap starts, a second tap stops
/// (15 s at most). [onResult] gets every try with words in it.
class SpeakArea extends StatefulWidget {
  final String target;
  final String? pinyin;
  final Widget Function(BuildContext c, SpeakResult? res, bool busy, String heard) top;
  final void Function(SpeakResult r)? onResult;
  final Widget? after;
  const SpeakArea({super.key, required this.target, this.pinyin, required this.top, this.onResult, this.after});
  @override
  State<SpeakArea> createState() => _SpeakAreaState();
}

class _SpeakAreaState extends State<SpeakArea> {
  SpeakResult? res;
  bool busy = false, nothing = false;
  final level = ValueNotifier<double>(0);
  String partial = '', err = '';

  @override
  void initState() {
    super.initState();
    // the offline speech model: downloaded from Play the first time, then loaded (not at app start)
    unawaited(app.prepareSpeech());
  }

  @override
  void dispose() {
    level.dispose();
    if (busy) Native.I.listenStop();
    Native.I.listenEv = null;
    super.dispose();
  }

  Future<void> _tap() async {
    if (busy) {
      Hx.tick();
      Native.I.listenStop();
      return;
    }
    Hx.sheet();
    app.stopSpeaking();
    setState(() {
      busy = true;
      nothing = false;
      partial = '';
      err = '';
    });
    level.value = 0;
    final r = await app.hear(widget.target, onEvent: (ev) {
      if (!mounted) return;
      switch (ev['t']) {
        case 'rms':
          level.value = (((ev['v'] as num).toDouble() + 2) / 12).clamp(0.0, 1.0); // only BigMic redraws
        case 'partial':
          setState(() => partial = '${ev['v']}');
        case 'err':
          err = '${ev['v']}';
      }
    });
    if (!mounted) return;
    setState(() {
      busy = false;
      if (r == null) return; // cancelled / paused: keep previous state without scoring silence
      if (r.heard.isEmpty) {
        nothing = true;
        return;
      }
      res = r;
    });
    if (r != null && r.heard.isNotEmpty) {
      final sc = speakScore(r, widget.target);
      sc >= 76 ? Hx.ok() : Hx.no();
      widget.onResult?.call(r);
    }
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final r = res;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.top(context, busy ? null : r, busy, partial),
        // the result: score, what you said, the assist
        AnimatedSize(
          duration: motion(context, 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: busy || (r == null && !nothing)
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: nothing
                      ? Text(speakErrText(err), textAlign: TextAlign.center, style: F.s(15, w: FontWeight.w700, c: p.soft))
                      : Column(
                          children: [
                            ScoreRing(speakScore(r!, widget.target)),
                            const SizedBox(height: 8),
                            Text.rich(
                              TextSpan(children: [
                                TextSpan(text: '${t.spkYou} '),
                                TextSpan(text: r.heard, style: F.s(17, w: FontWeight.w700, family: F.zh, c: p.fg)),
                              ]),
                              textAlign: TextAlign.center,
                              style: F.s(14, c: p.soft),
                            ),
                          ],
                        ),
                ),
        ),
        const SizedBox(height: 4),
        if (app.canSpeak())
          Center(
            child: Opacity(
              opacity: busy ? .4 : 1,
              child: TextButton.icon(
                onPressed: busy ? null : () => speak(widget.target, pinyin: widget.pinyin),
                icon: Icon2(I.speaker, size: 18, color: th.acc),
                label: Text(r != null ? t.spkRight : t.spkHear, style: F.s(15, w: FontWeight.w700, c: th.acc)),
              ),
            ),
          ),
        Center(
          child: BigMic(onTap: _tap, busy: busy, levelListenable: level),
        ),
        Text(
          busy
              ? t.spkStop
              : (app.micOK ? '${t.spkTap} · ${L10.text(t.spkLv[spkLevels.indexOf(app.spk)])}' : t.spkAsk),
          textAlign: TextAlign.center,
          style: F.s(13.5, c: p.soft),
        ),
        if (widget.after != null) ...[const SizedBox(height: 14), widget.after!],
      ],
    );
  }
}

/// the speaking sheet (List): say the sentence (or the word), see each hanzi marked, try again as often as you like
void openSpeak(BuildContext context, Word d, {bool sentence = true}) {
  final sent = sentence && d.z.isNotEmpty;
  final target = sent ? d.z : d.h;
  openSheet(context, name: 'speak', (c) {
    final p = Th.pal(c);
    final t = app.t;
    return SheetBody(
      title: sent ? t.spkSay : t.qSpeak,
      children: [
        SpeakArea(
          target: target,
          pinyin: sent ? null : d.p,
          top: (c, res, busy, heard) => Column(
            children: [
              const SizedBox(height: 6),
              SpokenText(target, res?.ok, size: sent ? 26 : 56),
              const SizedBox(height: 6),
              if (sent) ZpText(d, plainWord: true) else Py(d, size: 17),
              const SizedBox(height: 4),
              Text(sent ? app.tr(d) : app.m1(d), textAlign: TextAlign.center, style: F.s(14, c: p.soft, h: 1.4)),
              if (busy) ...[
                const SizedBox(height: 12),
                Text(
                  heard.isEmpty ? t.spkListening : heard,
                  textAlign: TextAlign.center,
                  style: F.s(heard.isEmpty ? 15 : 20, w: FontWeight.w700, c: p.soft, family: heard.isEmpty ? F.ui : F.zh),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  });
}

/// Speaking sheet for any Mandarin phrase or sentence (BCT words/examples, grammar sentences, shadowing).
void openSpeakPhrase(
  BuildContext context, {
  required String target,
  String? pinyin,
  String? translation,
  bool sentence = true,
}) {
  final cleanTarget = target.trim();
  if (cleanTarget.isEmpty) return;
  final py = pinyin?.trim() ?? '';
  final tr = translation?.trim() ?? '';
  openSheet(context, name: 'speak', (c) {
    final p = Th.pal(c);
    final t = app.t;
    return SheetBody(
      title: sentence ? t.spkSay : t.qSpeak,
      children: [
        SpeakArea(
          target: cleanTarget,
          pinyin: sentence || py.isEmpty ? null : py,
          top: (c, res, busy, heard) => Column(
            children: [
              const SizedBox(height: 6),
              SpokenText(cleanTarget, res?.ok, size: sentence ? 26 : 52),
              if (py.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(py, textAlign: TextAlign.center, style: F.s(sentence ? 14 : 17, w: FontWeight.w600, c: p.soft, h: 1.35)),
              ],
              if (tr.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(tr, textAlign: TextAlign.center, style: F.s(14, c: p.soft, h: 1.4)),
              ],
              if (busy) ...[
                const SizedBox(height: 12),
                Text(
                  heard.isEmpty ? t.spkListening : heard,
                  textAlign: TextAlign.center,
                  style: F.s(heard.isEmpty ? 15 : 20, w: FontWeight.w700, c: p.soft, family: heard.isEmpty ? F.ui : F.zh),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  });
}

/// asked once per app start (Josh: "Later" asks again the next time the app opens, never twice in a row)
bool ttsAskedRun = false;

/// v1.4: the phone has no Mandarin voice. Ask, then go straight to the phone's voice settings
/// (at the first start, after the goal sheet; and at the first speaker tap of each app start)
Future<void> askTts(BuildContext context) {
  ttsAskedRun = true;
  return openSheet(context, name: 'ttsask', (c) {
    final th = Th.of(c);
    final p = th.p;
    final t = app.t;
    return SheetBody(
      title: t.ttsAskT,
      children: [
        Text(t.ttsAskD, style: F.s(15, c: p.fg, h: 1.45)),
        const SizedBox(height: 18),
        MainBtn(t.ttsAskGo, wide: true, big: true, radius: 28, onTap: () {
          Navigator.pop(c);
          Native.I.openTtsSettings();
        }),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: GhostBtn(t.ttsAskHow, wide: true, onTap: () {
              Navigator.pop(c);
              final cc = navKey.currentContext;
              if (cc != null) openTtsGuide(cc);
            })),
            const SizedBox(width: 8),
            Expanded(child: GhostBtn(t.tourLater, wide: true, onTap: () => Navigator.pop(c))),
          ],
        ),
      ],
    );
  });
}

/// at start: ask once if the voice is missing (a first start asks after its goal sheet instead)
void maybeAskTts({bool first = false}) {
  if (!Native.I.isAndroid || ttsAskedRun) return;
  if (!first && app.note['tts0'] != null) return;
  Future<void>.delayed(const Duration(milliseconds: 700), () async {
    if (await Native.I.ttsStatus() != 'missing') return;
    final c = navKey.currentContext;
    if (c == null || !c.mounted || ModalRoute.of(c)?.isCurrent == false || app.screen != 'home') return;
    app.note['tts0'] = 1;
    app.saveNote();
    if (c.mounted) askTts(c);
  });
}

/// how to install a Mandarin voice (the speaker needs one): steps and a button to the TTS settings
void openTtsGuide(BuildContext context) {
  openSheet(context, name: 'ttsguide', (c) {
    final th = Th.of(c);
    final p = th.p;
    final t = app.t;
    final steps = t.ttsGuide;
    return SheetBody(
      title: t.ttsGuideT,
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: th.acc.withValues(alpha: .15)),
                  child: Text('${i + 1}', style: F.s(13, w: FontWeight.w800, c: p.fg)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(L10.text(steps[i]), style: F.s(15, c: p.fg, h: 1.4))),
              ],
            ),
          ),
        const SizedBox(height: 14),
        MainBtn(t.ttsGuideBtn, wide: true, big: true, radius: 28, onTap: () {
          Navigator.pop(c);
          Native.I.openTtsSettings();
        }),
      ],
    );
  });
}
