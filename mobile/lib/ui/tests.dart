/// The two tests that move the realm (placement.js, breakthrough.js) and the gate after 飞升 (gate.js).
/// Placement test: 60 timed questions that adapt to the answers (an exam: "don't know" and time out are wrong). Tribulation (雷劫): the breakthrough as a series of strikes,
/// one per skill, with no feedback until the end; each strike opens with a bolt of lightning, a pass ends in gold.
/// One test a week; leaving a test after 10 answers still uses it (leaveTest).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../app/runner.dart';
import '../app/syllabus.dart' show SyllabusEngine;
import '../engine/learn.dart';
import '../engine/model.dart';
import '../i18n/l10.dart';
import 'donate.dart';
import 'focus.dart';
import 'gate_rite.dart';
import 'goal.dart';
import 'glass.dart';
import 'icons.dart';
import 'realm.dart';
import 'sheet.dart';
import 'shell.dart' show navKey;
import 'run_view.dart' show OptBtn, DottedBox, OrderPad, qPrompt, qOptLabel;
import 'theme.dart';
import 'widgets.dart';
import 'word_ui.dart';

PtState? _pt;
Item? _ptIt;
PtResult? _ptRes;
Trib? _bt;
TribResult? _btRes;

/// called before every screen change (App.beforeShow): leaving a test after 10 answers counts as this week's test
void leaveTest() {
  final lm = app.lm;
  if (app.screen == 'placement' && _pt != null && _ptRes == null && _pt!.items.length >= 10) lm.noteTest();
  if (app.screen == 'bt' && _bt != null && _btRes == null && _bt!.i >= 10) lm.noteTest();
  _btTimer?.cancel();
  _pt = null;
  _ptIt = null;
  _ptRes = null;
  _bt = null;
  _btRes = null;
}

Timer? _btTimer;
App? _owner;

/// the test state belongs to one App (tests boot several)
void _own() {
  if (identical(_owner, app)) return;
  _owner = app;
  _btTimer?.cancel();
  _pt = null;
  _ptIt = null;
  _ptRes = null;
  _bt = null;
  _btRes = null;
}

/// screenshots: answer placement questions (right while [right] says so) until one that [want] picks is up, or
/// (want null) to the end and show the result
@visibleForTesting
void ptJump(bool Function(Item it)? want, {bool Function(Item it)? right}) {
  final lm = app.lm;
  _own();
  _pt ??= lm.ptStart();
  while (_pt!.items.length < LM.ptN) {
    _ptIt ??= lm.ptNext(_pt!);
    if (_ptIt == null) break;
    if (want != null && want(_ptIt!)) break;
    lm.ptAnswer(_pt!, _ptIt!, (right?.call(_ptIt!) ?? true) ? 'ok' : 'ng');
    _ptIt = null;
  }
  if (want == null) {
    _ptRes = lm.ptResult(_pt!);
    lm.placementDone(_ptRes!);
  }
  app.changed();
}

/// screenshots: the tribulation at the first question of a strike (the ones before answered right)
@visibleForTesting
void btJump(String strike) {
  final st = _bt;
  if (st == null) return;
  while (st.i < st.items.length && st.items[st.i].strike != strike) {
    st.items[st.i].r = 'ok';
    st.right++;
    st.i++;
  }
  app.changed();
}

// ---------------------------------------------------------------- shared pieces
class _Page extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final ScrollController? scroll;
  const _Page({required this.title, required this.children, this.scroll});
  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return SingleChildScrollView(
      controller: scroll,
      padding: EdgeInsets.fromLTRB(16, pad.top + 10, 16, pad.bottom + 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Capsule(title: title), const SizedBox(height: 12), ...children],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final List<Widget> children;
  final CrossAxisAlignment cross;
  const _Card(this.children, {this.cross = CrossAxisAlignment.center});
  @override
  Widget build(BuildContext context) => Glass(
    solid: true,
    radius: 30,
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
    child: Column(crossAxisAlignment: cross, children: children),
  );
}

Widget _big(BuildContext context, String hz, {Color? c}) => Padding(
  padding: const EdgeInsets.only(bottom: 4),
  child: Text(hz, style: F.s(60, w: FontWeight.w900, family: F.hz, c: c ?? Th.of(context).p.t(5), h: 1.1)),
);
Widget _h3(BuildContext context, String s) => Padding(
  padding: const EdgeInsets.only(top: 4, bottom: 8),
  child: Semantics(
    header: true,
    child: Text(s, textAlign: TextAlign.center, style: F.s(19, w: FontWeight.w800, c: Th.pal(context).fg, h: 1.3)),
  ),
);
/// a note: a short line sits centred, a paragraph reads from the left (centred lines are hard to follow)
Widget _note(BuildContext context, String s, {TextAlign? align}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: SizedBox(
    width: double.infinity,
    child: Rich(
      s,
      align: align ?? (plainText(s).length > 72 ? TextAlign.start : TextAlign.center),
      style: F.s(14.5, c: Th.pal(context).soft, h: 1.45),
      boldColor: Th.pal(context).fg,
    ),
  ),
);

