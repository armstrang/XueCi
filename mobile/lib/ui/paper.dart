/// The HSK simulation as the real paper (app/paper.dart): an opening, each section with its own clock (no way back to
/// a section left), one page per group of questions as printed (a recording or a text with its questions, five
/// dialogues and five pictures, five sentences and a word bank), the result with every question reviewed.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../app/native.dart';
import '../app/paper.dart';
import '../app/speech.dart' show isHan;
import '../engine/learn.dart';
import '../i18n/l10.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Ph { load, intro, sec, page, result }

class PaperScreen extends StatefulWidget {
  const PaperScreen({super.key});
  @override
  State<PaperScreen> createState() => _PaperState();
}

class _PaperState extends State<PaperScreen> {
  _Ph ph = _Ph.load;
  MockBank? bank;
  PaperRun? run;
  bool short = false;
  Timer? _tick;
  int left = 0;
  int active = 0; // the question chosen on a group page
  int _leaveAt = 0;
  bool _warned = false;
  // the recording of the open page
  int _playSeq = 0, plays = 0, playing = -1;
  bool _playOn = false;
  final _inputs = <String, TextEditingController>{};
  final _scroll = ScrollController();

  int get L => app.paperL;
  int get maxPlays => L <= 2 ? 2 : 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final b = await MockBank.load();
    if (!mounted) return;
    bank = b;
    _build();
    setState(() => ph = _Ph.intro);
  }

  void _build() {
    if (bank == null || !bank!.has(L)) return;
    run = buildPaper(bank!, L, short: short);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _playSeq++;
    Native.I.ttsDone = null;
    app.stopSpeaking();
    for (final c in _inputs.values) {
      c.dispose();
    }
    _scroll.dispose();
    if (app.inExam) {
      app.inExam = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => app.changed());
    }
    super.dispose();
  }

  // ---------------------------------------------------------------- flow
  bool _back() {
    if (ph == _Ph.sec || ph == _Ph.page) {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - _leaveAt > 3000) {
        _leaveAt = now;
        app.toast(app.t.mkLeave, 3000);
        return true;
      }
    }
    _stopAudio();
    app.go(app.backTarget());
    return true;
  }

  void _start() {
    final r = run;
    if (r == null) return;
    r.started = true;
    paperSeen(r);
    app.inExam = true;
    app.changed();
    Hx.open();
    setState(() => ph = _Ph.sec);
  }

  void _openSection() {
    final r = run!;
    r.pi = 0;
    r.secT0 = DateTime.now().millisecondsSinceEpoch;
    left = r.sec.sec;
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    _enterPage();
    setState(() => ph = _Ph.page);
  }

  void _onTick() {
    final r = run;
    if (r == null || ph != _Ph.page) return;
    final gone = ((DateTime.now().millisecondsSinceEpoch - r.secT0) / 1000).floor();
    final l = r.sec.sec - gone;
    if (l <= 0) {
      app.toast(app.t.ppTimeUp);
      _endSection();
      return;
    }
    if (mounted) setState(() => left = l);
  }

  void _enterPage() {
    final r = run!;
    final pg = r.page;
    _stopAudio();
    plays = 0;
    _warned = false;
    active = 0;
    for (var i = 0; i < pg.n; i++) {
      if (r.ans[pg.key(pg.qi[i])] == null) {
        active = i;
        break;
      }
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (r.sec.k == 'listen') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _play();
      });
    }
  }

  void _go(int d) {
    final r = run!;
    final n = r.sec.pages.length;
    final to = r.pi + d;
    if (to < 0) return;
    if (to >= n) {
      final missing = _unanswered(r.sec);
      if (missing > 0 && !_warned) {
        setState(() => _warned = true);
        return;
      }
      _endSection();
      return;
    }
    Hx.tick();
    setState(() {
      r.pi = to;
      _enterPage();
    });
  }

  int _unanswered(PSec s) {
    final r = run!;
    var n = 0;
    for (final pg in s.pages) {
      for (final i in pg.qi) {
        final a = r.ans[pg.key(i)];
        if (a == null || a.trim().isEmpty) n++;
      }
    }
    return n;
  }

  void _endSection() {
    final r = run!;
    _stopAudio();
    _tick?.cancel();
    r.used += ((DateTime.now().millisecondsSinceEpoch - r.secT0) / 1000).round().clamp(0, r.sec.sec);
    FocusManager.instance.primaryFocus?.unfocus();
    if (r.si + 1 < r.secs.length) {
      r.si++;
      setState(() => ph = _Ph.sec);
    } else {
      r.finished = true;
      _save();
      app.inExam = false;
      app.changed();
      Hx.win();
      setState(() => ph = _Ph.result);
    }
  }

  void _save() {
    final r = run!;
    if (r.saved) return;
    r.saved = true;
    final s = paperScore(r);
    int? by(String k) {
      for (final p in s.parts) {
        if (p.k == k) return p.score;
      }
      return null;
    }

    app.lm.mockSaveRaw(r.L, s.total, s.max, [for (final k in LM.mockSections) by(k)], r.used, r.short);
    app.changed();
  }

  void _answer(PPage pg, int i, String v) {
    final r = run!;
    r.ans[pg.key(pg.qi[i])] = v;
    Hx.tap();
    if (paperGroups.contains(pg.u.k)) {
      for (var k = 1; k <= pg.n; k++) {
        final j = (i + k) % pg.n;
        if (r.ans[pg.key(pg.qi[j])] == null) {
          active = j;
          break;
        }
      }
    }
    setState(() {});
  }

  // ---------------------------------------------------------------- the recording
  static double pitchOf(String w) => w == '男' ? 0.8 : (w == '女' ? 1.14 : 1.0);

  /// what the open page plays: each item's lines in turn (a group), the dialogue, the text then its questions
  List<({int row, PLine line})> _script(PPage pg) {
    final u = pg.u;
    final out = <({int row, PLine line})>[];
    if (u.k == 'pic') {
      for (var i = 0; i < pg.n; i++) {
        for (final l in splitLines(u.qs[pg.qi[i]].z)) {
          out.add((row: i, line: l));
        }
      }
      return out;
    }
    for (final l in u.say) {
      out.add((row: -1, line: l));
    }
    if (paperTalks.contains(u.k)) {
      for (var i = 0; i < pg.n; i++) {
        out.add((row: i, line: PLine('问', u.qs[pg.qi[i]].ask, '')));
      }
    }
    return out;
  }

  void _stopAudio() {
    _playSeq++;
    Native.I.ttsDone = null;
    app.stopSpeaking();
    _playOn = false;
    playing = -1;
  }

  Future<void> _play() async {
    final r = run;
    if (r == null || r.sec.k != 'listen' || plays >= maxPlays || _playOn) return;
    final pg = r.page;
    final seq = ++_playSeq;
    setState(() {
      _playOn = true;
      plays++;
    });
    var prevRow = -2;
    for (final s in _script(pg)) {
      if (!mounted || seq != _playSeq) return;
      if (s.row != prevRow && prevRow != -2) await Future.delayed(const Duration(milliseconds: 900));
      if (!mounted || seq != _playSeq) return;
      if (s.row != playing) setState(() => playing = s.row);
      prevRow = s.row;
      await _say(s.line, seq);
      await Future.delayed(const Duration(milliseconds: 450));
    }
    if (!mounted || seq != _playSeq) return;
    setState(() {
      _playOn = false;
      playing = -1;
    });
  }

  Future<void> _say(PLine l, int seq) async {
    final done = Completer<void>();
    final tag = 'pp:$seq:${l.z.hashCode}';
    void onActive() {
      if (app.activeTts.value != tag && !done.isCompleted) done.complete();
    }

    app.activeTts.addListener(onActive);
    Native.I.ttsDone = () {
      if (!done.isCompleted) done.complete();
    };
    final n = l.z.runes.length;
    final timer = Timer(Duration(milliseconds: (n / 3.0 * 1000).round() + 2500), () {
      if (!done.isCompleted) done.complete();
    });
    final ok = app.speakText(l.z, id: tag, pitch: pitchOf(l.w));
    if (!ok && !done.isCompleted) done.complete();
    await done.future;
    timer.cancel();
    app.activeTts.removeListener(onActive);
    if (seq == _playSeq) Native.I.ttsDone = null;
  }

  // ---------------------------------------------------------------- screen
  @override
  Widget build(BuildContext context) {
    if (app.screen == 'paper') app.backHook = _back;
    final p = Th.pal(context);
    final t = app.t;
    final r = run;
    final inPage = ph == _Ph.page && r != null;
    String title = t.mkIntroT(L);
    if (inPage || ph == _Ph.sec) title = L10.text(t.partN[r!.sec.k]);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 16, 0),
                child: Row(
                  children: [
                    Press(
                      onTap: _back,
                      scale: .9,
                      label: t.close,
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(child: Icon2(ph == _Ph.result || ph == _Ph.intro ? I.back : I.close, size: 20, color: p.fg, width: 2.2)),
                      ),
                    ),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: F.s(20, family: F.news, w: FontWeight.w500, c: p.fg)),
                      ),
                    ),
                  ],
                ),
              ),
              // the clock and the question numbers, on a mist pill so the painting's sun never sits behind them
              if (inPage)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                  child: Row(
                    children: [
                      _Pill(
                        child: Text(
                          '${r.page.first}${r.page.n > 1 ? '–${r.page.first + r.page.n - 1}' : ''} / ${r.total}',
                          style: F.s(13.5, w: FontWeight.w700, c: p.fg, feat: F.tab),
                        ),
                      ),
                      const Spacer(),
                      _Pill(
                        child: Text(
                          _clock(left),
                          semanticsLabel: t.mkTime((left / 60).ceil()),
                          style: F.s(15, w: FontWeight.w800, c: left <= 60 ? p.bad : p.fg, feat: F.tab),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: motion(context, 200),
                  reverseDuration: Duration.zero,
                  layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
                  transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
                  child: KeyedSubtree(key: ValueKey('$ph${r?.si}${r?.pi}'), child: _body(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _clock(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  Widget _body(BuildContext context) => switch (ph) {
    _Ph.load => const SizedBox(),
    _Ph.intro => _intro(context),
    _Ph.sec => _secIntro(context),
    _Ph.page => _page(context),
    _Ph.result => _PaperResult(run: run!, onAgain: _again, onDone: () => app.go(app.backTarget())),
  };

  void _again() {
    _build();
    setState(() => ph = _Ph.intro);
  }

  Widget _frame(List<Widget> children, {Widget? bottom}) => Column(
    children: [
      Expanded(
        child: ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: children),
      ),
      if (bottom != null)
        Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.paddingOf(context).bottom + 12), child: bottom),
    ],
  );

  // the opening: the paper's sections, full or short, the rules
  Widget _intro(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final r = run;
    if (r == null) return _frame([Text(t.mkNoTts, style: F.s(15, c: p.soft))]);
    final noTts = !app.lm.ttsReady();
    final prev = app.lm.mocks.where((x) => x[1] == L).toList();
    return _frame(
      [
        Text(t.mkIntro, style: F.s(14.5, c: p.soft, h: 1.45)),
        const SizedBox(height: 14),
        SegPill(
          items: [t.mkLenFull, t.mkLenShort],
          selected: short ? 1 : 0,
          height: 38,
          label: t.mkIntroT(L),
          onSelect: (i) => setState(() {
            short = i == 1;
            _build();
          }),
        ),
        const SizedBox(height: 14),
        for (final s in r.secs) ...[
          Paper(
            radius: 20,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                Text(_secZh(s.k), style: F.s(18, family: F.hz, w: FontWeight.w700, c: th.acc)),
                const SizedBox(width: 12),
                Expanded(child: Text(L10.text(t.partN[s.k]), style: F.s(15.5, w: FontWeight.w700, c: p.fg))),
                Text(t.mkRows(s.n, (s.sec / 60).round()), style: F.s(13, c: p.soft, feat: F.tab)),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        _note(t.ppNoBack),
        _note(t.ppPlays(maxPlays)),
        if (r.secs.any((s) => s.pages.any((g) => g.u.img.isNotEmpty))) _note(t.ppNoPic),
        if (noTts) _note(t.mkNoTts, warn: true),
        if (prev.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(t.mkLast(prev.last[2], prev.last[3], app.dateS(app.tDate(prev.last[0] as num))), style: F.s(13, c: p.soft)),
        ],
      ],
      bottom: GoBtn(label: t.mkStart, wide: true, icon: I.chevRight, onTap: _start),
    );
  }

  Widget _note(String s, {bool warn = false}) {
    final p = Th.pal(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7, right: 10),
            child: Container(width: 5, height: 5, decoration: BoxDecoration(color: warn ? p.bad : p.mute, shape: BoxShape.circle)),
          ),
          Expanded(child: Text(s, style: F.s(13.5, c: warn ? p.bad : p.soft, h: 1.4))),
        ],
      ),
    );
  }

  static String _secZh(String k) => const {'listen': '听力', 'read': '阅读', 'write': '书写'}[k] ?? '';

  Widget _secIntro(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final r = run!;
    final s = r.sec;
    final parts = <PPart>[];
    for (final pg in s.pages) {
      if (!parts.contains(pg.part)) parts.add(pg.part);
    }
    int count(PPart part) => s.pages.where((x) => x.part == part).fold(0, (a, x) => a + x.n);
    return _frame(
      [
        Text(t.mkPartT(r.si + 1, r.secs.length), style: F.s(13, w: FontWeight.w700, c: p.soft)),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(_secZh(s.k), style: F.s(30, family: F.hz, w: FontWeight.w700, c: th.acc)),
            const SizedBox(width: 12),
            Text(L10.text(t.partN[s.k]), style: F.s(22, family: F.news, w: FontWeight.w500, c: p.fg)),
          ],
        ),
        const SizedBox(height: 6),
        Text(t.mkTime((s.sec / 60).round()), style: F.s(14, c: p.soft)),
        const SizedBox(height: 16),
        for (final part in parts) ...[
          Paper(
            radius: 18,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Text('第${'一二三四五'[part.no - 1]}部分', style: F.s(14, family: F.hz, w: FontWeight.w700, c: p.soft)),
                const SizedBox(width: 12),
                Expanded(child: Text(part.zh, style: F.s(15, family: F.hz, w: FontWeight.w600, c: p.fg))),
                Text('${count(part)}', style: F.s(15, w: FontWeight.w800, c: p.fg, feat: F.tab)),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (r.si > 0) _note(t.ppNoBack),
      ],
      bottom: GoBtn(label: t.mkPartGo, wide: true, icon: I.chevRight, onTap: _openSection),
    );
  }

  // ---------------------------------------------------------------- one page
  Widget _page(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final r = run!;
    final pg = r.page;
    final last = r.pi == r.sec.pages.length - 1;
    final kids = <Widget>[
      Row(
        children: [
          Text('第${'一二三四五'[pg.part.no - 1]}部分', style: F.s(13, family: F.hz, w: FontWeight.w700, c: th.acc)),
          const SizedBox(width: 10),
          Expanded(child: Text(pg.part.zh, style: F.s(14, family: F.hz, w: FontWeight.w600, c: p.soft))),
        ],
      ),
      const SizedBox(height: 12),
      if (r.sec.k == 'listen') ...[_player(context), const SizedBox(height: 12)],
      ..._content(context, pg),
    ];
    return _frame(
      kids,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_warned)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(t.ppLeft(_unanswered(r.sec)), textAlign: TextAlign.center, style: F.s(13, w: FontWeight.w600, c: p.bad)),
            ),
          Row(
            children: [
              if (r.pi > 0) ...[
                Expanded(
                  flex: 2,
                  child: MainBtn(t.ppPrev, onTap: () => _go(-1), wide: true, radius: 16, color: p.sunk),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 3,
                child: MainBtn(
                  last ? (r.si + 1 < r.secs.length ? t.ppEndSec : t.ppEndAll) : t.ppNext,
                  onTap: () => _go(1),
                  wide: true,
                  radius: 16,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _player(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final can = !_playOn && plays < maxPlays;
    final label = _playOn ? t.ppPlaying : (can ? t.ppPlay : t.ppPlayed);
    return Center(
      child: Press(
        onTap: can ? _play : null,
        label: label,
        scale: .96,
        child: Glass(
          radius: 999,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon2(_playOn ? I.speaker : I.play, size: 18, color: can || _playOn ? th.acc : p.mute, width: 2.2),
              const SizedBox(width: 10),
              Text(label, style: F.s(14, w: FontWeight.w700, c: can || _playOn ? p.fg : p.mute)),
              if (maxPlays > 1) ...[
                const SizedBox(width: 8),
                Text('${maxPlays - plays}', style: F.s(13, w: FontWeight.w800, c: p.soft, feat: F.tab)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, PPage pg) {
    final u = pg.u;
    final listen = run!.sec.k == 'listen';
    switch (u.k) {
      case 'pic' || 'picr' || 'pair' || 'gap' || 'gapw' || 'ins' || 'po':
        return _group(context, pg, listen);
      case 'ord':
        return [for (var i = 0; i < pg.n; i++) _ordItem(context, pg, i)];
      case 'es' || 'el':
        return [_esItem(context, pg)];
      case 'pq' || 'pq2':
        return [_qHead(context, pg, 0), _picChoices(context, pg)];
      case 'dq':
        return [_qHead(context, pg, 0), _choices(context, pg, 0, u.opt)];
      case 'mq' || 'ml':
        return [
          for (var i = 0; i < pg.n; i++) ...[
            _qHead(context, pg, i, ask: null),
            _choices(context, pg, i, u.qs[pg.qi[i]].opt),
            const SizedBox(height: 14),
          ],
        ];
      case 'rq' || 'cz':
        return [
          Paper(
            radius: 18,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: ZhText(u.text, size: 19, py: u.tp),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < pg.n; i++) ...[
            _qHead(context, pg, i, ask: u.qs[pg.qi[i]].ask, py: u.qs[pg.qi[i]].askp),
            _choices(context, pg, i, u.qs[pg.qi[i]].opt),
            const SizedBox(height: 14),
          ],
        ];
      case 'py':
        return [for (var i = 0; i < pg.n; i++) _pyItem(context, pg, i)];
      case 'mk':
        return [_mkItem(context, pg)];
    }
    return const [];
  }

  Widget _qHead(BuildContext context, PPage pg, int i, {String? ask, String py = ''}) {
    final th = Th.of(context);
    final p = th.p;
    final no = pg.first + i;
    final on = playing == i;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: on ? th.acc : p.sunk, borderRadius: BorderRadius.circular(999)),
            child: Text('$no', style: F.s(13, w: FontWeight.w800, c: on ? Pal.on(th.acc) : p.fg, feat: F.tab)),
          ),
          const SizedBox(width: 10),
          if (ask != null) Expanded(child: ZhText(ask, size: 17, py: py)),
        ],
      ),
    );
  }

  /// a question's own options, one per row (A / B / C)
  Widget _choices(BuildContext context, PPage pg, int i, List<POpt> opts) {
    final th = Th.of(context);
    final p = th.p;
    final r = run!;
    final got = r.ans[pg.key(pg.qi[i])];
    return Column(
      children: [
        for (final o in opts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Press(
              onTap: () => _answer(pg, i, o.a),
              selected: got == o.a,
              label: '${o.a}. ${o.z}',
              scale: .98,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: got == o.a ? th.acc.withValues(alpha: .14) : p.cardC,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: got == o.a ? th.acc : p.line, width: got == o.a ? 1.6 : 1),
                ),
                child: Row(
                  children: [
                    SizedBox(width: 24, child: Text(o.a, style: F.s(14, w: FontWeight.w800, c: got == o.a ? th.acc : p.soft))),
                    Expanded(child: ZhText(o.z, size: 17, py: o.p)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// one question, three pictures side by side (HSK 1–2 listening)
  Widget _picChoices(BuildContext context, PPage pg) {
    final th = Th.of(context);
    final p = th.p;
    final r = run!;
    final got = r.ans[pg.key(pg.qi[0])];
    return Row(
      children: [
        for (final (k, o) in pg.u.img.indexed) ...[
          if (k > 0) const SizedBox(width: 10),
          Expanded(
            child: Press(
              onTap: () => _answer(pg, 0, o.a),
              selected: got == o.a,
              label: o.a,
              scale: .96,
              child: AspectRatio(
                aspectRatio: .9,
                child: Container(
                  decoration: BoxDecoration(
                    color: got == o.a ? th.acc.withValues(alpha: .14) : p.cardC,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: got == o.a ? th.acc : p.line, width: got == o.a ? 1.8 : 1),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(padding: const EdgeInsets.fromLTRB(12, 14, 12, 4), child: SceneImg(o.z, color: p.fg)),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(o.a, style: F.s(15, w: FontWeight.w800, c: got == o.a ? th.acc : p.soft)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// five questions sharing pictures (A–E) or a list of sentences or words: choose a number, then its answer
  List<Widget> _group(BuildContext context, PPage pg, bool listen) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final r = run!;
    final u = pg.u;
    final pics = u.img.isNotEmpty;
    final opts = pics ? u.img : u.opt;
    final usedBy = <String, int>{};
    for (var i = 0; i < pg.n; i++) {
      final a = r.ans[pg.key(pg.qi[i])];
      if (a != null) usedBy[a] = pg.first + i;
    }
    Widget row(int i) {
      final q = u.qs[pg.qi[i]];
      final got = r.ans[pg.key(pg.qi[i])];
      final on = i == active;
      final speaking = playing == i;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Press(
          onTap: () => setState(() => active = i),
          selected: on,
          label: '${pg.first + i}',
          scale: .98,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            decoration: BoxDecoration(
              color: on ? th.acc.withValues(alpha: .10) : p.cardC,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: on ? th.acc : p.line, width: on ? 1.6 : 1),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: Text('${pg.first + i}', style: F.s(15, w: FontWeight.w800, c: on ? th.acc : p.soft, feat: F.tab)),
                ),
                Expanded(
                  child: listen
                      ? Row(
                          children: [
                            Icon2(speaking ? I.speaker : I.play, size: 16, color: speaking ? th.acc : p.mute, width: 2),
                            const SizedBox(width: 8),
                            Expanded(child: _Wave(on: speaking)),
                          ],
                        )
                      : ZhText(q.z.replaceAll('/', '\n'), size: 16.5, py: q.zp),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: got != null ? th.acc : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: got != null ? th.acc : p.line, width: 1.4),
                  ),
                  child: Text(got ?? '', style: F.s(15, w: FontWeight.w800, c: Pal.on(th.acc))),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget opt(POpt o) {
      final no = usedBy[o.a];
      void tap() => _answer(pg, active, o.a);
      if (pics) {
        return Press(
          onTap: tap,
          label: o.a,
          scale: .96,
          child: AspectRatio(
            aspectRatio: 1.15,
            child: Container(
              decoration: BoxDecoration(color: p.cardC, borderRadius: BorderRadius.circular(18), border: Border.all(color: p.line)),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(padding: const EdgeInsets.all(16), child: SceneImg(o.z, color: p.fg)),
                  ),
                  Positioned(left: 8, top: 6, child: Text(o.a, style: F.s(14, w: FontWeight.w800, c: p.soft))),
                  if (no != null)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: th.acc, borderRadius: BorderRadius.circular(999)),
                        child: Text('$no', style: F.s(12, w: FontWeight.w800, c: Pal.on(th.acc), feat: F.tab)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Press(
          onTap: tap,
          label: '${o.a}. ${o.z}',
          scale: .98,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
            decoration: BoxDecoration(color: p.cardC, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.line)),
            child: Row(
              children: [
                SizedBox(width: 24, child: Text(o.a, style: F.s(14, w: FontWeight.w800, c: p.soft))),
                Expanded(child: ZhText(o.z, size: 16.5, py: o.p)),
                if (no != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: th.acc, borderRadius: BorderRadius.circular(999)),
                    child: Text('$no', style: F.s(12, w: FontWeight.w800, c: Pal.on(th.acc), feat: F.tab)),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return [
      if (u.text.isNotEmpty) ...[
        Paper(
          radius: 18,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: ZhText(u.text, size: 18, py: u.tp),
        ),
        const SizedBox(height: 12),
      ],
      Text(u.k == 'po' ? t.ppTextOrder : t.ppPick, style: F.s(13, c: p.soft)),
      const SizedBox(height: 10),
      for (var i = 0; i < pg.n; i++) row(i),
      const SizedBox(height: 10),
      if (pics)
        LayoutBuilder(
          builder: (c, k) {
            final cols = k.maxWidth >= 520 ? 3 : 2;
            final w = (k.maxWidth - (cols - 1) * 10) / cols;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [for (final o in opts) SizedBox(width: w, child: opt(o))],
            );
          },
        )
      else
        for (final o in opts) opt(o),
    ];
  }

  TextEditingController _ctl(String key) => _inputs.putIfAbsent(key, () => TextEditingController(text: run!.ans[key] ?? ''));

  Widget _pyItem(BuildContext context, PPage pg, int i) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final q = pg.u.qs[pg.qi[i]];
    final key = pg.key(pg.qi[i]);
    final parts = q.z.split('{}');
    final got = run!.ans[key] ?? '';
    final zs = F.s(19, family: F.hz, c: p.fg, h: 1.9);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        radius: 18,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _qHead(context, pg, i),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: parts.first),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.bottom,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(q.py, style: F.s(13, w: FontWeight.w600, c: th.acc)),
                          Container(
                            width: 14.0 + 22.0 * (got.runes.isEmpty ? 1 : got.runes.length),
                            height: 34,
                            decoration: BoxDecoration(
                              border: Border.all(color: th.acc, width: 1.4),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(child: Text(got, maxLines: 1, style: F.s(19, family: F.hz, c: p.fg, h: 1.1))),
                          ),
                        ],
                      ),
                    ),
                  ),
                  TextSpan(text: parts.length > 1 ? parts[1] : ''),
                ],
              ),
              style: zs,
            ),
            const SizedBox(height: 10),
            Glass(
              inner: true,
              radius: 14,
              child: TextField(
                controller: _ctl(key),
                onChanged: (v) => setState(() => run!.ans[key] = v.trim()),
                style: F.s(18, family: F.hz, c: p.fg),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: t.hzPh,
                  hintStyle: F.s(15, c: p.mute),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // the pieces put in order so far, per question (indexes into the pieces)
  final _ord = <String, List<int>>{};

  /// put the pieces in order: tap a piece to add it to the sentence, tap it in the sentence to take it back
  Widget _ordItem(BuildContext context, PPage pg, int i) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final q = pg.u.qs[pg.qi[i]];
    final key = pg.key(pg.qi[i]);
    final pieces = [for (final x in q.z.split('·')) if (x.trim().isNotEmpty) x.trim()];
    final chosen = _ord.putIfAbsent(key, () => []);
    void put() {
      final v = chosen.map((k) => pieces[k]).join();
      run!.ans[key] = chosen.length == pieces.length ? '$v。' : v;
      setState(() {});
    }

    Widget chip(String s, {required bool on, required VoidCallback onTap}) => Press(
      onTap: onTap,
      label: s,
      scale: .95,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on ? th.acc.withValues(alpha: .14) : p.cardC,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? th.acc : p.line, width: on ? 1.5 : 1),
        ),
        child: Text(s, style: F.s(18, family: F.hz, c: p.fg, h: 1.2)),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        radius: 18,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _qHead(context, pg, i),
            // the sentence so far
            Container(
              constraints: const BoxConstraints(minHeight: 52),
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: chosen.isEmpty ? p.line : th.acc, width: 1.2),
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final k in chosen)
                    chip(pieces[k], on: true, onTap: () {
                      chosen.remove(k);
                      Hx.tap();
                      put();
                    }),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var k = 0; k < pieces.length; k++)
                  if (!chosen.contains(k))
                    chip(pieces[k], on: false, onTap: () {
                      chosen.add(k);
                      Hx.tap();
                      put();
                    }),
              ],
            ),
            if (i == 0) ...[
              const SizedBox(height: 8),
              Text(t.ppOrdHint, style: F.s(12.5, c: p.soft)),
            ],
          ],
        ),
      ),
    );
  }

  /// an essay: the task, the words to use (ticked once used), the count against the least length
  Widget _esItem(BuildContext context, PPage pg) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final u = pg.u;
    final key = pg.key(0);
    final got = run!.ans[key] ?? '';
    final n = got.runes.map(String.fromCharCode).where(isHan).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _qHead(context, pg, 0, ask: u.ask),
        if (u.img.isNotEmpty)
          Container(
            height: 150,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(color: p.cardC, borderRadius: BorderRadius.circular(20), border: Border.all(color: p.line)),
            padding: const EdgeInsets.all(20),
            child: SceneImg(u.img.first.z, color: p.fg),
          ),
        Text(t.ppEsWords, style: F.s(13, w: FontWeight.w700, c: p.soft)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final w in u.words)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: got.contains(w) ? p.good.withValues(alpha: .14) : p.cardC,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: got.contains(w) ? p.good : p.line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (got.contains(w)) ...[Icon2(I.check, size: 14, color: p.good, width: 2.4), const SizedBox(width: 4)],
                    Text(w, style: F.s(17, family: F.hz, w: FontWeight.w600, c: p.fg)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Glass(
          inner: true,
          radius: 16,
          child: TextField(
            controller: _ctl(key),
            onChanged: (v) => setState(() => run!.ans[key] = v.trim()),
            minLines: 7,
            maxLines: 16,
            style: F.s(17, family: F.hz, c: p.fg, h: 1.6),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: t.ppEsPh,
              hintStyle: F.s(15, c: p.mute),
              contentPadding: const EdgeInsets.all(14),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            t.ppEsCount(n, u.min),
            style: F.s(13, w: FontWeight.w700, c: n >= u.min ? p.good : p.soft, feat: F.tab),
          ),
        ),
      ],
    );
  }

  Widget _mkItem(BuildContext context, PPage pg) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final u = pg.u;
    final key = pg.key(0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _qHead(context, pg, 0),
        if (u.img.isNotEmpty)
          Container(
            height: 170,
            decoration: BoxDecoration(color: p.cardC, borderRadius: BorderRadius.circular(20), border: Border.all(color: p.line)),
            padding: const EdgeInsets.all(22),
            child: SceneImg(u.img.first.z, color: p.fg),
          ),
        const SizedBox(height: 12),
        Center(child: Text(u.word, style: F.s(26, family: F.hz, w: FontWeight.w700, c: th.acc))),
        const SizedBox(height: 6),
        Text(t.ppMkHint(mkMinChars(L)), textAlign: TextAlign.center, style: F.s(13, c: p.soft)),
        const SizedBox(height: 10),
        Glass(
          inner: true,
          radius: 16,
          child: TextField(
            controller: _ctl(key),
            onChanged: (v) => setState(() => run!.ans[key] = v.trim()),
            minLines: 3,
            maxLines: 5,
            style: F.s(18, family: F.hz, c: p.fg, h: 1.5),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: t.ppMkPh,
              hintStyle: F.s(15, c: p.mute),
              contentPadding: const EdgeInsets.all(14),
            ),
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final Widget child;
  const _Pill({required this.child});
  @override
  Widget build(BuildContext context) => Glass(
    radius: 999,
    steady: true,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: child,
  );
}

/// a line of a dialogue as printed: '男：…' → speaker + words
List<PLine> splitLines(String z) => [
  for (final s in z.split('/').map((x) => x.trim()).where((x) => x.isNotEmpty))
    () {
      final m = RegExp(r'^(男|女|问)[：:](.*)$').firstMatch(s);
      return m == null ? PLine('', s, '') : PLine(m.group(1)!, m.group(2)!.trim(), '');
    }(),
];

/// Chinese text, with its pinyin above it on HSK 1–2 papers
class ZhText extends StatelessWidget {
  final String z;
  final double size;
  final String py;
  const ZhText(this.z, {super.key, this.size = 17, this.py = ''});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final zh = Text(z, style: F.s(size, family: F.hz, c: p.fg, h: 1.55));
    if (py.isEmpty) return zh;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(py, style: F.s(12.5, c: p.soft, h: 1.35)),
        zh,
      ],
    );
  }
}

/// a picture of the bank (ink drawn in the theme's colour; Fluent Emoji High Contrast, MIT)
class SceneImg extends StatelessWidget {
  final String name;
  final Color color;
  const SceneImg(this.name, {super.key, required this.color});
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/scenes/$name.png',
    color: color,
    colorBlendMode: BlendMode.srcIn,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    semanticLabel: '',
    errorBuilder: (c, e, s) => const SizedBox(),
  );
}

/// the small sound wave of a recording row (still; brighter while it plays)
class _Wave extends StatelessWidget {
  final bool on;
  const _Wave({required this.on});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final c = on ? th.acc : th.p.mute;
    const hs = [6.0, 10, 14, 9, 16, 11, 7, 13, 9, 5];
    return Row(
      children: [
        for (final h in hs) ...[
          Container(width: 3, height: h.toDouble(), decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 3),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- the result
class _PaperResult extends StatefulWidget {
  final PaperRun run;
  final VoidCallback onAgain, onDone;
  const _PaperResult({required this.run, required this.onAgain, required this.onDone});
  @override
  State<_PaperResult> createState() => _PaperResultState();
}

class _PaperResultState extends State<_PaperResult> {
  final _open = <String>{};

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final r = widget.run;
    final s = paperScore(r);
    final need = (s.max * 0.6).round();
    final lang = app.lang;
    String tr(Map<String, String> m) => m[lang] ?? m['en'] ?? m['id'] ?? '';
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.paddingOf(context).bottom + 20),
      children: [
        Paper(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${s.total}', style: F.s(44, w: FontWeight.w800, c: p.fg, feat: F.tab, h: 1)),
                  Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 6),
                    child: Text('/ ${s.max}', style: F.s(16, w: FontWeight.w700, c: p.soft, feat: F.tab)),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: (s.pass ? p.good : p.bad).withValues(alpha: .14), borderRadius: BorderRadius.circular(999)),
                    child: Text(s.pass ? t.mkPassY : t.mkPassN, style: F.s(13, w: FontWeight.w800, c: s.pass ? p.good : p.bad, ls: .6)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(t.mkNeed(need, s.max), style: F.s(13, c: p.soft)),
              const SizedBox(height: 14),
              for (final part in s.parts) ...[
                Row(
                  children: [
                    SizedBox(width: 92, child: Text(L10.text(t.partN[part.k]), style: F.s(14, w: FontWeight.w700, c: p.fg))),
                    Expanded(child: FillBar(value: part.score / 100, color: th.acc)),
                    const SizedBox(width: 10),
                    SizedBox(width: 36, child: Text('${part.score}', textAlign: TextAlign.right, style: F.s(14, w: FontWeight.w800, c: p.fg, feat: F.tab))),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 92, top: 2, bottom: 8),
                  child: Text(t.mkRight(part.right, part.n), style: F.s(12, c: p.soft)),
                ),
              ],
              Text(t.mkUsed(_mins(r.used), _mins(r.secs.fold(0, (a, x) => a + x.sec))), style: F.s(12.5, c: p.soft)),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(t.mkRevT, style: F.s(22, family: F.news, w: FontWeight.w500, c: p.fg)),
        if (r.secs.any((x) => x.pages.any((g) => g.u.k == 'mk'))) ...[
          const SizedBox(height: 6),
          Text(t.ppGuide, style: F.s(13, c: p.soft, h: 1.4)),
        ],
        if (r.secs.any((x) => x.pages.any((g) => paperEssay(g.u.k)))) ...[
          const SizedBox(height: 6),
          Text(t.ppEsGuide, style: F.s(13, c: p.soft, h: 1.4)),
        ],
        const SizedBox(height: 10),
        for (final sec in r.secs)
          for (final pg in sec.pages) _pageReview(context, pg, tr),
        const SizedBox(height: 16),
        MainBtn(t.mkAgain, onTap: widget.onAgain, wide: true, radius: 16, color: p.sunk),
        const SizedBox(height: 10),
        MainBtn(t.tourDone, onTap: widget.onDone, wide: true, radius: 16),
      ],
    );
  }

  static String _mins(int s) => '${(s / 60).round()}′';

  Widget _pageReview(BuildContext context, PPage pg, String Function(Map<String, String>) tr) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final r = widget.run;
    final u = pg.u;
    final open = _open.contains(u.id);
    final script = <String>[
      for (final l in u.say) '${l.w.isEmpty ? '' : '${l.w}：'}${l.z}',
      if (u.text.isNotEmpty) u.text,
      if (u.k == 'po') for (final o in u.opt) '${o.a}  ${o.z}',
    ];
    final model = u.k == 'mk' || paperEssay(u.k);
    final allRight = [for (var i = 0; i < pg.n; i++) paperRight(r, pg, pg.qi[i])].every((x) => x == true);
    String optText(String a) {
      for (final o in [...u.opt, ...u.img]) {
        if (o.a == a) return u.img.isNotEmpty ? a : '$a  ${o.z}';
      }
      if (paperTalks.contains(u.k) || paperTexts.contains(u.k)) {
        for (final q in u.qs) {
          for (final o in q.opt) {
            if (o.a == a) return '$a  ${o.z}';
          }
        }
      }
      return a;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Paper(
        radius: 18,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Press(
              onTap: () => setState(() => open ? _open.remove(u.id) : _open.add(u.id)),
              label: pg.part.zh,
              child: Row(
                children: [
                  Text('${pg.first}${pg.n > 1 ? '–${pg.first + pg.n - 1}' : ''}', style: F.s(14, w: FontWeight.w800, c: p.fg, feat: F.tab)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(pg.part.zh, maxLines: 1, overflow: TextOverflow.ellipsis, style: F.s(13.5, family: F.hz, c: p.soft))),
                  Icon2(allRight ? I.check : I.close, size: 16, color: allRight ? p.good : p.bad, width: 2.4),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: open ? .5 : 0,
                    duration: motion(context, 180),
                    child: Icon2(I.chev, size: 14, color: p.soft, width: 2),
                  ),
                ],
              ),
            ),
            if (open) ...[
              const SizedBox(height: 10),
              if (script.isNotEmpty) ...[
                Text(u.say.isEmpty ? t.ppText : t.ppHeard, style: F.s(12, w: FontWeight.w700, c: p.mute)),
                const SizedBox(height: 4),
                for (final l in script) Text(l, style: F.s(15.5, family: F.hz, c: p.fg, h: 1.5)),
                if (tr(u.tr).isNotEmpty) Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(tr(u.tr), style: F.s(13, c: p.soft, h: 1.4)),
                ),
                const SizedBox(height: 10),
              ],
              for (var i = 0; i < pg.n; i++) () {
                final qi = pg.qi[i];
                final ok = paperRight(r, pg, qi) == true;
                final got = r.ans[pg.key(qi)];
                final q = u.qs.isEmpty ? null : u.qs[qi];
                final lines = <String>[
                  if (q != null && q.z.isNotEmpty) q.z.replaceAll('{}', '（${q.py}）').replaceAll('/', '　'),
                  if (q != null && q.ask.isNotEmpty) q.ask,
                  if (u.ask.isNotEmpty) u.ask,
                ];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 30,
                        child: Text('${pg.first + i}', style: F.s(13.5, w: FontWeight.w800, c: ok ? p.good : p.bad, feat: F.tab)),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final l in lines) Text(l, style: F.s(15, family: F.hz, c: p.fg, h: 1.45)),
                            if (q != null && tr(q.tr).isNotEmpty) Text(tr(q.tr), style: F.s(12.5, c: p.soft, h: 1.35)),
                            const SizedBox(height: 3),
                            Text(
                              '${t.mkYour}: ${got == null || got.isEmpty ? t.mkNone : optText(got)}',
                              style: F.s(13.5, w: FontWeight.w600, c: ok ? p.good : p.bad),
                            ),
                            if (!ok || model)
                              Text(
                                '${model ? t.ppModel : t.mkAns}: ${model ? u.ex.join('　') : optText(paperAnswer(pg, qi))}',
                                style: F.s(13.5, w: FontWeight.w600, c: p.fg),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }(),
            ],
          ],
        ),
      ),
    );
  }
}
