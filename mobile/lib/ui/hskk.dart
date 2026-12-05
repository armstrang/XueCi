/// HSKK (v1.4): the speaking tab and its runs.
///
/// The tab: the level as a glass lens (Dasar, Menengah, Lanjutan; a level opens with the learner's HSK level), the
/// practice path (three or four stations joined by a line); the mock test is on the Tests tab (exam.dart). A run (screen 'hkrun', no
/// tab bar) is practice of one part or a whole mock test: listen (the phone's TTS) or get ready, then speak (the
/// phone's recognizer, offline first), then the marks: per hanzi for a repeat or a text read aloud, keywords,
/// length and the level's words for a retell or an answer. In a mock
/// test nothing is marked until the end, every item has its own clock, and the music is off.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../app/daily_talk.dart';
import '../app/hskk.dart';
import '../app/native.dart';
import '../app/speaking_i18n.dart';
import '../app/speech.dart';
import '../i18n/l10.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'paper.dart' show SceneImg;
import 'sheet.dart';
import 'splash.dart';
import 'stage.dart' show NoPager;
import 'shadowing.dart' show shadowStart;
import 'daily_talk.dart' show dailyStart;
import 'theme.dart';
import 'widgets.dart';
import 'word_ui.dart';

String hkName(int lv) => switch (lv) {
  1 => app.t.hkL1,
  2 => app.t.hkL2,
  _ => app.t.hkL3,
};

String hkKindName(String k) => switch (k) {
  'r' || 'x' => app.t.hkKr,
  'a' => app.t.hkKa,
  'p' => app.t.hkKp,
  'g' => app.t.hkKg,
  's' => app.t.hkKs,
  't' => app.t.hkKt,
  _ => app.t.hkKq,
};

String hkKindShort(String k) => switch (k) {
  'r' || 'x' => app.t.hkSr,
  'a' => app.t.hkSa,
  'p' => app.t.hkSp,
  'g' => app.t.hkSg,
  's' => app.t.hkSs,
  't' => app.t.hkSt,
  _ => app.t.hkSq,
};

String _kindHan(String k) => const {'r': '跟', 'x': '跟', 'a': '问', 'p': '看', 'g': '图', 's': '复', 't': '读', 'q': '答'}[k] ?? '说';

/// about how long a mock test takes, in minutes
int hkMockMin(int lv) => const [0, 15, 17, 21][lv];

int hkMockN(int lv) => hkPaper(lv).fold(0, (a, p) => a + p.$2);

// =================================================================== the tab
/// v14 (prototype "Ucapkan"): the level as a segmented pill on the painting, the kinds of practice as four cards
/// with their hanzi (跟 复 读 答 词), the chosen kind's next item laid out with its pinyin (listen to it), the big
/// microphone that starts it; the free offline practice below.
class HskkScreen extends StatefulWidget {
  const HskkScreen({super.key});
  @override
  State<HskkScreen> createState() => _HskkScreenState();
}