Widget _head(BuildContext context, int i, int n) {
  final th = Th.of(context);
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Text(app.t.qN(i, n), style: F.s(12.5, c: th.p.soft, feat: F.tab)),
        const Spacer(),
        SizedBox(width: 120, child: StackBar([((i - 1) / math.max(1, n)).clamp(0.0, 1.0)].map((x) => (x, th.acc)).toList(), height: 5)),
      ],
    ),
  );
}

/// the screen a test shows while this week's test is used
Widget lockedCard(BuildContext context) {
  final t = app.t;
  return _Card([
    _big(context, '静'),
    _h3(context, t.testLocked),
    _note(context, t.testNext(app.dateS(app.tDate(app.lm.nextTestAt())))),
    _note(context, t.testWhy),
    const SizedBox(height: 12),
    MainBtn(t.sumHome, wide: true, onTap: () => app.go('home')),
  ]);
}

/// a question card: the prompt, the options (or the typing box, or the pieces of a sentence), "Don't know".
/// pm (placement): type the pinyin first, then pick the meaning; the typed result waits in [Item.extra].
class _QCard extends StatefulWidget {
  final Item it;
  final int? pick; // -1 don't know
  final void Function(int i) onPick;
  final void Function(String typed)? onTyped;
  final void Function(List<String> order)? onOrder;
  final String aid;
  const _QCard({super.key, required this.it, required this.pick, required this.onPick, this.onTyped, this.onOrder, this.aid = 'test'});
  @override
  State<_QCard> createState() => _QCardState();
}

class _QCardState extends State<_QCard> {
  final _in = TextEditingController();
  final _focus = FocusNode();
  @override
  void initState() {
    super.initState();
    final it = widget.it;
    if ((it.q == 'l' || it.q == 'lm') && app.ttsOK) {
      Timer(const Duration(milliseconds: 250), () {
        if (mounted && widget.pick == null) speak(it.d.h);
      });
    }
    if (it.q == 'p' || it.q == 'pm') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _typing => widget.it.q == 'p' || (widget.it.q == 'pm' && widget.it.extra == null);

  void _submit() {
    if (_in.text.trim().isEmpty || widget.pick != null) return;
    final it = widget.it;
    if (it.q == 'pm') {
      it.typedText = _in.text;
      it.extra = app.lm.pyCheck(it.d, _in.text).ok;
      _focus.unfocus();
      setState(() {});
      return;
    }
    widget.onTyped?.call(_in.text);
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final it = widget.it;
    final busy = widget.pick != null;
    final pt = widget.aid == 'pt';
    final c = <Widget>[];
    if (it.q == 'pm') {
      // the two steps as chips
      Widget chip(String s, bool on) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: on ? p.gold : p.sunk, borderRadius: BorderRadius.circular(99)),
        child: Text(s, style: F.s(11.5, w: FontWeight.w800, c: on ? Pal.on(p.gold) : p.soft)),
      );
      c.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [chip(it.extra == null ? t.ptStep1 : '${t.ptStep1} ✓', it.extra == null), chip(t.ptStep2, it.extra != null)],
          ),
        ),
      );
    }
    c.add(qPrompt(context, it, aid: widget.aid));
    if (it.q == 'wo') {
      c.addAll([const SizedBox(height: 10), OrderPad(it, key: ValueKey(it), onDone: busy ? null : widget.onOrder)]);
      if (pt) c.add(Padding(padding: const EdgeInsets.only(top: 8), child: Text(t.ptOrderNote, textAlign: TextAlign.center, style: F.s(12, c: p.soft))));
    } else if (_typing) {
      c.addAll([
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Glass(
                solid: true,
                radius: 14,
                child: TextField(
                  controller: _in,
                  focusNode: _focus,
                  readOnly: busy,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  style: F.s(18, w: FontWeight.w700, c: p.fg),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: t.pyPh,
                    hintStyle: F.s(16, c: p.mute),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            MainBtn(
              it.q == 'pm' ? t.ptNext : t.pyCheck,
              onTap: busy ? null : _submit,
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            ),
          ],
        ),
        Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 0), child: Rich(t.pyHelp, style: F.s(13.5, c: p.soft, h: 1.45))),
      ]);
    } else {
      final n = it.words?.length ?? it.tones!.length;
      c.add(const SizedBox(height: 14));
      for (var i = 0; i < n; i++) {
        if (i > 0) c.add(const SizedBox(height: 8));
        c.add(OptBtn(n: i + 1, label: qOptLabel(context, it.q == 'pm' || it.q == 'lm' ? (Item.q(it.d, 'm')..words = it.words) : it, i), selected: widget.pick == i, onTap: busy ? null : () => widget.onPick(i)));
      }
      if (it.q == 'pm') c.add(Padding(padding: const EdgeInsets.only(top: 8), child: Text(t.ptBoth, textAlign: TextAlign.center, style: F.s(12, c: p.soft))));
    }
    {
      c.add(const SizedBox(height: 10));
      c.add(
        Press(
          onTap: busy ? null : () => widget.onPick(-1),
          scale: .97,
          label: t.idk,
          child: Container(
            decoration: BoxDecoration(
              color: widget.pick == -1 ? th.acc.withValues(alpha: .14) : null,
              borderRadius: BorderRadius.circular(14),
            ),
            child: DottedBox(
              child: Padding(
                padding: const EdgeInsets.all(11),
                child: Text(t.idk, textAlign: TextAlign.center, style: F.s(14, w: FontWeight.w700, c: p.soft)),
              ),
            ),
          ),
        ),
      );
      if (pt) c.add(Padding(padding: const EdgeInsets.only(top: 6), child: Text(t.ptIdkNote, textAlign: TextAlign.center, style: F.s(12, c: p.soft))));
    }
    return Glass(
      solid: true,
      radius: 30,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: c),
    );
  }
}

