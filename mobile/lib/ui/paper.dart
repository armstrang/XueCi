/// The HSK simulation as the real paper (app/paper.dart): an opening, each section with its own clock (no way back to
/// a section left), one page per group of questions as printed (a recording or a text with its questions, five
/// dialogues and five pictures, five sentences and a word bank), the result with every question reviewed.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../app/paper.dart';
import '../app/speech.dart' show isHan;
import '../engine/learn.dart';
import '../i18n/l10.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'sheet.dart' show openSheet;
import 'theme.dart';
import 'widgets.dart';

enum _Ph { load, intro, sec, page, result }

/// tests draw the same paper every run (null = a new one each time)
@visibleForTesting
int? paperSeed;

/// the clock the section timers read (milliseconds); a screenshot test pins it so the shown time never depends on how
/// fast the machine runs
int Function() paperNow = () => DateTime.now().millisecondsSinceEpoch;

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
  int get maxPlays => paperPlays(L, short: short);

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
    run = buildPaper(bank!, L, short: short, rnd: paperSeed == null ? null : math.Random(paperSeed));
  }

  @override
  void dispose() {
    _tick?.cancel();
    _playSeq++;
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
    r.secT0 = paperNow();
    left = r.sec.sec;
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    _enterPage();
    setState(() => ph = _Ph.page);
  }

  void _onTick() {
    final r = run;
    if (r == null || ph != _Ph.page) return;
    final gone = ((paperNow() - r.secT0) / 1000).floor();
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
    r.used += ((paperNow() - r.secT0) / 1000).round().clamp(0, r.sec.sec);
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

    // the result per kind of question: what the daily practice works on when one stays weak (app/weak.dart)
    final kinds = <String, List<int>>{};
    for (final sec in r.secs) {
      for (final pg in sec.pages) {
        for (var i = 0; i < pg.n; i++) {
          final k = kinds[pg.u.k] ??= [0, 0];
          if (paperRight(r, pg, pg.qi[i]) == true) k[0]++;
          k[1]++;
        }
      }
    }
    app.lm.mockSaveRaw(r.L, s.total, s.max, [for (final k in LM.mockSections) by(k)], r.used, r.short, kinds);
    app.rewardsCheck();
    app.changed();
  }

  void _answer(PPage pg, int i, String v) {
    final r = run!;
    if (paperGroups.contains(pg.u.k)) {
      // one choice answers one item (as on the paper): a choice given to another number moves here
      for (var j = 0; j < pg.n; j++) {
        if (j != i && r.ans[pg.key(pg.qi[j])] == v) r.ans.remove(pg.key(pg.qi[j]));
      }
    }
    r.ans[pg.key(pg.qi[i])] = v;
    Hx.tap();
    active = i;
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

  /// the question the star marks: the chosen one on a group page, the last one touched elsewhere
  String get _activeKey {
    final r = run!;
    final pg = r.page;
    return pg.key(pg.qi[active.clamp(0, pg.n - 1)]);
  }

  void _toggleFlag() {
    final r = run!;
    final k = _activeKey;
    if (!r.flags.remove(k)) r.flags.add(k);
    Hx.tick();
    setState(() {});
  }

  /// opens a page of the open section (from the answer sheet), on the question asked for
  void _jump(int pi, int i) {
    final r = run!;
    if (pi == r.pi) {
      setState(() => active = i);
      return;
    }
    Hx.tick();
    setState(() {
      r.pi = pi;
      _warned = false;
      _enterPage();
      active = i;
    });
  }

  /// 答题卡: every question of the open section, answered / marked / here; a tap opens it
  void _openSheet() {
    final r = run!;
    openSheet(context, name: 'answersheet', (c) {
      final th = Th.of(c);
      final p = th.p;
      final t = app.t;
      final cells = <({int no, int pi, int i, bool done, bool flag})>[];
      for (final (pi, pg) in r.sec.pages.indexed) {
        for (var i = 0; i < pg.n; i++) {
          final k = pg.key(pg.qi[i]);
          final a = r.ans[k];
          cells.add((no: pg.first + i, pi: pi, i: i, done: a != null && a.trim().isNotEmpty, flag: r.flags.contains(k)));
        }
      }
      final done = cells.where((x) => x.done).length;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t.ppSheet,
              style: F.s(22, family: F.news, w: FontWeight.w500, c: p.fg),
            ),
            const SizedBox(height: 4),
            Text('${L10.text(t.partN[r.sec.k])} · ${t.ppAnswered(done, cells.length)}', style: F.s(13.5, c: p.soft)),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                child: LayoutBuilder(
                  builder: (_, box) {
                    // as many columns of at least 48 dp as fit, the cells stretched so the rows end at the edge
                    const gap = 8.0;
                    final cols = ((box.maxWidth + gap) / (52 + gap)).floor().clamp(5, 12);
                    final w = (box.maxWidth - (cols - 1) * gap) / cols;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final x in cells)
                          Press(
                            onTap: () {
                              Navigator.of(c).maybePop();
                              _jump(x.pi, x.i);
                            },
                            label: [
                              '${x.no}',
                              if (x.done) t.ppCellDone,
                              if (x.flag) t.ppCellFlag,
                              if (x.pi == r.pi) t.ppCellHere,
                            ].join(', '),
                            selected: x.pi == r.pi,
                            scale: .92,
                            child: Container(
                              width: w,
                              height: math.min(w, 56),
                              decoration: BoxDecoration(
                                color: x.done ? th.acc.withValues(alpha: .16) : p.cardC,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: x.pi == r.pi ? th.acc : (x.done ? th.acc.withValues(alpha: .5) : p.line),
                                  width: x.pi == r.pi ? 2 : 1,
                                ),
                              ),
                              child: Stack(
                                children: [
                                  Center(
                                    child: Text(
                                      '${x.no}',
                                      style: F.s(15, w: FontWeight.w800, c: x.done ? th.acc : p.fg, feat: F.tab),
                                    ),
                                  ),
                                  if (x.flag) Positioned(right: 4, top: 4, child: Icon2(I.star, size: 11, color: th.acc, width: 2.4)),
                                  // answered: a small bar under the number, so it is not told by colour alone
                                  if (x.done)
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 6,
                                      child: Center(
                                        child: Container(
                                          width: 14,
                                          height: 3,
                                          decoration: BoxDecoration(color: th.acc, borderRadius: BorderRadius.circular(2)),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(t.ppSheetHow, style: F.s(12.5, c: p.soft, h: 1.4)),
          ],
        ),
      );
    });
  }

  // ---------------------------------------------------------------- the recording
  /// the speakers: 男 takes the man's voice ([App.otherVoice]: a second offline voice as good as the main one, or the
  /// learner's pick), 女 and the narrator's 问 the voice in use; pitch is never shifted (it made both sound robotic)

  /// what the open page plays: each item's lines in turn (a group), the dialogue, the text then its questions
  List<({int row, PLine line})> _script(PPage pg) {
    final u = pg.u;
    final out = <({int row, PLine line})>[];
    if (u.k == 'pic' || u.k == 'tf') {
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
    app.stopSpeaking();
    _playOn = false;
    playing = -1;
  }

  /// plays the open page's recording as one queue on the phone (the lines can no longer cut each other off); a
  /// longer silence between questions than between the turns of one dialogue
  Future<void> _play() async {
    final r = run;
    if (r == null || r.sec.k != 'listen' || plays >= maxPlays || _playOn) return;
    final script = _script(r.page);
    final seq = ++_playSeq;
    setState(() {
      _playOn = true;
      plays++;
      playing = script.isEmpty ? -1 : script.first.row;
    });
    final other = app.otherVoice;
    final lines = [
      for (var i = 0; i < script.length; i++)
        TtsLine(
          script[i].line.z,
          voice: script[i].line.w == '男' ? other : null,
          gapMs: i == script.length - 1 ? 0 : (script[i + 1].row != script[i].row ? 2600 : 600),
          row: script[i].row,
        ),
    ];
    await app.sayScript(
      lines,
      id: 'pp:$seq',
      onRow: (row) {
        if (mounted && seq == _playSeq && row != playing) setState(() => playing = row);
      },
    );
    if (!mounted || seq != _playSeq) return;
    setState(() {
      _playOn = false;
      playing = -1;
    });
  }

  // ---------------------------------------------------------------- screen
  @override
  Widget build(BuildContext context) {
    if (app.screen == 'paper') app.backHook = _back;
    final p = Th.pal(context);
    final t = app.t;
    final r = run;
    final inPage = ph == _Ph.page && r != null;
    String title = paperBct(L) ? (L == 101 ? t.ppBctA : t.ppBctB) : t.mkIntroT(L);
    if (inPage || ph == _Ph.sec) title = L10.text(t.partN[r!.sec.k]);
    // a wide landscape screen shows a reading page as the computer test does: the text left, the questions right
    final sideBySide = inPage && _splitKinds.contains(r.page.u.k) && r.sec.k != 'listen' && MediaQuery.sizeOf(context).width >= 960;
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: sideBySide ? 1180 : 720),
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
                        child: Center(
                          child: Icon2(ph == _Ph.result || ph == _Ph.intro ? I.back : I.close, size: 20, color: p.fg, width: 2.2),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: F.s(20, family: F.news, w: FontWeight.w500, c: p.fg),
                        ),
                      ),
                    ),
                    // like the computer test: the answer sheet, a star to come back to, the section's clock
                    if (inPage) ...[
                      _TopBtn(icon: I.grid, label: t.ppSheet, onTap: _openSheet),
                      _TopBtn(
                        icon: I.star,
                        label: r.flags.contains(_activeKey) ? t.ppUnflag : t.ppFlag,
                        on: r.flags.contains(_activeKey),
                        onTap: _toggleFlag,
                      ),
                      const SizedBox(width: 4),
                      _Pill(
                        child: Text(
                          _clock(left),
                          semanticsLabel: t.mkTime((left / 60).ceil()),
                          style: F.s(15, w: FontWeight.w800, c: left <= 60 ? p.bad : p.fg, feat: F.tab),
                        ),
                      ),
                    ],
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
      if (bottom != null) Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.paddingOf(context).bottom + 12), child: bottom),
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
    return _frame([
      Text(paperBct(L) ? t.ppBctIntro : t.mkIntro, style: F.s(14.5, c: p.soft, h: 1.45)),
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
              Text(
                _secZh(s.k),
                style: F.s(18, family: F.hz, w: FontWeight.w700, c: th.acc),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      L10.text(t.partN[s.k]),
                      style: F.s(15.5, w: FontWeight.w700, c: p.fg),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t.mkRows(s.n, (s.sec / 60).round()),
                      style: F.s(13, c: p.soft, feat: F.tab),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
      const SizedBox(height: 8),
      _note(t.ppNoBack),
      _note(maxPlays >= paperPlaysFree ? t.ppPlaysFree : t.ppPlays(maxPlays)),
      if (maxPlays > paperPlaysOfficial(L)) _note(t.ppPlaysEasy(paperPlaysOfficial(L))),
      if (r.secs.any((s) => s.pages.any((g) => g.u.img.isNotEmpty))) _note(t.ppNoPic),
      if (noTts) _note(t.mkNoTts, warn: true),
      if (prev.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(t.mkLast(prev.last[2], prev.last[3], app.dateS(app.tDate(prev.last[0] as num))), style: F.s(13, c: p.soft)),
      ],
    ], bottom: GoBtn(label: t.mkStart, wide: true, icon: I.chevRight, onTap: _start));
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
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: warn ? p.bad : p.mute, shape: BoxShape.circle),
            ),
          ),
          Expanded(
            child: Text(s, style: F.s(13.5, c: warn ? p.bad : p.soft, h: 1.4)),
          ),
        ],
      ),
    );
  }

  // BCT（B） calls its writing 写作
  String _secZh(String k) => k == 'write' && L == 102 ? '写作' : (const {'listen': '听力', 'read': '阅读', 'write': '书写'}[k] ?? '');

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
    return _frame([
      Text(
        t.mkPartT(r.si + 1, r.secs.length),
        style: F.s(13, w: FontWeight.w700, c: p.soft),
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          Text(
            _secZh(s.k),
            style: F.s(30, family: F.hz, w: FontWeight.w700, c: th.acc),
          ),
          const SizedBox(width: 12),
          Text(
            L10.text(t.partN[s.k]),
            style: F.s(22, family: F.news, w: FontWeight.w500, c: p.fg),
          ),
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
              Text(
                '第${'一二三四五'[part.no - 1]}部分',
                style: F.s(14, family: F.hz, w: FontWeight.w700, c: p.soft),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  part.zh,
                  style: F.s(15, family: F.hz, w: FontWeight.w600, c: p.fg),
                ),
              ),
              Text(
                '${count(part)}',
                style: F.s(15, w: FontWeight.w800, c: p.fg, feat: F.tab),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
      if (r.si > 0) _note(t.ppNoBack),
    ], bottom: GoBtn(label: t.mkPartGo, wide: true, icon: I.chevRight, onTap: _openSection));
  }

  // ---------------------------------------------------------------- one page
  Widget _page(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final r = run!;
    final pg = r.page;
    final last = r.pi == r.sec.pages.length - 1;
    final listen = r.sec.k == 'listen';
    final head = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          Text(
            '第${'一二三四五'[pg.part.no - 1]}部分',
            style: F.s(13, family: F.hz, w: FontWeight.w700, c: th.acc),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              pg.part.zh,
              style: F.s(14, family: F.hz, w: FontWeight.w600, c: p.soft),
            ),
          ),
          const SizedBox(width: 8),
          _Pill(
            child: Text(
              '${pg.first}${pg.n > 1 ? '–${pg.first + pg.n - 1}' : ''}/${r.total}',
              style: F.s(13, w: FontWeight.w700, c: p.fg, feat: F.tab),
            ),
          ),
        ],
      ),
    );
    final bottom = Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.paddingOf(context).bottom + 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_warned)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                t.ppLeft(_unanswered(r.sec)),
                textAlign: TextAlign.center,
                style: F.s(13, w: FontWeight.w600, c: p.bad),
              ),
            ),
          Row(
            children: [
              if (r.pi > 0) ...[
                Expanded(
                  flex: 2,
                  child: MainBtn(t.ppPrev, onTap: () => _go(-1), wide: true, radius: 16, color: p.sunk, fit: true),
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
                  fit: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
    final split = _splitOf(pg, listen);
    return Column(
      children: [
        head,
        if (listen) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: _player(context)),
        Expanded(
          child: split == null
              ? ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: _content(context, pg))
              : _SplitPane(key: ValueKey('split${r.si}-${r.pi}'), top: split.top, bottom: split.bottom, label: t.ppDivider),
        ),
        bottom,
      ],
    );
  }

  /// a reading page as the computer test shows it: the sentences or the text above, the choices below, a handle
  /// between the two to give either more room
  static const _splitKinds = {'pair', 'gap', 'gapw', 'ins', 'po', 'picr', 'form', 'rq', 'cz', 'mt'};

  ({List<Widget> top, List<Widget> bottom})? _splitOf(PPage pg, bool listen) {
    if (listen) return null;
    final u = pg.u;
    switch (u.k) {
      case 'pair' || 'gap' || 'gapw' || 'ins' || 'po' || 'picr' || 'form':
        final g = _groupParts(context, pg, false);
        return (top: g.top, bottom: g.bottom);
      case 'mt':
        return _matchParts(context, pg);
      case 'rq' || 'cz':
        return (
          top: [if (u.look.isNotEmpty || u.chart != null) PaperDoc(u) else ZhText(u.text, size: 19, py: u.tp)],
          bottom: [
            for (var i = 0; i < pg.n; i++) ...[
              _qHead(context, pg, i, ask: u.qs[pg.qi[i]].ask, py: u.qs[pg.qi[i]].askp),
              _choices(context, pg, i, u.qs[pg.qi[i]].opt),
              const SizedBox(height: 14),
            ],
          ],
        );
    }
    return null;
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
        scale: .97,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
          decoration: BoxDecoration(
            color: _playOn ? th.acc.withValues(alpha: .12) : p.cardC,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _playOn ? th.acc : p.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon2(_playOn || !can ? I.speaker : I.play, size: 18, color: can || _playOn ? th.acc : p.mute, width: 2.2),
              const SizedBox(width: 10),
              Flexible(child: _Wave(on: _playOn, bars: 18)),
              const SizedBox(width: 10),
              Text(
                label,
                style: F.s(12.5, w: FontWeight.w700, c: can || _playOn ? p.fg : p.mute),
              ),
              if (maxPlays > 1 && maxPlays < paperPlaysFree) ...[
                const SizedBox(width: 6),
                Text(
                  '×${maxPlays - plays}',
                  style: F.s(12.5, w: FontWeight.w800, c: p.soft, feat: F.tab),
                ),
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
      case 'pic' || 'picr' || 'pair' || 'gap' || 'gapw' || 'ins' || 'po' || 'form':
        return _group(context, pg, listen);
      case 'tf':
        return _tfItems(context, pg);
      case 'mt':
        final m = _matchParts(context, pg);
        return [...m.top, const SizedBox(height: 12), ...m.bottom];
      case 'ord':
        return [for (var i = 0; i < pg.n; i++) _ordItem(context, pg, i)];
      case 'es' || 'el':
        return [_esItem(context, pg)];
      case 'pq' || 'pq2':
        return [_qHead(context, pg, 0), _picChoices(context, pg)];
      case 'dq' || 'dq2' || 'dq4':
        return [_qHead(context, pg, 0), _choices(context, pg, 0, u.opt)];
      case 'mq' || 'ml':
        return [
          for (var i = 0; i < pg.n; i++) ...[
            _qHead(context, pg, i, ask: null, audio: true),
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

  Widget _qHead(BuildContext context, PPage pg, int i, {String? ask, String py = '', bool audio = false}) {
    final th = Th.of(context);
    final p = th.p;
    final no = pg.first + i;
    final on = playing == i;
    final flag = run!.flags.contains(pg.key(pg.qi[i]));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: audio ? 10 : 9, vertical: audio ? 5 : 3),
            decoration: BoxDecoration(
              color: on ? th.acc.withValues(alpha: .16) : p.sunk,
              borderRadius: BorderRadius.circular(999),
              border: on ? Border.all(color: th.acc) : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$no',
                  style: F.s(13, w: FontWeight.w800, c: on ? th.acc : p.fg, feat: F.tab),
                ),
                if (audio) ...[
                  const SizedBox(width: 8),
                  Icon2(I.speaker, size: 14, color: on ? th.acc : p.mute, width: 2),
                  const SizedBox(width: 6),
                  _Wave(on: on, bars: 6, h: .7),
                ],
              ],
            ),
          ),
          if (flag) ...[
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Icon2(I.star, size: 14, color: th.acc, width: 2.4),
            ),
          ],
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
                    SizedBox(
                      width: 24,
                      child: Text(
                        o.a,
                        style: F.s(14, w: FontWeight.w800, c: got == o.a ? th.acc : p.soft),
                      ),
                    ),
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
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
                          child: SceneImg(o.z, color: p.fg),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          o.a,
                          style: F.s(15, w: FontWeight.w800, c: got == o.a ? th.acc : p.soft),
                        ),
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
    final g = _groupParts(context, pg, listen);
    return [...g.top, const SizedBox(height: 10), ...g.bottom];
  }

  /// a page where several questions share one list (pictures, replies, words, sentences): the numbered questions
  /// with their answer slots, and the list. Listening: compact audio chips two by two, as on the computer test
  ({List<Widget> top, List<Widget> bottom}) _groupParts(BuildContext context, PPage pg, bool listen) {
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
    Widget slot(String? got) => Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: got != null ? th.acc : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: got != null ? th.acc : p.line, width: 1.4),
      ),
      child: Text(
        got ?? '',
        style: F.s(15, w: FontWeight.w800, c: Pal.on(th.acc)),
      ),
    );

    Widget star(int i) => r.flags.contains(pg.key(pg.qi[i]))
        ? Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Icon2(I.star, size: 12, color: th.acc, width: 2.4),
          )
        : const SizedBox();

    // a heard item: number, speaker, a wave that moves while it plays, the slot
    Widget chip(int i) {
      final got = r.ans[pg.key(pg.qi[i])];
      final on = i == active;
      final speaking = playing == i;
      return Press(
        onTap: () => setState(() => active = i),
        selected: on,
        label: '${pg.first + i}${got != null ? ', $got' : ''}',
        scale: .97,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
          decoration: BoxDecoration(
            color: speaking || on ? th.acc.withValues(alpha: speaking ? .16 : .08) : p.cardC,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on || speaking ? th.acc : p.line, width: on ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Text(
                '${pg.first + i}',
                style: F.s(14, w: FontWeight.w800, c: on ? th.acc : p.soft, feat: F.tab),
              ),
              star(i),
              const SizedBox(width: 8),
              Icon2(I.speaker, size: 14, color: speaking ? th.acc : p.mute, width: 2),
              const SizedBox(width: 6),
              Expanded(child: _Wave(on: speaking, bars: 8, h: .8)),
              const SizedBox(width: 6),
              slot(got),
            ],
          ),
        ),
      );
    }

    // a read item: number, the sentence (pinyin over it at HSK 1–2), the slot
    Widget row(int i) {
      final q = u.qs[pg.qi[i]];
      final got = r.ans[pg.key(pg.qi[i])];
      final on = i == active;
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
                  width: 34,
                  child: Row(
                    children: [
                      Text(
                        '${pg.first + i}',
                        style: F.s(15, w: FontWeight.w800, c: on ? th.acc : p.soft, feat: F.tab),
                      ),
                      star(i),
                    ],
                  ),
                ),
                Expanded(child: ZhText(q.z.replaceAll('/', '\n'), size: 16.5, py: q.zp)),
                const SizedBox(width: 10),
                slot(got),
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
              decoration: BoxDecoration(
                color: no != null ? th.acc.withValues(alpha: .08) : p.cardC,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: no != null ? th.acc.withValues(alpha: .6) : p.line),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SceneImg(o.z, color: p.fg),
                    ),
                  ),
                  Positioned(
                    left: 6,
                    top: 6,
                    child: Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: p.sunk, shape: BoxShape.circle),
                      child: Text(
                        o.a,
                        style: F.s(13, w: FontWeight.w800, c: p.fg),
                      ),
                    ),
                  ),
                  if (no != null)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: th.acc, borderRadius: BorderRadius.circular(999)),
                        child: Text(
                          '$no',
                          style: F.s(12, w: FontWeight.w800, c: Pal.on(th.acc), feat: F.tab),
                        ),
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
            decoration: BoxDecoration(
              color: no != null ? th.acc.withValues(alpha: .08) : p.cardC,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: no != null ? th.acc.withValues(alpha: .6) : p.line),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    o.a,
                    style: F.s(14, w: FontWeight.w800, c: p.soft),
                  ),
                ),
                Expanded(child: ZhText(o.z, size: 16.5, py: o.p)),
                if (no != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: th.acc, borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      '$no',
                      style: F.s(12, w: FontWeight.w800, c: Pal.on(th.acc), feat: F.tab),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    Widget grid(List<Widget> items, {int narrow = 2, int wide = 3}) => LayoutBuilder(
      builder: (c, k) {
        final cols = k.maxWidth >= 520 ? wide : narrow;
        final w = (k.maxWidth - (cols - 1) * 10) / cols;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final x in items) SizedBox(width: w, child: x)],
        );
      },
    );

    return (
      top: [
        if (u.k == 'form') ...[PaperDoc(u), const SizedBox(height: 12)]
        // a BCT passage's paragraphs are split by "/" (HSK texts have none)
        else if (u.text.isNotEmpty) ...[ZhText(u.tp.isEmpty ? u.text.replaceAll('/', '\n') : u.text, size: 18, py: u.tp), const SizedBox(height: 12)],
        Text(u.k == 'po' ? t.ppTextOrder : t.ppPick, style: F.s(13, c: p.soft)),
        const SizedBox(height: 10),
        if (listen) grid([for (var i = 0; i < pg.n; i++) chip(i)], wide: 2) else for (var i = 0; i < pg.n; i++) row(i),
      ],
      bottom: [
        if (pics) grid([for (final o in opts) opt(o)]) else for (final o in opts) opt(o),
      ],
    );
  }

  /// BCT（A） listening 1: a picture and a heard word each; √ when they match, × when not
  List<Widget> _tfItems(BuildContext context, PPage pg) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final r = run!;
    final u = pg.u;
    Widget mark(int i, String v, String label) {
      final got = r.ans[pg.key(pg.qi[i])];
      final on = got == v;
      return Press(
        onTap: () => _answer(pg, i, v),
        selected: on,
        label: '${pg.first + i}, $label',
        scale: .94,
        child: Container(
          width: 56,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? th.acc : p.cardC,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? th.acc : p.line, width: on ? 1.6 : 1),
          ),
          child: Text(
            v,
            style: F.s(22, w: FontWeight.w800, c: on ? Pal.on(th.acc) : p.fg),
          ),
        ),
      );
    }

    Widget item(int i) {
      final q = u.qs[pg.qi[i]];
      final speaking = playing == i;
      final flag = r.flags.contains(pg.key(pg.qi[i]));
      return Press(
        onTap: () => setState(() => active = i),
        selected: active == i,
        label: '${pg.first + i}',
        scale: .99,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            color: speaking ? th.acc.withValues(alpha: .10) : p.cardC,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: speaking || active == i ? th.acc : p.line, width: active == i ? 1.6 : 1),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 40,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${pg.first + i}',
                          style: F.s(15, w: FontWeight.w800, c: speaking ? th.acc : p.soft, feat: F.tab),
                        ),
                        if (flag) ...[const SizedBox(width: 3), Icon2(I.star, size: 12, color: th.acc, width: 2.4)],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Icon2(I.speaker, size: 15, color: speaking ? th.acc : p.mute, width: 2),
                  ],
                ),
              ),
              Expanded(
                child: SizedBox(height: 84, child: SceneImg(q.img, color: p.fg)),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [mark(i, '√', t.ppTrue), const SizedBox(height: 8), mark(i, '×', t.ppFalse)],
              ),
            ],
          ),
        ),
      );
    }

    return [
      Text(t.ppTfHow, style: F.s(13, c: p.soft)),
      const SizedBox(height: 10),
      LayoutBuilder(
        builder: (c, k) {
          final cols = k.maxWidth >= 560 ? 2 : 1;
          final w = (k.maxWidth - (cols - 1) * 10) / cols;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [for (var i = 0; i < pg.n; i++) SizedBox(width: w, child: item(i))],
          );
        },
      ),
    ];
  }

  /// BCT（B） reading 3: four texts A–D above; under them each statement takes a text (a text may come back)
  ({List<Widget> top, List<Widget> bottom}) _matchParts(BuildContext context, PPage pg) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final r = run!;
    final u = pg.u;
    Widget text(POpt o) => Paper(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: th.acc.withValues(alpha: .14), shape: BoxShape.circle),
            child: Text(
              o.a,
              style: F.s(13.5, w: FontWeight.w800, c: th.acc),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: ZhText(o.z, size: 16.5)),
        ],
      ),
    );
    Widget letters(int i) {
      final got = r.ans[pg.key(pg.qi[i])];
      return Row(
        children: [
          for (final (k, o) in u.opt.indexed) ...[
            if (k > 0) const SizedBox(width: 8),
            Expanded(
              child: Press(
                onTap: () => _answer(pg, i, o.a),
                selected: got == o.a,
                label: '${pg.first + i}, ${o.a}',
                scale: .95,
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: got == o.a ? th.acc : p.cardC,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: got == o.a ? th.acc : p.line),
                  ),
                  child: Text(
                    o.a,
                    style: F.s(17, w: FontWeight.w800, c: got == o.a ? Pal.on(th.acc) : p.fg),
                  ),
                ),
              ),
            ),
          ],
        ],
      );
    }

    return (
      top: [
        if (u.ask.isNotEmpty) ...[ZhText(u.ask, size: 16.5), const SizedBox(height: 10)],
        for (final o in u.opt) ...[text(o), const SizedBox(height: 8)],
      ],
      bottom: [
        Text(t.ppMtHow, style: F.s(13, c: p.soft)),
        const SizedBox(height: 10),
        for (var i = 0; i < pg.n; i++) ...[
          _qHead(context, pg, i, ask: u.qs[pg.qi[i]].z),
          letters(i),
          const SizedBox(height: 16),
        ],
      ],
    );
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
                          Text(
                            q.py,
                            style: F.s(13, w: FontWeight.w600, c: th.acc),
                          ),
                          Container(
                            width: 14.0 + 22.0 * (got.runes.isEmpty ? 1 : got.runes.length),
                            height: 34,
                            decoration: BoxDecoration(
                              border: Border.all(color: th.acc, width: 1.4),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Text(
                                got,
                                maxLines: 1,
                                style: F.s(19, family: F.hz, c: p.fg, h: 1.1),
                              ),
                            ),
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
    final pieces = [
      for (final x in q.z.split('·'))
        if (x.trim().isNotEmpty) x.trim(),
    ];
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
        child: Text(
          s,
          style: F.s(18, family: F.hz, c: p.fg, h: 1.2),
        ),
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
                    chip(
                      pieces[k],
                      on: true,
                      onTap: () {
                        chosen.remove(k);
                        Hx.tap();
                        put();
                      },
                    ),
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
                    chip(
                      pieces[k],
                      on: false,
                      onTap: () {
                        chosen.add(k);
                        Hx.tap();
                        put();
                      },
                    ),
              ],
            ),
            if (i == 0) ...[const SizedBox(height: 8), Text(t.ppOrdHint, style: F.s(12.5, c: p.soft))],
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
        // BCT（B）: the chart or the letter the task is about
        if (u.chart != null || u.text.isNotEmpty) ...[PaperDoc(u), const SizedBox(height: 12)],
        if (u.img.isNotEmpty)
          Container(
            height: 150,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: p.cardC,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.line),
            ),
            padding: const EdgeInsets.all(20),
            child: SceneImg(u.img.first.z, color: p.fg),
          ),
        if (u.words.isNotEmpty) ...[
        Text(
          t.ppEsWords,
          style: F.s(13, w: FontWeight.w700, c: p.soft),
        ),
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
                    Text(
                      w,
                      style: F.s(17, family: F.hz, w: FontWeight.w600, c: p.fg),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ],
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
            decoration: BoxDecoration(
              color: p.cardC,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.line),
            ),
            padding: const EdgeInsets.all(22),
            child: SceneImg(u.img.first.z, color: p.fg),
          ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            u.word,
            style: F.s(26, family: F.hz, w: FontWeight.w700, c: th.acc),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          t.ppMkHint(mkMinChars(L)),
          textAlign: TextAlign.center,
          style: F.s(13, c: p.soft),
        ),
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

