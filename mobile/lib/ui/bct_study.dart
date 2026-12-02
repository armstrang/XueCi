/// BCT study (v1.12): the business words as a path like HSK's: the list, cards and a quiz, for BCT A or B.
/// Extra practice only: progress is kept in `xc_bct` (app/bct_prog.dart) and never changes the realm or the plan.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/bct_engine.dart';
import '../app/speech.dart' show SpeakResult;
import '../data/bct.dart';
import '../data/pinyin.dart';
import 'bct_stats.dart';
import 'bct_words.dart';
import 'focus.dart';
import 'glass.dart';
import 'home.dart' show HomeHeader;
import 'icons.dart';
import 'run_view.dart' show CardFlip, CardSwipe, OptBtn, qtIcon;
import 'splash.dart';
import 'theme.dart';
import 'widgets.dart';
import 'word_ui.dart';
import 'write_sheet.dart' show WriteBtn;

@visibleForTesting
int? bctStudySeed;

/// the HSK | BCT switch at the top of Home and of the BCT screen
class StudyPick extends StatelessWidget {
  final bool bct;
  const StudyPick({super.key, required this.bct});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final dur = motion(context, 220);
    Widget seg(String label, bool on, VoidCallback f) => Press(
      onTap: on ? () {} : f,
      scale: .95,
      selected: on,
      label: label,
      child: AnimatedContainer(
        duration: dur,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: on ? th.acc.withValues(alpha: .2) : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: F.s(13.5, w: FontWeight.w800, c: p.fg),
        ),
      ),
    );
    return ValueListenableBuilder<bool>(
      valueListenable: splashPlaying,
      builder: (_, playing, child) => Visibility(
        visible: !playing,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: child!,
      ),
      child: Glass(
        frost: true,
        radius: 999,
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            seg('HSK', !bct, () => app.setStudy('hsk')),
            seg('BCT', bct, () => app.setStudy('bct')),
          ],
        ),
      ),
    );
  }
}

class BctStudyScreen extends StatefulWidget {
  const BctStudyScreen({super.key});
  @override
  State<BctStudyScreen> createState() => _BctStudyState();
}

class _BctStudyState extends State<BctStudyScreen> {
  final _scroll = ScrollController();
  int _top = app.scrollTop;
  String mode = 'home'; // home | cards | quiz | done
  List<BctW> deck = [];
  int i = 0, right = 0, combo = 0;
  BctCardCheck? _cardCheck;
  String? _cardResult;
  bool _cardHeard = false;
  List<num>? _cardPrevProg;
  final Set<String> _requeued = {};
  List<BctQuizItem> qs = [];
  String kind = 'cards';
  BctQuizKind? _quizKind;
  final _rnd = math.Random(bctStudySeed);
  Timer? _listenAuto;