/// a question's clock: a ring that empties, the seconds left in it; red for the last 5 seconds
class _Clock extends StatelessWidget {
  final int sec;
  const _Clock(this.sec, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: Duration(seconds: sec),
        builder: (c, v, _) {
          final left = (v * sec).ceil();
          final col = left <= 5 ? p.bad : p.gold;
          return Semantics(
            label: app.t.ptSecLeft(left),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(child: CircularProgressIndicator(value: v, strokeWidth: 4, color: col, backgroundColor: p.sunk)),
                  Text('$left', style: F.s(14, w: FontWeight.w800, c: p.fg, feat: F.tab)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

bool _leavingTest = false;
void _confirmLeaveTest(BuildContext context) {
  if (_leavingTest) return;
  _leavingTest = true;
  final t = app.t;
  final p = Th.themePal(context);
  openSheet<bool>(
    context,
    (c) => SheetBody(
      title: t.testLeaveT,
      children: [
        Text(t.testLeaveD, style: F.s(14, c: p.soft, h: 1.45)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: GhostBtn(t.testLeaveStay, wide: true, onTap: () => Navigator.of(c).pop(false))),
            const SizedBox(width: 10),
            Expanded(child: MainBtn(t.testLeaveGo, wide: true, color: p.bad, onTap: () => Navigator.of(c).pop(true))),
          ],
        ),
      ],
    ),
  ).then((leave) {
    _leavingTest = false;
    if (leave == true) app.go('home');
  });
}

// ---------------------------------------------------------------- the placement test
class PlacementScreen extends StatefulWidget {
  const PlacementScreen({super.key});
  @override
  State<PlacementScreen> createState() => _PlacementScreenState();
}

class _PlacementScreenState extends State<PlacementScreen> {
  int? pick;
  int t0 = 0;
  Timer? _tm;
  Item? _timed;

  @override
  void initState() {
    super.initState();
    app.backHook = _onBack;
  }

  bool _onBack() {
    if (_pt != null && _ptRes == null && _pt!.items.isNotEmpty) {
      _confirmLeaveTest(context);
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    if (app.backHook == _onBack) app.backHook = null;
    _tm?.cancel();
    super.dispose();
  }

  void _begin() {
    final o = app.lm.ptOpen();
    if (o == 'first' || o == 'retake') {
      app.lm.ptTts = app.ttsOK;
      _pt = app.lm.ptStart();
      // the Syllabus Map's change-level test: its 14-day wait starts now, not when its button was tapped
      if (app.realmJumpPending) SyllabusEngine.recordRealmJump(app);
    }
    app.realmJumpPending = false;
    setState(() {});
  }

  /// the answer to the current question: right or not; "don't know" (idk) and out of time (to) are wrong
  void _answer(Item it, bool ok, {String? r, String? x, int? option}) {
    if (_ptIt != it || pick != null) return;
    _tm?.cancel();
    final lm = app.lm;
    final res = r ?? (ok ? 'ok' : 'ng');
    lm.answer(it.d, Ans(LM.logQ(it.q!), res == 'ok', ms: nowMs() - t0, x: x, placement: true));
    lm.ptAnswer(_pt!, it, res);
    it.done = true;
    app.runner.studied();
    setState(() => pick = option ?? (res == 'idk' ? -1 : -2));
    Timer(const Duration(milliseconds: 160), () {
      if (!mounted || _ptIt != it) return;
      _ptIt = null;
      pick = null;
      if (_pt!.items.length >= LM.ptN) {
        _finish();
      } else {
        setState(() {});
      }
    });
  }

  void _pick(int i) {
    final it = _ptIt;
    if (it == null || pick != null) return;
    if (i < 0) return _answer(it, false, r: 'idk');
    final ok = i == it.ans && (it.q != 'pm' || it.extra == true);
    final x = !ok && it.q != 's' && it.q != 'pm' && it.words != null ? it.words![i].id : null;
    _answer(it, ok, x: x, option: i);
  }

  void _typed(String v) {
    final it = _ptIt;
    if (it == null) return;
    _answer(it, app.lm.pyCheck(it.d, v).ok);
  }

  void _order(List<String> o) {
    final it = _ptIt;
    if (it == null) return;
    _answer(it, o.join() == (app.lm.ptPieces(it.d) ?? const []).join());
  }

  void _finish() {
    _tm?.cancel();
    final lm = app.lm;
    final r = _ptRes = lm.ptResult(_pt!);
    lm.placementDone(r);
    Hx.seal();
    app.runner.reset();
    final l = lm.baseLevel();
    if (l != app.level) {
      app.setLevel(l);
    } else {
      app.changed();
    }
    app.toast(app.t.ptDone(app.rn[lm.realm()]));
    if (mounted) setState(() {});
  }

  /// each level: right answers of the questions it got, and whether it was passed
  Widget _levels(BuildContext context, PtResult r) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final rows = <Widget>[];
    for (var l = 1; l <= r.lvN.length; l++) {
      final n = r.lvN[l - 1], ok = r.lvOk[l - 1];
      if (n == 0) continue;
      final pass = l <= r.m;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            children: [
              SizedBox(width: 56, child: Text('HSK $l', style: F.s(13.5, w: FontWeight.w800, c: p.fg))),
              Expanded(child: StackBar([(ok / n, pass ? p.good : p.bad)], height: 7)),
              SizedBox(width: 54, child: Text('$ok/$n', textAlign: TextAlign.right, style: F.s(13, c: p.soft, feat: F.tab))),
              SizedBox(width: 22, child: Text(pass ? '✓' : '×', textAlign: TextAlign.right, style: F.s(13, w: FontWeight.w800, c: pass ? p.good : p.bad))),
            ],
          ),
        ),
      );
    }
    final next = r.m + 1;
    String? why;
    if (next <= r.lvN.length && r.lvN[next - 1] > 0) {
      final n = r.lvN[next - 1], ok = r.lvOk[next - 1];
      why = t.ptLvWhy(next, (ok * 100 / n).round(), next >= 5 ? 80 : 75);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Text(
            t.ptLvT,
            style: F.s(13, w: FontWeight.w700, c: p.soft),
          ),
        ),
        ...rows,
        if (why != null) _note(context, why, align: TextAlign.start),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    _own();
    final t = app.t;
    final lm = app.lm;
    final p = Th.pal(context);
    List<Widget> body;
    if (_ptRes != null) {
      final r = _ptRes!, rr = lm.realm();
      body = [
        _Card([
          Text(t.ptResT, style: F.s(14, w: FontWeight.w800, c: p.soft)),
          const SizedBox(height: 6),
          RealmHead(rr, big: true),
          _note(context, t.ptResN(r.right, r.n, r.idk)),
          _note(context, r.m > 0 ? t.ptResM(r.m) : t.ptRes0),
          if (r.lvN.isNotEmpty) _levels(context, r),
          if (rr >= 1 && rr <= 6) StageBox(rr),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: GhostBtn(t.sumHome, wide: true, onTap: () => app.go('home'))),
              const SizedBox(width: 10),
              Expanded(
                child: MainBtn(
                  t.ptGoal,
                  wide: true,
                  onTap: () {
                    final lv = lm.baseLevel();
                    app.go('home');
                    Timer(const Duration(milliseconds: 300), () {
                      final c = navKey.currentContext;
                      if (c != null) openGoal(c, false, null, lv);
                    });
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SoulBtn(),
        ], cross: CrossAxisAlignment.stretch),
      ];
    } else if (_pt == null) {
      final o = lm.ptOpen();
      if (o == 'wait') {
        body = [lockedCard(context)];
      } else if (o == null) {
        body = [
          _Card([
            _big(context, '门'),
            _h3(context, t.ptClosedT),
            _note(context, t.ptClosed),
            const SizedBox(height: 12),
            MainBtn(t.sumHome, wide: true, onTap: () => app.go('home')),
          ]),
        ];
      } else {
        body = [
          _Card([
            _big(context, '测', c: p.t(3)),
            _h3(context, t.ptIntroT),
            _note(context, t.ptIntro),
            _note(context, t.ptIntro2),
            if (!app.ttsOK) _note(context, t.ptNoTts),
            _note(context, o == 'retake' ? t.ptRetakeNote(app.dateS(app.tDate(lm.ptRetakeUntil()))) : t.ptOnce),
            const SizedBox(height: 14),
            MainBtn(t.ptBegin, wide: true, onTap: _begin),
          ]),
        ];
      }
    } else {
      if (_ptIt == null) {
        _ptIt = lm.ptNext(_pt!);
        t0 = nowMs();
        if (_ptIt == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
          return const SizedBox();
        }
      }
      final it = _ptIt!;
      if (!identical(_timed, it)) {
        _timed = it;
        _tm?.cancel();
        _tm = Timer(Duration(seconds: it.limit ?? 20), () {
          if (mounted && _ptIt == it && pick == null) _answer(it, false, r: 'to');
        });
      }
      final n = _pt!.items.length;
      final th = Th.of(context);
      body = [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Text(t.qN(n + 1, LM.ptN), style: F.s(12.5, c: th.p.soft, feat: F.tab)),
              const SizedBox(width: 12),
              Expanded(child: StackBar([((n) / LM.ptN).clamp(0.0, 1.0)].map((x) => (x, th.acc)).toList(), height: 5)),
              const SizedBox(width: 12),
              _Clock(it.limit ?? 20, key: ValueKey(it)),
            ],
          ),
        ),
        _EnterQ(
          key: ValueKey(it),
          child: _QCard(key: ValueKey(it), it: it, pick: pick, onPick: _pick, onTyped: _typed, onOrder: _order, aid: 'pt'),
        ),
      ];
    }
    return _Page(title: t.ptT, children: body);
  }
}

