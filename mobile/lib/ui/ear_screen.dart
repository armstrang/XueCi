/// Telinga tajam / Sharp Ear (app/ear.dart): pairs of words that sound alike. An intro with how far the level's pairs
/// are, then a round of ten: hear, pick; the answer shows at once with both words and their pinyin to hear again.
/// Phase 3 (Bab Hidup): the screen is the place for listening practice, with two more modes picked under the title:
/// Tone Pairs (tone_pairs_view.dart) and Dictation (dikte_view.dart).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/ear.dart';
import '../app/haptics.dart';
import 'focus.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'dikte_view.dart';
import 'motion.dart' show inkSwap;
import 'practice_kit.dart';
import 'theme.dart';
import 'tone_pairs_view.dart';
import 'word_ui.dart' show speak, Spk;

/// the mode shown: 0 sound-alike words, 1 Tone Pairs, 2 Dictation (kept while the app runs, not stored)
int earMode = 0;

class EarScreen extends StatefulWidget {
  const EarScreen({super.key});
  @override
  State<EarScreen> createState() => _EarState();
}

class _EarState extends State<EarScreen> {
  List<EarQ>? run;
  int i = 0, right = 0;
  int? picked; // 0/1 the hanzi picked (forms 1 and 3), or 0 same / 1 different (form 2)
  int t0 = 0;
  PracticeHead? _head; // what the Tone Pairs or Dictation mode shows in the capsule
  final _scroll = ScrollController();

  int get upTo => math.max(1, math.min(6, app.lm.realm() >= 1 ? app.lm.baseLevel() : app.level));

