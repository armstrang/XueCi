/// Sentence Shadowing Station:
/// - HSK mode (`bctOnly: false`, launched from HSKK): 5,334 HSK 1–6 sentences with graduated difficulty
///   (HSK 1–2: Pinyin + Meaning; HSK 3: Pinyin + Tap-to-Peek Meaning; HSK 4–6: Pure Hanzi, NO Pinyin + Tap-to-Peek).
/// - BCT mode (`bctOnly: true`, launched from Speak BCT): 1,100 BCT A/B sentences with graduated difficulty
///   (BCT A: Pinyin + Meaning; BCT B: Pure Hanzi, NO Pinyin + Tap-to-Peek).
/// Free practice only: never mutates FSRS memory states or schema keys.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/daily_talk.dart' show DailyDifficulty;
import '../app/speaking_i18n.dart';
import '../app/speech.dart';
import 'glass.dart';
import 'icons.dart';
import 'theme.dart';
import 'widgets.dart';
import 'word_ui.dart';

class _ShadowItem {
  final String badge, zh, py, tr;
  const _ShadowItem({required this.badge, required this.zh, required this.py, required this.tr});
}

/// the HSK level a round opens on, set by the HSKK hub just before it goes here (read once)
int? shadowStart;

/// the BCT book a round opens on, set by the BCT talk hub (read once)
String? shadowStartBook;

class ShadowingScreen extends StatefulWidget {
  final bool bctOnly;
  const ShadowingScreen({super.key, this.bctOnly = false});
  @override
  State<ShadowingScreen> createState() => _ShadowingState();
}

class _ShadowingState extends State<ShadowingScreen> {
  static const _roundSize = 10;
  static final _braceRe = RegExp('[{}]');
  final _rnd = math.Random();

  // In HSK mode: _hskLv = 1..6. In BCT mode: _bctBook = 'a' | 'b'.
  late int _hskLv = (shadowStart ?? app.level).clamp(1, 6);
  String _bctBook = shadowStartBook ?? 'a';
  List<_ShadowItem> _round = const [];
  int _idx = 0;
  bool _loading = false;
  bool _done = false;
  bool _peekTr = false;
  final Map<int, int> _scores = {};

  bool get _showPinyin => widget.bctOnly ? _bctBook == 'a' : DailyDifficulty.forLevel(_hskLv).showPinyin;
  bool get _autoShowTr => widget.bctOnly ? _bctBook == 'a' : DailyDifficulty.forLevel(_hskLv).showTransByDefault;

  @override
  void initState() {
    super.initState();
    shadowStart = null;
    shadowStartBook = null;
    app.backHook = _back;
    _buildRound();
  }

  @override
  void dispose() {
    if (app.backHook == _back) app.backHook = null;
    app.stopSpeaking();
    super.dispose();
  }

  bool _back() {
    app.stopSpeaking();
    app.go(widget.bctOnly ? 'talk' : 'hskk');
    return true;
  }

  Future<void> _buildRound() async {
    app.stopSpeaking();
    if (!widget.bctOnly) {
      final pool = [
        for (final w in app.vocab.data)
          if (w.l == _hskLv && w.z.trim().isNotEmpty)
            _ShadowItem(
              badge: 'HSK $_hskLv',
              zh: w.z.trim(),
              py: (w.zp ?? '').replaceAll(_braceRe, '').trim(),
              tr: app.tr(w),
            ),
      ];
      pool.shuffle(_rnd);
      setState(() {
        _loading = false;
        _round = pool.take(_roundSize).toList();
        _idx = 0;
        _done = false;
        _peekTr = false;
        _scores.clear();
      });
      return;
    }

    final book = _bctBook;
    var bank = app.lm.bct;
    if (bank == null) {
      setState(() => _loading = true);
      bank = await app.ensureBct();
      if (!mounted) return;
    }
    final list = bank?.by[book] ?? const [];
    final pool = [
      for (final s in list)
        if (s.z.trim().isNotEmpty)
          _ShadowItem(
            badge: book == 'a' ? 'BCT A' : 'BCT B',
            zh: s.z.trim(),
            py: (s.zp ?? '').replaceAll(_braceRe, '').trim(),
            tr: s.t[app.lang] ?? s.t['en'] ?? s.t['id'] ?? '',
          ),
    ];
    pool.shuffle(_rnd);
    setState(() {
      _loading = false;
      _round = pool.take(_roundSize).toList();
      _idx = 0;
      _done = false;
      _peekTr = false;
      _scores.clear();
    });
  }

