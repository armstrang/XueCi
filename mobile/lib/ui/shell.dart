/// The frame of the app: theme, background, the screen of the moment, the tab bar, toasts, the back button.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../i18n/l10.dart' show jsTruthy;
import '../app/bct_rank.dart';
import '../app/native.dart';
import 'bct_study.dart';
import 'daily_talk.dart';
import 'exam.dart';
import 'fx.dart';
import 'flight.dart' show SealFlight;
import 'frame_meter.dart';
import 'glass.dart';
import 'hskk.dart';
import 'home.dart';
import 'kit.dart';
import 'laoshi.dart';
import 'lens.dart';
import 'qi.dart';
import 'screens.dart';
import 'gate_rite.dart' show realmSealColors;
import 'motion.dart';
import 'shadowing.dart';
import 'sky.dart';
import 'splash.dart';
import 'paper.dart';
import 'stage.dart';
import 'lesson.dart';
import 'syllabus_screen.dart';
import 'world_shift.dart';
import 'talk.dart';
import 'theme.dart';

final navKey = GlobalKey<NavigatorState>();

class XueCiApp extends StatefulWidget {
  const XueCiApp({super.key});
  @override
  State<XueCiApp> createState() => _XueCiAppState();
}

class _XueCiAppState extends State<XueCiApp> with WidgetsBindingObserver {
  // ColorScheme.fromSeed works out whole tonal palettes: made once per theme and level colour, not on every change
  ThemeData? _th;
  (Pal, Color)? _thKey;
  ThemeData _theme(Pal p, Color acc) {
    if (_th != null && _thKey == (p, acc)) return _th!;
    _thKey = (p, acc);
    var cs = ColorScheme.fromSeed(seedColor: acc, brightness: p.brightness, primary: acc);
    if (p.black) {
      cs = cs.copyWith(
        surface: Colors.black,
        surfaceContainerLowest: Colors.black,
        surfaceContainerLow: const Color(0xff0b0b0c),
        surfaceContainer: const Color(0xff121215),
        surfaceContainerHigh: const Color(0xff1a1a1e),
        surfaceContainerHighest: const Color(0xff222227),
      );
    }
    return _th = ThemeData(
      brightness: p.brightness,
      fontFamily: F.ui,
      fontFamilyFallback: F.fallback,
      colorScheme: cs,
      scaffoldBackgroundColor: p.bg,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      textSelectionTheme: TextSelectionThemeData(cursorColor: acc, selectionHandleColor: acc),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    wireSheets();
    // a donation paid while the app showed an error is counted a while after the start, off the opening's frames
    if (!App.underTest) Future<void>.delayed(const Duration(seconds: 8), app.donSweep);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (app.langPref == 'auto' && app.sysLang() != app.lang) app.setLang('auto', silent: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused ||
        s == AppLifecycleState.inactive ||
        s == AppLifecycleState.hidden ||
        s == AppLifecycleState.detached) {
      app.lm.pause();
      app.store.flush();
      if (!App.underTest) unawaited(app.driveSync.syncIfDue(app, onBackground: true));
    }
    if (s == AppLifecycleState.resumed) {
      Native.I.ttsStatus().then((_) => app.changed());
      if (!App.underTest) unawaited(app.driveSync.syncIfDue(app));
      app.changed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final platform = WidgetsBinding.instance.platformDispatcher.platformBrightness;
        final p = palFor(app.theme, platform, now: DateTime.fromMillisecondsSinceEpoch(app.nowMs()));
        // v14: the theme's own ink colour is the accent in both worlds (the level keeps its colour in the HSK lens)
        final acc = p.sky.primary;
        final r = app.lm.realm();
        return MaterialApp(
          navigatorKey: navKey,
          debugShowCheckedModeBanner: false,
          title: 'Huhu Chinese',
          locale: Locale(app.lang),
          supportedLocales: const [Locale('id'), Locale('en'), Locale('th'), Locale('vi')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: _theme(p, acc),
          builder: (c, child) {
            final mq = MediaQuery.of(c);
            final fs = mq.textScaler.scale(1).clamp(.85, 1.6);
            return MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(fs)),
              child: Th(
                p: p,
                acc: acc,
                rc: p.realm(r, band: app.band),
                low: app.fx == 'low',
                full: app.fx == 'full',
                fs: fs,
                tick: app.tick,
                child: BackdropGroup(
                  child: AnnotatedRegion<SystemUiOverlayStyle>(
                    value: (p.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
                      statusBarColor: Colors.transparent,
                      systemNavigationBarColor: Colors.transparent,
                      systemNavigationBarDividerColor: Colors.transparent,
                      systemNavigationBarContrastEnforced: false,
                    ),
                    child: child!,
                  ),
                ),
              ),
            );
          },
          home: const Shell(),
        );
      },
    );
  }
}

