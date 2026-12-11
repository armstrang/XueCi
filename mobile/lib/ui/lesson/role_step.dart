/// Step 4 演 (and the revisit's role): the learner plays their part of the dialogue. Help fades with the strength
/// of the line's words: weak words show the whole line, middling ones its first character, strong ones only the
/// meaning (at the revisit: never more than the meaning). Spoken, the score grades recall and sound; typed, the
/// line is checked against the dialogue's accepted answers. Where the chapter gives other right answers for a turn
/// (`pick:` in content/lesson), the learner first picks one (all are right) and the other person answers that one.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/haptics.dart';
import '../../app/lesson.dart';
import '../../app/native.dart';
import '../../app/own_voice.dart';
import '../../app/voice_pack.dart';
import '../glass.dart';
import '../theme.dart';
import 'common.dart';
import 'pattern_step.dart' show sameSentence;
import 'shadow_step.dart' show lessonTapped;

/// the learner's turns played (a longer dialogue stops here)
const roleMost = 4;

/// a typed line that matches the dialogue's accepted answer counts as this score (not as perfect)
const roleTypedAccepted = 80;

/// help by the weakest word of the line: from this level only the meaning, from [roleHintLevel] the first character
/// PENDING-JOSH: thresholds (doc 5.1A: "help fades with word strength")
const roleBareLevel = 10, roleHintLevel = 7;

RoleHelp roleHelpFor(Lesson l, DLine d) {
  if (l.revisit) return RoleHelp.none;
  final ws = l.wordsIn(d.zh, among: [...l.core, ...l.newWords]);
  if (ws.isEmpty) return RoleHelp.full;
  final weakest = ws.map((w) => app.lm.levelOf(app.lm.mem[w.id])).reduce(math.min);
  return weakest >= roleBareLevel ? RoleHelp.none : (weakest >= roleHintLevel ? RoleHelp.firstChar : RoleHelp.full);
}

class RoleStep extends StatefulWidget {
  final Lesson l;
  final VoidCallback onNext;
  const RoleStep({super.key, required this.l, required this.onNext});
  @override
  State<RoleStep> createState() => _RoleStepState();
}

class _RoleStepState extends State<RoleStep> {
  int k = 0;
  String? said;
  int score = 0;

  /// the choice picked for each turn played (by turn)
  final picked = <int, RoleChoice>{};

  /// the choice picked for this turn (null while the learner is still picking)
  RoleChoice? get chosen {
    final cs = widget.l.choicesFor(turns[k]);
    return cs.length == 1 ? cs.first : picked[turns[k].turn];
  }

  /// the choices in a fixed order per turn (the dialogue's own answer is not always first)
  List<RoleChoice> _shuffled(DLine d) {
    final cs = widget.l.choicesFor(d);
    final r = math.Random(d.turn * 31 + d.talkId.hashCode);
    return cs..shuffle(r);
  }

  List<DLine> get turns => widget.l.role.where((d) => d.learner).take(roleMost).toList();

  void _answer(String text, {bool spoken = false, int score = 0}) {
    final l = widget.l;
    final d = chosen?.line ?? turns[k];
    final s = spoken
        ? score
        : (sameSentence(text, [d.zh]) ? 100 : ((turns[k].accept?.hasMatch(text) ?? false) ? roleTypedAccepted : 0));
    s >= LessonGrader.rolePass ? Hx.ok() : Hx.no();
    LessonGrader(app).role(l.wordsIn(d.zh), help: roleHelpFor(l, d), score: s);
    if (spoken) l.evidence.speak.add(s);
    setState(() {
      said = text;
      this.score = s;
    });
  }

  /// the recording name of this turn's line (as picked)
  String _ownName() {
    final turn = turns[k];
    final cs = widget.l.choicesFor(turn);
    final c = chosen;
    final at = c == null ? 0 : cs.indexWhere((x) => x.line.zh == c.line.zh);
    return OwnVoice.nameOf(turn, pick: at <= 0 ? null : at - 1);
  }

  /// the dialogue so far as played back: the other person's lines, 你's lines as picked (own voice when recorded)
  List<PlaybackLine> _playback() {
    final l = widget.l;
    final last = turns[k].turn;
    final out = <PlaybackLine>[];
    for (final x in l.role) {
      if (x.part == 'close' || x.turn > last) continue;
      if (!x.learner) {
        out.add(PlaybackLine(x));
        continue;
      }
      final c = picked[x.turn];
      final cs = l.choicesFor(x);
      final at = c == null ? 0 : cs.indexWhere((y) => y.line.zh == c.line.zh);
      final line = c?.line ?? x;
      out.add(PlaybackLine(line, own: OwnVoice.nameOf(x, pick: at <= 0 ? null : at - 1)));
      if (c?.back case final b?) out.add(PlaybackLine(b));
    }
    return out;
  }