/// a BCT page's material as it is printed: an email, a text message, a shop page, a notice, a business card, a table,
/// a sign, a chart or an article (u.look; a form when u.k is 'form'). Text only: lines split by "/", table cells by
/// "|", "__word__" underlined
class PaperDoc extends StatelessWidget {
  final PUnit u;
  const PaperDoc(this.u, {super.key});

  static List<String> _lines(String s) => [for (final x in s.split('/')) if (x.trim().isNotEmpty) x.trim()];

  /// a line with its underlined words (the article's "第二段中画线的词语")
  static Widget rich(String z, TextStyle st, {TextAlign align = TextAlign.start}) {
    if (!z.contains('__')) return Text(z, style: st, textAlign: align);
    final parts = z.split('__');
    return Text.rich(
      TextSpan(
        children: [
          for (final (i, x) in parts.indexed)
            TextSpan(text: x, style: i.isOdd ? st.copyWith(decoration: TextDecoration.underline, decorationThickness: 1.6) : null),
        ],
      ),
      style: st,
      textAlign: align,
    );
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final body = F.s(17, family: F.hz, c: p.fg, h: 1.6);
    final small = F.s(14, family: F.hz, c: p.soft, h: 1.45);
    final lines = _lines(u.text);
    Widget frame(Widget child, {EdgeInsets pad = const EdgeInsets.fromLTRB(16, 14, 16, 14), double radius = 16}) => Container(
      padding: pad,
      decoration: BoxDecoration(
        color: p.cardC,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.line),
      ),
      child: child,
    );
    Widget paras() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final l in lines)
          Padding(padding: const EdgeInsets.only(bottom: 6), child: rich(l, body)),
      ],
    );

    if (u.k == 'form') {
      // a form: label and value per row; a blank is the question's number in brackets
      return frame(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (u.head.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(u.head.first, textAlign: TextAlign.center, style: F.s(18, family: F.hz, w: FontWeight.w700, c: p.fg)),
              ),
            for (final l in lines)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: Text(l.split('：').first, style: body.copyWith(color: p.soft))),
                    Expanded(flex: 3, child: Text(l.contains('：') ? l.substring(l.indexOf('：') + 1) : '', style: body)),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    switch (u.look) {
      case 'email':
        return frame(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final h in u.head) Text(h, style: small),
              Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Divider(height: 1, color: p.line)),
              paras(),
            ],
          ),
        );
      case 'sms':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (u.head.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 6, bottom: 6), child: Text(u.head.join('  '), style: small)),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              margin: const EdgeInsets.only(right: 40),
              decoration: BoxDecoration(
                color: th.acc.withValues(alpha: .10),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
              ),
              child: paras(),
            ),
          ],
        );
      case 'web':
        return frame(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, h) in u.head.indexed)
                Text(h, style: i == 0 ? F.s(18, family: F.hz, w: FontWeight.w700, c: p.fg) : F.s(16, family: F.hz, w: FontWeight.w700, c: p.bad)),
              const SizedBox(height: 8),
              paras(),
            ],
          ),
        );
      case 'notice':
        return Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          decoration: BoxDecoration(
            color: p.cardC,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: p.fg.withValues(alpha: .45), width: 1.6),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (u.head.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(u.head.first, textAlign: TextAlign.center, style: F.s(20, family: F.hz, w: FontWeight.w700, c: p.fg)),
                ),
              paras(),
              for (final h in u.head.skip(1)) Text(h, textAlign: TextAlign.right, style: body),
            ],
          ),
        );
      case 'card':
        // a business card: company, the name large, the title, then the contact lines
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: AspectRatio(
              aspectRatio: 1.7,
              child: frame(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (u.head.isNotEmpty) Text(u.head[0], style: small.copyWith(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    if (u.head.length > 1)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(u.head[1], style: F.s(24, family: F.hz, w: FontWeight.w700, c: p.fg)),
                          if (u.head.length > 2) ...[const SizedBox(width: 10), Text(u.head[2], style: small)],
                        ],
                      ),
                    const Spacer(),
                    for (final l in lines) Text(l, style: F.s(13, family: F.hz, c: p.soft, h: 1.35)),
                  ],
                ),
                radius: 10,
              ),
            ),
          ),
        );
      case 'table':
        final rows = [for (final l in lines) l.split('|').map((x) => x.trim()).toList()];
        final cols = rows.fold<int>(0, (a, r) => math.max(a, r.length));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (u.head.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(u.head.first, textAlign: TextAlign.center, style: F.s(17, family: F.hz, w: FontWeight.w700, c: p.fg)),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
                defaultColumnWidth: const IntrinsicColumnWidth(),
                border: TableBorder.all(color: p.line),
                children: [
                  for (final (i, r) in rows.indexed)
                    TableRow(
                      decoration: BoxDecoration(color: i == 0 ? p.sunk : p.cardC),
                      children: [
                        for (var c = 0; c < cols; c++)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            child: Text(
                              c < r.length ? r[c] : '',
                              style: F.s(15, family: F.hz, w: i == 0 ? FontWeight.w700 : FontWeight.w400, c: p.fg, h: 1.4),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            for (final h in u.head.skip(1)) Padding(padding: const EdgeInsets.only(top: 6), child: Text(h, style: small)),
          ],
        );
      case 'sign':
        return Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 18),
            decoration: BoxDecoration(
              color: p.cardC,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.bad, width: 2.4),
            ),
            child: Column(
              children: [
                for (final (i, l) in lines.indexed)
                  Text(
                    l,
                    textAlign: TextAlign.center,
                    style: i == 0 ? F.s(26, family: F.hz, w: FontWeight.w800, c: p.fg) : small,
                  ),
              ],
            ),
          ),
        );
    }
    // a chart (with its commentary), an article, or the task's letter
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (u.head.isNotEmpty && u.look != 'article')
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(u.head.first, textAlign: TextAlign.center, style: F.s(17, family: F.hz, w: FontWeight.w700, c: p.fg)),
          ),
        if (u.chart != null) ...[PaperChart(u.chart!), const SizedBox(height: 10)],
        if (u.look == 'article' && u.head.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(u.head.first, textAlign: TextAlign.center, style: F.s(18, family: F.hz, w: FontWeight.w700, c: p.fg)),
          ),
        if (lines.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final l in lines)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: rich('　　$l', body)),
            ],
          ),
      ],
    );
  }
}

