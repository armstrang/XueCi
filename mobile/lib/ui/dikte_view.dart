/// Dikte / Dictation inside Sharp Ear (app/dikte.dart): hear a line of a chapter dialogue (the recorded voice when the
/// voice pack has it, else the phone's), then type its pinyin or put its hanzi pieces in order; each syllable or piece
/// is marked, the line's translation follows.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/daily_talk.dart';
import '../app/dikte.dart';
import '../app/haptics.dart';
import '../app/syllabus.dart' show SyllabusEngine;
import '../app/voice_pack.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'motion.dart' show inkSwap;
import 'practice_kit.dart';
import 'theme.dart';
import 'widgets.dart' show GhostBtn, Tile;
import 'word_ui.dart' show speak;

/// the seed of the pieces' order; a screenshot test pins it so the pieces always stand in the same order
int? dikteSeed;

/// the mode picked last (kept while the app runs, not stored)
DkMode _lastMode = DkMode.pinyin;

class DikteView extends StatefulWidget {
  final int upTo;
  final ValueChanged<PracticeHead> onHead;
  const DikteView({super.key, required this.upTo, required this.onHead});
  @override
  State<DikteView> createState() => _DikteState();
}

class _DikteState extends State<DikteView> {
  late final dk = Dikte(app);
  DkMode mode = _lastMode;
  bool loading = true;
  DailyBank? bank;
  List<DikteLine>? run;
  int i = 0, right = 0;
  final _typed = TextEditingController();
  final _focus = FocusNode();
  List<String>? _pieces, _shuffled;
  final List<int> _pick = [];
  List<SylMark>? _marks; // pinyin mode, once checked
  List<bool>? _placed; // order mode, once checked

