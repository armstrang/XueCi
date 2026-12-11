/// HSK 1–6 Daily Conversation: 120 multi-turn everyday Mandarin scenarios (20 per level × 4 turns,
/// randomized detail variants, 4 languages) powered by on-device Local AI coaching & branching replies.
/// Graduated difficulty:
/// - HSK 1–2: Hanzi + Pinyin + Translation + Pinyin keyword hints
/// - HSK 3: Hanzi + Pinyin + Tap-to-peek Translation
/// - HSK 4–6: Pure Hanzi (NO Pinyin) + Tap-to-peek Translation + Hanzi-only keywords
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/daily_talk.dart';
import '../app/native.dart';
import '../app/speaking_i18n.dart';
import '../app/syllabus.dart';
import '../app/talk/nlu.dart' show TalkNlu;
import '../app/voice_pack.dart';
import 'glass.dart';
import 'icons.dart';
import 'theme.dart';
import 'widgets.dart';
import 'word_ui.dart';

/// the situation to open at once, set by the HSKK hub just before it goes here (read once)
String? dailyStart;

class DailyTalkScreen extends StatefulWidget {
  const DailyTalkScreen({super.key});
  @override
  State<DailyTalkScreen> createState() => _DailyTalkState();
}

class _DailyTalkState extends State<DailyTalkScreen> with WidgetsBindingObserver {
  DailyBank? _bank = app.dailyTalk;
  late bool _loading = _bank == null;
  late int _lv = app.level.clamp(1, 6);
  DailyScenario? _active;
  DailySession? _session;
  TalkNlu? _nlu;
  int _variantTick = 0;
  final Set<int> _peekedMsgs = {};

  final _scroll = ScrollController();
  int _runSeq = 0;
  bool _audioReview = false, _listening = false, _playing = false, _sending = false, _dragging = false;
  int _recordedMs = 0, _positionMs = 0, _transcriptIndex = 0;
  List<int> _peaks = const [];
  List<String> _reviewHeard = const [];
  String _live = '';
  Timer? _playClock;
  final _recLevel = ValueNotifier<({double rms, int ms})>((rms: 0.0, ms: 0));
  static final _wordRe = RegExp(r'[\p{L}\p{N}]', unicode: true);

  @override
  void initState() {
    super.initState();
    app.backHook = _back;
    Native.I.talkRecEv = _onRecEv;
    Native.I.talkAudioDone = _onAudioDone;
    WidgetsBinding.instance.addObserver(this);
    // the offline speech model: downloaded from Play the first time, then loaded (not at app start)
    unawaited(app.prepareSpeech());
    unawaited(VoicePack.instance.prepare()); // the chapter dialogues' recorded voices, when the pack is here
    Native.I.talkAudioSupported().then((ok) {
      if (mounted) setState(() => _audioReview = ok);
    });
    _pendingStart = dailyStart;
    dailyStart = null;
    if (_bank == null) {
      _loadBank();
    } else {
      _openPending();
    }
    app.loadTalkNlu().then((v) {
      if (mounted) _nlu = v;
    });
  }

  Future<void> _loadBank() async {
    final bank = await app.ensureDailyTalk();
    if (!mounted) return;
    setState(() {
      _bank = bank;
      _loading = false;
    });
    _openPending();
  }

  String? _pendingStart;

