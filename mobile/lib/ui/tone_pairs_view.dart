/// Pasangan nada / Tone Pairs inside Sharp Ear (app/tone_pairs.dart): the 20 pairs as a grid that shows the weak
/// ones, then a round of ten: hear a word, pick its pair of four, see the word, say it (when the phone can listen).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../app/tone_pairs.dart';
import '../data/pinyin.dart';
import 'glass.dart';
import 'kit.dart';
import 'motion.dart' show inkSwap;
import 'practice_kit.dart';
import 'theme.dart';
import 'word_ui.dart' show speak, Spk, SpeakArea, speakScore;

/// the pair as the learner reads it: "2 + 4", "3 + ringan"
String pairLabel(String k) => '${k[0]} + ${k[1] == '5' ? app.t.tpNeu : k[1]}';

/// the pair sung on "ma": "má mà", "mǎ ma"
String pairMa(String k) => '${markTone('ma', int.parse(k[0]))} ${markTone('ma', int.parse(k[1]))}';

class TonePairsView extends StatefulWidget {
  final int upTo;
  final ValueChanged<PracticeHead> onHead;
  const TonePairsView({super.key, required this.upTo, required this.onHead});
  @override
  State<TonePairsView> createState() => _TonePairsState();
}

class _TonePairsState extends State<TonePairsView> {
  late final tp = TonePairs(app);
  List<TpQ>? run;
  int i = 0, right = 0, t0 = 0;

  void _head() => widget.onHead(
    run != null && i < run!.length
        ? PracticeHead('${i + 1} / ${run!.length}', _leave)
        : PracticeHead(app.t.tpSub, null),
  );

  void _leave() {
    app.stopSpeaking();
    setState(() => run = null);
    _head();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _head();
    });
  }

  void _start() {
    final r = tp.round(widget.upTo);
    if (r.isEmpty) return;
    setState(() {
      run = r;
      i = 0;
      right = 0;
    });
    _head();
    unawaited(_say());
  }

  Future<void> _say() async {
    final q = run![i];
    t0 = DateTime.now().millisecondsSinceEpoch;
    await speak(q.word.h, pinyin: q.word.p, id: 'tp$i');
  }

  void _pick(String k) {
    final q = run![i];
    if (q.picked != null) return;
    tp.answer(q, k, DateTime.now().millisecondsSinceEpoch - t0);
    q.ok ? Hx.ok() : Hx.no();
    setState(() {
      if (q.ok) right++;
    });
  }

  void _next() {
    app.stopSpeaking();
    setState(() => i++);
    _head();
    if (i >= run!.length) {
      Hx.win();
      return;
    }
    unawaited(_say());
  }

  @override
  Widget build(BuildContext context) {
    final String key;
    final Widget body;
    if (run == null) {
      key = 'intro';
      body = _intro(context);
    } else if (i >= run!.length) {
      key = 'end';
      body = _end(context);
    } else {
      key = 'q$i';
      body = _q(context, run![i]);
    }
    return AnimatedSwitcher(
      duration: motion(context, 180),
      reverseDuration: Duration.zero,
      layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
      transitionBuilder: inkSwap,
      child: RepaintBoundary(key: ValueKey(key), child: body),
    );
  }

  Widget _intro(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final av = tp.available(widget.upTo);
    final weak = tp.weak().where(av.contains).length;
    return Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('声', style: F.s(44, family: F.brush, c: th.acc, h: 1)),
              const SizedBox(width: 14),
              Expanded(child: Text(t.tpIntro, style: F.s(14.5, c: p.fg, h: 1.45))),
            ],
          ),
          const SizedBox(height: 16),
          TonePairGrid(tp: tp, upTo: widget.upTo),
          const SizedBox(height: 10),
          Text(t.tpRows, style: F.s(12.5, c: p.soft, h: 1.4)),
          Text(t.tpLegend, style: F.s(12.5, c: p.soft, h: 1.4)),
          const SizedBox(height: 12),
          Text(t.tpWeakN(weak), style: F.s(13.5, w: FontWeight.w700, c: p.soft, h: 1.4)),
          const SizedBox(height: 16),
          if (!app.canSpeak())
            Text(t.earNoTts, style: F.s(14, c: p.bad, h: 1.4))
          else if (av.isEmpty)
            Text(t.tpNoWords, style: F.s(14.5, c: p.fg, h: 1.4))
          else
            GoBtn(label: t.earGo, wide: true, onTap: _start),
        ],
      ),
    );
  }

  Widget _q(BuildContext context, TpQ q) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final done = q.picked != null;
    final w = q.word;
    Widget opt(String k) {
      final isAns = k == q.key, isPick = k == q.picked;
      return Press(
        onTap: done ? null : () => _pick(k),
        scale: .95,
        label: pairLabel(k),
        child: AnimatedContainer(
          duration: motion(context, 200),
          height: 84,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: !done
                ? p.surface
                : isAns
                ? Color.alphaBlend(p.good.withValues(alpha: .16), p.surface)
                : isPick
                ? Color.alphaBlend(p.bad.withValues(alpha: .14), p.surface)
                : p.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: done && isAns ? p.good : (done && isPick ? p.bad : p.line),
              width: done && (isAns || isPick) ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(pairLabel(k), style: F.s(21, w: FontWeight.w800, c: p.fg)),
              const SizedBox(height: 2),
              Text(pairMa(k), style: F.s(14, c: p.soft)),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Paper(
          child: Column(
            children: [
              Text(t.tpQ, textAlign: TextAlign.center, style: F.s(17, w: FontWeight.w700, c: p.fg)),
              const SizedBox(height: 16),
              PlayDisc(onTap: _say),
              const SizedBox(height: 8),
              Text(t.earPlay, style: F.s(12.5, c: p.soft)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (var row = 0; row < 2; row++) ...[
          if (row == 1) const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: opt(q.opts[row * 2])),
              const SizedBox(width: 12),
              Expanded(child: opt(q.opts[row * 2 + 1])),
            ],
          ),
        ],
        if (done) ...[
          const SizedBox(height: 14),
          Paper(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  q.ok ? t.earRight : t.tpWrong,
                  style: F.s(15, w: FontWeight.w800, c: q.ok ? p.good : p.bad),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(w.h, style: F.s(30, family: F.hz, w: FontWeight.w600, c: p.fg)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(w.p, style: F.s(16, w: FontWeight.w700, c: p.fg)),
                          Text(app.m1(w), maxLines: 2, overflow: TextOverflow.ellipsis, style: F.s(13.5, c: p.soft)),
                        ],
                      ),
                    ),
                    Spk(w.h, pinyin: w.p, size: 36),
                  ],
                ),
                const SizedBox(height: 6),
                Text(t.tpPair(q.key[0], q.key[1] == '5' ? t.tpNeu : q.key[1]), style: F.s(13.5, w: FontWeight.w700, c: p.soft)),
                if (q.key == '33') Text(t.tp33, style: F.s(13, c: p.soft, h: 1.4)),
              ],
            ),
          ),
          // say it: only where the phone can listen (the offline model, or its recognizer)
          if (app.canListen) ...[
            const SizedBox(height: 14),
            Paper(
              child: SpeakArea(
                key: ValueKey('say$i'),
                target: w.h,
                pinyin: w.p,
                top: (c, res, busy, heard) => Text(
                  busy && heard.isNotEmpty ? heard : t.tpSay,
                  textAlign: TextAlign.center,
                  style: F.s(16, w: FontWeight.w700, c: p.fg),
                ),
                onResult: (r) => tp.spoken(q, speakScore(r, w.h)),
              ),
            ),
          ],
          const SizedBox(height: 14),
          GoBtn(label: t.earNext, wide: true, onTap: _next),
        ],
      ],
    );
  }

  Widget _end(BuildContext context) {
    final p = Th.of(context).p;
    final t = app.t;
    final weak = tp.weak().where(tp.available(widget.upTo).contains).toList();
    return Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.earDone(right, run!.length), style: F.s(22, family: F.news, w: FontWeight.w500, c: p.fg)),
          if (weak.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(t.tpWeakNow, style: F.s(13.5, w: FontWeight.w700, c: p.soft)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final k in weak) SoftPill('${pairLabel(k)} · ${pairMa(k)}')],
            ),
          ],
          const SizedBox(height: 18),
          GoBtn(label: t.earAgain, wide: true, onTap: _start),
          const SizedBox(height: 10),
          Tonal(label: t.wrFinish, onTap: _leave),
        ],
      ),
    );
  }
}