/// Single-child upward fade-slide entry so the previous question unmounts immediately on advance (no ghost buttons).
class _EnterQ extends StatelessWidget {
  final Widget child;
  const _EnterQ({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final dur = motion(context, 180);
    if (dur == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: dur,
      curve: Curves.easeOutCubic,
      builder: (_, v, ch) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 8), child: ch),
      ),
      child: child,
    );
  }
}

class _SoulBtn extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GhostBtn(
    '${app.t.soulGo} ›',
    wide: true,
    lead: Text('识海', style: F.s(14, w: FontWeight.w900, family: F.hz, c: Th.of(context).acc)),
    onTap: () => app.go('soul'),
  );
}

// ---------------------------------------------------------------- the tribulation
/// a strike's breath sign (or the golden light of a pass), over the whole screen
final ValueNotifier<({String? hz, bool gold, int seed})?> boltV = ValueNotifier(null);
void bolt(String? hz, {bool gold = false}) {
  boltV.value = (hz: hz, gold: gold, seed: DateTime.now().microsecondsSinceEpoch);
  (gold ? Hx.win : Hx.seal).play();
}

class BoltLayer extends StatefulWidget {
  const BoltLayer({super.key});
  @override
  State<BoltLayer> createState() => _BoltLayerState();
}