  void _pickBct(String book) {
    if (_bctBook == book) return;
    _bctBook = book;
    _buildRound();
  }

  void _pickHskLv(int lv) {
    if (_hskLv == lv) return;
    _hskLv = lv;
    _buildRound();
  }

  void _onSpoken(SpeakResult r) {
    if (_idx >= _round.length) return;
    final sc = speakScore(r, _round[_idx].zh);
    // the first try of a sentence counts in the day's speaking
    if (_scores[_idx] == null) {
      app.spkLog.spoke(app.lm.today(), sc);
      app.saveSpk();
    }
    setState(() {
      final prev = _scores[_idx];
      _scores[_idx] = prev == null ? sc : math.max(prev, sc);
    });
  }

  void _next() {
    app.stopSpeaking();
    if (_idx + 1 >= _round.length) {
      app.playSfx('done');
      setState(() => _done = true);
    } else {
      setState(() {
        _idx++;
        _peekTr = false;
      });
    }
  }

  int get _avgScore {
    if (_scores.isEmpty) return 0;
    final sum = _scores.values.fold<int>(0, (a, b) => a + b);
    return (sum / _scores.length).round();
  }

  String _diffBadge(SpeakingCopy c) {
    if (!_showPinyin) return c.noPinyinBadge;
    if (!_autoShowTr) return c.midBadge;
    return c.guidedBadge;
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final c = SpeakingCopy(app.lang);
    final bottom = MediaQuery.paddingOf(context).bottom;

    Widget bctChip(String key, String label) {
      final on = _bctBook == key;
      return Press(
        onTap: () => _pickBct(key),
        label: label,
        selected: on,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: on ? th.acc.withValues(alpha: .18) : Colors.transparent,
          ),
          child: Text(label, style: F.s(13.5, w: on ? FontWeight.w800 : FontWeight.w600, c: on ? th.acc : p.soft)),
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 16, 4),
                child: Row(
                  children: [
                    Press(
                      onTap: _back,
                      label: app.t.back,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(child: Icon2(I.back, size: 20, color: p.fg, width: 2.2)),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              widget.bctOnly ? c.shadowBctTitle : c.shadowHskTitle,
                              style: F.s(21, w: FontWeight.w800, c: p.fg, ls: -.4),
                            ),
                          ),
                          if (_round.isNotEmpty && !_done)
                            Text(
                              '${_round[_idx].badge} · ${_idx + 1}/${_round.length}',
                              style: F.s(12.5, c: p.soft, feat: F.tab),
                            ),
                        ],
                      ),
                    ),
                    if (_scores.isNotEmpty)
                      Glass(
                        radius: 999,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Text(
                          '${c.shadowAvg} $_avgScore%',
                          style: F.s(12.5, w: FontWeight.w800, c: th.acc, feat: F.tab),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, bottom + 24),
                  children: [
                    if (widget.bctOnly)
                      Center(
                        child: Glass(
                          radius: 999,
                          padding: const EdgeInsets.all(4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              bctChip('a', 'BCT A'),
                              bctChip('b', 'BCT B'),
                            ],
                          ),
                        ),
                      )
                    else
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var lv = 1; lv <= 6; lv++) ...[
                              if (lv > 1) const SizedBox(width: 8),
                              Press(
                                onTap: () => _pickHskLv(lv),
                                label: 'HSK $lv',
                                selected: _hskLv == lv,
                                child: Glass(
                                  radius: 999,
                                  color: _hskLv == lv ? p.l(lv).withValues(alpha: .2) : null,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  child: Text(
                                    'HSK $lv',
                                    style: F.s(13, w: _hskLv == lv ? FontWeight.w800 : FontWeight.w600, c: _hskLv == lv ? p.l(lv) : p.soft),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 10),
                    // Clear graduated difficulty badge
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: (_showPinyin ? th.acc : p.gold).withValues(alpha: .14),
                        ),
                        child: Text(
                          _diffBadge(c),
                          style: F.s(12, w: FontWeight.w700, c: _showPinyin ? th.acc : p.gold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator.adaptive()),
                      )
                    else if (_round.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Text(c.shadowEmpty, textAlign: TextAlign.center, style: F.s(14, c: p.soft)),
                      )
                    else if (_done)
                      _summaryCard(th, c)
                    else
                      _practiceCard(th, c, _round[_idx]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _practiceCard(Th th, SpeakingCopy c, _ShadowItem item) {
    final p = th.p;
    final t = app.t;
    final tried = _scores.containsKey(_idx);
    final showTr = _autoShowTr || _peekTr || tried;
    return SpeakArea(
      key: ValueKey('sh-${widget.bctOnly ? _bctBook : _hskLv}-$_idx-${item.zh}'),
      target: item.zh,
      onResult: _onSpoken,
      top: (ctx, res, busy, heard) => Glass(
        solid: true,
        radius: 28,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Spk(item.zh, size: 36),
                const SizedBox(width: 8),
                Text(item.badge, style: F.s(12.5, w: FontWeight.w800, c: th.acc)),
              ],
            ),
            const SizedBox(height: 14),
            SpokenText(item.zh, res?.ok, size: item.zh.length > 16 ? 24 : 30),
            if (_showPinyin && item.py.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(item.py, textAlign: TextAlign.center, style: F.s(14.5, c: p.soft, h: 1.4)),
            ],
            if (item.tr.isNotEmpty) ...[
              const SizedBox(height: 8),
              if (showTr)
                Text(item.tr, textAlign: TextAlign.center, style: F.s(14, c: p.fg, h: 1.4))
              else
                Press(
                  onTap: () => setState(() => _peekTr = true),
                  label: c.peekTr,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: p.fgA(.06),
                      border: Border.all(color: p.line),
                    ),
                    child: Text(c.peekTr, style: F.s(12.5, w: FontWeight.w700, c: p.soft)),
                  ),
                ),
            ],
            if (busy) ...[
              const SizedBox(height: 12),
              Text(
                heard.isEmpty ? t.spkListening : heard,
                textAlign: TextAlign.center,
                style: F.s(
                  heard.isEmpty ? 15 : 19,
                  w: FontWeight.w700,
                  c: p.soft,
                  family: heard.isEmpty ? F.ui : F.zh,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(c.shadowHint, textAlign: TextAlign.center, style: F.s(12, c: p.mute, h: 1.35)),
          ],
        ),
      ),
      after: Row(
        children: [
          if (!tried)
            Expanded(child: GhostBtn(c.shadowSkip, wide: true, onTap: _next))
          else
            Expanded(
              child: MainBtn(
                _idx + 1 >= _round.length ? c.finish : t.next,
                wide: true,
                big: true,
                radius: 22,
                onTap: _next,
              ),
            ),
        ],
      ),
    );
  }

  Widget _summaryCard(Th th, SpeakingCopy c) {
    final p = th.p;
    final avg = _avgScore;
    return Glass(
      solid: true,
      radius: 28,
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: ScoreRing(avg)),
          const SizedBox(height: 14),
          Text(c.shadowDone, textAlign: TextAlign.center, style: F.s(21, w: FontWeight.w800, c: p.fg)),
          const SizedBox(height: 6),
          Text(
            '${_scores.length}/${_round.length} · ${c.shadowAvg} $avg%',
            textAlign: TextAlign.center,
            style: F.s(14, c: p.soft, feat: F.tab),
          ),
          const SizedBox(height: 20),
          MainBtn(c.shadowAgain, wide: true, big: true, radius: 22, onTap: _buildRound),
          const SizedBox(height: 10),
          GhostBtn(app.t.back, wide: true, onTap: _back),
        ],
      ),
    );
  }
}