  void _next() {
    if (k + 1 >= turns.length) {
      widget.onNext();
      return;
    }
    setState(() {
      k++;
      said = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final l = widget.l;
    final turn = turns[k];
    final pick = chosen;
    final d = pick?.line ?? turn;
    final help = roleHelpFor(l, d);
    // the lines up to this turn: what the other person said, and the learner's lines already played (as picked,
    // with the other person's answer to a picked line); after this turn's answer, the answer to it
    final shown = <DLine>[
      for (final x in l.role)
        if (x.part != 'close' && (x.turn < turn.turn || (x.turn == turn.turn && !x.learner)))
          if (x.learner && picked[x.turn] != null) ...[
            picked[x.turn]!.line,
            ?picked[x.turn]!.back,
          ] else
            x,
    ];
    final from = math.max(0, shown.length - 3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHead(l.revisit ? revisitSeals[1] : lessonSeals[4], t.lsRoleT(castLabel(app, l.learner)), sub: t.lsRoleSub),
        for (final x in shown.sublist(from))
          Bubble(
            who: x.learner ? l.learner : l.talkWhoFor(x.talkId),
            zh: x.zh,
            py: x.py,
            tr: x.tr,
            mine: x.learner,
            showPy: !l.revisit,
            onPlay: lessonCanHear() ? () => lessonSay(x.zh, py: x.py, talkId: x.talkId, turn: x.turn, part: x.part) : null,
            onWord: (w) => lessonTapped(l, w),
          ),
        LCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${t.lsYourTurn} · ${k + 1}/${turns.length}', style: F.s(14, w: FontWeight.w800, c: p.soft)),
              const SizedBox(height: 6),
              if (pick == null) ...[
                Text(t.lsPick, style: F.s(15.5, w: FontWeight.w600, c: p.fg, h: 1.4)),
                const SizedBox(height: 8),
                for (final c in _shuffled(turn))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: LChoice(
                      tr: c.line.tr,
                      zh: roleHelpFor(l, c.line) == RoleHelp.full ? c.line.zh : null,
                      onTap: () {
                        Hx.tap.play();
                        setState(() => picked[turn.turn] = c);
                      },
                    ),
                  ),
              ] else ...[
              Text(d.tr, style: F.s(15.5, w: FontWeight.w600, c: p.fg, h: 1.4)),
              if (help == RoleHelp.firstChar)
                Text('${d.zh.substring(0, 1)}…', style: F.s(22, family: F.hz, c: th.acc)),
              if (help == RoleHelp.full) ...[
                Text(d.zh, style: F.s(21, family: F.hz, c: p.fg, h: 1.35)),
                Text(d.py, style: F.s(13, c: p.soft)),
              ],
              const SizedBox(height: 10),
              if (said == null)
                AnswerBox(key: ValueKey('rl$k'), target: d.zh, hint: t.lsHint, onAnswer: _answer)
              else ...[
                Verdict(
                  ok: score >= LessonGrader.rolePass,
                  title: score >= LessonGrader.rolePass ? t.lsRight : t.lsAlmost,
                  zh: d.zh,
                  py: d.py,
                ),
                if (pick.back case final b?)
                  Bubble(
                    who: l.talkWhoFor(d.talkId),
                    zh: b.zh,
                    py: b.py,
                    tr: b.tr,
                    showPy: !l.revisit,
                    onPlay: lessonCanHear()
                        ? () => lessonSay(b.zh, py: b.py, talkId: b.talkId, turn: b.turn, part: b.part)
                        : null,
                    onWord: (w) => lessonTapped(l, w),
                  ),
                  if (said != null) _OwnRecord(key: ValueKey('own$k'), name: _ownName()),
                if (said != null && k + 1 >= turns.length) _PlayMine(lines: _playback),
                LMain(label: t.lsNext, onTap: _next),
              ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// record 你's line in the learner's own voice (kept on the phone for the dialogue's playback)
class _OwnRecord extends StatefulWidget {
  final String name;
  const _OwnRecord({super.key, required this.name});
  @override
  State<_OwnRecord> createState() => _OwnRecordState();
}

class _OwnRecordState extends State<_OwnRecord> {
  bool recording = false, saved = false;

  @override
  void initState() {
    super.initState();
    OwnVoice.instance.known().then((k) {
      if (mounted && k.contains(widget.name)) setState(() => saved = true);
    });
  }

  Future<void> _record() async {
    Hx.tap.play();
    setState(() => recording = true);
    final out = await Native.I.talkRecord(); // ends at stop (or after 30 s)
    final ok = out != null && await OwnVoice.instance.keep(widget.name);
    await Native.I.talkAudioClear();
    if (!mounted) return;
    setState(() {
      recording = false;
      saved = saved || ok;
    });
    if (ok) Hx.ok.play();
  }

  @override
  Widget build(BuildContext context) {
    final t = app.t;
    final p = Th.of(context).p;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(saved && !recording ? t.lsRecSaved : '',
                style: F.s(13.5, c: p.soft, h: 1.3)),
          ),
          TextButton.icon(
            onPressed: recording ? () => Native.I.talkRecordStop() : _record,
            icon: Icon(recording ? Icons.stop_rounded : Icons.mic_rounded, size: 20),
            label: Text(recording ? t.lsRecStop : (saved ? t.lsRecAgain : t.lsRec)),
          ),
        ],
      ),
    );
  }
}

/// play the dialogue so far: the pack's voices for the others, the learner's own recordings for 你
class _PlayMine extends StatefulWidget {
  final List<PlaybackLine> Function() lines;
  const _PlayMine({required this.lines});
  @override
  State<_PlayMine> createState() => _PlayMineState();
}

class _PlayMineState extends State<_PlayMine> {
  bool playing = false;

  Future<void> _play() async {
    if (playing) {
      setState(() => playing = false);
      await VoicePack.instance.stop();
      return;
    }
    setState(() => playing = true);
    await OwnVoice.instance.known();
    await playBack(widget.lines(), (d) => lessonSay(d.zh, py: d.py), () => !mounted || !playing);
    if (mounted) setState(() => playing = false);
  }

  @override
  void dispose() {
    if (playing) VoicePack.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: _play,
      icon: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 20),
      label: Text(playing ? app.t.lsPlayStop : app.t.lsPlayMine),
    ),
  );
}