class _BoltLayerState extends State<BoltLayer> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this);
  ({String? hz, bool gold, int seed})? cur;

  @override
  void initState() {
    super.initState();
    boltV.addListener(_on);
  }

  void _on() {
    final v = boltV.value;
    if (v == null) return;
    setState(() => cur = v);
    c.duration = Duration(milliseconds: v.gold ? 1050 : 620);
    c.forward(from: 0);
  }

  @override
  void dispose() {
    boltV.removeListener(_on);
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = cur;
    if (v == null) return const SizedBox.shrink();
    final th = Th.of(context);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: c,
            builder: (ctx, _) {
              final x = c.value;
              if (!c.isAnimating && x >= 1) return const SizedBox.shrink();
              double op;
              // Josh, Nov 2026: calm, no lightning: the strike's sign rises softly and fades like breath
              if (reduce) {
                op = x < .35 ? x / .35 * .7 : .7 * (1 - (x - .35) / .65);
              } else if (v.gold) {
                op = x < .25 ? x / .25 : 1 - (x - .25) / .75;
              } else {
                op = math.sin(math.pi * x) * .85;
              }
              final sc = v.gold || reduce ? 1.0 : .94 + .06 * x;
              return Opacity(
                opacity: op.clamp(0, 1).toDouble(),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: v.gold
                            ? RadialGradient(
                                center: const Alignment(0, -.24),
                                radius: .75,
                                colors: [th.p.gold.withValues(alpha: .55), th.p.gold.withValues(alpha: 0)],
                              )
                            : RadialGradient(
                                center: const Alignment(0, -.1),
                                radius: .6,
                                colors: [th.p.gold.withValues(alpha: .16), th.p.gold.withValues(alpha: 0)],
                              ),
                      ),
                    ),
                    if (!v.gold && v.hz != null)
                      Center(
                        child: Transform.scale(
                          scale: sc.toDouble(),
                          child: Text(
                            v.hz!,
                            style: F.s(112, w: FontWeight.w700, family: F.hz, c: th.p.dark ? th.p.gold : const Color(0xff8a5a12), h: 1).copyWith(
                              shadows: [Shadow(color: th.p.gold.withValues(alpha: .45), blurRadius: 30)],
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
      ),
    );
  }
}

class TribScreen extends StatefulWidget {
  const TribScreen({super.key});
  @override
  State<TribScreen> createState() => _TribScreenState();
}

class _TribScreenState extends State<TribScreen> {
  int? pick;
  int t0 = 0;
  Item? bolted;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    app.backHook = _onBack;
  }

  bool _onBack() {
    if (_bt != null && _btRes == null && _bt!.i > 0) {
      _confirmLeaveTest(context);
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    if (app.backHook == _onBack) app.backHook = null;
    _btTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _begin() {
    final lm = app.lm;
    if (lm.btOpen() && lm.canTest()) _bt = lm.btStart();
    setState(() {});
  }

  /// i: an option, −1 don't know, −2 typed right, −3 out of time, −4 typed wrong
  void _pick(int i) {
    final st = _bt;
    final it = st == null || st.i >= st.items.length ? null : st.items[st.i];
    if (it == null || pick != null) return;
    _btTimer?.cancel();
    final lm = app.lm;
    final ms = nowMs() - t0;
    final late = it.limit != null && ms > it.limit! * 1000 + 150;
    final r = late || i == -3 ? 'to' : (i == -1 ? 'idk' : (i == -2 || i == it.ans ? 'ok' : 'ng'));
    final x = r == 'ng' && i >= 0 && it.q != 's' && it.q != 't' && it.words != null ? it.words![i].id : null;
    it.r = r;
    if (r == 'ok') st!.right++;
    lm.answer(it.d, Ans(LM.logQ(it.q!), r == 'ok', ms: ms, x: x, exam: true));
    app.runner.studied();
    setState(() => pick = i);
    Timer(const Duration(milliseconds: 160), () {
      if (!mounted || _bt != st) return;
      st!.i++;
      pick = null;
      if (st.i >= st.items.length) {
        _done();
      } else {
        setState(() {});
        if (_scroll.hasClients) _scroll.jumpTo(0);
      }
    });
  }

  void _done() {
    _btTimer?.cancel();
    final lm = app.lm;
    final res = _btRes = lm.btFinish(_bt!);
    if (!res.pass) {
      Hx.lose();
      // 金石为开: a breakthrough passed after one failed (app/rewards.dart)
      if (!_bt!.makeup) app.rw.noteTribFail(_bt!.r);
    }
    if (res.pass) {
      bolt(null, gold: true);
      if (!res.gate) {
        final l = lm.baseLevel();
        if (l != app.level) {
          app.setLevel(l);
        } else {
          app.changed();
        }
        app.toast(app.t.btToast(app.rn[res.r]));
      } else {
        app.changed();
      }
    } else {
      app.changed();
    }
    if (mounted) setState(() {});
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    _own();
    final t = app.t;
    return Stack(
      fit: StackFit.expand,
      children: [
        _Page(title: t.btT, scroll: _scroll, children: _body(context)),
        const Positioned.fill(child: BoltLayer()),
      ],
    );
  }

  List<Widget> _body(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final lm = app.lm;
    final r = lm.realm();
    if (_btRes != null) return [_result(context, _btRes!)];
    if (_bt == null) {
      if (!lm.btOpen()) {
        return [
          _Card([
            RealmHead(r),
            StageBox(r),
            _note(context, app.memo('stability', lm.stability).ok ? t.btNotOpen : t.btUnstable),
            const SizedBox(height: 12),
            MainBtn(t.sumHome, wide: true, onTap: () => app.go('home')),
          ]),
        ];
      }
      if (!lm.canTest()) return [lockedCard(context)];
      final mk = lm.makeupOpen();
      final l = mk ? 6 : lm.realmLevel(r);
      final to = mk ? 7 : r + 1;
      final cut = (LM.cutOf(l) * 100).round();
      final list = LM.strikes.where((s) => (!s.band || l >= 7) && (!s.tts || app.ttsOK)).toList();
      return [
        _Card([
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(app.rn[r], style: F.s(34, w: FontWeight.w900, family: F.hz, c: rcol(context, r), ls: 2)),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('→', style: F.s(22, c: p.soft))),
              Text(mk ? '补劫' : app.rn[to], style: F.s(34, w: FontWeight.w900, family: F.hz, c: rcol(context, to), ls: 2)),
            ],
          ),
          _h3(context, mk ? t.mkIntroT(null) : t.btIntroT(L10.text(t.realmM[to]))),
          const SizedBox(height: 4),
          for (final s in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: th.acc.withValues(alpha: .5), width: 1.5)),
                    child: Text(s.hz, style: F.s(17, w: FontWeight.w900, family: F.hz, c: p.dark ? th.acc : Color.lerp(th.acc, p.fg, .50), h: 1)),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(L10.text(t.strike[s.k]), style: F.s(14, w: FontWeight.w800, c: p.fg, h: 1.3)),
                        Text(
                          '${s.n} ${t.strikeQ}${s.timed ? ' · ${t.strikeTime(LM.limitOf(l))}' : ''}',
                          style: F.s(12, c: p.soft, h: 1.3),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Tile(
            margin: const EdgeInsets.only(top: 12, bottom: 16),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            radius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Rich(t.btRule(cut), style: F.s(13, c: p.fg, h: 1.45)),
                const SizedBox(height: 6),
                Rich(t.btQuality, style: F.s(13, c: p.fg, h: 1.45)),
                if (!app.ttsOK) ...[const SizedBox(height: 6), Rich(t.strikeNoTts, style: F.s(13.5, c: p.soft, h: 1.45))],
                const SizedBox(height: 6),
                Rich(t.btIntro2, style: F.s(13.5, c: p.soft, h: 1.45)),
              ],
            ),
          ),
          MainBtn(t.btBegin, wide: true, onTap: _begin),
        ], cross: CrossAxisAlignment.stretch),
      ];
    }
    final st = _bt!;
    if (st.i >= st.items.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _done());
      return const [];
    }
    final it = st.items[st.i];
    final s = st.strikes.firstWhere((x) => x.k == it.strike);
    if (!identical(bolted, it) && pick == null) {
      bolted = it;
      t0 = nowMs();
      _btTimer?.cancel();
      if (it.limit != null) {
        _btTimer = Timer(Duration(seconds: it.limit!), () {
          if (mounted && _bt == st && st.items[st.i] == it && pick == null) _pick(-3);
        });
      }
    }
    return [
      _head(context, st.i + 1, st.items.length),
      // the strikes as a row of seals: done, current, still to come
      Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 6),
        child: ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final x in st.strikes.where((x) => !x.skipped && x.n > 0))
                Builder(
                  builder: (c) {
                    final a = st.items.indexWhere((y) => y.strike == x.k), z = a + x.n;
                    final done = st.i >= z, cur = !done && st.i >= a;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Transform.scale(
                        scale: cur ? 1.12 : 1,
                        child: Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: done ? th.acc.withValues(alpha: .18) : null,
                            border: Border.all(color: cur ? th.acc : (done ? th.acc.withValues(alpha: .5) : p.line), width: 1.5),
                          ),
                          child: Text(x.hz, style: F.s(14, w: FontWeight.w900, family: F.hz, c: cur || done ? th.acc : p.mute, h: 1)),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: s.hz, style: F.s(16, w: FontWeight.w900, family: F.hz, c: th.acc)),
              TextSpan(text: ' ${L10.text(t.strike[s.k])}'),
            ],
          ),
          textAlign: TextAlign.center,
          style: F.s(13, w: FontWeight.w700, c: p.soft),
        ),
      ),
      if (it.limit != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: Container(
              height: 5,
              color: p.sunk,
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                key: ValueKey(it),
                tween: Tween(begin: 1, end: 0),
                duration: Duration(seconds: it.limit!),
                builder: (c, v, _) => FractionallySizedBox(widthFactor: v, heightFactor: 1, child: ColoredBox(color: th.acc)),
              ),
            ),
          ),
        ),
      _EnterQ(
        key: ValueKey(it),
        child: _QCard(
          key: ValueKey(it),
          it: it,
          pick: pick,
          onPick: _pick,
          onTyped: (v) => _pick(app.lm.pyCheck(it.d, v).ok ? -2 : -4),
          onOrder: (o) => _pick(o.join() == (app.lm.ptPieces(it.d) ?? const []).join() ? -2 : -4),
        ),
      ),
    ];
  }

  Widget _result(BuildContext context, TribResult x) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final lm = app.lm;
    final to = x.makeup ? 7 : x.r;
    final rows = Column(
      children: [
        // each strike: its name and score on one line, the bar under them at full width (no squeezed label)
        for (final s in x.strikes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: s.hz, style: F.s(15, w: FontWeight.w900, family: F.hz)),
                            TextSpan(text: ' ${L10.text(t.strike[s.k])}'),
                          ],
                        ),
                        style: F.s(14, w: FontWeight.w600, c: !s.skipped && !s.pass ? p.bad : p.fg),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      s.skipped ? t.strikeSkip : '${s.right}/${s.n}',
                      style: F.s(14, w: FontWeight.w800, c: !s.skipped && !s.pass ? p.bad : p.fg, feat: F.tab),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    height: 6,
                    color: p.sunk,
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: (s.skipped || s.n == 0 ? 0 : s.right / s.n).clamp(0, 1).toDouble(),
                      heightFactor: 1,
                      child: ColoredBox(color: s.skipped ? p.mute : (s.pass ? p.good : p.bad)),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    if (x.pass) {
      return _Card([
        Text('${x.makeup ? '补劫' : '突破'} · ${t.btPassT}', style: F.s(14, w: FontWeight.w800, c: p.soft)),
        const SizedBox(height: 6),
        RealmHead(to, big: true),
        if (x.grade > 0) BigGrade(x.grade, to),
        if (x.grade > 0) _note(context, L10.text(t.gradeM[x.grade])),
        _note(context, t.btPass(app.rn[to], L10.text(t.realmM[to]))),
        _note(context, t.btScore(x.right, x.n)),
        rows,
        TextButton(
          onPressed: () => app.openShare?.call(context),
          child: Text('${t.shareGo} · ${t.shareT} ›', style: F.s(12.5, w: FontWeight.w800, c: th.acc)),
        ),
        const SizedBox(height: 6),
        if (!x.gate && !x.makeup) DonateAsk(to),
        if (x.gate)
          MainBtn(t.gateGo, wide: true, onTap: () => openGate(context, true))
        else
          Row(
            children: [
              Expanded(child: GhostBtn(t.sumHome, wide: true, onTap: () => app.go('home'))),
              const SizedBox(width: 10),
              Expanded(child: MainBtn(t.soulGo, wide: true, onTap: () => app.go('soul'))),
            ],
          ),
      ]);
    }
    final failed = x.strikes.where((s) => !s.pass).map((s) => s.hz).join(' ');
    return _Card([
      _big(context, '未破'),
      _h3(context, t.btFailT),
      _note(context, t.btFail(x.right, x.n, (x.need * 100).round())),
      rows,
      _note(context, '${failed.isNotEmpty ? t.btFailStrike(failed) : ''} ${t.btGrow}'.trim()),
      if (x.weak.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 6),
          child: Text(t.btWeak, style: F.s(12, w: FontWeight.w800, c: p.soft)),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final d in x.weak.take(12))
              Tile(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                radius: 999,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Hz(d, size: 16, weight: FontWeight.w900, family: F.hz),
                    const SizedBox(width: 6),
                    Flexible(child: Text(app.m1(d), maxLines: 1, overflow: TextOverflow.ellipsis, style: F.s(12.5, c: p.fg))),
                  ],
                ),
              ),
          ],
        ),
      ],
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon2(I.lock, size: 14, color: p.soft),
            const SizedBox(width: 6),
            Flexible(child: Text(t.testNext(app.dateS(app.tDate(lm.nextTestAt()))), style: F.s(12, c: p.soft))),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(child: GhostBtn(t.sumHome, wide: true, onTap: () => app.go('home'))),
          const SizedBox(width: 10),
          Expanded(
            child: x.weak.isNotEmpty
                ? MainBtn(
                    t.btPractice,
                    wide: true,
                    onTap: () {
                      app.runner.pending = Pending('quiz', [for (final d in x.weak.take(12)) Item.q(d, lm.pickType(d))]);
                      app.go('quiz');
                    },
                  )
                : MainBtn(t.soulGo, wide: true, onTap: () => app.go('soul')),
          ),
        ],
      ),
    ]);
  }
}