/// v14 · hidup: today's speaking at a glance (answers and their mean score, all three modes) and the last 7 days as
/// small bars; nothing when there was no speaking this week
class _SpeakStrip extends StatelessWidget {
  const _SpeakStrip();
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final days = app.spkLog.days(app.lm.today());
    if (days.every((d) => d.$1 == 0)) return const SizedBox.shrink();
    final today = days.last;
    final hi = days.fold<int>(1, (a, d) => math.max(a, d.$1));
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        label:
            '${today.$1 > 0 ? t.spkToday(today.$1, today.$2) : t.spkTodayNone}. ${t.spkWeekL}: ${days.map((d) => d.$1).join(', ')}',
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 9, 12, 9),
            decoration: BoxDecoration(
              color: p.cardC.withValues(alpha: .92),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    today.$1 > 0 ? t.spkToday(today.$1, today.$2) : t.spkTodayNone,
                    maxLines: 2,
                    style: F.s(13, w: FontWeight.w600, c: p.fg, feat: F.tab),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 22,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < days.length; i++) ...[
                        if (i > 0) const SizedBox(width: 3),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: days[i].$1 / hi),
                          duration: motion(context, 600 + 60 * i),
                          curve: Curves.easeOutCubic,
                          builder: (c, v, _) => Container(
                            width: 6,
                            height: math.max(3, 22 * v),
                            decoration: BoxDecoration(
                              color: i == days.length - 1 ? th.acc : th.acc.withValues(alpha: .35),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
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
}

/// the hub's mode while the app runs (0 HSKK, 1 shadowing, 2 conversation)
int hskkHubMode = 0;

class _HskkScreenState extends State<HskkScreen> {
  String? _k;
  int _shLv = app.level.clamp(1, 6);

  @override
  void initState() {
    super.initState();
    if (app.spkBank == null) {
      app.loadSpk().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final spk = SpeakingCopy(app.lang);
    final lv = app.hkLv.clamp(1, 3);
    final open = app.hkOpenTo;
    final locked = lv > open;
    final bottom = MediaQuery.paddingOf(context).bottom + 10 + 64 + 18;
    final kinds = hkKinds(lv);
    final k = kinds.contains(_k) ? _k! : kinds.first;
    final bank = app.spkBank;
    final next = bank == null ? null : app.spkLog.peek(bank.of(lv, k));
    final paperN = {for (final (kk, n) in hkPaper(lv)) kk: n};

    void start() => locked ? app.toast(t.hkLocked(hkBand(lv))) : app.startHk(lv, k: k);

    final preview = Paper(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: SoftPill(hkKindName(k)))),
              const SizedBox(width: 8),
              Text(
                paperN[k] != null ? t.hkPaperN(paperN[k]!) : t.hkDone(app.spkLog.count(lv, k)),
                style: F.s(12, c: p.soft),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var j = 0; j < math.max(1, paperN[k] ?? 1); j++) ...[
                if (j > 0) const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: j < (app.spkLog.count(lv, k) % math.max(1, paperN[k] ?? 1)) ? p.sky.goldBar : p.fgA(.12),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          if (next == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                L10.text(_kindDesc(k)),
                textAlign: TextAlign.center,
                style: F.s(14, c: p.soft, h: 1.4),
              ),
            )
          else if (hkHeard(k)) ...[
            // a heard part, as in the exam: no text before it is answered
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Center(child: Icon2(I.speaker, size: 34, color: p.soft)),
            ),
            Text(
              L10.text(_kindDesc(k)),
              textAlign: TextAlign.center,
              style: F.s(13.5, c: p.soft, h: 1.4),
            ),
          ] else ...[
            Center(
              child: Ruby(zh: next.zh, py: k == 't' && lv > 1 ? '' : next.py, size: k == 't' || k == 's' ? 20 : 28),
            ),
            const SizedBox(height: 6),
            Text(
              next.trIn(app.lang),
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
                  onTap: () => speak(next.zh),
                ),
              ),
            ],
          ],
        ],
      ),
    );

    // v14 · hidup (Josh: the free practice at the bottom was messy): three modes at the top, one big action each
    final mode = hskkHubMode;
    final List<Widget> body;
    if (mode == 0) {
      body = [
        Rise(
          1,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SegPill(
              items: [hkName(1), hkName(2), hkName(3)],
              selected: lv - 1,
              locked: {
                for (var l = 1; l <= 3; l++)
                  if (l > open) l - 1,
              },
              onSky: true,
              label: t.hkTitle,
              onSelect: (i) {
                if (i + 1 > open) {
                  app.toast(t.hkLocked(hkBand(i + 1)));
                  return;
                }
                Hx.tick();
                app.hkLv = i + 1;
                app.saveUI();
                app.changed();
              },
            ),
          ),
        ),
        const SizedBox(height: 14),
        Rise(
          2,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < kinds.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: KindCard(
                    han: _kindHan(kinds[i]),
                    name: hkKindShort(kinds[i]),
                    sub: paperN[kinds[i]] != null ? t.hkPaperN(paperN[kinds[i]]!) : t.hkFree,
                    on: kinds[i] == k,
                    onTap: () => setState(() => _k = kinds[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Rise(
          3,
          child: AnimatedSwitcher(
            duration: motion(context, 220),
            reverseDuration: Duration.zero,
            layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
            child: KeyedSubtree(key: ValueKey('$lv$k${next?.id}'), child: preview),
          ),
        ),
        const SizedBox(height: 22),
        Center(child: BigMic(onTap: start)),
        // what the kind asks (the preview says it itself when there is nothing to show yet)
        if (locked || next != null) ...[
          const SizedBox(height: 10),
          Text(
            locked ? t.hkLocked(hkBand(lv)) : L10.text(_kindDesc(k)),
            textAlign: TextAlign.center,
            style: F.s(12.5, c: p.soft, h: 1.4),
          ),
        ],
      ];
    } else if (mode == 1) {
      body = _shadowMode(context, spk);
    } else {
      body = _talkMode(context, spk);
    }
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 30, 16, bottom),
            children: [
              ScreenTitle(title: t.hkTitle2, sub: t.hkSub2),
              const SizedBox(height: 14),
              Rise(
                0,
                child: SegPill(
                  items: [t.hubHskk, t.hubShadow, t.hubTalk],
                  selected: mode,
                  onSky: true,
                  label: t.hkTitle2,
                  onSelect: (i) {
                    Hx.tick();
                    setState(() => hskkHubMode = i);
                  },
                ),
              ),
              const _SpeakStrip(),
              const SizedBox(height: 14),
              // the mode's page comes in alone, a short slide and fade
              AnimatedSwitcher(
                duration: motion(context, 260),
                reverseDuration: Duration.zero,
                layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
                transitionBuilder: (w, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(.03, 0), end: Offset.zero).animate(a),
                    child: w,
                  ),
                ),
                child: Column(
                  key: ValueKey('hub$mode'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: body,
                ),
              ),
              if (!app.canListen) ...[
                const SizedBox(height: 10),
                Text(
                  t.hkNoListen,
                  textAlign: TextAlign.center,
                  style: F.s(12, c: p.mute, h: 1.4),
                ),
              ],
              const SizedBox(height: 18),
              if (mode == 0) Text(t.hkNote, style: F.s(12, c: p.mute, h: 1.4)),
            ],
          ),
        ),
      ),
    );
  }

  /// a level of HSK 1–6 for the free practice: "HSK" then the six numbers
  Widget _hskPick(int lv, ValueChanged<int> pick) {
    final pk = Th.of(context).p.skyInk();
    return Row(
      children: [
        SkyZone(
          child: Text(
            'HSK',
            style: F.s(13, w: FontWeight.w700, c: pk.fg),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: SegPill(
              items: [for (var l = 1; l <= 6; l++) '$l'],
              selected: lv - 1,
              onSky: true,
              label: 'HSK',
              onSelect: (i) {
                Hx.tick();
                pick(i + 1);
              },
            ),
          ),
        ),
      ],
    );
  }

  /// shadowing: the level, today's sentence of that level laid out with its pinyin, the microphone that starts a round
  List<Widget> _shadowMode(BuildContext context, SpeakingCopy spk) {
    final p = Th.of(context).p;
    final t = app.t;
    final lv = _shLv;
    final pool = [
      for (final w in app.vocab.data)
        if (w.l == lv && w.z.trim().isNotEmpty) w,
    ];
    final w = pool.isEmpty ? null : pool[(app.lm.today() * 7919).abs() % pool.length];
    final py = (w?.zp ?? '').replaceAll(RegExp('[{}]'), '').trim();
    final showPy = lv <= 3;
    return [
      Rise(1, child: _hskPick(lv, (l) => setState(() => _shLv = l))),
      const SizedBox(height: 14),
      Rise(
        2,
        child: Paper(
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
                    t.hubSentences(app.fmt(pool.length)),
                    style: F.s(12, c: p.soft, feat: F.tab),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (w != null) ...[
                Center(
                  child: showPy
                      ? Ruby(zh: w.z.trim(), py: py, size: 22)
                      : Text(
                          w.z.trim(),
                          textAlign: TextAlign.center,
                          locale: const Locale('zh', 'CN'),
                          style: F.s(22, family: F.hz, w: FontWeight.w500, c: p.fg, h: 1.45),
                        ),
                ),
                const SizedBox(height: 8),
                Text(
                  app.tr(w),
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
                      onTap: () => speak(w.z.trim()),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 22),
      Center(
        child: BigMic(
          onTap: () {
            shadowStart = lv;
            app.go('shadowing');
          },
        ),
      ),
      const SizedBox(height: 10),
      Text(
        spk.shadowHskSub,
        textAlign: TextAlign.center,
        style: F.s(12.5, c: p.soft, h: 1.4),
      ),
    ];
  }

  /// conversation: the level, today's situation (who you talk to, how it opens), the microphone that starts it, and
  /// the other situations of the level in a row
  List<Widget> _talkMode(BuildContext context, SpeakingCopy spk) {
    final p = Th.of(context).p;
    final t = app.t;
    final lv = _shLv;
    final bank = app.dailyTalk;
    if (bank == null) {
      app.ensureDailyTalk().then((_) {
        if (mounted) setState(() {});
      });
    }
    final list = bank?.byLevel(lv) ?? const <DailyScenario>[];
    final sc = list.isEmpty ? null : list[(app.lm.today() * 31).abs() % list.length];
    void go(DailyScenario s) {
      dailyStart = s.id;
      app.go('dailytalk');
    }

    final first = sc != null && sc.turns.isNotEmpty ? sc.turns.first : null;
    return [
      Rise(1, child: _hskPick(lv, (l) => setState(() => _shLv = l))),
      const SizedBox(height: 14),
      Rise(
        2,
        child: Paper(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: sc == null
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    spk.dailySub,
                    textAlign: TextAlign.center,
                    style: F.s(13.5, c: p.soft, h: 1.4),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        SoftPill(t.hubToday),
                        const Spacer(),
                        Text(
                          t.hubTopics(app.fmt(list.length)),
                          style: F.s(12, c: p.soft, feat: F.tab),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      sc.titleIn(app.lang),
                      style: F.s(21, family: F.news, w: FontWeight.w500, c: p.fg, h: 1.2),
                    ),
                    const SizedBox(height: 2),
                    Text(sc.roleIn(app.lang), style: F.s(13, c: p.soft, h: 1.35)),
                    if (first != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: BoxDecoration(
                          color: p.sunk.withValues(alpha: .7),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(6),
                            topRight: Radius.circular(18),
                            bottomLeft: Radius.circular(18),
                            bottomRight: Radius.circular(18),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (lv <= 3 && first.py.isNotEmpty) Text(first.py, style: F.s(12.5, c: p.soft, h: 1.3)),
                            Text(
                              first.zh,
                              locale: const Locale('zh', 'CN'),
                              style: F.s(19, family: F.hz, w: FontWeight.w500, c: p.fg, h: 1.4),
                            ),
                            Text(first.tr[app.lang] ?? first.tr['en'] ?? '', style: F.s(12.5, c: p.soft, h: 1.35)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
      const SizedBox(height: 22),
      Center(child: BigMic(onTap: sc == null ? null : () => go(sc))),
      const SizedBox(height: 10),
      Text(
        spk.dailySub,
        textAlign: TextAlign.center,
        style: F.s(12.5, c: p.soft, h: 1.4),
      ),
      if (list.length > 1) ...[
        SecTitle(t.hubOther),
        NoPager(
          child: SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: math.min(12, list.length),
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (c, i) {
                final s = list[i];
                return Press(
                  onTap: () => go(s),
                  scale: .96,
                  label: s.titleIn(app.lang),
                  child: SizedBox(
                    width: 168,
                    child: Paper(
                      radius: 20,
                      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.titleIn(app.lang),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: F.s(14, w: FontWeight.w600, c: p.fg, h: 1.25),
                          ),
                          const Spacer(),
                          Text(
                            s.roleIn(app.lang),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: F.s(11.5, c: p.soft),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    ];
  }

  Object _kindDesc(String k) => switch (k) {
    'r' || 'x' => app.t.hkDr,
    'a' => app.t.hkDa,
    'p' => app.t.hkDp,
    'g' => app.t.hkDg,
    's' => app.t.hkDs,
    't' => app.t.hkDt,
    _ => app.t.hkDq,
  };
}

class _Seal extends StatelessWidget {
  final String ch;
  final double size;
  const _Seal(this.ch, {this.size = 44});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: -.07,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Pal.sealRedA, Pal.sealRedB],
          ),
          borderRadius: BorderRadius.circular(size * .22),
          boxShadow: sh([const BoxShadow(color: Color(0x55b3261e), blurRadius: 12, offset: Offset(0, 3))]),
        ),
        child: Text(ch, style: F.s(size * .56, family: F.hz, w: FontWeight.w600, c: Pal.sealInk, h: 1)),
      ),
    ),
  );
}

class _Note extends StatelessWidget {
  final String text;
  final bool warn;
  const _Note(this.text, {this.warn = false});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    return Glass(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      color: (warn ? p.gold : p.good).withValues(alpha: .12),
      child: Text(text, style: F.s(13.5, c: p.fg, h: 1.4)),
    );
  }
}

// =================================================================== a run: practice or a mock test
class HkRunScreen extends StatefulWidget {
  const HkRunScreen({super.key});
  @override
  State<HkRunScreen> createState() => _HkRunState();
}

/// what the screen shows: the mock's opening, a part's card, listening to the text, getting ready, speaking, the
/// marks of one item, the end of a practice round, the mock's result
enum _Ph { load, intro, part, listen, prep, speak, result, end, mockEnd }

/// screenshots: a finished mock test to show
@visibleForTesting
HkMock? hkTestMock;

final _hkPunctRe = RegExp(r'[，。！？；：、,.!?;:]');

class _HkRunState extends State<HkRunScreen> {
  late final ({int lv, String k, bool mock}) run = app.hkRun ?? (lv: app.hkLv, k: hkKinds(app.hkLv).first, mock: false);
  _Ph ph = _Ph.load;
  List<HkTask> tasks = [];
  int i = 0;
  HkMock? mock;

  // the clock of the moment (getting ready, speaking); isolated in _leftV so 1s ticks never rebuild the screen
  Timer? _tick;
  final ValueNotifier<int> _leftV = ValueNotifier(0);
  int total = 0;
  int played = 0;
  bool _playingTts = false;
  int _playSeq = 0;
  bool showText = false, showPy = false, showTr = false;
  int? _speakStart;
  int? _speechBegin;
  List<String> _runes = const [];

  // listening
  bool busy = false;
  final level = ValueNotifier<double>(0);
  String partial = '';
  ({List<bool> ok, int frontier, double progress})? live; // a text read aloud: what has been read so far
  bool noListen = false;

  HkTask get task => tasks[i];
  SpkItem get it => task.it;

  @override
  void initState() {
    super.initState();
    app.backHook = _back;
    _load();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _playSeq++;
    Native.I.ttsDone = null;
    if (busy) Native.I.listenStop();
    app.stopSpeaking();
    Native.I.listenEv = null;
    level.dispose();
    _leftV.dispose();
    if (app.backHook == _back) app.backHook = null;
    if (app.inExam) {
      app.inExam = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => app.changed());
    }
    super.dispose();
  }

  Future<void> _load() async {
    final bank = await app.loadSpk();
    if (!mounted) return;
    final log = app.spkLog;
    if (run.mock && hkTestMock != null) {
      tasks = hkTestMock!.tasks;
      mock = hkTestMock;
      setState(() => ph = _Ph.mockEnd);
      return;
    }
    if (run.mock) {
      final ts = <HkTask>[];
      for (final (k, n) in hkPaper(run.lv)) {
        for (final x in log.take(bank.of(run.lv, k), n, mock: true)) {
          ts.add(HkTask(x));
        }
      }
      tasks = ts;
      mock = HkMock(run.lv, ts, app.lm.now());
      app.saveSpk();
      setState(() => ph = _Ph.intro);
    } else {
      _practiceRound(bank);
    }
  }

  void _practiceRound(SpkBank bank) {
    final n = switch (run.k) {
      'r' || 'x' || 'a' || 'p' => 5,
      's' || 'q' => 2,
      _ => 1,
    };
    tasks = [for (final x in app.spkLog.take(bank.of(run.lv, run.k), n)) HkTask(x)];
    app.saveSpk();
    i = 0;
    if (tasks.isEmpty) {
      app.go(app.hkFrom);
      return;
    }
    _enter();
  }

  // ------------------------------------------------------------ flow
  void _enter() {
    _tick?.cancel();
    _playSeq++;
    _playingTts = false;
    live = null;
    partial = '';
    played = 0;
    showText = false;
    showTr = false;
    showPy = it.lv == 1 && !run.mock;
    noListen = false;
    _runes = it.zh.runes.map(String.fromCharCode).toList();
    final k = it.k;
    if (hkHeard(k)) {
      setState(() => ph = _Ph.listen);
      Future.delayed(const Duration(milliseconds: 450), () {
        if (mounted && ph == _Ph.listen && played == 0 && !_playingTts) _play();
      });
    } else {
      _countdown(_Ph.prep, hkPrepSec(k, it.lv), then: _speak);
    }
  }

  void _countdown(_Ph phase, int secs, {required VoidCallback then}) {
    _tick?.cancel();
    _leftV.value = secs;
    setState(() {
      ph = phase;
      total = secs;
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (tm) {
      if (!mounted) return tm.cancel();
      final next = math.max(0, _leftV.value - 1);
      _leftV.value = next;
      if (next <= 0) {
        tm.cancel();
        then();
      }
    });
  }

  /// reads the text out (TTS) with punctuation-aware fallback timeout and double-tap protection;
  /// a mock test then listens by itself.
  Future<void> _play({bool slow = false}) async {
    if (_playingTts) return;
    if (!app.ttsOK) {
      await speak(it.zh); // opens the guide when the voice is missing
      return;
    }
    final maxPlays = it.k == 's' ? (run.mock ? 1 : 2) : (run.mock ? 1 : 99);
    if (played >= maxPlays) return;
    final seq = ++_playSeq;
    setState(() {
      _playingTts = true;
      played++;
    });
    final tag = 'hk:$seq:${it.id}';
    final done = Completer<void>();
    void onActive() {
      if (app.activeTts.value != tag && !done.isCompleted) done.complete();
    }

    app.activeTts.addListener(onActive);
    Native.I.ttsDone = () {
      if (!done.isCompleted) done.complete();
    };
    final puncts = _hkPunctRe.allMatches(it.zh).length;
    final cps = slow ? 2.1 : math.max(2.2, 3.3 * (app.ttsRate / 0.9));
    final est = Duration(milliseconds: (it.chars / cps * 1000).round() + puncts * 340 + 2500);
    final timer = Timer(est, () {
      if (!done.isCompleted) done.complete();
    });
    final ok = app.speakText(it.zh, slow: slow, id: tag);
    if (!ok && !done.isCompleted) done.complete();
    await done.future;
    timer.cancel();
    app.activeTts.removeListener(onActive);
    if (seq == _playSeq) Native.I.ttsDone = null;
    if (!mounted || seq != _playSeq) return;
    setState(() => _playingTts = false);
    if (ph != _Ph.listen) return;
    if (run.mock && played >= maxPlays) _speak();
  }

  Future<void> _speak() async {
    _tick?.cancel();
    _playSeq++;
    _playingTts = false;
    app.stopSpeaking();
    if (!app.canListen) {
      setState(() {
        noListen = true;
        ph = _Ph.speak;
      });
      return;
    }
    final secs = hkAnswerSec(it.k, it.lv, chars: it.chars);
    _leftV.value = secs;
    setState(() {
      ph = _Ph.speak;
      busy = true;
      partial = '';
      total = secs;
    });
    _speakStart = DateTime.now().millisecondsSinceEpoch;
    _speechBegin = null;
    _tick = Timer.periodic(const Duration(seconds: 1), (tm) {
      if (!mounted) return tm.cancel();
      _leftV.value = math.max(0, _leftV.value - 1);
    });
    level.value = 0;
    final hotwords = <String>[
      ...it.kw,
      if (it.w != null) it.w!.h,
      if (it.zh.length <= 10) it.zh,
    ];
    final heard = await app.listenRaw(
      limitMs: secs * 1000 + 600,
      hotwords: hotwords,
      onEvent: (ev) {
        if (!mounted) return;
        switch (ev['t']) {
          case 'begin':
            _speechBegin ??= DateTime.now().millisecondsSinceEpoch;
          case 'rms':
            level.value = (((ev['v'] as num).toDouble() + 2) / 12).clamp(0.0, 1.0);
          case 'partial':
            final v = '${ev['v']}';
            setState(() {
              partial = v;
              if (it.k == 't') live = alignLivePrefix(it.zh, v, app.spk, app.sounds);
            });
            // a text read aloud: done when its last characters were read
            if (it.k == 't' && _readToEnd(live)) Native.I.listenStop();
        }
      },
    );
    _tick?.cancel();
    if (!mounted) return;
    final t0 = _speechBegin ?? _speakStart ?? 0;
    final used = math.max(1, ((DateTime.now().millisecondsSinceEpoch - t0) / 1000).round());
    busy = false;
    if (heard == null) {
      // Cancelled/paused (e.g. app backgrounded) or permission/recognizer missing: do NOT score 0 silently.
      setState(() => noListen = !app.canListen);
      return;
    }
    _mark(heard, used);
  }

  bool _readToEnd(({List<bool> ok, int frontier, double progress})? r) {
    if (r == null) return false;
    final idx = <int>[];
    final len = math.min(r.ok.length, _runes.length);
    for (var k = 0; k < len; k++) {
      if (isHan(_runes[k])) idx.add(k);
    }
    if (idx.length < 4) return false;
    final last = idx.sublist(idx.length - 3);
    return last.every((k) => r.ok[k]) && r.progress > .6;
  }

  void _mark(List<String> heard, int secs) {
    final t = task;
    t.secs = secs;
    t.heard = heard.isEmpty ? '' : hanDigits(heard.first);
    if (it.k == 's' || it.k == 'q' || it.k == 'a' || it.k == 'p' || it.k == 'g') {
      final ts = scoreTalkBest(heard, it, secs, app.sounds, app.vocab);
      t.talk = ts;
      t.score = ts.score;
    } else {
      final r = scoreSpeech(it.zh, heard, app.spk, app.sounds);
      t.said = r;
      t.score = heard.isEmpty ? 0 : (r.share(it.zh) * 100).round();
      if (r.heard.isNotEmpty) t.heard = r.heard;
    }
    t.done = true;
    app.spkLog.counted(it.lv, it.k);
    app.spkLog.spoke(app.lm.today(), t.score);
    app.saveSpk();
    if (run.mock) {
      _nextMock();
    } else {
      t.score >= 76 ? Hx.ok() : Hx.no();
      setState(() => ph = _Ph.result);
    }
  }

  void _nextMock() {
    if (i + 1 >= tasks.length) {
      _endMock();
      return;
    }
    final partChange = tasks[i + 1].it.k != it.k;
    i++;
    if (partChange) {
      setState(() => ph = _Ph.part);
    } else {
      _enter();
    }
  }

  void _endMock() {
    final m = mock!;
    app.spkLog.saveMock(m, app.lm.now());
    app.saveSpk();
    app.inExam = false;
    app.changed();
    setState(() => ph = _Ph.mockEnd);
  }

  void _next() {
    if (i + 1 < tasks.length) {
      i++;
      _enter();
    } else {
      setState(() => ph = _Ph.end);
    }
  }

  void _retry() {
    final t = task;
    t
      ..done = false
      ..heard = ''
      ..score = 0
      ..said = null
      ..talk = null;
    _enter();
  }

  void _startMock() {
    if (!app.ttsOK && Native.I.isAndroid) {
      askTts(context);
      return;
    }
    app.inExam = true;
    app.changed();
    i = 0;
    setState(() => ph = _Ph.part);
  }

  bool _back() {
    if (busy) {
      Native.I.listenStop();
      return true;
    }
    if (run.mock && mock != null && ph != _Ph.intro && ph != _Ph.mockEnd) {
      _askLeave();
      return true;
    }
    app.go(app.hkFrom);
    return true;
  }

  Future<void> _askLeave() async {
    final t = app.t;
    final yes = await openSheet<bool>(
      context,
      (c) => SheetBody(
        title: t.hkMockTitle,
        children: [
          Lead(t.hkLeave),
          const SizedBox(height: 6),
          MainBtn(t.hkLeaveYes, big: true, wide: true, onTap: () => Navigator.of(c).pop(true)),
          const SizedBox(height: 10),
          GhostBtn(t.back, wide: true, onTap: () => Navigator.of(c).pop(false)),
        ],
      ),
    );
    if (yes == true && mounted) {
      app.stopSpeaking();
      app.go(app.hkFrom);
    }
  }

  // ------------------------------------------------------------ view
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final t = app.t;
    final title = run.mock ? '${t.hkMockTitle} · ${hkName(run.lv)}' : hkKindName(run.k);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 16, 0),
                child: Row(
                  children: [
                    Press(
                      onTap: _back,
                      scale: .9,
                      label: app.t.close,
                      child: SizedBox(width: 48, height: 48, child: Center(child: Icon2(I.close, size: 20, color: p.fg, width: 2.2))),
                    ),
                    Expanded(
                      child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: F.s(16, w: FontWeight.w800, c: p.fg)),
                    ),
                    if (tasks.isNotEmpty && ph != _Ph.intro && ph != _Ph.mockEnd && ph != _Ph.end)
                      Text('${i + 1}/${tasks.length}', style: F.s(13.5, w: FontWeight.w700, c: p.soft, feat: F.tab)),
                  ],
                ),
              ),
              if (tasks.isNotEmpty && ph != _Ph.intro && ph != _Ph.mockEnd && ph != _Ph.end)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: _Segments(n: tasks.length, done: i + (task.done ? 1 : 0)),
                ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: motion(context, 220),
                  reverseDuration: Duration.zero,
                  layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
                  transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
                  child: KeyedSubtree(key: ValueKey('$ph$i'), child: _body(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) => switch (ph) {
    _Ph.load => const SizedBox(),
    _Ph.intro => _intro(context),
    _Ph.part => _partCard(context),
    _Ph.end => _practiceEnd(context),
    _Ph.mockEnd => _HkResult(mock: mock!, onTrain: (k) => app.startHk(run.lv, k: k), onDone: () => app.go(app.hkFrom)),
    _ => _item(context),
  };

  Widget _scroll(List<Widget> children, {Widget? bottom}) => Column(
    children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 16), children: children),
      ),
      if (bottom != null) Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.paddingOf(context).bottom + 14), child: bottom),
    ],
  );

  // the mock's opening: its parts, a check before starting, how it works
  Widget _intro(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final needTts = Native.I.isAndroid && !app.ttsOK;
    final checks = [(app.micOK, t.hkChkMic), (app.ttsOK, t.hkChkTts), (null, t.hkChkQuiet)];
    return _scroll(
      [
        _MockHead(lv: run.lv),
        if (needTts) ...[
          const SizedBox(height: 12),
          _Note(t.ttsNo, warn: true),
        ],
        const SizedBox(height: 18),
        Text(
          t.hkParts,
          style: F.s(20, family: F.news, w: FontWeight.w500, c: p.fg),
        ),
        const SizedBox(height: 10),
        for (final (k, n) in hkPaper(run.lv)) ...[
          Glass(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                _KindDot(k),
                const SizedBox(width: 12),
                Expanded(child: Text(hkKindName(k), style: F.s(15, w: FontWeight.w700, c: p.fg))),
                Text('$n', style: F.s(14, w: FontWeight.w800, c: p.soft)),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 10),
        Text(
          t.hkBefore,
          style: F.s(20, family: F.news, w: FontWeight.w500, c: p.fg),
        ),
        const SizedBox(height: 8),
        for (final (ok, label) in checks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ok == true ? p.good : Colors.transparent,
                    border: Border.all(color: ok == true ? p.good : p.line, width: 1.5),
                  ),
                  child: ok == true ? Icon2(I.check, size: 13, color: p.onAcc, width: 3) : null,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: F.s(14.5, c: p.fg))),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Text(t.hkMockRule(hkBand(run.lv)), style: F.s(13, c: p.soft, h: 1.45)),
      ],
      bottom: MainBtn(
        needTts ? t.ttsAskGo : t.hkStart,
        big: true,
        wide: true,
        icon: needTts ? I.speaker : I.play,
        onTap: tasks.isEmpty ? null : _startMock,
      ),
    );
  }

  Widget _partCard(BuildContext context) {
    final p = Th.pal(context);
    final t = app.t;
    final k = it.k;
    final n = tasks.where((x) => x.it.k == k).length;
    final how = switch (k) {
      'r' || 'x' => t.hkRepeatHow,
      'a' => t.hkHeardHow,
      'p' => t.hkPhotoHow,
      'g' => t.hkStoryHow,
      's' => t.hkRetellHow,
      't' => t.hkReadHow,
      _ => t.hkAnswerHow,
    };
    return _scroll(
      [
        const SizedBox(height: 40),
        Center(child: _KindDot(k, size: 72)),
        const SizedBox(height: 16),
        Text(hkKindName(k), textAlign: TextAlign.center, style: F.s(22, w: FontWeight.w800, c: p.fg)),
        const SizedBox(height: 6),
        Text('$n', textAlign: TextAlign.center, style: F.s(14, w: FontWeight.w700, c: p.soft)),
        const SizedBox(height: 14),
        Text(how, textAlign: TextAlign.center, style: F.s(15, c: p.soft, h: 1.45)),
      ],
      bottom: MainBtn(t.next, big: true, wide: true, onTap: _enter),
    );
  }

  // one item: the prompt, then listening, then (practice) the marks
  Widget _item(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final k = it.k;
    final result = ph == _Ph.result;
    final kids = <Widget>[];
    final how = switch (k) {
      'r' || 'x' => t.hkRepeatHow,
      'a' => t.hkHeardHow,
      'p' => t.hkPhotoHow,
      'g' => t.hkStoryHow,
      's' => t.hkRetellHow,
      't' => t.hkReadHow,
      _ => t.hkAnswerHow,
    };
    kids.add(Text(how, style: F.s(14, c: p.soft, h: 1.4)));
    kids.add(const SizedBox(height: 12));

    // ---- the prompt
    if (hkHeard(k)) {
      final visible = result || showText;
      final canPlay = !_playingTts && !(k == 's' && played >= 2);
      kids.add(Glass(
        radius: 24,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    k == 's' ? t.hkPlayed(played, run.mock ? 1 : 2) : '',
                    style: F.s(13, w: FontWeight.w700, c: p.soft),
                  ),
                ),
                if (!run.mock && ph != _Ph.speak) ...[
                  GhostBtn(
                    t.hkSlow,
                    fontSize: 13,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    onTap: canPlay ? () => _play(slow: true) : null,
                  ),
                  const SizedBox(width: 8),
                  GhostBtn(
                    t.hkPlay,
                    fontSize: 13,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    lead: Icon2(I.speaker, size: 15, color: p.fg),
                    onTap: canPlay ? () => _play() : null,
                  ),
                ],
              ],
            ),
            if (visible) ...[
              const SizedBox(height: 12),
              if (task.said != null && result)
                _MarkedText(it: it, ok: task.said!.ok)
              else
                Text(it.zh, locale: const Locale('zh', 'CN'), style: F.s(k == 's' ? 19 : 23, family: F.zh, w: FontWeight.w600, c: p.fg, h: 1.6)),
              const SizedBox(height: 6),
              Text(it.py, style: F.s(13.5, c: p.soft, h: 1.45)),
            ] else if (!run.mock && ph != _Ph.speak) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(onPressed: () => setState(() => showText = true), child: Text(t.hkShowText, style: F.s(14, w: FontWeight.w700, c: th.acc))),
              ),
            ],
          ],
        ),
      ));
    } else if (k == 'p' || k == 'g') {
      // a picture: one sentence about it; a story: three or four pictures left to right (the model once marked)
      final pics = it.img.split(' ').where((x) => x.isNotEmpty).toList();
      kids.add(Glass(
        radius: 24,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (pics.length == 1)
              SizedBox(height: 180, child: SceneImg(it.img, color: p.fg))
            else
              Row(
                children: [
                  for (final (n, x) in pics.indexed) ...[
                    if (n > 0) const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        children: [
                          AspectRatio(
                            aspectRatio: 1,
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: p.line)),
                              child: SceneImg(x, color: p.fg),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text('${n + 1}', style: F.s(12, w: FontWeight.w800, c: p.soft)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            if (result) ...[
              const SizedBox(height: 12),
              Text(it.zh, locale: const Locale('zh', 'CN'), style: F.s(20, family: F.zh, w: FontWeight.w600, c: p.fg, h: 1.5)),
              const SizedBox(height: 4),
              Text(it.py, style: F.s(13.5, c: p.soft, h: 1.4)),
            ],
          ],
        ),
      ));
    } else if (k == 't') {
      kids.add(Glass(
        radius: 24,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (result && task.said != null)
              _MarkedText(it: it, ok: task.said!.ok, size: 21)
            else if (live != null)
              _MarkedText(it: it, ok: live!.ok, size: 21, live: true)
            else
              Text(it.zh, locale: const Locale('zh', 'CN'), style: F.s(21, family: F.zh, w: FontWeight.w600, c: p.fg, h: 1.75)),
            if (showPy || result) ...[const SizedBox(height: 10), Text(it.py, style: F.s(13.5, c: p.soft, h: 1.45))],
            if (!run.mock && !result)
              Align(
                alignment: Alignment.centerLeft,
                child: _PyChip(on: showPy, onTap: () => setState(() => showPy = !showPy)),
              ),
          ],
        ),
      ));
    } else {
      // a question: its text (pinyin at Dasar), the study language in practice, the keywords
      kids.add(Glass(
        radius: 24,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Seal('师', size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(it.zh, locale: const Locale('zh', 'CN'), style: F.s(20, family: F.zh, w: FontWeight.w600, c: p.fg, h: 1.5)),
                      if (it.lv <= 2 || showPy || result) ...[const SizedBox(height: 4), Text(it.py, style: F.s(13.5, c: p.soft, h: 1.4))],
                      if (!run.mock || result) ...[const SizedBox(height: 6), Text(it.trIn(app.lang), style: F.s(13.5, c: p.mute, h: 1.4))],
                    ],
                  ),
                ),
                IgnorePointer(ignoring: busy, child: Opacity(opacity: busy ? .4 : 1, child: Spk(it.zh, size: 30))),
              ],
            ),
            if (it.lv > 1 && !showPy && !result)
              Align(
                alignment: Alignment.centerLeft,
                child: _PyChip(on: false, onTap: () => setState(() => showPy = true)),
              ),
          ],
        ),
      ));
    }

    // ---- keywords (a retell after listening, a question always)
    if ((k == 's' && (ph == _Ph.speak || result)) || k == 'q') {
      final said = task.talk?.hit ?? [for (final w in it.kw) if (partial.isNotEmpty && saysWord(partial, w, app.sounds)) w];
      kids.addAll([
        const SizedBox(height: 14),
        Text(
          k == 'q' ? t.hkKwQ : t.hkKw,
          style: F.s(13, w: FontWeight.w700, c: p.soft),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final w in it.kw) _KwChip(w, said.contains(w))]),
      ]);
    }

    // ---- what is being heard
    if (ph == _Ph.speak && partial.isNotEmpty && k != 't') {
      kids.addAll([
        const SizedBox(height: 14),
        Text(t.hkHeard, style: F.s(12.5, w: FontWeight.w700, c: p.mute)),
        const SizedBox(height: 4),
        Text(partial, locale: const Locale('zh', 'CN'), style: F.s(17, family: F.zh, c: p.fg, h: 1.5)),
      ]);
    }
    if (noListen) kids.addAll([const SizedBox(height: 14), _Note(t.hkNoListen, warn: true)]);

    // ---- the marks (practice)
    if (result) kids.addAll(_marks(context));

    // ---- the bottom: the clock and the main action
    Widget bottom;
    if (ph == _Ph.listen) {
      bottom = run.mock
          ? _Clock(label: t.hkPlay, leftV: _leftV, total: 0)
          : MainBtn(t.hkSpeak, big: true, wide: true, icon: I.mic, onTap: _speak);
    } else if (ph == _Ph.prep) {
      bottom = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Clock(label: t.hkPrep, leftV: _leftV, total: total),
          const SizedBox(height: 10),
          MainBtn(t.hkReady, big: true, wide: true, icon: I.mic, onTap: _speak),
        ],
      );
    } else if (ph == _Ph.speak) {
      bottom = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Clock(label: t.hkLeft, leftV: _leftV, total: total),
          const SizedBox(height: 8),
          BigMic(
            onTap: busy ? () => Native.I.listenStop() : (noListen ? null : _speak),
            busy: busy,
            levelListenable: level,
            seconds: math.max(1, total),
          ),
          Text(busy ? t.hkListening : t.spkTap, textAlign: TextAlign.center, style: F.s(13, c: p.soft)),
          if (noListen) ...[const SizedBox(height: 8), GhostBtn(t.next, wide: true, onTap: () => _mark(const [], 0))],
        ],
      );
    } else {
      // the marks: try again, next
      bottom = Row(
        children: [
          Expanded(child: GhostBtn(t.hkRetry, wide: true, onTap: _retry)),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: MainBtn(t.next, big: true, wide: true, onTap: _next)),
        ],
      );
    }
    return _scroll(kids, bottom: bottom);
  }

  List<Widget> _marks(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final tk = task;
    final out = <Widget>[const SizedBox(height: 16)];
    out.add(Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ScoreRing(tk.score),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.hkHeard, style: F.s(12.5, w: FontWeight.w700, c: p.mute)),
              const SizedBox(height: 2),
              Text(tk.heard.isEmpty ? t.hkNothing : tk.heard, style: F.s(tk.heard.isEmpty ? 14 : 16, family: tk.heard.isEmpty ? F.ui : F.zh, c: p.fg, h: 1.45)),
              if (tk.talk != null) ...[
                const SizedBox(height: 6),
                Text(t.hkSaid(tk.talk!.chars, tk.talk!.cpm), style: F.s(12.5, c: p.soft)),
                Text(t.hkBandN(tk.talk!.band, hkBand(it.lv)), style: F.s(12.5, c: p.soft)),
              ],
            ],
          ),
        ),
      ],
    ));
    if (it.k == 's' || it.k == 't') {
      out.addAll([
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => showTr = !showTr),
            child: Text(t.hkMeaning, style: F.s(14, w: FontWeight.w700, c: th.acc)),
          ),
        ),
        if (showTr && it.trIn(app.lang).isNotEmpty) Text(it.trIn(app.lang), style: F.s(14, c: p.soft, h: 1.45)),
      ]);
    }
    if (it.k == 'r' || it.k == 'x' || it.k == 'a') {
      final tr = it.trIn(app.lang);
      if (tr.isNotEmpty) out.addAll([const SizedBox(height: 10), Text(tr, style: F.s(13.5, c: p.mute, h: 1.4))]);
    }
    return out;
  }

  Widget _practiceEnd(BuildContext context) {
    final p = Th.pal(context);
    final t = app.t;
    final avg = tasks.isEmpty ? 0 : (tasks.fold<int>(0, (a, x) => a + x.score) / tasks.length).round();
    return _scroll(
      [
        const SizedBox(height: 30),
        Center(child: _KindDot(run.k, size: 64)),
        const SizedBox(height: 14),
        Text(hkKindName(run.k), textAlign: TextAlign.center, style: F.s(20, w: FontWeight.w800, c: p.fg)),
        const SizedBox(height: 16),
        Center(child: ScoreRing(avg)),
        const SizedBox(height: 16),
        for (final x in tasks)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Glass(
              radius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(child: Text(x.it.zh, maxLines: 1, overflow: TextOverflow.ellipsis, style: F.s(15, family: F.zh, c: p.fg))),
                  const SizedBox(width: 10),
                  Text('${x.score}', style: F.s(15, w: FontWeight.w800, c: x.score >= 76 ? p.good : (x.score > 50 ? p.gold : p.bad))),
                ],
              ),
            ),
          ),
      ],
      bottom: Row(
        children: [
          Expanded(child: GhostBtn(t.back, wide: true, onTap: () => app.go(app.hkFrom))),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: MainBtn(t.hkRetry, big: true, wide: true, onTap: () {
              final b = app.spkBank;
              if (b != null) _practiceRound(b);
            }),
          ),
        ],
      ),
    );
  }
}