/// a chart as printed (no numbers on the bars: read them off the scale); TalkBack hears every value
class PaperChart extends StatelessWidget {
  final PChart c;
  const PaperChart(this.c, {super.key});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final colors = [th.acc, p.fg.withValues(alpha: .55), p.good, p.bad, p.soft, p.mute];
    final legend = c.t == 'pie' ? [for (final r in c.rows) r.label] : c.series;
    return Semantics(
      label: c.spoken(),
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          decoration: BoxDecoration(color: p.cardC, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.line)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (c.unit.isNotEmpty) Text(c.unit, style: F.s(13, family: F.hz, c: p.soft)),
              const SizedBox(height: 6),
              SizedBox(
                height: 190,
                child: CustomPaint(
                  painter: _ChartPainter(c, colors, p.fg, p.line, p.soft),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  for (final (i, s) in legend.indexed)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(color: colors[i % colors.length], borderRadius: BorderRadius.circular(3)),
                        ),
                        const SizedBox(width: 6),
                        Text(s, style: F.s(13.5, family: F.hz, c: p.fg)),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  final PChart c;
  final List<Color> colors;
  final Color ink, line, soft;
  _ChartPainter(this.c, this.colors, this.ink, this.line, this.soft);

  void _text(Canvas cv, String s, Offset at, {double size = 12, Color? color, bool center = true, bool right = false}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: F.s(size, family: F.hz, c: color ?? soft)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 120);
    final dx = right ? at.dx - tp.width : (center ? at.dx - tp.width / 2 : at.dx);
    tp.paint(cv, Offset(dx, at.dy));
  }

  @override
  void paint(Canvas cv, Size size) {
    if (c.t == 'pie') {
      final total = c.rows.fold<double>(0, (a, r) => a + (r.v.isEmpty ? 0 : r.v.first));
      final rr = math.min(size.width, size.height) / 2 - 6;
      final ctr = Offset(size.width / 2, size.height / 2);
      var a0 = -math.pi / 2;
      for (final (i, r) in c.rows.indexed) {
        final sw = total == 0 ? 0.0 : (r.v.first / total) * math.pi * 2;
        cv.drawArc(Rect.fromCircle(center: ctr, radius: rr), a0, sw, true, Paint()..color = colors[i % colors.length]);
        final mid = a0 + sw / 2;
        _text(cv, '${(r.v.first / math.max(1e-9, total) * 100).round()}%', ctr + Offset(math.cos(mid), math.sin(mid)) * rr * .62 - const Offset(0, 7),
            color: ink, size: 12.5);
        a0 += sw;
      }
      return;
    }
    // the scale: a round top, five lines
    final top = c.rows.fold<double>(0, (a, r) => r.v.fold(a, math.max));
    var step = 1.0;
    for (final s in [1, 2, 5, 10, 20, 25, 50, 100, 200, 250, 500, 1000, 2000, 5000]) {
      step = s.toDouble();
      if (top / step <= 5) break;
    }
    final maxV = (top / step).ceil() * step;
    const left = 34.0, bottom = 22.0;
    final h = size.height - bottom, w = size.width - left;
    final grid = Paint()..color = line..strokeWidth = 1;
    for (var y = 0.0; y <= maxV + 1e-9; y += step) {
      final py = h - y / maxV * h;
      cv.drawLine(Offset(left, py), Offset(size.width, py), grid);
      _text(cv, y == y.roundToDouble() ? '${y.round()}' : '$y', Offset(left - 6, py - 7), right: true);
    }
    final n = c.rows.length;
    final slot = w / n;
    final ns = math.max(1, c.series.length);
    if (c.t == 'line') {
      for (var s = 0; s < ns; s++) {
        final path = Path();
        for (final (i, r) in c.rows.indexed) {
          final pt = Offset(left + slot * (i + .5), h - r.v[s] / maxV * h);
          i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
          cv.drawCircle(pt, 3.5, Paint()..color = colors[s % colors.length]);
        }
        cv.drawPath(path, Paint()..color = colors[s % colors.length]..style = PaintingStyle.stroke..strokeWidth = 2.4);
      }
    } else {
      final bw = math.min(26.0, slot * .7 / ns);
      for (final (i, r) in c.rows.indexed) {
        final x0 = left + slot * (i + .5) - bw * ns / 2;
        for (var s = 0; s < ns && s < r.v.length; s++) {
          final bh = r.v[s] / maxV * h;
          cv.drawRRect(
            RRect.fromRectAndCorners(Rect.fromLTWH(x0 + s * bw + 1, h - bh, bw - 2, bh), topLeft: const Radius.circular(3), topRight: const Radius.circular(3)),
            Paint()..color = colors[s % colors.length],
          );
        }
      }
    }
    for (final (i, r) in c.rows.indexed) {
      _text(cv, r.label, Offset(left + slot * (i + .5), h + 4), color: ink);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter o) => o.c != c || o.ink != ink;
}

class _Pill extends StatelessWidget {
  final Widget child;
  const _Pill({required this.child});
  @override
  Widget build(BuildContext context) =>
      Glass(radius: 999, steady: true, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: child);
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
    final zh = Text(
      z,
      style: F.s(size, family: F.hz, c: p.fg, h: 1.55),
    );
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
    'assets/scenes/$name.webp',
    color: color,
    colorBlendMode: BlendMode.srcIn,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    semanticLabel: '',
    errorBuilder: (c, e, s) => const SizedBox(),
  );
}

/// the small sound wave of a recording row (still; brighter while it plays)
/// a recording's wave: still bars, or bars that rise and fall while it plays (still with remove animations)
class _Wave extends StatefulWidget {
  final bool on;
  final int bars;
  final double h; // height scale
  const _Wave({required this.on, this.bars = 10, this.h = 1});
  @override
  State<_Wave> createState() => _WaveState();
}

class _WaveState extends State<_Wave> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  static const hs = [6.0, 10, 14, 9, 16, 11, 7, 13, 9, 5, 12, 8, 15, 10, 6, 13, 9, 11];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Wave old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.on && !calm) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final c = widget.on ? th.acc : th.p.mute;
    return RepaintBoundary(
      child: ClipRect(
        child: SizedBox(
          height: 18 * widget.h,
          // as many bars as the room holds: a narrow chip (large text, small phone) shows fewer
          child: LayoutBuilder(
            builder: (_, box) {
              final n = box.maxWidth.isFinite ? math.max(3, math.min(widget.bars, ((box.maxWidth + 3) / 6).floor())) : widget.bars;
              return AnimatedBuilder(
                animation: _c,
                builder: (_, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < n; i++) ...[
                      Container(
                        width: 3,
                        height:
                            widget.h *
                            (widget.on
                                ? 4 + (hs[i % hs.length] - 4) * (.55 + .45 * math.sin((_c.value + i / 7) * 2 * math.pi).abs())
                                : hs[i % hs.length] * .7),
                        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
                      ),
                      if (i < n - 1) const SizedBox(width: 3),
                    ],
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

/// a round button of the exam's top bar
class _TopBtn extends StatelessWidget {
  final Ic icon;
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _TopBtn({required this.icon, required this.label, required this.onTap, this.on = false});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    return Press(
      onTap: onTap,
      label: label,
      selected: on,
      scale: .9,
      child: SizedBox(
        width: 44,
        height: 48,
        child: Center(
          child: Icon2(icon, size: 21, color: on ? th.acc : th.p.fg, width: on ? 2.6 : 2),
        ),
      ),
    );
  }
}

/// two panes, one above the other, each scrolling on its own, with a handle between them to give either more
/// room (as the computer test shows a text and its questions)
class _SplitPane extends StatefulWidget {
  final List<Widget> top, bottom;
  final String label;
  const _SplitPane({super.key, required this.top, required this.bottom, required this.label});
  @override
  State<_SplitPane> createState() => _SplitPaneState();
}

class _SplitPaneState extends State<_SplitPane> {
  double f = .48; // the first pane's share (the text: top, or left on a wide screen)
  static const _stops = [.3, .48, .7];

  void _set(double v) => setState(() => f = v.clamp(.22, .78));

  /// a tap on the handle steps through three sizes: the same as dragging, for anyone who can't drag
  void _step() {
    final i = _stops.indexWhere((x) => x > f + .01);
    _set(i < 0 ? _stops.first : _stops[i]);
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    return LayoutBuilder(
      builder: (c, k) {
        const handle = 28.0;
        // wide (a tablet on its side): the text on the left, the questions on the right, as on the computer test
        final side = k.maxWidth >= 900;
        final room = (side ? k.maxWidth : k.maxHeight) - handle;
        final first = (room * f).clamp(room * .22, room * .78);
        final textPane = Paper(
          radius: 18,
          padding: EdgeInsets.zero,
          child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 12), children: widget.top),
        );
        final grip = Semantics(
          label: widget.label,
          value: '${(f * 100).round()}%',
          increasedValue: '${((f + .1).clamp(.22, .78) * 100).round()}%',
          decreasedValue: '${((f - .1).clamp(.22, .78) * 100).round()}%',
          onIncrease: () => _set(f + .1),
          onDecrease: () => _set(f - .1),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _step,
            onVerticalDragUpdate: side ? null : (d) => _set((first + d.delta.dy) / room),
            onHorizontalDragUpdate: side ? (d) => _set((first + d.delta.dx) / room) : null,
            child: SizedBox(
              width: side ? handle : null,
              height: side ? null : handle,
              child: Center(
                child: Container(
                  width: side ? 5 : 44,
                  height: side ? 44 : 5,
                  decoration: BoxDecoration(color: p.mute.withValues(alpha: .7), borderRadius: BorderRadius.circular(3)),
                ),
              ),
            ),
          ),
        );
        if (side) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: first - 16, child: textPane),
                grip,
                Expanded(
                  child: ListView(padding: const EdgeInsets.only(bottom: 12), children: widget.bottom),
                ),
              ],
            ),
          );
        }
        return Column(
          children: [
            SizedBox(
              height: first,
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: textPane),
            ),
            grip,
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), children: widget.bottom),
            ),
          ],
        );
      },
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
                  Text(
                    '${s.total}',
                    style: F.s(44, w: FontWeight.w800, c: p.fg, feat: F.tab, h: 1),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 6),
                    child: Text(
                      '/ ${s.max}',
                      style: F.s(16, w: FontWeight.w700, c: p.soft, feat: F.tab),
                    ),
                  ),
                  const Spacer(),
                  if (!paperBct(r.L))
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: (s.pass ? p.good : p.bad).withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      s.pass ? t.mkPassY : t.mkPassN,
                      style: F.s(13, w: FontWeight.w800, c: s.pass ? p.good : p.bad, ls: .6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(paperBct(r.L) ? t.ppBctNoPass : t.mkNeed(need, s.max), style: F.s(13, c: p.soft, h: 1.4)),
              const SizedBox(height: 14),
              for (final part in s.parts) ...[
                Row(
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(
                        L10.text(t.partN[part.k]),
                        style: F.s(14, w: FontWeight.w700, c: p.fg),
                      ),
                    ),
                    Expanded(
                      child: FillBar(value: part.score / 100, color: th.acc),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 36,
                      child: Text(
                        '${part.score}',
                        textAlign: TextAlign.right,
                        style: F.s(14, w: FontWeight.w800, c: p.fg, feat: F.tab),
                      ),
                    ),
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
        Text(
          t.mkRevT,
          style: F.s(22, family: F.news, w: FontWeight.w500, c: p.fg),
        ),
        if (r.secs.any((x) => x.pages.any((g) => g.u.k == 'mk'))) ...[
          const SizedBox(height: 6),
          Text(t.ppGuide, style: F.s(13, c: p.soft, h: 1.4)),
        ],
        if (r.secs.any((x) => x.pages.any((g) => paperEssay(g.u.k)))) ...[
          const SizedBox(height: 6),
          Text(paperBct(r.L) ? t.ppBctEsGuide : t.ppEsGuide, style: F.s(13, c: p.soft, h: 1.4)),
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
      ...u.head,
      if (u.text.isNotEmpty) u.text.replaceAll('__', '').replaceAll('|', '　').replaceAll('/', '\n'),
      if (u.k == 'mt')
        for (final o in u.opt) '${o.a}  ${o.z}',
      if (u.k == 'po')
        for (final o in u.opt) '${o.a}  ${o.z}',
    ];
    final model = u.k == 'mk' || paperEssay(u.k);
    final allRight = [for (var i = 0; i < pg.n; i++) paperRight(r, pg, pg.qi[i])].every((x) => x == true);
    String optText(String a) {
      if (u.k == 'mt' || u.k == 'tf') return a;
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
                  Text(
                    '${pg.first}${pg.n > 1 ? '–${pg.first + pg.n - 1}' : ''}',
                    style: F.s(14, w: FontWeight.w800, c: p.fg, feat: F.tab),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      pg.part.zh,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: F.s(13.5, family: F.hz, c: p.soft),
                    ),
                  ),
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
                Text(
                  u.say.isEmpty ? t.ppText : t.ppHeard,
                  style: F.s(12, w: FontWeight.w700, c: p.mute),
                ),
                const SizedBox(height: 4),
                for (final l in script)
                  Text(
                    l,
                    style: F.s(15.5, family: F.hz, c: p.fg, h: 1.5),
                  ),
                if (tr(u.tr).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(tr(u.tr), style: F.s(13, c: p.soft, h: 1.4)),
                  ),
                const SizedBox(height: 10),
              ],
              for (var i = 0; i < pg.n; i++)
                () {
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
                          child: Text(
                            '${pg.first + i}',
                            style: F.s(13.5, w: FontWeight.w800, c: ok ? p.good : p.bad, feat: F.tab),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final l in lines)
                                Text(
                                  l,
                                  style: F.s(15, family: F.hz, c: p.fg, h: 1.45),
                                ),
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