/// the foundation's quality after a breakthrough: 上品筑基 shàngpǐn zhùjī
class BigGrade extends StatelessWidget {
  final int g, r;
  const BigGrade(this.g, this.r, {super.key});
  static const gpy = ['', 'xiàpǐn', 'zhōngpǐn', 'shàngpǐn', 'wánměi'];
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final gc = switch (g) {
      2 => p.l(3),
      3 => p.l(5),
      4 => p.gold,
      _ => p.mute,
    };
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      decoration: BoxDecoration(
        color: gc.withValues(alpha: .10),
        border: Border.all(color: gc, width: 1.5),
        borderRadius: BorderRadius.circular(16),
        boxShadow: sh(g == 4 ? [BoxShadow(color: p.gold.withValues(alpha: .18), spreadRadius: 3)] : null),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${LMNames.grades[g]}${app.rn[r]}', style: F.s(24, w: FontWeight.w900, family: F.hz, c: gc, ls: 1)),
          Text('${gpy[g]} ${app.rpy[r]}', style: F.s(11.5, c: p.soft)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- the gate
/// The gate after 飞升 opens with a breakthrough to 飞升: the sealed words join (they ship inside the app) and a short
/// ceremony shows what lies behind it, one tap at a time. Restored on another phone: a welcome instead.
/// Everything it names comes from the sealed part.
Future<void> openGate(BuildContext context, bool ceremony) async {
  try {
    await app.openBand();
  } catch (_) {
    app.toast(app.t.dataFail);
    return;
  }
  app.changed();
  final gs = app.lm.lvInfo?['gs'];
  if (ceremony && !jsTruthy(gs)) {
    if (context.mounted) gateShow(context);
  } else {
    app.lm.gateSeen();
    app.toast(app.t.gateWelcome);
    if (app.screen == 'bt') app.go('home');
  }
}

bool _gateShowing = false;

void gateShow(BuildContext context) {
  // once at a time (a start that finds the rite unfinished and a breakthrough may both ask)
  if (_gateShowing) return;
  _gateShowing = true;
  final g = (app.sealedX['gate'] as Map?) ?? const {};
  showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierLabel: '${g['hz'] ?? ''} ${g['py'] ?? ''}',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (c, a, _) => const GateRite(),
    transitionBuilder: (c, a, _, child) => FadeTransition(opacity: a, child: child),
  ).then((_) {
    _gateShowing = false;
    app.lm.gateSeen();
    app.go('soul');
  });
}
