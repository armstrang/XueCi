/// Bicara BCT: answer an angry business client with voice notes. The phone's recognizer writes what was said, the
/// talk engine (app/talk/) reads it, the client answers from what he still needs, and at the end a coach scores it.
/// All on the device; nothing here changes the realm, the plan or the memory states.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/native.dart';
import '../app/speaking_i18n.dart';
import '../app/talk/coach.dart';
import '../app/talk/dialog.dart';
import '../app/talk/nlu.dart';
import '../app/talk/practice.dart';
import '../app/talk/recognition.dart';
import 'glass.dart';
import 'icons.dart';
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

class _TalkState extends State<TalkScreen> with WidgetsBindingObserver {
  TalkNlu _nlu = TalkNlu();
  late TalkDialog _d;
  PracticeLevel? _level;
  late final Random _random = Random(talkSeed);
  final _decks = <PracticeLevel, List<String>>{};
  final _lastByLevel = <PracticeLevel, String>{};
  String _hint = '';
  int _session = 0;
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
    _d = TalkDialog(
      scenario,
      seed: talkSeed ?? _random.nextInt(100000),
      forwardOnly: true,
      lang: app.lang,
    );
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
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: motion(context, 250),
          curve: Curves.easeOut,
        );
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
                padding: const EdgeInsets.fromLTRB(8, 10, 16, 4),
                child: Row(
                  children: [
                    Press(
                      onTap: _back,
                      label: t.back,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Icon2(I.back, size: 20, color: p.fg, width: 2.2),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              t.talkTitle,
                              style: F.s(24, w: FontWeight.w800, c: p.fg, ls: -.4),
                            ),
                          ),
                          if (_level != null)
                            Text(
                              _level == PracticeLevel.a ? 'BCT A' : 'BCT B',
                              style: F.s(12.5, c: p.soft),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_level == null)
                Expanded(child: _levelPicker(th, bottom))
              else ...[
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
                                style: F.s(24, w: FontWeight.w800, c: p.fg),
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
                            for (final m in _msgs) _bubble(m, th),
                            if (_rep == null) ...[
                              if (_level == PracticeLevel.a && _hint.isNotEmpty)
                                Text(_hint, style: F.s(12, c: p.soft, h: 1.4)),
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
        child: Glass(
          radius: 24,
          color: a ? th.acc.withValues(alpha: .08) : null,
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon2(a ? I.mic : I.speaker, size: 24, color: th.acc),
              const SizedBox(height: 12),
              Text(
                label,
                style: F.s(23, w: FontWeight.w800, c: p.fg),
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
          alignment: const Alignment(0, .12),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 84, 16, 108 + bottom),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        t.talkLevelPick,
                        style: F.s(24, w: FontWeight.w800, c: p.fg),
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
                    const SizedBox(height: 22),
                    Builder(
                      builder: (_) {
                        final spk = SpeakingCopy(app.lang);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              spk.freeSection,
                              style: F.s(12, w: FontWeight.w800, c: p.mute, ls: 1.2),
                            ),
                            const SizedBox(height: 10),
                            Press(
                              onTap: () => app.go('bctshadow'),
                              label: '${spk.shadowBctTitle}. ${spk.shadowBctSub}',
                              child: Glass(
                                radius: 22,
                                padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        color: th.acc.withValues(alpha: .16),
                                      ),
                                      child: Icon2(I.speaker, size: 20, color: th.acc),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(spk.shadowBctTitle, style: F.s(15.5, w: FontWeight.w800, c: p.fg)),
                                          const SizedBox(height: 2),
                                          Text(spk.shadowBctSub, style: F.s(12.5, c: p.soft, h: 1.35)),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Icon2(I.chevRight, size: 17, color: p.mute),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _bubble(_Msg m, Th th) {
    final p = th.p;
    if (!m.mine) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10, right: 40),
          child: Glass(
            radius: 20,
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  excluding: _listening,
                  child: IgnorePointer(ignoring: _listening, child: Spk(m.zh)),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.zh,
                        style: F.s(17, family: F.zh, c: p.fg, h: 1.4),
                      ),
                      if (_level == PracticeLevel.a && m.id.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(m.id, style: F.s(13, c: p.soft, h: 1.35)),
                      ],
                    ],
                  ),
                ),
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
            Glass(
              radius: 20,
              color: th.acc.withValues(alpha: .16),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Text(
                m.zh,
                style: F.s(17, family: F.zh, c: p.fg, h: 1.4),
              ),
            ),
            if (m.score != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${m.score}/10',
                  style: F.s(13, w: FontWeight.w800, c: p.soft),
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
          MainBtn(
            _listening ? t.talkStop : t.talkSpeak,
            big: true,
            wide: true,
            icon: I.mic,
            onTap: _listen,
          ),
        ],
      ),
    );
  }
}