/// the 20 pairs: rows = the first tone, columns = the second; a cell shows how often the pair was heard right
/// (weak in the bad colour, steady in the good one, not tried plain, no word at the level dimmed)
class TonePairGrid extends StatelessWidget {
  final TonePairs tp;
  final int upTo;
  const TonePairGrid({super.key, required this.tp, required this.upTo});

  static const _cellH = 40.0, _headW = 34.0, _gap = 5.0;
  static const _steady = .85; // a pair heard right this often (and asked enough) counts as steady

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final av = tp.available(upTo).toSet();
    Widget head(String s) => SizedBox(
      height: 24,
      child: Center(child: Text(s, style: F.s(13, w: FontWeight.w700, c: p.soft))),
    );
    Widget cell(String k) {
      final sh = tp.share(k);
      final n = tp.asked(k);
      final weak = tp.isWeak(k);
      final steady = sh != null && n >= weakMinAsked && sh >= _steady;
      final tint = weak ? p.bad : (steady ? p.good : null);
      return Semantics(
        label: '${pairLabel(k)}${sh == null ? '' : ', ${(sh * 100).round()}%'}',
        child: Opacity(
          opacity: av.contains(k) ? 1 : .4,
          child: Container(
            height: _cellH,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tint == null ? p.sunk : Color.alphaBlend(tint.withValues(alpha: .18), p.surface),
              borderRadius: BorderRadius.circular(10),
              border: tint == null ? null : Border.all(color: tint, width: 1.5),
            ),
            child: Text(
              !av.contains(k) ? '–' : (sh == null ? '' : '${(sh * 100).round()}%'),
              style: F.s(12.5, w: FontWeight.w700, c: p.fg),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            const SizedBox(width: _headW),
            for (var b = 1; b <= 5; b++) Expanded(child: head(markTone('ma', b))),
          ],
        ),
        for (var a = 1; a <= 4; a++)
          Padding(
            padding: const EdgeInsets.only(top: _gap),
            child: Row(
              children: [
                SizedBox(width: _headW, child: head(markTone('ma', a))),
                for (var b = 1; b <= 5; b++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: b == 1 ? 0 : _gap),
                      child: cell('$a$b'),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