  @override
  void initState() {
    super.initState();
    app.ear.load(app.bundle).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _start() {
    final r = app.ear.round(upTo);
    if (r.isEmpty) return;
    setState(() {
      run = r;
      i = 0;
      right = 0;
      picked = null;
    });
    _say();
  }

  Future<void> _say() async {
    final q = run![i];
    t0 = DateTime.now().millisecondsSinceEpoch;
    if (q.form == 2) {
      await app.sayScript([TtsLine(q.said.h, gapMs: 700), TtsLine(q.second!.h)], id: 'ear$i');
    } else if (q.form == 3) {
      await speak(q.said.z, id: 'ear$i');
    } else {
      await speak(q.said.h, pinyin: q.said.p, id: 'ear$i');
    }
  }

  void _pick(int k) {
    if (picked != null) return;
    final q = run![i];
    final ok = q.form == 2 ? (k == 0) == q.same : (k == 0 ? q.pair.a : q.pair.b).id == q.said.id;
    app.ear.answer(q, ok, DateTime.now().millisecondsSinceEpoch - t0);
    ok ? Hx.ok() : Hx.no();
    setState(() {
      picked = k;
      if (ok) right++;
    });
  }

  void _next() {
    if (i + 1 >= run!.length) {
      Hx.win();
      app.rewardsCheck();
      setState(() => i++);
      return;
    }
    setState(() {
      i++;
      picked = null;
    });
    unawaited(_say());
  }

  @override
  Widget build(BuildContext context) {
    final t = app.t;
    final pad = MediaQuery.paddingOf(context);
    final hp = math.max(16.0, (MediaQuery.sizeOf(context).width - 680) / 2);
    final String key;
    final Widget body;
    if (earMode == 1) {
      key = 'tp';
      body = TonePairsView(upTo: upTo, onHead: (h) => setState(() => _head = h));
    } else if (earMode == 2) {
      key = 'dk';
      body = DikteView(upTo: upTo, onHead: (h) => setState(() => _head = h));
    } else if (run == null) {
      key = 'intro';
      body = _intro(context);
    } else if (i >= run!.length) {
      key = 'end';
      body = _end(context);
    } else {
      key = 'q$i';
      body = _q(context, run![i]);
    }
    return Stack(
      children: [
        SingleChildScrollView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(hp, pad.top + 10, hp, pad.bottom + 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Capsule(
                title: t.earT,
                sub: earMode != 0
                    ? _head?.sub
                    : (run != null && i < run!.length ? '${i + 1} / ${run!.length}' : t.earSub),
                onBack: earMode != 0
                    ? _head?.onBack
                    : (run != null && i < run!.length ? () => setState(() => run = null) : null),
              ),
              // the three listening practices; hidden while one of them runs
              if (earMode == 0 ? run == null : _head?.onBack == null) ...[
                SegPill(
                  items: [t.earModeEar, t.earModeTone, t.earModeDk],
                  selected: earMode,
                  onSky: true,
                  onSelect: (k) => setState(() {
                    app.stopSpeaking();
                    earMode = k;
                    _head = null;
                  }),
                ),
                const SizedBox(height: 14),
              ],
              AnimatedSwitcher(
                duration: motion(context, 180),
                reverseDuration: Duration.zero,
                layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
                transitionBuilder: inkSwap,
                child: RepaintBoundary(key: ValueKey(key), child: body),
              ),
            ],
          ),
        ),
        FloatTitle(controller: _scroll, title: t.earT),
      ],
    );
  }

  Widget _intro(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final ear = app.ear;
    if (ear.loading) return const PracticeSkeleton();
    final total = ear.total(upTo), done = ear.passedUpTo(upTo);
    final own = ear.own().where((x) => !ear.isPassed(x.key)).length;
    final due = ear.due(upTo);
    return Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '耳',
                style: F.s(44, family: F.brush, c: th.acc, h: 1),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(t.earIntro, style: F.s(14.5, c: p.fg, h: 1.45)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            t.earPassed(done, total, 'HSK $upTo'),
            style: F.s(13.5, w: FontWeight.w700, c: p.soft),
          ),
          const SizedBox(height: 6),
          FillBar(value: total == 0 ? 0 : done / total, color: th.acc, height: 6),
          if (own > 0) ...[const SizedBox(height: 10), Text(t.earOwnN(own), style: F.s(13.5, c: p.soft, h: 1.4))],
          const SizedBox(height: 18),
          if (!app.canSpeak())
            Text(t.earNoTts, style: F.s(14, c: p.bad, h: 1.4))
          else if (due.isEmpty)
            Text(t.earNone, style: F.s(14.5, c: p.fg, h: 1.4))
          else
            GoBtn(label: t.earGo, wide: true, onTap: _start),
        ],
      ),
    );
  }

  Widget _q(BuildContext context, EarQ q) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final ask = switch (q.form) {
      2 => t.earQ2,
      3 => t.earQ3,
      _ => t.earQ1,
    };
    final opts = q.form == 2 ? [t.earSame, t.earDiff] : [q.pair.a.h, q.pair.b.h];
    final ans = q.form == 2 ? (q.same ? 0 : 1) : (q.pair.a.id == q.said.id ? 0 : 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Paper(
          child: Column(
            children: [
              Text(
                ask,
                textAlign: TextAlign.center,
                style: F.s(17, w: FontWeight.w700, c: p.fg),
              ),
              const SizedBox(height: 16),
              Press(
                onTap: _say,
                scale: .94,
                label: t.earPlay,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(color: p.sky.pc, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Icon2(I.speaker, size: 44, color: p.sky.onPc),
                ),
              ),
              const SizedBox(height: 8),
              Text(t.earPlay, style: F.s(12.5, c: p.soft)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (var k = 0; k < 2; k++) ...[
              if (k == 1) const SizedBox(width: 12),
              Expanded(
                child: Press(
                  onTap: () => _pick(k),
                  scale: .95,
                  label: opts[k],
                  child: AnimatedContainer(
                    duration: motion(context, 200),
                    height: 96,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: picked == null
                          ? p.surface
                          : k == ans
                          ? Color.alphaBlend(p.good.withValues(alpha: .16), p.surface)
                          : k == picked
                          ? Color.alphaBlend(p.bad.withValues(alpha: .14), p.surface)
                          : p.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: picked != null && k == ans ? p.good : (picked == k ? p.bad : p.line),
                        width: picked != null && (k == ans || k == picked) ? 2 : 1,
                      ),
                    ),
                    child: Text(
                      opts[k],
                      style: q.form == 2
                          ? F.s(18, w: FontWeight.w700, c: p.fg)
                          : F.s(34, family: F.hz, w: FontWeight.w600, c: p.fg),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (picked != null) ...[
          const SizedBox(height: 14),
          Paper(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  picked == ans ? t.earRight : t.earWrong,
                  style: F.s(15, w: FontWeight.w800, c: picked == ans ? p.good : p.bad),
                ),
                const SizedBox(height: 8),
                for (final d in [q.pair.a, q.pair.b])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Text(
                          d.h,
                          style: F.s(22, family: F.hz, w: FontWeight.w600, c: p.fg),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('${d.p} · ${app.m1(d)}', style: F.s(13.5, c: p.soft)),
                        ),
                        Spk(d.h, pinyin: d.p, size: 36),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GoBtn(label: t.earNext, wide: true, onTap: _next),
        ],
      ],
    );
  }

  Widget _end(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final n = run!.length;
    return Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.earDone(right, n),
            style: F.s(22, family: F.news, w: FontWeight.w500, c: p.fg),
          ),
          const SizedBox(height: 8),
          Text(
            t.earPassed(app.ear.passedUpTo(upTo), app.ear.total(upTo), 'HSK $upTo'),
            style: F.s(14, c: p.soft, h: 1.4),
          ),
          const SizedBox(height: 18),
          GoBtn(label: t.earAgain, wide: true, onTap: _start),
          const SizedBox(height: 10),
          Tonal(label: t.wrFinish, onTap: () => backFrom(context)),
        ],
      ),
    );
  }
}