  @override
  void initState() {
    super.initState();
    app.backHook = _back;
    if (app.lm.bct == null) {
      app.ensureBct().then((_) {
        if (mounted) setState(() {});
      });
    }
    // a new rank is told once (the first time only the rank is noted)
    final r = app.bctInfo.rank, seen = app.note['bctr'];
    if (seen is! num || seen != r) {
      app.note['bctr'] = r;
      app.saveNote();
      if (seen is num && r > seen) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => app.toast(app.t.brUp(rankMeaning(r)), 3200),
        );
      }
    }
  }

  @override
  void dispose() {
    _listenAuto?.cancel();
    _scroll.dispose();
    if (app.backHook == _back) app.backHook = null;
    super.dispose();
  }

  String _beforeWords = 'home';

  void _openWords() {
    _beforeWords = mode;
    setState(() => mode = 'words');
  }

  bool _back() {
    _listenAuto?.cancel();
    if (mode == 'words') {
      setState(() => mode = _beforeWords);
      return true;
    }
    if (mode != 'home') {
      setState(() => mode = 'home');
      return true;
    }
    return false;
  }

  String _m(BctW w) => BctEngine.meaningOf(w, app.lang);
  String _id(BctW w) => w.h;
  List<BctW> get _words => app.lm.bct?.wordsOf(app.bctBook) ?? const [];

  void _prefetchBct() {
    if (!app.ttsOK) return;
    final clips = <({String text, String? pinyin})>[];
    if (mode == 'cards' && deck.isNotEmpty) {
      final end = math.min(deck.length, i + 3);
      for (var j = i; j < end && clips.length < 4; j++) {
        final w = deck[j];
        clips.add((text: w.h, pinyin: w.p));
        if (j == i && w.z != null && w.z!.isNotEmpty) {
          clips.add((text: w.z!, pinyin: null));
        }
      }
    } else if (mode == 'quiz' && qs.isNotEmpty) {
      final end = math.min(qs.length, i + 3);
      for (var j = i; j < end && clips.length < 4; j++) {
        final w = qs[j].w;
        clips.add((text: w.h, pinyin: w.p));
      }
    }
    if (clips.isNotEmpty) app.prefetchSpeech(clips);
  }

  void _recordCombo(bool ok) {
    if (ok) {
      combo++;
      final milestone = combo >= 3 && (combo == 3 || combo == 5 || combo % 5 == 0);
      app.playSfx(milestone ? 'combo' : 'ok');
    } else {
      combo = 0;
    }
  }

  void _startCards() =>
      _openCards(BctEngine.pickDeck(_words, app.bprog, _rnd, count: 12), 'cards');

  void _startReview() =>
      _openCards(BctEngine.reviewDeck(_words, app.bprog), 'review');

  void _openCards(List<BctW> words, String type) {
    deck = words;
    i = 0;
    right = 0;
    combo = 0;
    _resetCard();
    _requeued.clear();
    kind = type;
    setState(() => mode = deck.isEmpty ? 'home' : 'cards');
    _prefetchBct();
  }

  List<BctQuizKind> get _available => [
    BctQuizKind.meaning,
    BctQuizKind.recall,
    if (app.ttsOK) BctQuizKind.listen,
    if (_words.any((w) => BctEngine.supports(w, BctQuizKind.tone, app.lang)))
      BctQuizKind.tone,
    if (_words.any((w) => BctEngine.supports(w, BctQuizKind.sentence, app.lang)))
      BctQuizKind.sentence,
    if (app.canListen) BctQuizKind.speak,
  ];

  void _scheduleQuizListen() {
    _listenAuto?.cancel();
    if (mode != 'quiz' || i >= qs.length || !app.ttsOK) return;
    final q = qs[i];
    if (q.kind == BctQuizKind.listen && q.pick == null) {
      _listenAuto = Timer(const Duration(milliseconds: 250), () {
        if (mounted && mode == 'quiz' && i < qs.length && qs[i] == q && q.pick == null) {
          speak(q.w.h, pinyin: q.w.p);
        }
      });
    }
  }

  void _startQuiz() {
    final available = _available;
    final selected = _quizKind;
    final modes = selected != null && available.contains(selected)
        ? [selected]
        : available;
    qs = BctEngine.buildQuiz(
      words: _words,
      modes: modes,
      prog: app.bprog,
      lang: app.lang,
      rnd: _rnd,
      count: 10,
    );
    i = 0;
    right = 0;
    combo = 0;
    kind = 'quiz';
    setState(() => mode = qs.isEmpty ? 'home' : 'quiz');
    _prefetchBct();
    _scheduleQuizListen();
  }

  String _label(BctQuizKind? kind) => switch (kind) {
    null => app.t.bsMixed,
    BctQuizKind.meaning => app.t.tMean,
    BctQuizKind.recall => app.t.tHz,
    BctQuizKind.listen => app.t.tListen,
    BctQuizKind.tone => app.t.tTone,
    BctQuizKind.sentence => app.t.tCloze,
    BctQuizKind.speak => app.t.tSpeak,
  };

  String _icon(BctQuizKind? kind) => switch (kind) {
    BctQuizKind.recall => 'f',
    BctQuizKind.listen => 'l',
    BctQuizKind.tone => 's',
    BctQuizKind.sentence => 'c',
    BctQuizKind.speak => 'u',
    _ => 'm',
  };

  Widget _quizPicker(Th th) => Press(
    label: '${app.t.qTypeL}: ${_label(_quizKind)}',
    onTap: () async {
      app.menuOpen = true;
      app.changed();
      try {
        final result = await openMenu<(BctQuizKind?,)>(
          context,
          (menu) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final type in [null, ..._available])
                  Press(
                    label: _label(type),
                    selected: type == _quizKind,
                    scale: .97,
                    onTap: () => Navigator.pop(menu, (type,)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        color: type == _quizKind ? Th.of(menu).acc.withValues(alpha: .14) : null,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 34,
                            child: Center(
                              child: qtIcon(
                                _icon(type),
                                type == _quizKind ? Th.of(menu).acc : th.p.fg,
                                size: 22,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _label(type),
                              style: F.s(14.5, w: type == _quizKind ? FontWeight.w800 : FontWeight.w600, c: th.p.fg),
                            ),
                          ),
                          if (type == _quizKind) Icon2(I.check, size: 16, color: Th.of(menu).acc),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
        if (mounted && result != null && result.$1 != _quizKind) {
          _quizKind = result.$1;
          _startQuiz();
        }
      } finally {
        app.menuOpen = false;
        app.changed();
      }
    },
    child: Glass(
      radius: 22,
      width: 58,
      height: 44,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          qtIcon(_icon(_quizKind), th.p.fg),
          const SizedBox(width: 2),
          Icon2(I.chev, size: 12, color: th.p.mute),
        ],
      ),
    ),
  );

  void _resetCard() {
    _cardCheck = null;
    _cardResult = null;
    _cardHeard = false;
    _cardPrevProg = null;
  }

  void _claimCard(BctW word) {
    final seen = app.bprog.seen(_id(word));
    if (_rnd.nextDouble() < (seen ? .35 : .65)) {
      final check = BctEngine.buildCardCheck(
        word: word,
        pool: _words,
        lang: app.lang,
        heard: _cardHeard,
        rnd: _rnd,
      );
      if (check != null) {
        setState(() => _cardCheck = check);
        return;
      }
    }
    _cardAnswer('trust');
  }

  void _cardAnswer(String result) {
    if (_cardResult != null) return;
    final word = deck[i];
    final id = _id(word);
    final ok = result == 'ok' || result == 'trust';
    _cardPrevProg = app.bprog.j[id] == null ? null : List<num>.of(app.bprog.j[id]!);
    app.bprog.answer(id, ok, verified: result != 'trust');
    app.runner.studied();
    _recordCombo(ok);
    setState(() {
      _cardResult = result;
      if (ok) {
        right++;
      } else if (_requeued.add(id)) {
        deck.insert(math.min(i + 5, deck.length), word);
      }
    });
  }

  void _cardOops() {
    if (_cardResult != 'trust') return;
    final word = deck[i];
    final id = _id(word);
    app.bprog.undoToMiss(id, _cardPrevProg);
    app.runner.studied();
    combo = 0;
    setState(() {
      _cardResult = 'over';
      if (right > 0) right--;
      if (_requeued.add(id)) {
        deck.insert(math.min(i + 5, deck.length), word);
      }
    });
  }

  void _cardNext() {
    final finished = i + 1 >= deck.length;
    setState(() {
      if (finished) {
        mode = 'done';
      } else {
        i++;
        _resetCard();
      }
    });
    if (finished) {
      app.playSfx('done');
    } else {
      _prefetchBct();
    }
  }

  void _quizPick(int k) {
    final q = qs[i];
    if (q.pick != null) return;
    final ok = k == q.ans;
    app.bprog.answer(_id(q.w), ok);
    app.runner.studied();
    _recordCombo(ok);
    if (ok) right++;
    setState(() => q.pick = k);
  }

  void _quizSpoken(SpeakResult r) {
    final q = qs[i];
    if (q.pick != null) return;
    final ok = r.all || speakScore(r, q.w.h) >= 75;
    app.bprog.answer(_id(q.w), ok);
    app.runner.studied();
    _recordCombo(ok);
    if (ok) right++;
    setState(() => q.pick = ok ? 0 : -1);
  }

  void _quizNext() {
    if (i + 1 >= qs.length) {
      setState(() => mode = 'done');
      app.playSfx('done');
    } else {
      setState(() => i++);
      _prefetchBct();
      _scheduleQuizListen();
    }
  }

  Widget _toneHz(BctW w, Pal p, {required double size}) {
    final syls = BctEngine.splitSyllables(w);
    final chars = w.h.runes.map(String.fromCharCode).toList();
    if (syls.length != chars.length) {
      return Text(
        w.h,
        locale: const Locale('zh', 'CN'),
        style: F.s(size, family: F.hz, w: FontWeight.w900, c: p.fg, h: 1.05),
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          for (var k = 0; k < chars.length; k++)
            TextSpan(text: chars[k], style: TextStyle(color: p.t(tone(syls[k])))),
        ],
      ),
      locale: const Locale('zh', 'CN'),
      style: F.s(size, family: F.hz, w: FontWeight.w900, h: 1.05),
    );
  }

  Widget _tonePy(BctW w, Pal p, {double size = 16}) {
    final syls = BctEngine.splitSyllables(w);
    if (syls.isEmpty) {
      return Text(w.p, style: F.s(size, w: FontWeight.w700, c: p.soft));
    }
    return Text.rich(
      TextSpan(
        children: [
          for (var k = 0; k < syls.length; k++) ...[
            if (k > 0) const TextSpan(text: ' '),
            TextSpan(text: syls[k], style: TextStyle(color: p.t(tone(syls[k])))),
          ],
        ],
      ),
      style: F.s(size, w: FontWeight.w700),
    );
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    app.backHook = _back;
    if (_top != app.scrollTop) {
      _top = app.scrollTop;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(0, duration: motion(context, 280), curve: Curves.easeOutCubic);
        }
      });
    }
    if (mode == 'words') {
      return BctWordsPage(app.bctBook, onBack: _back);
    }
    final bottom = MediaQuery.paddingOf(context).bottom + 98;
    Widget body = switch (mode) {
      'cards' => _cards(th),
      'quiz' => _quiz(th),
      'done' => _done(th),
      _ => _home(th),
    };
    return SingleChildScrollView(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 10,
        16,
        bottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (mode == 'home') ...[
                const HomeHeader(short: false),
                const SizedBox(height: 16),
                Rise(
                  1,
                  child: Semantics(
                    header: true,
                    child: Text(
                      t.bsTitle,
                      style: F.s(28, w: FontWeight.w800, c: p.fg, ls: -.5),
                    ),
                  ),
                ),
              ] else
                Capsule(
                  title: mode == 'cards'
                      ? t.card
                      : t.bsBook(app.bctBook.toUpperCase()),
                  lead: [
                    if (mode == 'quiz') _quizPicker(th),
                    if (mode == 'cards')
                      Glass(
                        radius: 999,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        child: Text(
                          t.bsBook(app.bctBook.toUpperCase()),
                          style: F.s(15, w: FontWeight.w800, c: th.acc),
                        ),
                      ),
                  ],
                  onBack: () {
                    _listenAuto?.cancel();
                    setState(() => mode = 'home');
                  },
                ),
              const SizedBox(height: 14),
              if (mode == 'home')
                Rise(2, child: body)
              else
                AnimatedSwitcher(
                  duration: motion(context, 200),
                  reverseDuration: Duration.zero,
                  layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
                  child: KeyedSubtree(
                    key: ValueKey('$mode:$i:${qs.length}:${deck.length}'),
                    child: body,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ home
  Widget _reviewSchedule(Th th) {
    final t = app.t;
    final ids = _words.map(_id).toSet();
    final now = app.lm.now();
    final ready = ids
        .where((id) => (app.bprog.reviewAt(id) ?? double.infinity) <= now)
        .length;
    final counts = app.bprog.reviewDays(ids);
    final n = app.fmt(ready);
    final highest = counts.fold<int>(0, math.max);
    final p = th.p;
    return Glass(
      radius: 22,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.bsSchedT,
            style: F.s(16, w: FontWeight.w800, c: p.fg),
          ),
          const SizedBox(height: 8),
          Text(
            '${t.bsReadyNow} · $n',
            style: F.s(13, c: p.soft),
          ),
          const SizedBox(height: 6),
          if (highest > 0) ...[
            Text(
              '${t.bsScheduled} · ${t.bsToday} ${app.fmt(counts[0])} · ${t.bsTomorrow} ${app.fmt(counts[1])}',
              style: F.s(12.5, c: p.soft),
            ),
            const SizedBox(height: 8),
          ],
          if (highest == 0)
            Text(t.bsSchedEmpty, style: F.s(12.5, c: p.mute))
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (day, count) in counts.indexed)
                  Expanded(
                    child: Semantics(
                      label:
                          '${day == 0
                              ? t.bsToday
                              : day == 1
                              ? t.bsTomorrow
                              : '+$day'} · $count',
                      child: Column(
                        children: [
                          Text(app.fmt(count), style: F.s(11, c: p.soft, feat: F.tab)),
                          const SizedBox(height: 4),
                          Container(
                            width: 10,
                            height: count == 0 ? 2 : 4 + 40 * count / highest,
                            decoration: BoxDecoration(
                              color: count == 0 ? p.line : th.acc,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            day == 0 ? '0' : '+$day',
                            style: F.s(11, c: p.mute, feat: F.tab),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          if (ready > 0) ...[
            const SizedBox(height: 12),
            MainBtn(t.bsReviewN(n), wide: true, radius: 16, onTap: _startReview),
          ],
        ],
      ),
    );
  }

  Widget _home(Th th) {
    final p = th.p;
    final t = app.t;
    final ws = _words;
    Widget book(String b) {
      final on = app.bctBook == b;
      final n = app.lm.bct?.wordsOf(b).length ?? 0;
      return Expanded(
        child: Press(
          onTap: () => setState(() => app.bctBook = b),
          scale: .96,
          selected: on,
          label: '${t.bsBook(b.toUpperCase())}, ${t.bwCount(app.fmt(n))}',
          child: Tile(
            radius: 20,
            color: on ? th.acc.withValues(alpha: .14) : null,
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                Text(
                  t.bsBook(b.toUpperCase()),
                  style: F.s(17, w: FontWeight.w800, c: on ? th.acc : p.fg),
                ),
                Text(t.bwCount(app.fmt(n)), style: F.s(12.5, c: p.soft)),
              ],
            ),
          ),
        ),
      );
    }

    Widget tile(String label, Widget icon, VoidCallback f) => Expanded(
      child: Press(
        onTap: ws.isEmpty ? () {} : f,
        label: label,
        child: Glass(
          radius: 22,
          height: 74,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: F.s(13, w: FontWeight.w800, c: p.fg),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.bsSub, style: F.s(14, c: p.soft, h: 1.4)),
            const SizedBox(height: 14),
            Row(children: [book('a'), const SizedBox(width: 10), book('b')]),
            const SizedBox(height: 14),
            const BctRankCard(),
            const SizedBox(height: 14),
            _reviewSchedule(th),
            const SizedBox(height: 14),
          ],
        ),
        Column(
          children: [
            Row(
              children: [
                tile(
                  t.list,
                  Icon2(I.list, size: 22, color: th.acc, width: 1.9),
                  _openWords,
                ),
                const SizedBox(width: 10),
                tile(
                  t.card,
                  Icon2(I.cards, size: 22, color: th.acc, width: 1.9),
                  _startCards,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                tile(
                  t.quiz,
                  Icon2(I.quiz, size: 22, color: th.acc, width: 1.9),
                  _startQuiz,
                ),
                const SizedBox(width: 10),
                tile(
                  t.gram,
                  MediaQuery.withNoTextScaling(
                    child: Text(
                      '语',
                      locale: const Locale('zh', 'CN'),
                      style: F.s(
                        21,
                        w: FontWeight.w800,
                        c: th.acc,
                        family: F.zh,
                        h: 1.05,
                      ),
                    ),
                  ),
                  () {
                    app.gramBook = 'bct';
                    app.go('grammar');
                  },
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  // ------------------------------------------------------------ cards
  Widget _count(Th th, int n, int total) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: StackBar([(total == 0 ? 0.0 : (n / total).clamp(0.0, 1.0), th.acc)], height: 6),
            ),
            const SizedBox(width: 10),
            Text(
              '${n + 1}/$total',
              style: F.s(13, w: FontWeight.w700, c: th.p.soft, feat: F.tab),
            ),
          ],
        ),
        if (combo >= 2)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: ComboPill(combo),
            ),
          ),
      ],
    ),
  );

  Widget _cards(Th th) {
    final p = th.p;
    final t = app.t;
    final word = deck[i];
    final result = _cardResult;
    final check = _cardCheck;
    final mq = MediaQuery.of(context);
    final height = result == null && check != null
        ? 228.0
        : (mq.size.height -
                  mq.padding.vertical -
                  365 -
                  80 * (mq.textScaler.scale(1) - 1).clamp(0, 1))
              .clamp(218.0, 520.0);
    final message = switch (result) {
      'ok' => t.resOk,
      'over' => t.resOver,
      'no' => t.resNo,
      _ => t.resTrust,
    };
    final color = switch (result) {
      'ok' => p.good,
      'over' => p.bad,
      _ => p.soft,
    };
    final frontFace = Glass(
      solid: true,
      radius: 32,
      padding: const EdgeInsets.all(22),
      child: Stack(
        children: [
          if (!app.bprog.seen(_id(word)))
            Align(
              alignment: Alignment.topRight,
              child: Text(
                t.newWord,
                style: F.s(12.5, w: FontWeight.w800, c: th.acc),
              ),
            ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    word.h,
                    locale: const Locale('zh', 'CN'),
                    style: F.s(
                      word.h.length > 2 ? 82 : 120,
                      family: F.hz,
                      w: FontWeight.w900,
                      h: 1,
                      c: p.fg,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Spk(
                  word.h,
                  pinyin: word.p,
                  size: 46,
                  onSpoken: () => _cardHeard = true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final backFace = Glass(
      solid: true,
      radius: 32,
      padding: const EdgeInsets.all(22),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _toneHz(word, p, size: 52),
                  _tonePy(word, p, size: 16),
                  Spk(word.h, pinyin: word.p, size: 34),
                  PhraseMic(
                    target: word.h,
                    pinyin: word.p,
                    translation: _m(word),
                    sentence: false,
                    size: 34,
                  ),
                  WriteBtn(word.h, pinyin: word.p, meaning: _m(word), size: 34),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _m(word),
                style: F.s(20, w: FontWeight.w800, c: p.fg),
              ),
              if (word.z != null) ...[
                const SizedBox(height: 10),
                Divider(height: 1, color: p.line),
                const SizedBox(height: 12),
                BctExample(word, small: true),
              ],
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _count(th, i, deck.length),
        AnimatedContainer(
          duration: motion(context, 260),
          curve: Curves.easeOutCubic,
          height: height,
          child: CardSwipe(
            enabled: result == null && check == null,
            onLeft: () => _cardAnswer('no'),
            onRight: () => _claimCard(word),
            child: CardFlip(
              on: result != null,
              front: frontFace,
              back: backFace,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (result != null) ...[
          Semantics(
            liveRegion: true,
            child: Glass(
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              color: color.withValues(alpha: .10),
              child: Rich(
                message,
                style: F.s(13.5, w: FontWeight.w700, c: color),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (result == 'trust') ...[
                Expanded(
                  child: GhostBtn(
                    t.oops,
                    wide: true,
                    big: true,
                    onTap: _cardOops,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: MainBtn(t.next, wide: true, big: true, onTap: _cardNext),
              ),
            ],
          ),
        ] else if (check != null)
          Glass(
            radius: 22,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  check.kind == BctQuizKind.tone ? t.chkTone : t.chkMean,
                  textAlign: TextAlign.center,
                  style: F.s(13, w: FontWeight.w800, c: th.acc),
                ),
                for (final (index, option) in check.opts.indexed) ...[
                  const SizedBox(height: 8),
                  OptBtn(
                    n: index + 1,
                    label: Text(
                      option,
                      style: F.s(15, w: FontWeight.w600, c: p.fg),
                    ),
                    onTap: () =>
                        _cardAnswer(index == check.ans ? 'ok' : 'over'),
                  ),
                ],
              ],
            ),
          )
        else ...[
          Text(
            t.fcHint,
            textAlign: TextAlign.center,
            style: F.s(15, c: p.soft, h: 1.35),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: GhostBtn(
                  t.fcDont,
                  wide: true,
                  big: true,
                  onTap: () => _cardAnswer('no'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MainBtn(
                  t.fcKnow,
                  wide: true,
                  big: true,
                  onTap: () => _claimCard(word),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // ------------------------------------------------------------ quiz
  Widget _quiz(Th th) {
    final p = th.p;
    final t = app.t;
    final q = qs[i];
    final done = q.pick != null;
    final tile =
        q.opts.length == 4 &&
        q.kind != BctQuizKind.meaning &&
        q.kind != BctQuizKind.sentence;
    Widget opt(int index) => OptBtn(
      key: ValueKey('bct-quiz-option-$index'),
      n: index + 1,
      tile: tile,
      label: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: tile ? Alignment.center : Alignment.centerLeft,
        child: Text(
          q.opts[index],
          textAlign: tile ? TextAlign.center : TextAlign.start,
          locale: q.kind == BctQuizKind.meaning || q.kind == BctQuizKind.tone
              ? null
              : const Locale('zh', 'CN'),
          style: F.s(
            tile ? 22 : 16,
            family: q.kind == BctQuizKind.meaning || q.kind == BctQuizKind.tone
                ? F.ui
                : F.hz,
            w: FontWeight.w700,
            c: p.fg,
          ),
        ),
      ),
      state: !done
          ? null
          : index == q.ans
          ? true
          : index == q.pick
          ? false
          : null,
      picked: done && index == q.pick,
      onTap: done ? null : () => _quizPick(index),
    );
    if (q.kind == BctQuizKind.speak) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _count(th, i, qs.length),
          SpeakArea(
            key: ValueKey('bct-spk-$i-${q.w.h}'),
            target: q.w.h,
            pinyin: q.w.p,
            onResult: _quizSpoken,
            top: (c, res, busy, heard) => Glass(
              solid: true,
              radius: 32,
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 196),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(t.qSpeak, textAlign: TextAlign.center, style: F.s(13, w: FontWeight.w700, c: p.mute)),
                    const SizedBox(height: 10),
                    SpokenText(q.w.h, res?.ok, size: q.w.h.length > 3 ? 38 : 48),
                    const SizedBox(height: 6),
                    _tonePy(q.w, p, size: 16),
                    const SizedBox(height: 4),
                    Text(_m(q.w), textAlign: TextAlign.center, style: F.s(15, c: p.soft)),
                    if (busy) ...[
                      const SizedBox(height: 12),
                      Text(
                        heard.isEmpty ? t.spkListening : heard,
                        textAlign: TextAlign.center,
                        style: F.s(
                          heard.isEmpty ? 15 : 20,
                          w: FontWeight.w700,
                          c: p.soft,
                          family: heard.isEmpty ? F.ui : F.zh,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            after: done
                ? MainBtn(
                    t.bsNext,
                    wide: true,
                    radius: 16,
                    big: true,
                    onTap: _quizNext,
                  )
                : null,
          ),
        ],
      );
    }
    final prompt = switch (q.kind) {
      BctQuizKind.meaning => t.bsQM,
      BctQuizKind.recall => t.bsQH,
      BctQuizKind.listen => t.listen,
      BctQuizKind.tone => t.qTone,
      BctQuizKind.sentence => t.tCloze,
      BctQuizKind.speak => t.qSpeak,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _count(th, i, qs.length),
        Glass(
          solid: true,
          radius: 32,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
          child: Column(
            children: [
              Text(
                prompt,
                style: F.s(13, w: FontWeight.w700, c: p.mute),
              ),
              const SizedBox(height: 10),
              if (q.kind == BctQuizKind.meaning || q.kind == BctQuizKind.tone) ...[
                if (done)
                  _toneHz(q.w, p, size: 39)
                else
                  Text(
                    q.w.h,
                    textAlign: TextAlign.center,
                    locale: const Locale('zh', 'CN'),
                    style: F.s(39, family: F.hz, c: p.fg),
                  ),
                if (q.kind == BctQuizKind.meaning || done) _tonePy(q.w, p, size: 16),
                if (q.kind == BctQuizKind.meaning || done)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Spk(q.w.h, pinyin: q.w.p, size: 36),
                  ),
              ] else if (q.kind == BctQuizKind.listen)
                Spk(q.w.h, pinyin: q.w.p, size: 54)
              else ...[
                if (q.kind == BctQuizKind.sentence) ...[
                  Text(
                    q.w.z!.replaceAll(q.w.h, '＿＿'),
                    textAlign: TextAlign.center,
                    locale: const Locale('zh', 'CN'),
                    style: F.s(22, family: F.zh, c: p.fg, h: 1.45),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  _m(q.w),
                  textAlign: TextAlign.center,
                  style: F.s(19, c: p.fg),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (tile) ...[
          for (var k = 0; k < q.opts.length; k += 2) ...[
            Row(
              children: [
                Expanded(child: opt(k)),
                const SizedBox(width: 10),
                if (k + 1 < q.opts.length) Expanded(child: opt(k + 1)) else const Expanded(child: SizedBox()),
              ],
            ),
            const SizedBox(height: 10),
          ],
        ] else
          for (var k = 0; k < q.opts.length; k++) ...[
            opt(k),
            const SizedBox(height: 10),
          ],
        if (done) ...[
          if (app.canSpeak() && q.kind != BctQuizKind.meaning && q.kind != BctQuizKind.tone)
            Center(
              child: TextButton.icon(
                onPressed: () => speak(q.w.h, pinyin: q.w.p),
                icon: Icon2(I.speaker, size: 20, color: th.acc),
                label: Text('${q.w.h} · ${q.w.p}', style: F.s(14.5, c: p.soft)),
              ),
            ),
          MainBtn(
            t.bsNext,
            wide: true,
            radius: 16,
            big: true,
            onTap: _quizNext,
          ),
        ],
      ],
    );
  }

  // ------------------------------------------------------------ end
  Widget _done(Th th) {
    final p = th.p;
    final t = app.t;
    final total = kind == 'quiz' ? qs.length : deck.length;
    return Glass(
      solid: true,
      radius: 30,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: CalmRing(
              active: total > 0 && right * 10 >= total * 6,
              color: th.acc,
              child: Text(
                t.bsDone,
                textAlign: TextAlign.center,
                style: F.s(22, w: FontWeight.w800, c: p.fg),
              ),
            ),
          ),
          const SizedBox(height: 8),
          RollNum(
            right,
            format: (v) => t.bsScore(v, total),
            align: TextAlign.center,
            style: F.s(16, c: p.soft, feat: F.tab),
          ),
          const SizedBox(height: 20),
          MainBtn(
            kind == 'review' ? t.back : t.bsAgain,
            wide: true,
            radius: 16,
            onTap: switch (kind) {
              'review' => _back,
              'quiz' => _startQuiz,
              _ => _startCards,
            },
          ),
          const SizedBox(height: 10),
          GhostBtn(t.bsWordsBtn, wide: true, onTap: _openWords),
        ],
      ),
    );
  }
}