bool _showTabs(BuildContext context) {
  final s = app.screen;
  final kb = MediaQuery.viewInsetsOf(context).bottom > 80;
  return !const ['session', 'placement', 'bt', 'hkrun', 'shadowing', 'bctshadow', 'paper', 'syllabus', 'lesson'].contains(s) &&
      !(s == 'talk' && app.talkActive) &&
      !(s == 'dailytalk' && app.dailyTalkActive) &&
      !kb &&
      !app.menuOpen &&
      !app.inExam &&
      app.mockPick.isEmpty;
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  bool _readySent = false;
  String? _shown;
  double? _world;
  // the opening plays once, on a start that opens on Home
  late bool _splash = splashOn && app.screen == 'home';

  void _on() => setState(() {});

  int _splashN = 0;

  @override
  void initState() {
    super.initState();
    FrameMeter.boot();
    app.addListener(_on);
    splashReplay.addListener(_replay);
    // before Home is built, so its pieces start hidden
    splashT.value = _splash ? 0 : splashDone;
    splashPlaying.value = _splash;
  }

  // Settings › Play the opening: back on Home, its pieces hidden, the opening again
  void _replay() {
    if (splashReplay.value == null || !mounted || _splash) return;
    app.go('home');
    splashT.value = 0;
    splashOrb.value = 0;
    sky.rise.jump(0);
    splashPlaying.value = true;
    setState(() {
      _splash = true;
      _splashN++;
    });
  }

  @override
  void dispose() {
    app.removeListener(_on);
    splashReplay.removeListener(_replay);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    if (!_readySent) {
      _readySent = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Native.I.ready();
        // the tour, the goal sheet or a welcome wait until the opening is over
        if (!_splash) startTasks(context);
      });
    }
    final s = app.screen;
    final calm = calmOf(context);
    if (s != _shown) {
      // v14 · tinta: a page closing lies over the screen it returns to with its own painting, so that screen's
      // painting is already in place under it (Josh: Home must not "catch up" after the page has gone); the ink wash
      // is kept for tab changes only (a page brings its own motion)
      final closing = _shown != null && rootIndex(_shown!) < 0;
      final tabMove = _shown != null && rootIndex(_shown!) >= 0 && rootIndex(s) >= 0;
      if (tabMove && !_splash) qiSweep(th.p.dark ? Colors.white : const Color(0xff1b1d27));
      // the painting stands tall on Home and low elsewhere
      final mode = SkyCtl.modeOf(s);
      // v14 · sutra: a page rising from a tab screen leaves the painting still under it; the stage puts the page's
      // mode in place once the page covers the screen (no full repaint of the painting every frame of the rise)
      final opening = !closing && rootIndex(s) < 0 && !calm;
      if (_shown == null || closing) {
        sky.m.jump(mode);
      } else if (opening || (tabMove && !calm)) {
        // (the stage puts the painting in place: at its settle under an opened page, or once a tab change's
        // pictures carry the paintings)
      } else if (sky.m.target != mode) {
        sky.m.to(mode, Spr.glide, calm: calm);
      }
      _shown = s;
    }
    // above the clouds once the gate is open (the rite springs it itself)
    // (before the rite is seen the valley stays: the rite raises the clouds itself)
    final gTarget = app.band && jsTruthy(app.lm.lvInfo?['gs']) ? 1.0 : 0.0;
    if (!sky.gating.value && sky.gate.target != gTarget) sky.gate.jump(gTarget);
    final wTarget = app.bctMode ? 1.0 : 0.0;
    if (_world == null) {
      sky.world.jump(wTarget);
    } else if (_world != wTarget) {
      sky.world.to(wTarget, Spr.world, calm: calm);
    }
    _world = wTarget;
    final tabs = _showTabs(context);
    final tabDur = motion(context, 220);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) back(context);
      },
      child: Listener(
        onPointerDown: (_) => fxWake.value++,
        child: Scaffold(
          backgroundColor: th.p.bg,
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              // v14: the painted sky, tall on Home and low elsewhere, fading into the page
              const Positioned.fill(child: _SkyHost()),
              // qi in the air: on Home (v14 · tinta: only there, so other screens draw nothing behind them) and as
              // storm clouds during a tribulation; never in an HSK simulation
              // (the slot is always there: a missing child would shift the stage below and rebuild it)
              Positioned.fill(
                child: !app.inExam && (s == 'home' || s == 'bt') ? QiField(storm: s == 'bt') : const SizedBox.shrink(),
              ),
              // v14: the stage (swipes between the tab screens, pages that grow out of their buttons); it steps aside
              // while the gate's rite shows the sky alone
              Positioned.fill(
                child: _Gated(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _scrollNote,
                    child: ScreenStage(
                      build: screenFor,
                      keyOf: (s) => s == 'list' || focusScreens.contains(s)
                          ? 'f:$s'
                          : (s == 'home' && app.bctMode ? 'home:bct' : s),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  ignoring: !tabs,
                  child: AnimatedSlide(
                    offset: tabs ? Offset.zero : const Offset(0, 1.2),
                    duration: tabDur,
                    curve: tabs ? Curves.easeOutCubic : Curves.easeInCubic,
                    child: AnimatedOpacity(
                      opacity: tabs ? 1 : 0,
                      duration: tabDur,
                      child: const _Gated(
                        child: Rise(4, child: RepaintBoundary(child: TabBar2())),
                      ),
                    ),
                  ),
                ),
              ),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _Gated(child: RepaintBoundary(child: ToastHost())),
              ),
              const Positioned.fill(child: QiOver()),
              // HSK ↔ BCT: the mist wall over everything
              const Positioned.fill(child: WorldShiftLayer()),
              const Positioned.fill(child: FrameMeterView()),
              if (_splash)
                Positioned.fill(
                  child: RepaintBoundary(
                    child: Splash(
                      key: ValueKey(_splashN),
                      onDone: () {
                        if (!mounted) return;
                        splashPlaying.value = false;
                        setState(() => _splash = false);
                        startTasks(context);
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget screenFor(String s) => switch (s) {
  'home' => app.bctMode ? const BctStudyScreen() : const HomeScreen(),
  'laoshi' => const LaoshiScreen(),
  'stats' => const SoulScreenHost(),
  'soul' => const SoulScreenHost(),
  'hskk' => const HskkScreen(),
  'exam' => const ExamScreen(),
  'hkrun' => const HkRunScreen(),
  'paper' => const PaperScreen(),
  'talk' => const TalkScreen(),
  'shadowing' => const ShadowingScreen(),
  'bctshadow' => const ShadowingScreen(bctOnly: true),
  'dailytalk' => const DailyTalkScreen(),
  'syllabus' => const SyllabusScreen(),
  'lesson' => const LessonScreen(),
  _ => FocusScreenHost(mode: s),
};

/// Android's back button: an open sheet closes first (the navigator), then the screen goes back; on Home the app
/// leaves.
void back(BuildContext context) {
  if (app.backHook != null && app.backHook!()) return;
  if (app.screen == 'home') {
    SystemNavigator.pop();
    return;
  }
  app.go(app.backTarget());
}

/// the tab bar (v14, prototype): a frosted pill with Study, HSKK (Bicara in the BCT world) and Tests, each a hanzi and
/// its name on one line; the open one sits on a pill of the theme's accent that stretches as it slides and can be
/// dragged. Beside it, apart, the realm's (or the rank's) seal.
class TabBar2 extends StatelessWidget {
  const TabBar2({super.key});
  static const tabs = ['home', 'hskk', 'exam'];
  static const height = 62.0;

  /// the tab a screen belongs to (List, Cards and Quiz live under Study)
  static int tabOf(String s) => switch (s) {
    'home' || 'list' || 'card' || 'quiz' || 'grammar' || 'bct' || 'ear' => 0,
    'hskk' || 'talk' || 'shadowing' || 'bctshadow' || 'dailytalk' => 1,
    'exam' || 'paper' => 2,
    _ => -1,
  };

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final bct = app.bctMode;
    final names = [t.tabHsk, bct ? t.tabTalk : t.tabHskk, t.tabExam];
    final han = ['学', bct ? '谈' : '听', '考'];
    final destinations = [tabs[0], bct ? 'talk' : tabs[1], tabs[2]];
    final cur = tabOf(app.screen);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final w = MediaQuery.sizeOf(context).width;
    final barW = (w - 32).clamp(0, 460).toDouble();
    final on = onAccOf(th);
    return Padding(
      padding: EdgeInsets.only(bottom: bottom + 14),
      child: Center(
        child: SizedBox(
          width: barW,
          height: height,
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  container: true,
                  label: t.modesL,
                  child: Glass(
                    radius: 999,
                    frost: true,
                    steady: true,
                    child: Compact(
                      max: 1.1,
                      child: LensRow(
                        count: tabs.length,
                        selected: cur,
                        height: height,
                        padding: const EdgeInsets.all(6),
                        widths: (total, sel) {
                          final u = total / 3;
                          return [u, u, u];
                        },
                        onSelect: (i) => app.go(destinations[i]),
                        lens: (c, sel, drag) => sel < 0 ? const SizedBox() : const PriLens(),
                        item: (c, i, o) {
                          final col = o ? on : p.soft;
                          return Press(
                            onTap: () {
                              if (app.screen == destinations[i]) {
                                app.scrollTop++;
                                app.changed();
                              } else {
                                app.go(destinations[i]);
                              }
                            },
                            scale: .92,
                            label: names[i],
                            selected: o,
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AnimatedDefaultTextStyle(
                                        duration: motion(context, 200),
                                        style: F.s(15, family: F.hz, w: FontWeight.w700, c: col, h: 1),
                                        child: Text(han[i], locale: const Locale('zh', 'CN')),
                                      ),
                                      const SizedBox(width: 6),
                                      AnimatedDefaultTextStyle(
                                        duration: motion(context, 200),
                                        style: F.s(13, w: FontWeight.w600, c: col),
                                        child: Text(names[i], maxLines: 1),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const SoulOrbButton(size: height),
            ],
          ),
        ),
      ),
    );
  }
}

/// the Soul Sea button beside the tab bar: the realm's red seal (see _SoulStampState)
class SoulOrbButton extends StatefulWidget {
  final double size;
  const SoulOrbButton({super.key, this.size = 64});
  @override
  State<SoulOrbButton> createState() => _SoulStampState();
}

/// v1.6 (Josh): the Soul Sea's button is a red seal (印) with the realm's name written top to bottom, a little
/// askew like a stamp pressed by hand; a new realm stamps it again (≈250 ms; a fade with "remove animations"), a
/// thin gold line round it while the Soul Sea is open. HSK realm and BCT rank track separately so switching modes
/// never fires a false breakthrough stamp.
class _SoulStampState extends State<SoulOrbButton> with TickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
    value: 1,
  );
  // v14 · hidup: words that grew land in the seal and it swells once
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 560));

  void _onPulse() {
    if (!mounted || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) return;
    Hx.seal();
    _pulse.forward(from: 0);
  }

  static int? _shownHsk;
  static int? _shownBct;

  @override
  void initState() {
    super.initState();
    app.addListener(_onApp);
    SealFlight.pulse.addListener(_onPulse);
    _shownHsk ??= app.lm.realm();
    _shownBct ??= app.bctInfo.rank;
  }

  void _onApp() {
    if (!mounted) return;
    final hsk = app.lm.realm();
    final bct = app.bctInfo.rank;
    final stamped = app.bctMode
        ? (_shownBct != null && _shownBct != bct)
        : (_shownHsk != null && _shownHsk != hsk);
    _shownHsk = hsk;
    _shownBct = bct;
    if (stamped) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _a.value = 1;
      } else {
        _a.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    app.removeListener(_onApp);
    SealFlight.pulse.removeListener(_onPulse);
    _pulse.dispose();
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final t = app.t;
    final bct = app.bctMode;
    final on = bct ? app.screen == 'bctstats' : (app.screen == 'soul' || app.screen == 'stats');
    final r = app.lm.realm();
    final name = bct ? BctRank.names[app.bctInfo.rank] : (r >= 0 && r < app.rn.length ? app.rn[r] : app.rn.first);
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final size = widget.size;
    final w = size * .87, hgt = size * .97;
    final chars = name.characters.toList();
    final fs = w * (chars.length > 2 ? .3 : .39);
    // v14: past the mortal world each realm has its own seal (飞升 turns gold once the gate is open)
    final rs = !bct && r >= 7 ? realmSealColors(r, open: app.band) : null;
    final sealInk = rs != null ? rs[2] : (bct ? bctSealInk : const Color(0xFFFBEBDA));
    final seal = Transform.rotate(
      angle: on ? 0 : -.07,
      child: Container(
        width: w,
        height: hgt,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: bct ? bctSeal : (rs != null ? [rs[0], rs[1]] : const [Color(0xFFD14A37), Color(0xFF9A2217)]),
          ),
          border: on
              ? Border.all(color: th.p.sky.goldBar, width: 2)
              : (rs != null && rs[3].a > 0
                    ? Border.all(color: rs[3], width: 1.5)
                    : Border.all(color: (bct ? bctSealInk : const Color(0xFFFBEBDA)).withValues(alpha: .35), width: 2)),
          boxShadow: th.low
              ? const []
              : [
                  BoxShadow(
                    color: (bct ? bctSeal[1] : (rs != null ? rs[1] : Pal.sealRedB)).withValues(
                      alpha: th.p.dark ? .55 : .35,
                    ),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                    spreadRadius: -4,
                  ),
                ],
        ),
        alignment: Alignment.center,
        padding: EdgeInsets.all(w * .07),
        // the seal keeps its size with large text (the name is the picture, the label carries it for TalkBack)
        child: FittedBox(
          child: MediaQuery.withNoTextScaling(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final c in chars)
                  Text(
                    c,
                    locale: const Locale('zh', 'CN'),
                    style: F.s(fs, family: F.brush, c: sealInk, h: .98),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Press(
      onTap: () {
        if (on) {
          if (!bct && app.soulTab != 0) {
            app.go('soul');
          } else {
            app.scrollTop++;
            app.changed();
          }
        } else {
          app.go(bct ? 'bctstats' : 'soul');
        }
      },
      scale: .92,
      label: '${bct ? t.bstTitle : t.tabSoul} · $name',
      selected: on,
      child: RepaintBoundary(
        child: SizedBox(
          key: SealFlight.seal,
          width: size,
          height: size,
          child: Center(
            child: AnimatedBuilder(
              animation: Listenable.merge([_a, _pulse]),
              child: seal,
              builder: (c, child) {
                final v = Curves.easeOutBack.transform(_a.value.clamp(0, 1).toDouble());
                if (calm) return Opacity(opacity: _a.value, child: child);
                // pressed down from above: big and faint, then down onto the bar; a landing word swells it once
                final sw = _pulse.isAnimating ? math.sin(math.pi * _pulse.value) : 0.0;
                return Opacity(
                  opacity: (_a.value * 2).clamp(0, 1).toDouble(),
                  child: Transform.scale(scale: (1.45 - .45 * v) * (1 + .14 * sw), child: child),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// toasts: a frosted capsule above the tab bar
class ToastHost extends StatelessWidget {
  const ToastHost({super.key});
  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final tabs = _showTabs(context);
    return ValueListenableBuilder(
      valueListenable: app.toastV,
      builder: (c, v, _) => IgnorePointer(
        ignoring: v == null,
        child: AnimatedSwitcher(
          duration: motion(c, 240),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (w, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, .3), end: Offset.zero).animate(a),
              child: w,
            ),
          ),
          child: v == null
              ? const SizedBox(key: ValueKey(0))
              : Padding(
                  key: ValueKey(v.id),
                  padding: EdgeInsets.fromLTRB(24, 0, 24, bottom + (tabs ? 86 : 20)),
                  child: GestureDetector(
                    onTap: () => app.toastV.value = null,
                    child: Semantics(
                      liveRegion: true,
                      child: Glass(
                        radius: v.ms > 2000 ? 22 : 999,
                        frost: true,
                        steady: true,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        child: Text(
                          v.msg,
                          textAlign: TextAlign.center,
                          style: F.s(14, w: FontWeight.w600, c: Th.themePal(c).fg, h: 1.35),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// work after the first frame: the tour or the goal sheet on a first start, a welcome back, the model fit
void startTasks(BuildContext context) {
  Timer(const Duration(seconds: 6), app.maybeOptimize);
  for (final f in app.startHooks) {
    f(context);
  }
}

/// hidden (state kept) while the gate's rite plays
class _Gated extends StatelessWidget {
  final Widget child;
  const _Gated({required this.child});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: sky.gating,
    child: child,
    builder: (c, g, child) =>
        Visibility(visible: !g, maintainState: true, maintainAnimation: true, maintainSize: true, child: child!),
  );
}

/// v14 · sutra (Josh: "scroll is not smooth at 60 and 120 Hz"): any scroll on the stage (a finger or a fling) rests the
/// blur behind floating glass, the mist and the orb's turn until it has stopped for 120 ms
Timer? _scrollRest;
int _scrollsActive = 0;
// a scroll can start inside a layout (a page grew shorter under a scrolled list and springs back): then the change
// waits for the end of the frame, since listeners may not rebuild during one
void _setScrolling(bool v) {
  final b = SchedulerBinding.instance;
  if (b.schedulerPhase == SchedulerPhase.persistentCallbacks) {
    b.addPostFrameCallback((_) => scrolling.value = v);
  } else {
    scrolling.value = v;
  }
}

bool _scrollNote(ScrollNotification n) {
  if (n is ScrollStartNotification) {
    _scrollsActive++;
    _scrollRest?.cancel();
    _setScrolling(true);
  } else if (n is ScrollEndNotification) {
    _scrollsActive = math.max(0, _scrollsActive - 1);
    if (_scrollsActive == 0) {
      _scrollRest?.cancel();
      _scrollRest = Timer(const Duration(milliseconds: 120), () => scrolling.value = false);
    }
  }
  return false;
}

/// the painting, built again when the screen changes (it stirs only on Home). v14 · sutra: wherever it is still (every
/// screen but Home, and anything on the stage moving) it is drawn from a picture, so a scroll or a move never paints
/// the mountains again; when the painting itself changes (its shape, the world, the theme) the picture is made anew
class _SkyHost extends StatefulWidget {
  const _SkyHost();
  @override
  State<_SkyHost> createState() => _SkyHostState();
}

class _SkyHostState extends State<_SkyHost> {
  final _snap = SnapshotController();

  @override
  void initState() {
    super.initState();
    stageSnap.addListener(_sync);
    app.addListener(_sync);
    sky.all.addListener(_changed);
    _sync();
  }

  @override
  void dispose() {
    stageSnap.removeListener(_sync);
    app.removeListener(_sync);
    sky.all.removeListener(_changed);
    _snap.dispose();
    super.dispose();
  }

  void _sync() => _snap.allowSnapshotting = stageSnap.allowSnapshotting || app.screen != 'home';

  void _changed() {
    if (_snap.allowSnapshotting) _snap.clear();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SnapshotWidget(
      controller: _snap,
      mode: SnapshotMode.permissive,
      child: ListenableBuilder(
        listenable: app,
        builder: (c, _) => PaintedSky(live: app.screen == 'home'),
      ),
    ),
  );
}