  @override
  void initState() {
    super.initState();
    Future.wait([Dikte.load(app.bundle), app.ensureDailyTalk()]).then((r) {
      if (!mounted) return;
      setState(() {
        loading = false;
        bank = r[1] as DailyBank?;
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _head();
    });
  }

  @override
  void dispose() {
    _typed.dispose();
    _focus.dispose();
    app.stopSpeaking();
    unawaited(VoicePack.instance.stop());
    super.dispose();
  }

  void _head() => widget.onHead(
    run != null && i < run!.length ? PracticeHead('${i + 1} / ${run!.length}', _leave) : PracticeHead(app.t.dkSub, null),
  );

  void _leave() {
    app.stopSpeaking();
    setState(() => run = null);
    _head();
  }

  void _start() {
    final r = dk.round(widget.upTo, mode);
    if (r.isEmpty) return;
    setState(() {
      run = r;
      i = 0;
      right = 0;
    });
    _prepare();
    _head();
  }

  void _prepare() {
    _typed.clear();
    _pick.clear();
    _marks = null;
    _placed = null;
    final line = run![i];
    _pieces = mode == DkMode.order ? line.pieces(app.lm) : null;
    _shuffled = _pieces == null ? null : ([..._pieces!]..shuffle(dikteSeed == null ? null : math.Random(dikteSeed)));
    // a shuffle that left the order as it was asks nothing
    if (_shuffled != null && _shuffled!.join() == _pieces!.join()) _shuffled = [..._pieces!.skip(1), _pieces!.first];
    unawaited(_say());
  }

  /// the recorded voice for a whole dialogue line when the voice pack has it, else the phone's voice
  Future<void> _say({bool slow = false}) async {
    final line = run![i];
    app.stopSpeaking();
    if (!slow && line.voice && line.turn >= 0 && await VoicePack.instance.play(line.talkId, line.turn)) return;
    await speak(line.zh, slow: slow, id: 'dk$i');
  }

  void _check() {
    final line = run![i];
    if (mode == DkMode.pinyin) {
      if (_typed.text.trim().isEmpty) return;
      _focus.unfocus();
      final m = dk.answerPinyin(line, _typed.text, widget.upTo);
      final ok = m.every((x) => x == SylMark.right);
      ok ? Hx.ok() : Hx.no();
      setState(() {
        _marks = m;
        if (ok) right++;
      });
    } else {
      final picked = [for (final k in _pick) _shuffled![k]];
      final pl = dk.answerOrder(line, _pieces!, picked, widget.upTo);
      final ok = pl.every((x) => x);
      ok ? Hx.ok() : Hx.no();
      setState(() {
        _placed = pl;
        if (ok) right++;
      });
    }
  }

  void _next() {
    app.stopSpeaking();
    setState(() => i++);
    _head();
    if (i >= run!.length) {
      Hx.win();
      return;
    }
    _prepare();
  }

  bool get _checked => _marks != null || _placed != null;

  @override
  Widget build(BuildContext context) {
    final String key;
    final Widget body;
    if (loading) {
      key = 'load';
      body = const PracticeSkeleton();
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
    final none = dk.candidates(widget.upTo, mode).isEmpty;
    return Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('听', style: F.s(44, family: F.brush, c: th.acc, h: 1)),
              const SizedBox(width: 14),
              Expanded(child: Text(t.dkIntro, style: F.s(14.5, c: p.fg, h: 1.45))),
            ],
          ),
          const SizedBox(height: 16),
          SegPill(
            items: [t.dkModePy, t.dkModeHz],
            selected: mode.index,
            onSelect: (k) => setState(() => mode = _lastMode = DkMode.values[k]),
          ),
          const SizedBox(height: 10),
          Text(mode == DkMode.pinyin ? t.dkHowPy : t.dkHowHz, style: F.s(13.5, c: p.soft, h: 1.45)),
          const SizedBox(height: 18),
          if (!app.canSpeak())
            Text(t.earNoTts, style: F.s(14, c: p.bad, h: 1.4))
          else if (none || Dikte.failed)
            Text(t.dkNone, style: F.s(14.5, c: p.fg, h: 1.4))
          else
            GoBtn(label: t.dkGo(dkRoundN), wide: true, onTap: _start),
        ],
      ),
    );
  }

  String _from(DikteLine line) {
    for (final ch in SyllabusEngine.chaptersFor(app, line.level)) {
      if (ch.talks.contains(line.talkId)) return app.t.dkFrom(ch.title[app.lang] ?? ch.title['en'] ?? ch.zhTag);
    }
    return '';
  }

  Widget _q(BuildContext context, DikteLine line) {
    final p = Th.of(context).p;
    final t = app.t;
    final from = _from(line);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Paper(
          child: Column(
            children: [
              Text(
                mode == DkMode.pinyin ? t.dkQPy : t.dkQHz,
                textAlign: TextAlign.center,
                style: F.s(17, w: FontWeight.w700, c: p.fg),
              ),
              if (from.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(from, textAlign: TextAlign.center, style: F.s(12.5, c: p.soft)),
              ],
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PlayDisc(onTap: _say, size: 84),
                  const SizedBox(width: 14),
                  Tonal(label: t.dkSlow, height: 44, onTap: () => _say(slow: true)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (mode == DkMode.pinyin) _typeArea(context) else _orderArea(context),
        if (_checked) ...[
          const SizedBox(height: 14),
          _feedback(context, line),
          const SizedBox(height: 14),
          GoBtn(label: t.earNext, wide: true, onTap: _next),
        ],
      ],
    );
  }

  Widget _typeArea(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Tile(
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: TextField(
            controller: _typed,
            focusNode: _focus,
            enabled: !_checked,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _check(),
            onChanged: (_) => setState(() {}),
            style: F.s(18, w: FontWeight.w600, c: p.fg),
            cursorColor: th.acc,
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: app.t.dkHint,
              hintStyle: F.s(18, c: p.soft),
            ),
          ),
        ),
        if (!_checked) ...[
          const SizedBox(height: 14),
          GoBtn(
            label: app.t.dkCheck,
            wide: true,
            icon: I.check,
            onTap: _typed.text.trim().isEmpty ? null : _check,
          ),
        ],
      ],
    );
  }

  Widget _orderArea(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final parts = _shuffled ?? const <String>[];
    final hz = F.s(19, w: FontWeight.w800, family: F.zh, c: p.fg);
    Widget piece(String s, VoidCallback? onTap, {bool placed = false, bool? ok}) => Press(
      onTap: onTap,
      scale: .94,
      label: s,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: ok == null ? p.surface : Color.alphaBlend((ok ? p.good : p.bad).withValues(alpha: .16), p.surface),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ok == null ? p.line : (ok ? p.good : p.bad), width: ok == null ? 1 : 2),
        ),
        child: Text(s, style: placed && ok == null ? hz.copyWith(color: th.acc) : hz, locale: const Locale('zh', 'CN')),
      ),
    );
    final full = _pick.length == parts.length && parts.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.line, width: 1.5))),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var k = 0; k < _pick.length; k++)
                piece(
                  parts[_pick[k]],
                  _checked ? null : () => setState(() => _pick.removeAt(k)),
                  placed: true,
                  ok: _placed == null ? null : _placed![k],
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (var k = 0; k < parts.length; k++)
              if (!_pick.contains(k)) piece(parts[k], _checked ? null : () => setState(() => _pick.add(k))),
          ],
        ),
        if (!_checked) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: GhostBtn(t.orderClear, wide: true, onTap: _pick.isEmpty ? null : () => setState(_pick.clear)),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: GoBtn(label: t.dkCheck, icon: I.check, onTap: full ? _check : null),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _feedback(BuildContext context, DikteLine line) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final marks = _marks;
    final hz = line.hanzi;
    final int got, all;
    if (marks != null) {
      got = marks.where((m) => m == SylMark.right).length;
      all = marks.length;
    } else {
      got = _placed!.where((x) => x).length;
      all = _placed!.length;
    }
    final ok = got == all;
    Color ink(int k) => marks == null
        ? p.fg
        : switch (marks[k]) {
            SylMark.right => p.good,
            SylMark.tone => p.fg,
            SylMark.wrong => p.bad,
          };
    Color? bar(int k) => marks == null
        ? null
        : switch (marks[k]) {
            SylMark.right => p.good,
            SylMark.tone => p.gold,
            SylMark.wrong => p.bad,
          };
    final tr = line.part ? '' : dikteTr(_scenario(line.talkId), line.turn, app.lang);
    return Paper(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            marks != null ? t.dkSylN(got, all) : t.dkPieceN(got, all),
            style: F.s(15, w: FontWeight.w800, c: ok ? p.good : p.bad),
          ),
          const SizedBox(height: 10),
          // the line: each hanzi under its syllable, marked
          Wrap(
            spacing: 2,
            runSpacing: 8,
            children: [
              for (var k = 0; k < hz.length; k++)
                Container(
                  constraints: const BoxConstraints(minWidth: 34),
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(line.syl[k], style: F.s(13, w: FontWeight.w700, c: ink(k))),
                      Text(hz[k], style: F.s(24, family: F.hz, w: FontWeight.w600, c: p.fg, h: 1.25)),
                      if (bar(k) != null)
                        Container(
                          width: 22,
                          height: 3,
                          decoration: BoxDecoration(color: bar(k), borderRadius: BorderRadius.circular(2)),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          if (marks != null && !ok) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                MarkKey(p.good, t.dkKRight),
                MarkKey(p.gold, t.dkKTone),
                MarkKey(p.bad, t.dkKWrong),
              ],
            ),
          ],
          if (tr.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(tr, style: F.s(14, c: p.soft, h: 1.4)),
          ],
        ],
      ),
    );
  }

  DailyScenario? _scenario(String id) {
    for (final s in bank?.all ?? const <DailyScenario>[]) {
      if (s.id == id) return s;
    }
    return null;
  }

  Widget _end(BuildContext context) {
    final p = Th.of(context).p;
    final t = app.t;
    return Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.dkDone(right, run!.length), style: F.s(22, family: F.news, w: FontWeight.w500, c: p.fg)),
          const SizedBox(height: 18),
          GoBtn(label: t.earAgain, wide: true, onTap: _start),
          const SizedBox(height: 10),
          Tonal(label: t.wrFinish, onTap: _leave),
        ],
      ),
    );
  }
}
