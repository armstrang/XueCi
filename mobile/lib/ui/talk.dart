/// Bicara BCT: answer an angry business client with voice notes. The phone's recognizer writes what was said, the
/// talk engine (app/talk/) reads it, the client answers from what he still needs, and at the end a coach scores it.
/// All on the device; nothing here changes the realm, the plan or the memory states.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../app/native.dart';
import '../data/bct.dart' show BctS;
import '../app/speaking_i18n.dart';
import '../app/talk/coach.dart';
import '../app/talk/dialog.dart';
import '../app/talk/nlu.dart';
import '../app/talk/practice.dart';
import '../app/talk/recognition.dart';
import '../i18n/l10.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'motion.dart';
import 'shadowing.dart' show shadowStartBook;
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';
import 'word_ui.dart';

/// a fixed seed for the client's lines (tests); null = a new talk each time
int? talkSeed;

@visibleForTesting
Scenario? talkScenarioOverride;

/// in tests: stands in for the phone's recognizer
Future<List<String>?> Function({void Function(Map ev)? onEvent, int limitMs})?
talkListen;

/// one message in the thread: the client's voice note (left) or the learner's reply (right)
class _Msg {
  final bool mine;
  final String zh, id;
  final int? score;
  const _Msg.client(this.zh, this.id) : mine = false, score = null;
  const _Msg.mine(this.zh, this.score) : mine = true, id = '';
}

class TalkScreen extends StatefulWidget {
  const TalkScreen({super.key});
  @override
  State<TalkScreen> createState() => _TalkState();
}

/// the BCT talk hub's mode while the app runs (0 a client, 1 shadowing)
int talkHubMode = 0;

class _TalkState extends State<TalkScreen> with WidgetsBindingObserver {
  String _shBook = app.bctBook == 'b' ? 'b' : 'a';
  TalkNlu _nlu = TalkNlu();
  late TalkDialog _d;
  PracticeLevel? _level;
  late final Random _random = Random(talkSeed);
  final _decks = <PracticeLevel, List<String>>{};
  final _lastByLevel = <PracticeLevel, String>{};
  String _hint = '';
  int _session = 0;
  int _talkN = 0; // one per talk started: keys the bubbles so only new ones pop in
  static const _answerLimit = Duration(seconds: 30);

  final _msgs = <_Msg>[];
  final _scroll = ScrollController();
  bool _viewThread = false;
  int _transcriptIndex = 0;
  bool _listening = false, _noMic = false;
  String _live = '';
  Report? _rep;
  bool _audioReview = false,
      _playing = false,
      _sending = false,
      _dragging = false,
      _audioUnavailable = false;
  int _recordedMs = 0, _positionMs = 0;
  List<int> _peaks = const [];
  List<String> _reviewHeard = const [];
  Timer? _playClock;
  final _recLevel = ValueNotifier<({double rms, int ms})>((rms: 0.0, ms: 0));
  static final _wordRe = RegExp(r'[\p{L}\p{N}]', unicode: true);