// =================================================================== small pieces
class _Segments extends StatelessWidget {
  final int n, done;
  const _Segments({required this.n, required this.done});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    return Row(
      children: [
        for (var k = 0; k < n; k++) ...[
          if (k > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 5,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                color: k < done ? th.acc : th.p.line,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _KindDot extends StatelessWidget {
  final String k;
  final double size;
  const _KindDot(this.k, {this.size = 36});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: th.acc.withValues(alpha: .16), border: Border.all(color: th.acc.withValues(alpha: .5))),
        child: Text(_kindHan(k), style: F.s(size * .5, family: F.hz, w: FontWeight.w600, c: th.p.fg, h: 1)),
      ),
    );
  }
}

class _KwChip extends StatelessWidget {
  final String w;
  final bool on;
  const _KwChip(this.w, this.on);
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    return AnimatedContainer(
      duration: motion(context, 220),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: on ? p.good.withValues(alpha: .16) : Colors.transparent,
        border: Border.all(color: on ? p.good : p.line, width: on ? 1.4 : 1),
      ),
      child: Text(on ? '$w ✓' : w, style: F.s(16, family: F.zh, w: FontWeight.w600, c: on ? p.fg : p.soft)),
    );
  }
}

/// the text with every hanzi marked: right (the text's colour), missed or wrong (red, underlined); [live] while
/// reading: what is still ahead stays faint (never flashes red ahead of the reader's voice)
class _MarkedText extends StatelessWidget {
  final SpkItem it;
  final List<bool> ok;
  final double size;
  final bool live;
  const _MarkedText({required this.it, required this.ok, this.size = 22, this.live = false});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    final ch = it.zh.runes.map(String.fromCharCode).toList();
    var lastOk = -1;
    for (var k = 0; k < ch.length && k < ok.length; k++) {
      if (ok[k] && isHan(ch[k])) lastOk = k;
    }
    final base = F.s(size, family: F.zh, w: FontWeight.w600, h: 1.75);
    return Text.rich(
      TextSpan(children: [
        for (var k = 0; k < ch.length; k++)
          TextSpan(
            text: ch[k],
            style: base.copyWith(
              color: !isHan(ch[k])
                  ? p.soft
                  : (k < ok.length && ok[k])
                  ? (live ? p.good : p.fg)
                  : (live && (lastOk < 0 || k > lastOk) ? p.mute : p.bad),
              decoration: !live && isHan(ch[k]) && k < ok.length && !ok[k] ? TextDecoration.underline : null,
              decorationColor: p.bad,
            ),
          ),
      ]),
      locale: const Locale('zh', 'CN'),
    );
  }
}