  /// the hub chose a situation: open it as soon as the bank is here
  void _openPending() {
    final id = _pendingStart;
    _pendingStart = null;
    if (id == null) return;
    final sc = _bank?.all.where((s) => s.id == id).firstOrNull;
    if (sc == null) return;
    _lv = sc.level;
    _fromHub = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _startScenario(sc);
    });
  }

  @override
  void dispose() {
    if (app.backHook == _back) app.backHook = null;
    if (Native.I.talkRecEv == _onRecEv) Native.I.talkRecEv = null;
    if (Native.I.talkAudioDone == _onAudioDone) Native.I.talkAudioDone = null;
    app.dailyTalkActive = false;
    WidgetsBinding.instance.removeObserver(this);
    if (_audioReview) _clearAudio();
    if (_listening && !_audioReview) Native.I.listenStop();
    app.stopSpeaking();
    _recLevel.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused) return;
    if (_listening) {
      if (_audioReview) {
        unawaited(Native.I.talkRecordStop());
      } else {
        unawaited(Native.I.listenStop());
      }
      setState(() {
        _runSeq++;
        _listening = false;
        _sending = false;
      });
    } else if (_playing) {
      _playClock?.cancel();
      _playClock = null;
      unawaited(Native.I.talkAudioPause());
      setState(() => _playing = false);
    }
  }

  void _onRecEv(Map ev) {
    if (!mounted || !_listening) return;
    if (ev['t'] == 'rms') {
      final v = ((ev['v'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0);
      final ms = (ev['ms'] as num?)?.toInt() ?? _recLevel.value.ms;
      _recLevel.value = (rms: v, ms: ms);
    }
  }

  void _onAudioDone() {
    if (!mounted || !_playing) return;
    _playClock?.cancel();
    _playClock = null;
    setState(() {
      _playing = false;
      _positionMs = _recordedMs;
    });
  }

  bool _back() {
    app.stopSpeaking();
    if (_active != null) {
      if (_listening && !_audioReview) Native.I.listenStop();
      _clearAudio();
      app.dailyTalkActive = false;
      setState(() {
        _runSeq++;
        _active = null;
        _session = null;
        _peekedMsgs.clear();
        _listening = false;
        _sending = false;
      });
      // opened from the hub: back goes straight home to it
      if (_fromHub) {
        app.go('hskk');
      } else {
        app.changed();
      }
      return true;
    }
    app.go('hskk');
    return true;
  }

  bool _fromHub = false;

  void _startScenario(DailyScenario sc) {
    app.stopSpeaking();
    _clearAudio();
    app.dailyTalkActive = true;
    _variantTick++;
    setState(() {
      _runSeq++;
      _active = sc;
      _peekedMsgs.clear();
      _session = DailySession(
        sc,
        lang: app.lang,
        seed: DateTime.now().microsecondsSinceEpoch + _variantTick,
        nlu: _nlu,
      );
      _listening = false;
      _sending = false;
      _live = '';
    });
    app.changed();
  }

  void _nextTopic() {
    final list = _bank?.byLevel(_lv) ?? const <DailyScenario>[];
    if (list.isEmpty) return;
    final curIdx = _active == null ? -1 : list.indexWhere((s) => s.id == _active!.id);
    final next = list[(curIdx + 1) % list.length];
    _startScenario(next);
  }

  void _clearAudio() {
    _playClock?.cancel();
    _playClock = null;
    _recordedMs = 0;
    _positionMs = 0;
    _playing = false;
    _dragging = false;
    _peaks = const [];
    _reviewHeard = const [];
    _transcriptIndex = 0;
    _recLevel.value = (rms: 0.0, ms: 0);
    if (_audioReview) unawaited(Native.I.talkAudioClear());
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        scrollSoft(_scroll, _scroll.position.maxScrollExtent, motion(context, 240), curve: Curves.easeOut);
      }
    });
  }

  List<String> _cleanHypotheses(List<String>? heard) => [
    if (heard != null)
      for (final text in heard)
        if (_wordRe.hasMatch(text)) text.trim(),
  ];

  Future<void> _recordOrListen() async {
    if (_sending) return;
    if (_audioReview) {
      if (_listening) {
        await Native.I.talkRecordStop();
        return;
      }
      app.stopSpeaking();
      setState(() {
        _clearAudio();
        _listening = true;
      });
      final seq = _runSeq;
      final rec = await Native.I.talkRecord();
      if (!mounted || _runSeq != seq) return;
      setState(() {
        _listening = false;
        _recordedMs = (rec?['ms'] as num?)?.toInt() ?? 0;
        _peaks = (rec?['peaks'] as List?)?.whereType<int>().toList() ?? const [];
      });
      if (_recordedMs == 0) {
        app.toast(app.t.talkNoHear, 2500);
        return;
      }
      setState(() => _sending = true);
      await app.prepareSpeech(); // the model may still be downloading or loading
      if (!mounted || _runSeq != seq) return;
      final heard = await Native.I.talkAudioSend(
        recordedMs: _recordedMs,
        hotwords: _session?.currentHotwords() ?? const [],
      );
      if (!mounted || _runSeq != seq) return;
      setState(() {
        _sending = false;
        _reviewHeard = _cleanHypotheses(heard);
      });
      return;
    }

    // Live offline ASR fallback
    if (_listening) {
      Native.I.listenStop();
      return;
    }
    app.stopSpeaking();
    setState(() {
      _listening = true;
      _live = '';
      _reviewHeard = const [];
      _transcriptIndex = 0;
    });
    final seq = _runSeq;
    final heard = await app.listenRaw(
      limitMs: 30000,
      conversation: true,
      hotwords: _session?.currentHotwords() ?? const [],
      onEvent: (ev) {
        if (!mounted || _runSeq != seq || ev['t'] != 'partial') return;
        setState(() => _live = '${ev['v']}');
      },
    );
    if (!mounted || _runSeq != seq) return;
    setState(() {
      _listening = false;
      _live = '';
    });
    final hyps = _cleanHypotheses(heard);
    if (hyps.isEmpty) {
      app.toast(app.t.talkNoHear, 2500);
      return;
    }
    setState(() => _reviewHeard = hyps);
  }

  Future<void> _togglePlay() async {
    if (_sending || _recordedMs == 0) return;
    if (_playing) {
      _playClock?.cancel();
      _playClock = null;
      await Native.I.talkAudioPause();
      if (mounted) setState(() => _playing = false);
      return;
    }
    final seq = _runSeq;
    if (_positionMs >= _recordedMs) {
      await Native.I.talkAudioSeek(0);
      _positionMs = 0;
    }
    final ok = await Native.I.talkAudioPlay();
    if (!mounted || seq != _runSeq || _recordedMs == 0 || _sending) return;
    if (!ok) {
      app.toast(app.t.talkNoHear, 2500);
      return;
    }
    setState(() => _playing = true);
    _playClock?.cancel();
    _playClock = Timer.periodic(const Duration(milliseconds: 125), (tm) async {
      final pos = await Native.I.talkAudioPosition();
      if (!mounted || !tm.isActive || _recordedMs == 0 || _dragging) return;
      setState(() {
        _positionMs = pos.clamp(0, _recordedMs);
        if (_positionMs >= _recordedMs) {
          _playing = false;
          _positionMs = _recordedMs;
          tm.cancel();
        }
      });
    });
  }

  void _sendReply() {
    final s = _session;
    if (s == null || _sending || _reviewHeard.isEmpty) return;
    final text = _reviewHeard[_transcriptIndex.clamp(0, _reviewHeard.length - 1)];
    setState(() {
      _clearAudio();
      final sc = s.submit(text);
      app.spkLog.spoke(app.lm.today(), sc * 10);
      app.saveSpk();
    });
    if (s.over) {
      app.playSfx('done');
      SyllabusEngine.markMissionDoneByDailyId(app, s.scenario.id);
    }
    _scrollDown();
  }

  static String _fmtMs(int ms) {
    final sec = (ms / 1000).round().clamp(0, 99);
    return '0:${sec.toString().padLeft(2, '0')}';
  }

  String _diffBadge(int lv, SpeakingCopy c) {
    final d = DailyDifficulty.forLevel(lv);
    if (!d.showPinyin) return c.noPinyinBadge;
    if (!d.showTransByDefault) return c.midBadge;
    return c.guidedBadge;
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final c = SpeakingCopy(app.lang);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final sc = _active;
    final ses = _session;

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
                              sc == null ? c.dailyTitle : sc.titleIn(app.lang),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: F.s(21, w: FontWeight.w800, c: p.fg, ls: -.4),
                            ),
                          ),
                          if (sc != null && ses != null)
                            Text(
                              'HSK ${sc.level} · ${sc.roleIn(app.lang)} · ${c.dailyTurnBadge(math.min(ses.turnIndex + 1, sc.turns.length), sc.turns.length)}',
                              style: F.s(12.5, c: p.soft),
                            ),
                        ],
                      ),
                    ),
                    if (sc != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: th.acc.withValues(alpha: .15),
                        ),
                        child: Text(c.aiBadge, style: F.s(11, w: FontWeight.w800, c: th.acc)),
                      ),
                  ],
                ),
              ),
              if (sc == null || ses == null)
                Expanded(child: _picker(th, c, bottom))
              else ...[
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    children: [
                      if (!ses.difficulty.showTransByDefault)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: (ses.difficulty.showPinyin ? th.acc : p.gold).withValues(alpha: .13),
                              ),
                              child: Text(
                                '${_diffBadge(sc.level, c)} · ${c.aiTapPeek}',
                                style: F.s(11.5, w: FontWeight.w700, c: ses.difficulty.showPinyin ? th.acc : p.gold),
                              ),
                            ),
                          ),
                        ),
                      for (var i = 0; i < ses.messages.length; i++) _bubble(i, ses.messages[i], ses, th, c),
                      if (!ses.over) ...[
                        if (ses.currentHint.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(ses.currentHint, style: F.s(12.5, c: p.soft, h: 1.4)),
                          ),
                        const SizedBox(height: 6),
                        Text(app.t.talkNote, style: F.s(12, c: p.mute, h: 1.4)),
                      ] else
                        _summaryCard(th, c, ses),
                    ],
                  ),
                ),
                if (!ses.over) _controls(th, bottom),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _picker(Th th, SpeakingCopy c, double bottom) {
    final p = th.p;
    final list = _bank?.byLevel(_lv) ?? const <DailyScenario>[];
    final diff = DailyDifficulty.forLevel(_lv);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 98 + bottom),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var lv = 1; lv <= 6; lv++) ...[
                if (lv > 1) const SizedBox(width: 8),
                Press(
                  onTap: () => setState(() => _lv = lv),
                  label: 'HSK $lv',
                  selected: _lv == lv,
                  child: Glass(
                    radius: 999,
                    color: _lv == lv ? p.l(lv).withValues(alpha: .2) : null,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text(
                      'HSK $lv',
                      style: F.s(13, w: _lv == lv ? FontWeight.w800 : FontWeight.w600, c: _lv == lv ? p.l(lv) : p.soft),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: Text(c.dailyPick, style: F.s(13, w: FontWeight.w800, c: p.mute))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: (diff.showPinyin ? th.acc : p.gold).withValues(alpha: .14),
              ),
              child: Text(
                _diffBadge(_lv, c),
                style: F.s(11.5, w: FontWeight.w700, c: diff.showPinyin ? th.acc : p.gold),
              ),
            ),
          ],
        ),
        if (list.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(c.dailyCount(list.length), style: F.s(12, c: p.soft, feat: F.tab)),
        ],
        const SizedBox(height: 10),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator.adaptive()),
          )
        else if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Text(c.dailyLoadErr, textAlign: TextAlign.center, style: F.s(14, c: p.soft)),
          )
        else
          for (var idx = 0; idx < list.length; idx++) ...[
            if (idx > 0) const SizedBox(height: 10),
            Press(
              onTap: () => _startScenario(list[idx]),
              label: list[idx].titleIn(app.lang),
              child: Glass(
                radius: 22,
                padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: p.l(_lv).withValues(alpha: .16),
                      ),
                      child: Text(
                        '${idx + 1}',
                        style: F.s(14, w: FontWeight.w800, c: p.l(_lv), feat: F.tab),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(list[idx].titleIn(app.lang), style: F.s(15.5, w: FontWeight.w800, c: p.fg)),
                          const SizedBox(height: 2),
                          Text(list[idx].roleIn(app.lang), style: F.s(12.5, c: p.soft)),
                        ],
                      ),
                    ),
                    Icon2(I.chevRight, size: 17, color: p.mute),
                  ],
                ),
              ),
            ),
          ],
      ],
    );
  }

  Widget _bubble(int idx, DailyMessage m, DailySession ses, Th th, SpeakingCopy c) {
    final p = th.p;
    if (!m.mine) {
      final showTr = ses.difficulty.showTransByDefault || _peekedMsgs.contains(idx);
      final canToggleTr = !ses.difficulty.showTransByDefault && m.tr.isNotEmpty;
      return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10, right: 32),
          child: GestureDetector(
            onTap: canToggleTr
                ? () => setState(() {
                    if (_peekedMsgs.contains(idx)) {
                      _peekedMsgs.remove(idx);
                    } else {
                      _peekedMsgs.add(idx);
                    }
                  })
                : null,
            child: Glass(
              radius: 20,
              padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    excluding: _listening,
                    child: IgnorePointer(ignoring: _listening, child: Spk(m.zh, voice: m.voice)),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.zh, style: F.s(17, family: F.zh, c: p.fg, h: 1.4)),
                        if (m.py.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(m.py, style: F.s(12.5, c: th.acc, h: 1.35)),
                        ],
                        if (showTr && m.tr.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(m.tr, style: F.s(13, c: p.soft, h: 1.35)),
                        ] else if (canToggleTr) ...[
                          const SizedBox(height: 4),
                          Text(c.peekTr, style: F.s(11.5, w: FontWeight.w700, c: p.mute)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final ev = m.eval;
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10, left: 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Glass(
              radius: 20,
              color: th.acc.withValues(alpha: .16),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Text(m.zh, style: F.s(17, family: F.zh, c: p.fg, h: 1.4)),
            ),
            if (m.score != null)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text('${m.score}/10', style: F.s(13, w: FontWeight.w800, c: m.score! >= 8 ? p.good : p.soft, feat: F.tab)),
                        if (ev != null)
                          for (final kw in ev.hitKw.take(3))
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: p.good.withValues(alpha: .15),
                              ),
                              child: Text('✓ $kw', style: F.s(11, w: FontWeight.w700, c: p.good)),
                            ),
                      ],
                    ),
                    if (ev != null && ev.tip.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(ev.tip, textAlign: TextAlign.right, style: F.s(11.5, c: p.soft, h: 1.35)),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard(Th th, SpeakingCopy c, DailySession ses) {
    final p = th.p;
    final total = ses.totalScore;
    final (bandLabel, bandCol) = total >= 80
        ? (c.dailyGood, p.good)
        : total >= 55
        ? (c.dailyFair, p.gold)
        : (c.dailyKeepGoing, p.bad);

    Widget meter(String label, int pct) => Expanded(
      child: Tile(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        radius: 14,
        child: Column(
          children: [
            Text('$pct%', style: F.s(16, w: FontWeight.w800, c: pct >= 80 ? p.good : (pct >= 60 ? p.gold : p.fg), feat: F.tab)),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: F.s(11, c: p.soft)),
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      child: Glass(
        solid: true,
        radius: 24,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              c.dailyResultTitle,
              style: F.s(13, w: FontWeight.w700, c: th.acc),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    app.t.talkScore(total),
                    style: F.s(22, w: FontWeight.w800, c: p.fg, ls: -.4),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: bandCol.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(bandLabel, style: F.s(12, w: FontWeight.w800, c: bandCol)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                meter(c.aiRel, ses.avgRelevance),
                const SizedBox(width: 8),
                meter(c.aiFlu, ses.avgFluency),
                const SizedBox(width: 8),
                meter(c.aiPol, ses.avgPoliteness),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              c.dailyModels,
              style: F.s(13, w: FontWeight.w700, c: p.soft),
            ),
            const SizedBox(height: 8),
            for (final (ti, turn) in ses.scenario.turns.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Spk(ses.fillZh(turn.sampleZh), size: 28, voice: ses.voiceOf(ti, part: 'ex')),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ses.fillZh(turn.sampleZh), style: F.s(15, family: F.zh, c: p.fg, h: 1.4)),
                          Text(ses.fillTr(turn.sampleTrIn(app.lang)), style: F.s(12.5, c: p.soft, h: 1.35)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            MainBtn(c.dailyNextTopic, wide: true, big: true, radius: 22, onTap: _nextTopic),
            const SizedBox(height: 8),
            GhostBtn(c.dailyReplay, wide: true, onTap: () => _startScenario(ses.scenario)),
          ],
        ),
      ),
    );
  }

  Widget _controls(Th th, double bottom) {
    final p = th.p;
    final t = app.t;
    final hasReview = _reviewHeard.isNotEmpty || (_audioReview && _recordedMs > 0);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 6, 16, bottom + 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_listening && _audioReview)
            Glass(
              radius: 22,
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  ValueListenableBuilder<({double rms, int ms})>(
                    valueListenable: _recLevel,
                    builder: (_, v, _) => Row(
                      children: [
                        Icon2(I.mic, size: 18, color: p.bad),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: (0.12 + v.rms * 0.88).clamp(0.12, 1.0),
                              minHeight: 7,
                              backgroundColor: p.fgA(.1),
                              valueColor: AlwaysStoppedAnimation(th.acc),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(_fmtMs(v.ms), style: F.s(13, w: FontWeight.w700, c: p.fg, feat: F.tab)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  MainBtn(t.spkStop, wide: true, radius: 18, onTap: _recordOrListen),
                ],
              ),
            )
          else if (_listening)
            Glass(
              radius: 22,
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Text(
                    _live.isEmpty ? t.spkListening : _live,
                    textAlign: TextAlign.center,
                    style: F.s(_live.isEmpty ? 14 : 18, family: _live.isEmpty ? F.ui : F.zh, c: p.fg),
                  ),
                  const SizedBox(height: 10),
                  MainBtn(t.spkStop, wide: true, radius: 18, onTap: _recordOrListen),
                ],
              ),
            )
          else if (_sending)
            Glass(
              radius: 22,
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: const Center(child: CircularProgressIndicator.adaptive()),
            )
          else if (hasReview)
            Glass(
              radius: 22,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_audioReview && _recordedMs > 0) ...[
                    Row(
                      children: [
                        Press(
                          onTap: _togglePlay,
                          label: _playing ? t.spkStop : t.listen,
                          child: Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: th.acc.withValues(alpha: .16)),
                            child: Icon2(_playing ? I.close : I.speaker, size: 17, color: th.acc),
                          ),
                        ),
                        Expanded(
                          child: Slider(
                            value: _positionMs.clamp(0, math.max(1, _recordedMs)).toDouble(),
                            max: math.max(1, _recordedMs).toDouble(),
                            activeColor: th.acc,
                            onChangeStart: (_) => _dragging = true,
                            onChanged: (v) => setState(() => _positionMs = v.round()),
                            onChangeEnd: (v) async {
                              _dragging = false;
                              await Native.I.talkAudioSeek(v.round());
                            },
                          ),
                        ),
                        Text(_fmtMs(_recordedMs), style: F.s(12.5, c: p.soft, feat: F.tab)),
                      ],
                    ),
                    if (_peaks.isNotEmpty) const SizedBox(height: 4),
                  ],
                  if (_reviewHeard.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(t.talkNoHear, textAlign: TextAlign.center, style: F.s(13.5, c: p.soft)),
                    )
                  else
                    for (var idx = 0; idx < _reviewHeard.length; idx++) ...[
                      if (idx > 0) const SizedBox(height: 6),
                      Press(
                        onTap: () => setState(() => _transcriptIndex = idx),
                        label: _reviewHeard[idx],
                        selected: idx == _transcriptIndex,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: idx == _transcriptIndex ? th.acc.withValues(alpha: .16) : p.fgA(.05),
                            border: Border.all(
                              color: idx == _transcriptIndex ? th.acc.withValues(alpha: .5) : p.line,
                            ),
                          ),
                          child: Text(_reviewHeard[idx], style: F.s(16, family: F.zh, c: p.fg, h: 1.35)),
                        ),
                      ),
                    ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: GhostBtn(t.talkRetrySpeech, wide: true, onTap: _recordOrListen)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MainBtn(
                          t.talkSend,
                          wide: true,
                          radius: 18,
                          onTap: _reviewHeard.isEmpty ? null : _sendReply,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            MainBtn(
              t.talkSpeak,
              wide: true,
              big: true,
              radius: 22,
              icon: I.mic,
              onTap: _recordOrListen,
            ),
        ],
      ),
    );
  }
}
