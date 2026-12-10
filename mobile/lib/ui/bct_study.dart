/// BCT study (v1.12): the business words as a path like HSK's: the list, cards and a quiz, for BCT A or B.
/// Extra practice only: progress is kept in `xc_bct` (app/bct_prog.dart) and never changes the realm or the plan.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/bct_engine.dart';
import '../app/laoshi.dart';
import '../app/laoshi_i18n.dart';
import '../app/speech.dart' show SpeakResult;
import '../data/bct.dart';
import '../data/pinyin.dart';
import '../i18n/l10.dart';
import 'bct_stats.dart';
import 'bct_tower.dart';
import 'bct_words.dart';
import 'focus.dart';
import 'glass.dart';
import 'kit.dart';
import 'laoshi.dart';
import 'motion.dart' show inkSwap;
import 'home14.dart' show HomeTop14;
import 'icons.dart';
import 'run_view.dart' show CardFlip, CardSwipe, OptBtn, qtIcon;
import 'splash.dart';
import 'stage.dart' show ZoomSwap;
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
    BctGain.mark();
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
    BctGain.mark();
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
    final t = app.t;
    // only while it is the open screen: a build during a page move must not take the back button from the page that
    // is opening (Josh: back from Bicara BCT A/B landed on Home)
    if (app.screen == 'home') app.backHook = _back;
    // 商海 asked to practise one building: cards on its words
    final topic = app.bctPendingTopic;
    if (topic != null) {
      app.bctPendingTopic = null;
      final words = _words.where((w) => w.s == topic).toList();
      if (words.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openCards(BctEngine.pickDeck(words, app.bprog, _rnd, count: 12), 'cards');
        });
      }
    }
    // the syllabus asked for one module's core words
    final pick = app.bctPendingWords;
    if (pick != null) {
      app.bctPendingWords = null;
      final want = pick.toSet();
      final words = _words.where((w) => want.contains(w.h)).toList();
      if (words.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openCards(BctEngine.pickDeck(words, app.bprog, _rnd, count: 12), 'cards');
        });
      }
    }
    // the trade abacus asked for one kind of practice
    final act = app.bctPendingAct;
    if (act != null) {
      app.bctPendingAct = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        switch (act) {
          case 'review':
            final now = app.lm.now();
            _words.any((w) => (app.bprog.reviewAt(w.h) ?? double.infinity) <= now) ? _startReview() : _startCards();
          case 'quiz':
            _startQuiz();
          default:
            _startCards();
        }
      });
    }
    if (_top != app.scrollTop) {
      _top = app.scrollTop;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          scrollSoft(_scroll, 0, motion(context, 280), curve: Curves.easeOutCubic);
        }
      });
    }
    if (mode == 'words') {
      return ZoomSwap(
        name: 'words',
        child: BctWordsPage(app.bctBook, onBack: _back),
      );
    }
    final bottom = MediaQuery.paddingOf(context).bottom + 98;
    Widget body = switch (mode) {
      'cards' => _cards(th),
      'quiz' => _quiz(th),
      'done' => _done(th),
      _ => _home(th),
    };
    return ZoomSwap(
      name: mode == 'home' ? 'home' : 'run',
      child: SingleChildScrollView(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 10, 16, bottom),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (mode == 'home') ...[
                  const HomeTop14(short: false),
                  const SizedBox(height: 22),
                  // v14: the rank tower stands where the orb stands in the HSK world, with a calm Laoshi Orb beside it
                  Rise(
                    1,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        const BctTowerMark(),
                        Positioned(
                          right: 12,
                          top: 4,
                          child: Builder(
                            builder: (ctx) {
                              final p = Th.of(ctx).p;
                              final sp = p.sky;
                              final copy = LaoshiCopy(app.lang);
                              return LaoshiOrbAura(
                                mood: LaoshiEngine.moodOf(app),
                                pad: 4,
                                child: Press(
                                  onTap: () => app.go('laoshi'),
                                  scale: 0.93,
                                  label: copy.orbSemantics,
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: sp.pc,
                                      border: Border.all(color: sp.primary, width: 1.5),
                                    ),
                                    child: Text(
                                      copy.sealZh,
                                      textScaler: TextScaler.noScaling,
                                      style: F.s(15, family: F.hz, w: FontWeight.w700, c: sp.onPc, h: 1),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                ] else
                  Capsule(
                    title: mode == 'cards' ? t.card : t.bsBook(app.bctBook.toUpperCase()),
                    lead: [
                      if (mode == 'quiz') _quizPicker(th),
                      if (mode == 'cards')
                        Glass(
                          radius: 999,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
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
                  body
                else
                  AnimatedSwitcher(
                    duration: motion(context, 180),
                    reverseDuration: Duration.zero,
                    layoutBuilder: (cur, prev) => cur ?? const SizedBox.shrink(),
                    switchInCurve: Curves.easeOutCubic,
                    transitionBuilder: inkSwap,
                    child: RepaintBoundary(key: ValueKey('$mode:$i:${qs.length}:${deck.length}'), child: body),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ home
  /// v14 (prototype): the BCT home mirrors Home: the book switch, "Latihan kerja" on paper (the words waiting or new,
  /// Start, the first due words), four pastel tiles
  Widget _home(Th th) {
    final p = th.p;
    final t = app.t;
    final ws = _words;
    final now = app.lm.now();
    final ready = ws.where((w) => (app.bprog.reviewAt(w.h) ?? double.infinity) <= now).toList();
    final rev = ready.length;
    final neu = rev > 0 ? 0 : math.min(12, ws.where((w) => !app.bprog.seen(w.h)).length);
    final n = rev > 0 ? rev : neu;
    final min = math.max(1, (n * 7 / 60).round());
    final held = ws.where((w) => app.bprog.held(w.h)).length;
    final info = app.bctInfo;
    final acc = info.answers >= 10 ? (info.right * 100 / info.answers).round() : -1;
    final chips = (rev > 0 ? ready : ws.where((w) => !app.bprog.seen(w.h)).toList()).take(4).toList();
    Widget chip(BctW w) => Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(color: p.sky.pc, borderRadius: BorderRadius.circular(11)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: app.bprog.held(w.h) ? p.good : (app.bprog.seen(w.h) ? p.sYellow : p.bad),
            ),
          ),
          const SizedBox(width: 7),
          Text(
            w.h,
            locale: const Locale('zh', 'CN'),
            style: F.s(15.5, family: F.hz, w: FontWeight.w700, c: p.sky.onPc),
          ),
        ],
      ),
    );
    final today = Paper(
      padding: const EdgeInsets.fromLTRB(18, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    t.bctTodayT,
                    style: F.s(23, family: F.news, w: FontWeight.w500, c: p.fg, ls: -.2, h: 1.15),
                  ),
                ),
              ),
              if (n > 0) SoftPill(t.todoMin(min)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          RollNum(
                            n,
                            format: app.fmt,
                            style: F.s(46, w: FontWeight.w300, c: p.fg, feat: F.tab, h: 1, ls: -1),
                          ),
                          const SizedBox(width: 6),
                          Text(t.bctWordsUnit, style: F.s(14, c: p.soft)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Rich(
                      n == 0 ? t.bctAllDone : t.todoSub(rev, neu),
                      style: F.s(12.5, c: p.soft),
                      boldColor: p.good,
                    ),
                  ],
                ),
              ),
              GoBtn(label: t.todoGo, onTap: ws.isEmpty ? null : (rev > 0 ? _startReview : _startCards)),
            ],
          ),
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 32,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.centerLeft,
                  maxWidth: double.infinity,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final w in chips) ...[chip(w), const SizedBox(width: 6)],
                      if (n > chips.length)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            t.todoMore(n - chips.length),
                            style: F.s(12.5, w: FontWeight.w600, c: p.soft),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SegPill(
            items: [t.bsBook('A'), t.bsBook('B')],
            selected: app.bctBook == 'b' ? 1 : 0,
            // it sits where the painting has faded into the page: page ink, not sky ink
            height: 34,
            label: t.bwBookL,
            onSelect: (k) => setState(() => app.bctBook = k == 1 ? 'b' : 'a'),
          ),
        ),
        const SizedBox(height: 12),
        Rise(3, child: today),
        const SizedBox(height: 10),
        Rise(
          4,
          child: TileGrid(
            short: false,
            label: t.studyL,
            tiles: [
              HanTile(
                han: '词',
                name: t.bctWordsT,
                sub: t.tileSolid(app.fmt(held)),
                tone: Pastel.sky,
                onTap: _openWords,
              ),
              HanTile(
                han: '卡',
                name: t.card,
                sub: rev > 0 ? t.tileDue(rev) : L10.text(t.tileSub[0]),
                tone: Pastel.lav,
                onTap: _startCards,
              ),
              HanTile(
                han: '问',
                name: t.quiz,
                sub: acc >= 0 ? t.tileAcc(acc) : L10.text(t.tileSub[1]),
                tone: Pastel.mint,
                onTap: _startQuiz,
              ),
              HanTile(
                han: '语',
                name: t.gram,
                sub: L10.text(t.tileSub[2]),
                tone: Pastel.pea,
                onTap: () {
                  app.gramBook = 'bct';
                  app.go('grammar');
                },
              ),
            ],
          ),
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
          const SizedBox(height: 16),
          LaoshiClosingStrip(ok: right, total: total, bct: true),
          const SizedBox(height: 16),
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