  @override
  void initState() {
    super.initState();
    app.backHook = _back;
    Native.I.talkRecEv = _onTalkRecEv;
    Native.I.talkAudioDone = _onTalkAudioDone;
    WidgetsBinding.instance.addObserver(this);
    _load();
    // the offline speech model: downloaded from Play the first time, then loaded (not at app start)
    unawaited(app.prepareSpeech());
    if (talkListen == null) {
      Native.I.talkAudioSupported().then((supported) {
        if (mounted) setState(() => _audioReview = supported);
      });
    }
    if (talkScenarioOverride != null) {
      _level = PracticeLevel.a;
      app.talkActive = true;
      _start();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) app.changed();
      });
    } else if (app.talkActive) {
      app.talkActive = false;
    }
  }

  Future<void> _load() async {
    final nlu = await app.loadTalkNlu();
    if (mounted) _nlu = nlu;
  }

  void _onTalkRecEv(Map ev) {
    if (!mounted || !_listening) return;
    if (ev['t'] == 'rms') {
      final v = ((ev['v'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0);
      final ms = (ev['ms'] as num?)?.toInt() ?? _recLevel.value.ms;
      _recLevel.value = (rms: v, ms: ms);
    }
  }

  void _onTalkAudioDone() {
    if (!mounted || !_playing) return;
    _playClock?.cancel();
    _playClock = null;
    setState(() {
      _playing = false;
      _positionMs = _recordedMs;
    });
  }

  @override
  void dispose() {
    if (app.backHook == _back) app.backHook = null;
    if (Native.I.talkRecEv == _onTalkRecEv) Native.I.talkRecEv = null;
    if (Native.I.talkAudioDone == _onTalkAudioDone) Native.I.talkAudioDone = null;
    app.talkActive = false;
    WidgetsBinding.instance.removeObserver(this);
    if (_audioReview) _clearAudio();
    if (_listening && !_audioReview) Native.I.listenStop();
    _recLevel.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool _back() {
    if (_viewThread) {
      setState(() => _viewThread = false);
      return true;
    }
    if (_level == null) {
      app.go('home');
      return true;
    }
    if (_listening && !_audioReview) Native.I.listenStop();
    _clearAudio();
    app.talkActive = false;
    setState(() {
      _session++;
      _level = null;
      _listening = false;
      _sending = false;
    });
    app.changed();
    return true;
  }

  void _start() {
    final level = _level!;
    final override = talkScenarioOverride;
    final pool = override == null
        ? practicePool(level, _random, lang: app.lang)
        : [(override, '')];
    final deck = _decks.putIfAbsent(level, () => []);
    if (deck.isEmpty) {
      deck.addAll(pool.map((entry) => entry.$1.id));
      deck.shuffle(_random);
      if (deck.length > 1 && deck.first == _lastByLevel[level]) {
        deck.add(deck.removeAt(0));
      }
    }
    final id = deck.removeAt(0);
    _lastByLevel[level] = id;
    final (scenario, hint) = pool.firstWhere((entry) => entry.$1.id == id);
    _hint = hint;
    _talkN++;
    _d = TalkDialog(scenario, seed: talkSeed ?? _random.nextInt(100000), forwardOnly: true, lang: app.lang);
    final l = _d.open();
    _msgs
      ..clear()
      ..add(_Msg.client(l.zh, l.id));
    _rep = null;
    _viewThread = false;
    _live = '';
  }

  void _down() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _rep == null && _scroll.hasClients) {
        scrollSoft(_scroll, _scroll.position.maxScrollExtent, motion(context, 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (_listening) {
        if (_audioReview) {
          unawaited(Native.I.talkRecordStop());
        } else {
          unawaited(Native.I.listenStop());
        }
        setState(() {
          _session++;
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
  }

  void _clearAudio() {
    _playClock?.cancel();
    _playClock = null;
    _recordedMs = 0;
    _positionMs = 0;
    _playing = false;
    _dragging = false;
    _audioUnavailable = false;
    _peaks = const [];
    _reviewHeard = const [];
    _transcriptIndex = 0;
    _recLevel.value = (rms: 0.0, ms: 0);
    if (_audioReview) unawaited(Native.I.talkAudioClear());
  }

  Future<void> _recordAnswer() async {
    if (_sending) return;
    if (_listening) {
      await Native.I.talkRecordStop();
      return;
    }
    setState(() {
      _clearAudio();
      _listening = true;
    });
    final session = _session;
    final recording = await Native.I.talkRecord();
    if (!mounted || _session != session) return;
    setState(() {
      _listening = false;
      _recordedMs = (recording?['ms'] as num?)?.toInt() ?? 0;
      _peaks =
          (recording?['peaks'] as List?)?.whereType<int>().toList() ?? const [];
    });
    if (_recordedMs == 0) {
      app.toast(app.t.talkNoHear, 2500);
      return;
    }
    await _transcribeRecording();
  }

  Future<void> _toggleAudioPlayback() async {
    if (_sending || _recordedMs == 0) return;
    if (_playing) {
      _playClock?.cancel();
      _playClock = null;
      await Native.I.talkAudioPause();
      if (mounted) setState(() => _playing = false);
      return;
    }
    final session = _session;
    if (_positionMs >= _recordedMs) {
      await Native.I.talkAudioSeek(0);
      _positionMs = 0;
    }
    final started = await Native.I.talkAudioPlay();
    if (!mounted || session != _session || _recordedMs == 0 || _sending) return;
    if (!started) {
      app.toast(app.t.talkNoHear, 2500);
      return;
    }
    setState(() => _playing = true);
    _playClock?.cancel();
    _playClock = Timer.periodic(const Duration(milliseconds: 125), (
      timer,
    ) async {
      final position = await Native.I.talkAudioPosition();
      if (!mounted || !timer.isActive || _recordedMs == 0 || _dragging) return;
      setState(() {
        _positionMs = position.clamp(0, _recordedMs);
        if (_positionMs >= _recordedMs) {
          _playing = false;
          _positionMs = _recordedMs;
          timer.cancel();
        }
      });
    });
  }

  static const _bctHotwords = [
    '合同', '发票', '退款', '换货', '道歉', '抱歉', '送到', '现货', '批发价', '取货',
    '报价', '交货', '样品', '折扣', '付款', '发货', '退货', '复检', '账期', '核实',
    '订单', '质量', '合作', '价格', '数量', '安排', '确认', '完工', '没问题', '不好意思',
  ];

  static final _cjkTermRe = RegExp(r'[\u4E00-\u9FFF]{2,6}');

  List<String> _talkHotwords() {
    final out = <String>[];
    if (_hint.isNotEmpty) {
      for (final m in _cjkTermRe.allMatches(_hint)) {
        final w = m[0]!;
        if (!out.contains(w)) out.add(w);
      }
    }
    for (final w in _bctHotwords) {
      if (!out.contains(w)) out.add(w);
    }
    return out;
  }

  Future<void> _transcribeRecording() async {
    final session = _session;
    setState(() => _sending = true);
    await app.prepareSpeech(); // the model may still be downloading or loading
    if (!mounted || session != _session) return;
    final heard = await Native.I.talkAudioSend(
      recordedMs: _recordedMs,
      hotwords: _talkHotwords(),
    );
    if (!mounted || session != _session) return;
    setState(() {
      _sending = false;
      _audioUnavailable = heard == null;
      _reviewHeard = _cleanHypotheses(heard);
    });
  }

  List<String> _cleanHypotheses(List<String>? heard) => [
    if (heard != null)
      for (final text in heard)
        if (_wordRe.hasMatch(text)) text.trim(),
  ];

  void _sendAudio() {
    if (_sending || _reviewHeard.isEmpty) return;
    final text = _reviewHeard[_transcriptIndex];
    setState(_clearAudio);
    _submit(text);
  }

  Future<void> _listen() async {
    if (_audioReview && talkListen == null) {
      await _recordAnswer();
      return;
    }
    if (_listening) {
      Native.I.listenStop();
      return;
    }
    setState(() {
      _listening = true;
      _live = '';
      _reviewHeard = const [];
      _transcriptIndex = 0;
    });
    final session = _session;
    void onEvent(Map ev) {
      if (!mounted || session != _session || ev['t'] != 'partial') return;
      setState(() => _live = '${ev['v']}');
    }

    final heard =
        await (talkListen ??
            ({onEvent, limitMs = 30000}) => app.listenRaw(
              onEvent: onEvent,
              limitMs: limitMs,
              conversation: true,
              hotwords: _talkHotwords(),
            ))(onEvent: onEvent, limitMs: _answerLimit.inMilliseconds);
    if (!mounted || session != _session) return;
    setState(() {
      _listening = false;
      _live = '';
    });
    if (heard == null) {
      if (!app.canListen) {
        setState(() => _noMic = true);
      } else {
        app.toast(app.t.talkNoHear, 2500);
      }
      return;
    }
    final hypotheses = _cleanHypotheses(heard);
    if (hypotheses.isEmpty) {
      app.toast(app.t.talkNoHear, 2500);
      return;
    }
    setState(() => _reviewHeard = hypotheses);
  }

  void _submit(String text) {
    final reading = readTalkSpeech(_nlu, _d, [text]).primary;
    setState(() {
      _msgs.add(
        _Msg.mine(reading.text, _d.turnScore(reading.text, reading.frames)),
      );
      final line = _d.reply(reading.text, reading.frames);
      _msgs.add(_Msg.client(line.zh, line.id));
      if (_d.over) _rep = coach(_d, lang: app.lang);
    });
    _down();
  }

  @override
  Widget build(BuildContext context) {
    if (app.screen == 'talk') app.backHook = _back;
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                child: _level == null
                    ? ScreenTitle(title: t.talkTitle, sub: t.talkSub2)
                    : SkyZone(
                        child: Row(
                          children: [
                            RoundBtn(icon: I.back, onTap: _back, label: t.back),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Semantics(
                                    header: true,
                                    child: Text(
                                      t.talkTitle,
                                      style: F.s(24, family: F.news, w: FontWeight.w500, c: p.skyInk().fg, h: 1.15),
                                    ),
                                  ),
                                  Text(
                                    _level == PracticeLevel.a ? 'BCT A' : 'BCT B',
                                    style: F.s(12.5, c: p.skyInk().soft),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              if (_level == null)
                Expanded(child: _levelPicker(th, bottom))
              else ...[
                if (_rep == null || _viewThread) _patience(th),
                Expanded(
                  child: _rep != null && !_viewThread
                      ? ListView(
                          key: const ValueKey('talk-report'),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                t.talkResults,
                                style: F.s(24, family: F.news, w: FontWeight.w500, c: p.fg),
                              ),
                            ),
                            _report(_rep!, th),
                            GhostBtn(
                              t.talkViewThread,
                              wide: true,
                              onTap: () => setState(() => _viewThread = true),
                            ),
                          ],
                        )
                      : ListView(
                          key: const ValueKey('talk-thread'),
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                          children: [
                            for (final (k, m) in _msgs.indexed)
                              _Pop(key: ValueKey('msg-$_talkN-$k'), right: m.mine, child: _bubble(m, th)),
                            if (_listening) _recBubble(th),
                            if (_msgs.any((m) => m.mine)) _steps(th),
                            if (_rep == null) ...[
                              if (_hint.isNotEmpty) _hintChips(th),
                              const SizedBox(height: 6),
                              Text(t.talkNote, style: F.s(12, c: p.mute, h: 1.4)),
                            ],
                          ],
                        ),
                ),
                _controls(th, bottom),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// how calm the client is now (0–1): a practice task rises with the best reply so far and falls with the
  /// turns used; a full talk follows the client's mood
  double _calm() {
    final st = _d.st;
    if (_d.sc.practice != null) {
      if (st.end == 'good') return 1;
      final scores = [
        for (final m in _msgs)
          if (m.mine && m.score != null) m.score!,
      ];
      final best = scores.isEmpty ? 0 : scores.reduce(max);
      final left = (_d.sc.patience - st.turns) / max(1, _d.sc.patience);
      return ((.3 + .6 * best / 10) * (.55 + .45 * left)).clamp(0.0, 1.0);
    }
    return ((st.mood + 4) / 7).clamp(0.0, 1.0);
  }

  Widget _patience(Th th) {
    final p = th.p;
    final t = app.t;
    final v = _calm();
    final who = _d.sc.client.isEmpty ? t.talkClient : _d.sc.client;
    final han = who.runes
        .map(String.fromCharCode)
        .firstWhere((c) => RegExp(r'[\u4e00-\u9fff]').hasMatch(c), orElse: () => '客');
    final lit = (v * 5).ceil().clamp(1, 5);
    final moodC = Color.lerp(p.bad, p.good, v)!;
    final word = L10.text(t.talkMood[(v * 4.99).floor().clamp(0, 4)]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Semantics(
        label: '${t.talkPatience}, $who: $word',
        child: ExcludeSemantics(
          child: Paper(
            radius: 22,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: bctSeal),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    han,
                    style: F.s(20, family: F.hz, w: FontWeight.w700, c: bctSealInk, h: 1),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        who,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: F.s(15, w: FontWeight.w600, c: p.fg),
                      ),
                      Text(t.talkClient, maxLines: 1, style: F.s(12.5, c: p.soft, h: 1.3)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < 5; i++) ...[
                          if (i > 0) const SizedBox(width: 3),
                          TweenAnimationBuilder<double>(
                            tween: Tween(end: i < lit ? 1 : 0),
                            duration: motion(context, 450),
                            curve: Curves.easeOutBack,
                            builder: (c, k, _) => Transform.scale(
                              scaleY: 1 + .3 * k,
                              child: Container(
                                width: 14,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: Color.lerp(p.sunk, moodC, k.clamp(0.0, 1.0)),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      word,
                      style: F.s(11.5, w: FontWeight.w600, c: p.soft),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// the words that help: Level A with pinyin and meaning, Level B the hanzi alone
  Widget _hintChips(Th th) {
    final p = th.p;
    final a = _level == PracticeLevel.a;
    final parts = [
      for (final h in _hint.split('|'))
        if (h.trim().isNotEmpty) [for (final x in h.split('·')) x.trim()],
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        key: const ValueKey('talk-hints'),
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (k, x) in parts.indexed)
            _Pop(
              key: ValueKey('hint-$_talkN-$k-${x.first}'),
              child: Container(
                padding: const EdgeInsets.fromLTRB(11, 6, 11, 7),
                decoration: BoxDecoration(
                  color: p.cardC,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.line),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      x.first,
                      locale: const Locale('zh', 'CN'),
                      style: F.s(16, family: F.hz, w: FontWeight.w700, c: p.fg),
                    ),
                    if (a && x.length > 1)
                      Text([x[1], if (x.length > 2) x[2]].join(' · '), style: F.s(11.5, c: p.soft)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// the learner's voice note being recorded: a right bubble with a red dot and the live wave
  Widget _recBubble(Th th) {
    final p = th.p;
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10, left: 60),
        child: _Pop(
          right: true,
          child: Glass(
            radius: 20,
            color: th.acc.withValues(alpha: .12),
            padding: const EdgeInsets.fromLTRB(12, 9, 14, 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: p.bad, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    app.t.talkRecording,
                    style: F.s(13, w: FontWeight.w700, c: p.fg),
                  ),
                ),
                const SizedBox(width: 10),
                ValueListenableBuilder<({double rms, int ms})>(
                  valueListenable: _recLevel,
                  builder: (c, v, _) => Row(
                    children: [
                      for (var i = 0; i < 5; i++)
                        Container(
                          width: 3,
                          height: 4 + 14 * (v.rms * (.55 + .45 * sin(v.ms / 90 + i * 1.3).abs())),
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(color: th.acc, borderRadius: BorderRadius.circular(2)),
                        ),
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

  /// the good steps found in the replies so far; each lights in turn when it is first found
  Widget _steps(Th th) {
    final p = th.p;
    final t = app.t;
    final st = _d.st;
    final List<(String, bool)> steps;
    if (_d.sc.practice != null) {
      var action = false, detail = false, polite = false;
      for (final m in _msgs) {
        if (!m.mine) continue;
        final s = _d.practiceSteps(m.zh);
        action |= s.action;
        detail |= s.detail;
        polite |= s.polite;
      }
      steps = [(t.stepAction, action), (t.stepDetail, detail), (t.stepPolite, polite)];
    } else if (_d.sc.requiresBilling) {
      steps = [
        (t.stepApology, st.apology),
        (t.stepInvoice, st.invoiceCorrected),
        (t.stepRefund, st.refundCents != null),
        (t.stepClose, st.closed),
      ];
    } else {
      steps = [
        (t.stepApology, st.apology),
        (t.stepReason, st.reason),
        if (_d.sc.requiresReplacement) (t.stepReplace, st.replacement),
        (t.stepDelivery, st.delivery),
        (t.stepComp, st.compensation),
        (t.stepClose, st.closed),
      ];
    }
    final lit = steps.where((x) => x.$2).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 2, 0, 10),
      child: Semantics(
        label:
            '${t.talkSteps}: ${[for (final x in steps)
              if (x.$2) x.$1].join(', ')}',
        child: ExcludeSemantics(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (k, (name, on)) in steps.indexed)
                _StepChip(key: ValueKey('step-$_talkN-$name'), name: name, on: on, order: on ? k : 0, total: lit, p: p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _levelPicker(Th th, double bottom) {
    final t = app.t;
    final p = th.p;
    Widget card(PracticeLevel level) {
      final a = level == PracticeLevel.a;
      final label = a ? 'BCT A' : 'BCT B';
      final detail = a ? t.talkLevelAHint : t.talkLevelBHint;
      return Press(
        label: '$label. $detail',
        onTap: () {
          app.talkActive = true;
          setState(() {
            _level = level;
            _start();
          });
          app.changed();
        },
        child: Paper(
          radius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: a ? th.acc : p.sky.pc, borderRadius: BorderRadius.circular(12)),
                alignment: Alignment.center,
                child: Text(
                  a ? 'A' : 'B',
                  style: F.s(18, w: FontWeight.w700, c: a ? onAccOf(th) : p.sky.onPc),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                style: F.s(22, family: F.news, w: FontWeight.w500, c: p.fg),
              ),
              const SizedBox(height: 4),
              Text(detail, style: F.s(14, c: p.soft, h: 1.4)),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: Icon2(I.chevRight, size: 18, color: th.acc),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final stack =
            box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 280;
        return Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 108 + bottom),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // v14 · hidup: two modes at the top, like the HSKK hub: talk to a client, or shadow BCT sentences
                    SegPill(
                      items: [t.hubClient, t.hubShadow],
                      selected: talkHubMode,
                      onSky: true,
                      label: t.talkTitle,
                      onSelect: (i) {
                        Hx.tick();
                        setState(() => talkHubMode = i);
                      },
                    ),
                    const SizedBox(height: 16),
                    if (talkHubMode == 1)
                      ..._bctShadow(th)
                    else ...[
                      Semantics(
                        header: true,
                        child: Text(
                          t.talkLevelPick,
                          style: F.s(20, family: F.news, w: FontWeight.w500, c: p.fg),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (stack) ...[
                        card(PracticeLevel.a),
                        const SizedBox(height: 12),
                        card(PracticeLevel.b),
                      ] else
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: card(PracticeLevel.a)),
                              const SizedBox(width: 12),
                              Expanded(child: card(PracticeLevel.b)),
                            ],
                          ),
                        ),
                      const SizedBox(height: 14),
                      Text(t.talkTimeNote, style: F.s(13, c: p.soft, h: 1.4)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// shadowing BCT sentences: the book, today's sentence of it, the microphone that starts a round
  List<Widget> _bctShadow(Th th) {
    final p = th.p;
    final t = app.t;
    final spk = SpeakingCopy(app.lang);
    final bank = app.lm.bct;
    if (bank == null) {
      app.ensureBct().then((_) {
        if (mounted) setState(() {});
      });
    }
    final list = [
      for (final s in bank?.by[_shBook] ?? const <BctS>[])
        if (s.z.trim().isNotEmpty) s,
    ];
    final s = list.isEmpty ? null : list[(app.lm.today() * 7919).abs() % list.length];
    final py = (s?.zp ?? '').replaceAll(RegExp('[{}]'), '').trim();
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: SegPill(
          items: const ['BCT A', 'BCT B'],
          selected: _shBook == 'b' ? 1 : 0,
          onSky: true,
          label: t.bwBookL,
          onSelect: (i) => setState(() => _shBook = i == 1 ? 'b' : 'a'),
        ),
      ),
      const SizedBox(height: 14),
      Paper(
        radius: 26,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SoftPill(t.hubTodaySent),
                const Spacer(),
                Text(
                  t.hubSentences(app.fmt(list.length)),
                  style: F.s(12, c: p.soft, feat: F.tab),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (s != null) ...[
              Center(
                child: _shBook == 'a'
                    ? Ruby(zh: s.z.trim(), py: py, size: 21)
                    : Text(
                        s.z.trim(),
                        textAlign: TextAlign.center,
                        locale: const Locale('zh', 'CN'),
                        style: F.s(21, family: F.hz, w: FontWeight.w500, c: p.fg, h: 1.45),
                      ),
              ),
              const SizedBox(height: 8),
              Text(
                s.t[app.lang] ?? s.t['en'] ?? s.t['id'] ?? '',
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: F.s(13, c: p.soft, h: 1.4),
              ),
              if (app.ttsOK) ...[
                const SizedBox(height: 12),
                Center(
                  child: Tonal(
                    label: t.hkListen2,
                    height: 42,
                    lead: Icon2(I.speaker, size: 16, color: p.sky.onPc),
                    onTap: () => speak(s.z.trim()),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
      const SizedBox(height: 22),
      Center(
        child: BigMic(
          onTap: () {
            shadowStartBook = _shBook;
            app.go('bctshadow');
          },
        ),
      ),
      const SizedBox(height: 10),
      Text(
        spk.shadowBctSub,
        textAlign: TextAlign.center,
        style: F.s(12.5, c: p.soft, h: 1.4),
      ),
    ];
  }

  Widget _bubble(_Msg m, Th th) {
    final p = th.p;
    final s = p.sky;
    if (!m.mine) {
      final secs = max(2, (m.zh.runes.length * .28).round());
      return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10, right: 40),
          child: Container(
            padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
            decoration: BoxDecoration(
              color: p.cardC,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomRight: Radius.circular(20),
                bottomLeft: Radius.circular(6),
              ),
              border: Border.all(color: p.line),
              boxShadow: sh(p.drop),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  excluding: _listening,
                  child: IgnorePointer(
                    ignoring: _listening,
                    child: Press(
                      onTap: () => speak(m.zh),
                      scale: .95,
                      label: app.t.listenAgain,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(color: th.acc, shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: Icon2(I.play, size: 11, color: onAccOf(th)),
                          ),
                          const SizedBox(width: 8),
                          for (var i = 0; i < 16; i++)
                            Container(
                              width: 3,
                              height: 5 + 14 * ((m.zh.hashCode >> (i % 16)) & 7) / 7,
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              decoration: BoxDecoration(
                                color: p.fg.withValues(alpha: .45),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          const SizedBox(width: 8),
                          Text(
                            '0:${secs.toString().padLeft(2, '0')}',
                            style: F.s(12, w: FontWeight.w600, c: p.soft, feat: F.tab),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  m.zh,
                  style: F.s(18, family: F.hz, w: FontWeight.w500, c: p.fg, h: 1.45),
                ),
                if (_level == PracticeLevel.a && m.id.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(m.id, style: F.s(13, c: p.soft, h: 1.35)),
                ],
              ],
            ),
          ),
        ),
      );
    }
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10, left: 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
              decoration: BoxDecoration(
                color: s.pc,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(6),
                ),
              ),
              child: Text(
                m.zh,
                style: F.s(18, family: F.hz, w: FontWeight.w500, c: s.onPc, h: 1.45),
              ),
            ),
            if (m.score != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${m.score}/10',
                  style: F.s(12.5, w: FontWeight.w700, c: p.soft),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _report(Report r, Th th) {
    final p = th.p;
    final t = app.t;
    final (label, color) = switch (r.end) {
      'good' => (t.talkEndGood, p.good),
      'lost' => (t.talkEndLost, p.bad),
      _ => (t.talkEndFair, p.gold),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Glass(
        radius: 22,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.talkScore(r.total),
                    style: F.s(24, w: FontWeight.w800, c: p.fg, ls: -.4),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    label,
                    style: F.s(12.5, w: FontWeight.w800, c: color),
                  ),
                ),
              ],
            ),
            if (r.end == 'good') const Padding(padding: EdgeInsets.only(top: 8), child: _GoodSeal()),
            const SizedBox(height: 2),
            Text(t.talkGuide, style: F.s(12.5, c: p.mute)),
            const SizedBox(height: 12),
            for (final x in r.parts)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${x.name}  ${x.got}/${x.max}',
                        style: F.s(13.5, w: FontWeight.w800, c: p.fg),
                      ),
                      TextSpan(
                        text: '  ${x.why}',
                        style: F.s(13, c: p.soft),
                      ),
                    ],
                  ),
                ),
              ),
            if (r.terms.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(t.talkTerms, style: F.s(12.5, w: FontWeight.w800, c: p.mute)),
              for (final term in r.terms)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          term.term,
                          style: F.s(16, family: F.zh, c: p.fg),
                        ),
                      ),
                      Text(
                        '${term.score}/10',
                        style: F.s(13, w: FontWeight.w800, c: th.acc),
                      ),
                    ],
                  ),
                ),
            ],
            if (r.slips.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                t.talkFix,
                style: F.s(12.5, w: FontWeight.w800, c: p.mute, ls: 1.1),
              ),
              const SizedBox(height: 4),
              for (final s in r.slips)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${s.said} → ${s.better}  ${s.why}',
                    style: F.s(14, family: F.zh, c: p.fg, h: 1.4),
                  ),
                ),
            ],
            if (r.models.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                t.talkModels,
                style: F.s(12.5, w: FontWeight.w800, c: p.mute, ls: 1.1),
              ),
              const SizedBox(height: 4),
              for (final m in r.models)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Spk(m.zh, size: 26),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.zh,
                              style: F.s(15, family: F.zh, c: p.fg, h: 1.4),
                            ),
                            if (m.id.isNotEmpty)
                              Text(m.id, style: F.s(12.5, c: p.soft, h: 1.3)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _reviewLabel(String name) {
    final t = app.t;
    return switch (name) {
      'play' => t.talkPlay,
      'pause' => t.talkPause,
      'redo' => t.talkRedo,
      'send' => t.talkSend,
      'sending' => t.talkSending,
      _ => t.talkRecUnavail,
    };
  }

  String _audioTime(int ms) {
    final seconds = ms ~/ 1000;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  Widget _transcriptPreview(Th th) {
    final t = app.t;
    final preview = _reviewHeard.isEmpty
        ? null
        : _reviewHeard[_transcriptIndex];
    final contradict = _reviewHeard.length > 1 &&
        readTalkSpeech(_nlu, _d, _reviewHeard).alternative != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (preview != null) ...[
            Text(
              t.talkHeardL,
              style: F.s(13, w: FontWeight.w800, c: th.p.fg),
            ),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 92),
              child: SingleChildScrollView(
                child: Text(
                  preview,
                  style: F.s(20, family: F.zh, c: th.p.fg, h: 1.35),
                ),
              ),
            ),
            Text(t.talkCheckHz, style: F.s(12, c: th.p.soft)),
            if (contradict)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: th.p.gold.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: th.p.gold.withValues(alpha: .42)),
                ),
                child: Text(
                  t.talkContradict,
                  style: F.s(12, w: FontWeight.w700, c: th.p.fg, h: 1.35),
                ),
              ),
            if (_reviewHeard.toSet().length > 1)
              TextButton(
                onPressed: _chooseTranscript,
                child: Text(t.talkChooseSpeech),
              ),
          ] else
            Text(
              _sending
                  ? _reviewLabel('sending')
                  : _audioUnavailable
                  ? _reviewLabel('unavailable')
                  : t.talkNoHear,
              style: F.s(13, c: th.p.soft),
            ),
        ],
      ),
    );
  }

  Future<void> _chooseTranscript() async {
    final heard = _reviewHeard;
    final index = await openSheet<int>(
      context,
      (context) => SheetBody(
        title: app.t.talkChooseSpeech,
        children: [
          for (final (index, text) in heard.indexed)
            if (heard.indexOf(text) == index)
              GhostBtn(
                text,
                wide: true,
                onTap: () => Navigator.of(context).pop(index),
              ),
        ],
      ),
    );
    if (!mounted || index == null || !identical(_reviewHeard, heard)) return;
    setState(() => _transcriptIndex = index);
  }

  Widget _reviewAction(
    String name,
    Ic icon,
    VoidCallback? action, {
    bool primary = false,
  }) {
    final th = Th.of(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Press(
          label: _reviewLabel(name),
          onTap: action,
          child: Glass(
            radius: 16,
            color: primary && action != null
                ? th.acc.withValues(alpha: .22)
                : null,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon2(
                  icon,
                  size: 20,
                  color: action == null ? th.p.mute : th.p.fg,
                ),
                const SizedBox(height: 4),
                Text(
                  _reviewLabel(name),
                  textAlign: TextAlign.center,
                  style: F.s(
                    11.5,
                    w: FontWeight.w700,
                    c: action == null ? th.p.mute : th.p.fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _recordingReview(Th th, EdgeInsets pad) {
    final progress = _recordedMs > 0
        ? (_positionMs / _recordedMs).clamp(0.0, 1.0)
        : 0.0;
    final maxH = (MediaQuery.sizeOf(context).height * .48).clamp(220.0, 420.0);
    return Padding(
      padding: pad,
      child: Glass(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _transcriptPreview(th),
                if (_recordedMs > 0) ...[
                  SizedBox(
                    height: 28,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        for (final (idx, peak) in _peaks.indexed)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 1),
                              child: Align(
                                child: Container(
                                  height: 2 + peak * .25,
                                  color: _peaks.isNotEmpty &&
                                          idx / _peaks.length <= progress
                                      ? th.acc
                                      : th.p.mute.withValues(alpha: .38),
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Slider(
                    value: _positionMs.clamp(0, _recordedMs).toDouble(),
                    max: _recordedMs.toDouble(),
                    activeColor: th.acc,
                    semanticFormatterCallback: (v) => _audioTime(v.round()),
                    onChangeStart: _sending ? null : (_) => _dragging = true,
                    onChanged: _sending
                        ? null
                        : (value) => setState(() => _positionMs = value.round()),
                    onChangeEnd: _sending
                        ? null
                        : (value) {
                            _dragging = false;
                            unawaited(Native.I.talkAudioSeek(value.round()));
                          },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_audioTime(_positionMs), style: F.s(12, c: th.p.soft, feat: F.tab)),
                        Text(_audioTime(_recordedMs), style: F.s(12, c: th.p.soft, feat: F.tab)),
                      ],
                    ),
                  ),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (_recordedMs > 0)
                      _reviewAction(
                        _playing ? 'pause' : 'play',
                        _playing ? I.pause : I.play,
                        _sending ? null : _toggleAudioPlayback,
                      ),
                    _reviewAction(
                      'redo',
                      I.replay,
                      _sending ? null : _listen,
                    ),
                    _reviewAction(
                      'send',
                      I.send,
                      _sending || _reviewHeard.isEmpty ? null : _sendAudio,
                      primary: true,
                    ),
                  ],
                ),
                if (_audioUnavailable)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: GhostBtn(
                      app.t.talkSpeakLive,
                      wide: true,
                      onTap: () => setState(() {
                        _clearAudio();
                        _audioReview = false;
                      }),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls(Th th, double bottom) {
    final p = th.p;
    final t = app.t;
    final pad = EdgeInsets.fromLTRB(16, 10, 16, 14 + bottom);
    if (_viewThread) {
      return Padding(
        padding: pad,
        child: MainBtn(
          t.talkBackResults,
          wide: true,
          onTap: () => setState(() => _viewThread = false),
        ),
      );
    }
    if (_rep != null) {
      return Padding(
        padding: pad,
        child: Row(
          children: [
            Expanded(
              child: MainBtn(
                t.talkAgain,
                big: true,
                wide: true,
                onTap: () => setState(_start),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: GhostBtn(t.talkDone, wide: true, onTap: _back)),
          ],
        ),
      );
    }
    if (_recordedMs > 0 || _reviewHeard.isNotEmpty) {
      return _recordingReview(th, pad);
    }
    // the practice is spoken: without a recognizer there is nothing to do here but say so
    if ((!app.canListen && !_audioReview) || _noMic) {
      return Padding(
        padding: pad,
        child: Glass(
          radius: 20,
          color: p.gold.withValues(alpha: .12),
          padding: const EdgeInsets.all(14),
          child: Text(t.talkNoMic, style: F.s(14, c: p.fg, h: 1.4)),
        ),
      );
    }
    return Padding(
      padding: pad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_listening && _audioReview && talkListen == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: RepaintBoundary(
                child: ValueListenableBuilder<({double rms, int ms})>(
                  valueListenable: _recLevel,
                  builder: (c, v, _) => Glass(
                    radius: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.bad,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            t.talkListeningRec,
                            style: F.s(13, w: FontWeight.w700, c: p.fg),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < 5; i++)
                              Container(
                                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                width: 3,
                                height: 6 + 14 * (v.rms * (i == 2 ? 1.0 : (i == 1 || i == 3 ? .75 : .48))).clamp(0.0, 1.0),
                                decoration: BoxDecoration(
                                  color: th.acc,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${_audioTime(v.ms)} / 0:30',
                          style: F.s(12.5, w: FontWeight.w700, c: p.soft, feat: F.tab),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else if (_listening && _live.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _live,
                style: F.s(15, family: F.zh, c: p.soft, h: 1.4),
              ),
            ),
          Center(
            child: BigMic(onTap: _listen, busy: _listening, seconds: 30),
          ),
          const SizedBox(height: 6),
          Text(
            t.talkMicHint,
            textAlign: TextAlign.center,
            style: F.s(12.5, c: p.soft),
          ),
        ],
      ),
    );
  }
}

/// a bubble arriving: up and in from its side on a spring (once, when it first appears)
class _Pop extends StatefulWidget {
  final Widget child;
  final bool right;
  const _Pop({super.key, required this.child, this.right = false});
  @override
  State<_Pop> createState() => _PopState();
}

class _PopState extends State<_Pop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(vsync: this);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      springTo(_c, 1, Spr.bounce, calm: calmOf(context));
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (c, child) {
      final v = _c.value;
      return Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - v)),
          child: Transform.scale(
            scale: .9 + .1 * v,
            alignment: widget.right ? Alignment.bottomRight : Alignment.bottomLeft,
            child: child,
          ),
        ),
      );
    },
  );
}

/// one good step: grey until it is found, then it lights (gold rim, a tick) a little after the one before
class _StepChip extends StatefulWidget {
  final String name;
  final bool on;
  final int order, total;
  final Pal p;
  const _StepChip({
    super.key,
    required this.name,
    required this.on,
    required this.order,
    required this.total,
    required this.p,
  });
  @override
  State<_StepChip> createState() => _StepChipState();
}

class _StepChipState extends State<_StepChip> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(vsync: this, value: widget.on ? 1 : 0);
  Timer? _t;

  @override
  void didUpdateWidget(_StepChip o) {
    super.didUpdateWidget(o);
    if (widget.on && !o.on) {
      _t?.cancel();
      _t = Timer(Duration(milliseconds: 160 * widget.order), () {
        if (!mounted) return;
        springTo(_c, 1, Spr.bounce, calm: calmOf(context));
      });
    } else if (!widget.on && o.on) {
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return AnimatedBuilder(
      animation: _c,
      builder: (c, _) {
        final v = _c.value.clamp(0.0, 1.2);
        final lit = v > .5;
        return Transform.scale(
          scale: 1 + .08 * (v > 1 ? v - 1 : (lit ? 1 - v : 0)) * 4,
          child: Container(
            padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
            decoration: BoxDecoration(
              color: lit ? p.gold.withValues(alpha: .14) : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: lit ? p.gold : p.line, width: lit ? 1.4 : 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (lit) ...[Icon2(I.check, size: 13, color: p.fg), const SizedBox(width: 4)],
                Text(
                  widget.name,
                  style: F.s(12.5, w: FontWeight.w700, c: lit ? p.fg : p.soft),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 好: a red seal stamped onto a good talk (falls in on a spring, a little askew)
class _GoodSeal extends StatefulWidget {
  const _GoodSeal();
  @override
  State<_GoodSeal> createState() => _GoodSealState();
}

class _GoodSealState extends State<_GoodSeal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(vsync: this);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final calm = calmOf(context);
      Hx.seal();
      springTo(_c, 1, const Spr(.4, .62), calm: calm);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: app.t.talkEndGood,
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _c,
        builder: (c, _) {
          final v = _c.value;
          return Opacity(
            opacity: v.clamp(0.0, 1.0),
            child: Transform.rotate(
              angle: -.08,
              child: Transform.scale(
                scale: 1.7 - .7 * v,
                child: Container(
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFFB3261E), borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    '好',
                    textScaler: TextScaler.noScaling,
                    style: F.s(40, family: F.brush, c: const Color(0xFFFFF4EA), h: 1),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