class _Clock extends StatelessWidget {
  final String label;
  final ValueNotifier<int> leftV;
  final int total;
  const _Clock({required this.label, required this.leftV, required this.total});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    String mmss(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
    return RepaintBoundary(
      child: Glass(
        radius: 999,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: F.s(13, c: p.soft)),
            if (total > 0) ...[
              const SizedBox(width: 10),
              ValueListenableBuilder<int>(
                valueListenable: leftV,
                builder: (c, left, _) => Text(mmss(left), style: F.s(16, w: FontWeight.w800, c: left <= 10 ? p.gold : p.fg, feat: F.tab)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// the Pinyin switch under a text: a small pill that shows whether the pinyin is on
class _PyChip extends StatelessWidget {
  final bool on;
  final VoidCallback onTap;
  const _PyChip({required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final p = th.p;
    final label = app.t.hkPinyin;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Press(
        onTap: onTap,
        scale: .95,
        label: label,
        selected: on,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: on ? th.acc : p.line, width: 1.2),
            color: on ? th.acc.withValues(alpha: .14) : null,
          ),
          child: Text(label, style: F.s(13.5, w: FontWeight.w700, c: on ? th.acc : p.soft)),
        ),
      ),
    );
  }
}

class _MockHead extends StatelessWidget {
  final int lv;
  const _MockHead({required this.lv});
  @override
  Widget build(BuildContext context) {
    final t = app.t;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(colors: [Color(0xffa23a2c), Color(0xff5b3f9e)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.hkMockT, style: F.s(12, w: FontWeight.w800, c: Colors.white.withValues(alpha: .85), ls: 1.2)),
          const SizedBox(height: 4),
          Text('HSKK ${hkName(lv)}', style: F.s(25, w: FontWeight.w800, c: Colors.white)),
          const SizedBox(height: 4),
          Text(t.hkMockS(hkMockN(lv), hkMockMin(lv)), style: F.s(14, c: Colors.white.withValues(alpha: .9))),
        ],
      ),
    );
  }
}

// =================================================================== the mock's result
class _HkResult extends StatelessWidget {
  final HkMock mock;
  final void Function(String k) onTrain;
  final VoidCallback onDone;
  const _HkResult({required this.mock, required this.onTrain, required this.onDone});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final parts = mock.partScores();
    final total = mock.total();
    final weak = parts.entries.isEmpty ? null : parts.entries.reduce((a, b) => b.value < a.value ? b : a);
    final hist = [for (final m in app.spkLog.mocks) if (m[1] == mock.lv) (m[2] as num).toInt()];
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              Row(
                children: [
                  Transform.rotate(
                    angle: -.05,
                    child: Container(
                      width: 78,
                      height: 78,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Pal.sealRedA, Pal.sealRedB],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('$total', style: F.s(32, w: FontWeight.w800, c: Pal.sealInk, h: 1)),
                          Text('/100', style: F.s(11, w: FontWeight.w700, c: Pal.sealInk)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(header: true, child: Text(t.hkResult, style: F.s(19, w: FontWeight.w800, c: p.fg))),
                        const SizedBox(height: 3),
                        Text(total >= 60 ? t.hkAbove : t.hkBelow, style: F.s(14, w: FontWeight.w700, c: total >= 60 ? p.good : p.soft)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              for (final e in parts.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Glass(
                    radius: 18,
                    padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            _KindDot(e.key, size: 26),
                            const SizedBox(width: 10),
                            Expanded(child: Text(hkKindName(e.key), style: F.s(14.5, w: FontWeight.w700, c: p.fg))),
                            Text('${e.value}', style: F.s(18, w: FontWeight.w800, c: e.value >= 60 ? p.good : p.gold)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(value: e.value / 100, minHeight: 6, backgroundColor: p.line, color: e.value >= 60 ? p.good : p.gold),
                        ),
                      ],
                    ),
                  ),
                ),
              if (weak != null) ...[
                const SizedBox(height: 6),
                _Note(t.hkWeak(hkKindShort(weak.key))),
                const SizedBox(height: 8),
                GhostBtn(t.hkTrain, wide: true, onTap: () => onTrain(weak.key)),
              ],
              const SizedBox(height: 16),
              Text(
                t.hkHeard,
                style: F.s(13, w: FontWeight.w700, c: p.soft),
              ),
              const SizedBox(height: 8),
              for (final x in mock.tasks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Glass(
                    radius: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: x.said != null
                                  ? _MarkedText(it: x.it, ok: x.said!.ok, size: 15)
                                  : Text(x.it.zh, maxLines: 2, overflow: TextOverflow.ellipsis, style: F.s(13, family: F.zh, c: p.mute, h: 1.4)),
                            ),
                            const SizedBox(width: 10),
                            Text('${x.score}', style: F.s(16, w: FontWeight.w800, c: x.score >= 60 ? p.good : p.gold)),
                          ],
                        ),
                        if (x.said == null) ...[
                          const SizedBox(height: 4),
                          Text(x.heard.isEmpty ? t.hkNothing : x.heard, maxLines: 4, overflow: TextOverflow.ellipsis, style: F.s(14.5, family: x.heard.isEmpty ? F.ui : F.zh, c: x.heard.isEmpty ? p.mute : p.fg, h: 1.45)),
                        ],
                      ],
                    ),
                  ),
                ),
              if (hist.length > 1) ...[
                const SizedBox(height: 10),
                Text(
                  t.hkHist,
                  style: F.s(20, family: F.news, w: FontWeight.w500, c: p.fg),
                ),
                const SizedBox(height: 6),
                Text(hist.reversed.take(8).join(' · '), style: F.s(14, w: FontWeight.w700, c: p.soft, feat: F.tab)),
              ],
              const SizedBox(height: 10),
              Text(t.hkNote, style: F.s(12, c: p.mute, h: 1.4)),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.paddingOf(context).bottom + 14),
          child: MainBtn(app.t.tourDone, big: true, wide: true, onTap: onDone),
        ),
      ],
    );
  }
}

