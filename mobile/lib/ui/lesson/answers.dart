/// The guided lesson's answers (ui/lesson.dart): the answer box (type, or speak where the phone listens), the pieces
/// to put in order, and a list of options.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/haptics.dart';
import '../../app/native.dart';
import '../glass.dart';
import '../icons.dart';
import '../theme.dart';
import 'common.dart';

/// a free answer: a text field, and the microphone where the phone listens. [onAnswer] gets the text and whether it
/// was spoken (with the speaking score against [target])
class AnswerBox extends StatefulWidget {
  final String target;
  final String hint;
  final bool enabled;
  final void Function(String text, {bool spoken, int score}) onAnswer;

  /// with nothing written yet the main button goes on without an answer (the try-first step)
  final VoidCallback? onSkip;
  const AnswerBox({
    super.key,
    required this.target,
    required this.hint,
    required this.onAnswer,
    this.enabled = true,
    this.onSkip,
  });
  @override
  State<AnswerBox> createState() => _AnswerBoxState();
}

class _AnswerBoxState extends State<AnswerBox> {
  final _c = TextEditingController();
  bool busy = false;
  String partial = '';

  @override
  void initState() {
    super.initState();
    if (lessonCanTalk()) unawaited(app.prepareSpeech());
  }

  @override
  void dispose() {
    _c.dispose();
    if (busy) Native.I.listenStop();
    super.dispose();
  }

  Future<void> _mic() async {
    if (busy) {
      Native.I.listenStop();
      return;
    }
    app.stopSpeaking();
    setState(() {
      busy = true;
      partial = '';
    });
    final r = await app.hear(widget.target, onEvent: (ev) {
      if (mounted && ev['t'] == 'partial') setState(() => partial = '${ev['v']}');
    });
    if (!mounted) return;
    setState(() => busy = false);
    if (r == null || r.heard.isEmpty) return;
    _c.text = r.heard;
    widget.onAnswer(r.heard, spoken: true, score: (r.share(widget.target) * 100).round());
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _c,
                enabled: widget.enabled && !busy,
                minLines: 1,
                maxLines: 3,
                style: F.s(19, family: F.hz, c: p.fg),
                decoration: InputDecoration(
                  hintText: busy ? (partial.isEmpty ? t.lsListening : partial) : widget.hint,
                  hintStyle: F.s(14.5, c: p.soft),
                  filled: true,
                  fillColor: p.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line)),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            if (lessonCanTalk()) ...[
              const SizedBox(width: 8),
              Press(
                onTap: widget.enabled ? _mic : () {},
                label: t.lsSay,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: busy ? p.bad : p.sky.primary, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Icon2(busy ? I.pause : I.mic, size: 24, color: p.sky.onPrimary),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (widget.onSkip != null && _c.text.trim().isEmpty)
          LMain(label: t.lsNext, onTap: widget.enabled ? widget.onSkip : null)
        else
          LMain(
            label: t.lsCheck,
            onTap: widget.enabled && _c.text.trim().isNotEmpty ? () => widget.onAnswer(_c.text.trim()) : null,
          ),
      ],
    );
  }
}

/// the pieces of a sentence: tap them in order; the built sentence goes to [onDone] once all are placed
class PiecesBox extends StatefulWidget {
  final List<String> pieces;
  final int seed;
  final void Function(String built) onDone;
  final bool enabled;
  const PiecesBox({super.key, required this.pieces, required this.onDone, this.seed = 0, this.enabled = true});
  @override
  State<PiecesBox> createState() => _PiecesBoxState();
}

class _PiecesBoxState extends State<PiecesBox> {
  late List<int> order = _mixed();
  final picked = <int>[];

  /// shuffled, but never already in order
  List<int> _mixed() {
    final n = widget.pieces.length;
    final o = List.generate(n, (i) => i)..shuffle(math.Random(widget.seed));
    if (n > 1 && List.generate(n, (i) => o[i] == i).every((x) => x)) o.insert(0, o.removeLast());
    return o;
  }

  void _tap(int k) {
    if (!widget.enabled || picked.contains(k)) return;
    Hx.tick();
    setState(() => picked.add(k));
    if (picked.length == widget.pieces.length) widget.onDone(picked.map((i) => widget.pieces[i]).join());
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    Widget chip(int k, {bool placed = false}) => Press(
      onTap: () => placed ? null : _tap(k),
      label: widget.pieces[k],
      child: Container(
        constraints: const BoxConstraints(minHeight: lessonTap, minWidth: lessonTap),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: placed ? Color.alphaBlend(th.acc.withValues(alpha: .14), p.cardC) : p.cardC,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: placed ? th.acc : p.line),
        ),
        // as wide as the piece (a Container's own alignment would stretch it over the whole row)
        child: Align(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(widget.pieces[k], style: F.s(20, family: F.hz, c: p.fg)),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: lessonTap + 16),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line),
            color: p.surface,
          ),
          child: Wrap(spacing: 6, runSpacing: 6, children: [for (final k in picked) chip(k, placed: true)]),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in order)
              AnimatedOpacity(
                opacity: picked.contains(k) ? 0 : 1,
                duration: motion(context, 160),
                child: IgnorePointer(ignoring: picked.contains(k), child: chip(k)),
              ),
          ],
        ),
        if (picked.isNotEmpty && widget.enabled)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => setState(picked.clear),
              style: TextButton.styleFrom(minimumSize: const Size(lessonTap, lessonTap)),
              child: Text(t.lsClear, style: F.s(14, w: FontWeight.w700, c: th.acc)),
            ),
          ),
      ],
    );
  }
}

/// options to pick from; after the pick the right one turns green and a wrong pick red
class Choices extends StatelessWidget {
  final List<String> opts;
  final int ans;
  final int? picked;
  final bool hanzi;
  final void Function(int k) onPick;
  const Choices({super.key, required this.opts, required this.ans, required this.picked, required this.onPick, this.hanzi = true});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var k = 0; k < opts.length; k++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Press(
              onTap: () => picked == null ? onPick(k) : null,
              label: opts[k],
              child: AnimatedContainer(
                duration: motion(context, 200),
                constraints: const BoxConstraints(minHeight: lessonTap + 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: picked == null
                      ? p.cardC
                      : k == ans
                      ? Color.alphaBlend(p.good.withValues(alpha: .16), p.cardC)
                      : k == picked
                      ? Color.alphaBlend(p.bad.withValues(alpha: .14), p.cardC)
                      : p.cardC,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: picked != null && k == ans ? p.good : (picked == k ? p.bad : p.line),
                    width: picked != null && (k == ans || k == picked) ? 2 : 1,
                  ),
                ),
                child: Text(
                  opts[k],
                  style: hanzi ? F.s(21, family: F.hz, c: p.fg, h: 1.3) : F.s(15.5, w: FontWeight.w600, c: p.fg, h: 1.35),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

