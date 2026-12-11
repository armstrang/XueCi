/// Home v14 "Kabut Hidup" (phones): the painting is the head of the screen and the information floats on it in mist
/// glass; below it, tidy paper. Top to bottom: the greeting (早安 and the date, the HSK | BCT switch) and the capsule
/// (cultivation days · 护法 · Settings); the realm in brush with its stage seal, and the word orb where the sun was;
/// the stage band (mist glass); today's practice (paper); four pastel tiles. The content sits in thumb reach: on a
/// tall phone the spare room goes to the sky (≤ 200 dp) and the mountains, the halo and the orb come down with it.
///
/// Pull the painting down: the layers move apart (.20 / .36 / .58), 学而时习之 appears; past 84 dp a tick and a
/// toast. Let go: the painting springs back with the finger's speed.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'backup_sheet.dart' show BkCloud, bkCloudLabel;

import '../app/app.dart';
import '../app/haptics.dart';
import '../app/laoshi.dart';
import '../app/laoshi_i18n.dart';
import '../app/lesson.dart' show LessonMarks, LessonNav;
import '../app/syllabus.dart';
import '../app/syllabus_i18n.dart';
import '../app/term_help.dart';
import '../i18n/l10.dart';
import 'flight.dart';
import 'glass.dart';
import 'home.dart' show TaiJi;
import 'icons.dart';
import 'kit.dart';
import 'laoshi.dart';
import 'motion.dart';
import 'orb.dart';
import 'qi.dart';
import 'sky.dart';
import 'stage.dart';
import 'splash.dart';
import 'syllabus_screen.dart' show TermLine, launchSyllabusNextStep;
import 'lesson.dart' show lessonChapter;
import 'lesson/chapter_sheet.dart' show lessonCta, lessonNext;
import 'theme.dart';
import 'world_shift.dart';
import 'exam_date.dart';
import 'recap.dart' show WrapPill;

class Home14 extends StatefulWidget {
  /// tablets: the column at most this wide (centred), [extra] under the tiles (upright: word mastery opened out),
  /// [side] beside the column (landscape: word mastery with the HSK lens and counts)
  final double maxW;
  final Widget? extra, side;
  const Home14({super.key, this.maxW = double.infinity, this.extra, this.side});
  @override
  State<Home14> createState() => _Home14State();
}

class _Home14State extends State<Home14> {
  final _realmKey = GlobalKey();
  final _bodyKey = GlobalKey();
  final _scroll = ScrollController();
  double _orbY = -1; // the orb's centre, from the top of the content
  bool _ticked = false;
  // a tiny phone or very large text: Home scrolls (and the painting is not pulled)
  bool _over = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// after layout: where the realm sits decides the extra sky (the halo and mountains come down with the content);
  /// content taller than the screen makes Home scroll
  void _measure() {
    if (!mounted) return;
    final rb = _realmKey.currentContext?.findRenderObject() as RenderBox?;
    final bb = _bodyKey.currentContext?.findRenderObject() as RenderBox?;
    if (rb == null || bb == null || !rb.hasSize || !rb.attached) return;
    final top = rb.localToGlobal(Offset.zero, ancestor: bb).dy + (_scroll.hasClients ? _scroll.offset : 0);
    final w = bb.size.width;
    final sc = math.max(w / 412, 1.0);
    final cy = top - 36;
    final ex = (cy / sc - 168).clamp(0.0, 200.0);
    if ((sky.ex.value - ex).abs() > .5) sky.ex.value = ex;
    final over = _scroll.hasClients && _scroll.position.maxScrollExtent > .5;
    if ((_orbY - cy).abs() > .5 || over != _over) {
      setState(() {
        _orbY = cy;
        _over = over;
      });
    }
  }

  void _pullStart(DragStartDetails d) => _ticked = false;

  void _pullUpdate(DragUpdateDetails d) {
    final raw = sky.pull.value / .72 + d.delta.dy;
    // follows 1:1 at first, then harder (rubber), never up past the rest
    final p = raw <= 0 ? 0.0 : rubber(raw, 220, k: .9);
    sky.pull.jump(p);
    if (!_ticked && p > 84) {
      _ticked = true;
      Hx.tick();
      app.toast(app.t.pullToast);
    }
  }

  void _pullEnd(DragEndDetails d) {
    sky.pull.to(0, Spr.bounce, v: d.velocity.pixelsPerSecond.dy * .4, calm: calmOf(context));
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final mq = MediaQuery.of(context);
    final bottom = mq.padding.bottom + 10 + 64 + 12; // above the tab bar
    final short = mq.size.height < 760;
    final orbS = short ? 128.0 : 156 + sky.ex.value * .5;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final pk = th.p.skyInk();
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HomeTop14(short: short),
        const Spacer(),
        SizedBox(height: short ? 10 : 18),
        KeyedSubtree(
          key: _realmKey,
          child: Rise(1, child: _RealmMark(short: short)),
        ),
        SizedBox(height: short ? 12 : 18),
        Rise(2, child: _Today(short: short)),
        SizedBox(height: short ? 8 : 10),
        Rise(3, child: _Tiles(short: short)),
        // a fixed height: the column measures itself (IntrinsicHeight) and the HSK lens inside cannot be asked to
        // (only where there is room: an upright tablet ≥ 900 tall)
        if (widget.extra != null && mq.size.height >= 900) ...[
          const SizedBox(height: 18),
          SizedBox(height: 236, child: Rise(4, child: widget.extra!)),
        ],
      ],
    );
    // the content and the orb move together (pull, scroll)
    final content = LayoutBuilder(
      builder: (c, bc) => SingleChildScrollView(
        controller: _scroll,
        physics: _over ? const ClampingScrollPhysics() : const NeverScrollableScrollPhysics(),
        // tablets: the column at most maxW wide and centred; its height is measured at that width
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: bc.maxHeight, maxWidth: widget.maxW),
            child: IntrinsicHeight(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (_orbY > 0)
                    Positioned(
                      right: 6 - sky.ex.value * .06,
                      top: math.max(mq.padding.top + 58, _orbY - orbS / 2),
                      width: orbS,
                      height: orbS,
                      // hidden while the opening's ink flies to it; it takes over as the points land
                      child: ValueListenableBuilder<double>(
                        valueListenable: splashOrb,
                        builder: (c, o, child) => o >= 1 ? child! : Opacity(opacity: o, child: child),
                        child: _HomeOrb(size: orbS),
                      ),
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, mq.padding.top + (short ? 6 : 12), 16, bottom),
                    child: column,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final body = widget.side == null
        ? content
        : Row(
            children: [
              Expanded(child: content),
              Padding(
                padding: EdgeInsets.fromLTRB(8, mq.padding.top + 12, 28, bottom),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440, minWidth: 320),
                  child: Center(
                    child: SingleChildScrollView(child: Rise(4, child: widget.side!)),
                  ),
                ),
              ),
            ],
          );
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragStart: _over ? null : _pullStart,
      onVerticalDragUpdate: _over ? null : _pullUpdate,
      onVerticalDragEnd: _over ? null : _pullEnd,
      child: Stack(
        key: _bodyKey,
        clipBehavior: Clip.none,
        children: [
          // 学而时习之 不亦说乎: the proverb behind the painting, shown by the pull
          ValueListenableBuilder<double>(
            valueListenable: sky.pull,
            builder: (c, pull, child) => pull <= 1
                ? const SizedBox.shrink()
                : Positioned(
                    left: 24,
                    right: 24,
                    top: mq.padding.top + 6 + pull * .28 - 14,
                    child: IgnorePointer(
                      child: Opacity(opacity: ss(36, 96, pull), child: child),
                    ),
                  ),
            child: Column(
              children: [
                Text(
                  '学而时习之 不亦说乎',
                  textAlign: TextAlign.center,
                  style: F.s(17, family: F.hz, w: FontWeight.w700, c: pk.fg, ls: 2),
                ),
                const SizedBox(height: 3),
                Text(
                  app.t.proverb,
                  textAlign: TextAlign.center,
                  style: F.s(12.5, c: pk.soft),
                ),
              ],
            ),
          ),
          Positioned.fill(
            child: ValueListenableBuilder<double>(
              valueListenable: sky.pull,
              builder: (c, pull, child) => Transform.translate(offset: Offset(0, pull * .72), child: child),
              child: body,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- the greeting and the capsule
/// the greeting, the HSK | BCT switch and the capsule (Home and the BCT home)
class HomeTop14 extends StatelessWidget {
  final bool short;
  const HomeTop14({super.key, required this.short});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final pk = th.p.skyInk();
    final t = app.t;
    final part = app.dayPart();
    final s = app.memo('streak', app.lm.streak);
    final hi = L10.text(t.hiZh[part]);
    final greet = L10.text(t.greetP[part]);
    Widget btn({required String label, required VoidCallback onTap, required Widget child, double w = 44}) => Press(
      onTap: onTap,
      scale: .9,
      label: label,
      child: SizedBox(
        width: w,
        height: 42,
        child: Center(child: child),
      ),
    );
    return SkyZone(
      mist: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // the wordmark's place for the opening's flight; seven taps here are the easter egg
                Press(
                  onTap: app.onWordmark,
                  scale: 1,
                  label: '$hi, ${app.todayLong()}',
                  child: MarkSlot(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          hi,
                          style: F.s(14, w: FontWeight.w700, family: F.hz, c: _hiColor(th.p)),
                        ),
                        const SizedBox(width: 10),
                        // Monday (the 1st, January's first week): the look back waits here in place of the date
                        Flexible(
                          child: switch (app.memo('wrapDue', app.wraps.due)) {
                            final w? => WrapPill(w),
                            _ => Text(
                              app.todayLong(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: F.s(13, c: pk.soft),
                            ),
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Semantics(
                  header: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      greet,
                      maxLines: 1,
                      style: F.s(short ? 25 : 29, family: F.news, w: FontWeight.w500, c: pk.fg, ls: -.4, h: 1.1),
                    ),
                  ),
                ),
                SizedBox(height: short ? 8 : 10),
                Rise(0, child: WorldSwitch(bct: app.bctMode)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // cultivation days · 护法 · backup · Settings in one capsule of mist glass
          Rise(
            0,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Glass(
                radius: 21,
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Compact(
                  max: 1.15,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      btn(
                        label: L10.text(t.v('streakAria'), [app.fmt(s.days), s.today]),
                        onTap: () => app.openStreak?.call(context),
                        w: 56,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            QiSpin(
                              on: s.today,
                              child: TaiJi(lit: s.today, size: 15),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              app.fmt(s.days),
                              style: F.s(15, w: FontWeight.w600, c: pk.fg, feat: F.tab),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 18, color: pk.fg.withValues(alpha: .2)),
                      btn(
                        label: t.dnAria,
                        onTap: () => app.openDonate?.call(context),
                        w: 42,
                        child: _Coin(size: 22, color: th.p.sky.goldBar),
                      ),
                      Container(width: 1, height: 18, color: pk.fg.withValues(alpha: .2)),
                      // backup & sync within reach (Josh, Dec 2026): the cloud shows the state, a tap opens the sheet
                      ListenableBuilder(
                        listenable: app.driveSync,
                        builder: (_, _) => btn(
                          label: bkCloudLabel(),
                          onTap: () => app.openBackupSheet?.call(context),
                          w: 42,
                          child: BkCloud(color: pk.fg),
                        ),
                      ),
                      Container(width: 1, height: 18, color: pk.fg.withValues(alpha: .2)),
                      btn(
                        label: t.setT,
                        onTap: () => app.openSettings?.call(context),
                        w: 42,
                        child: Icon2(I.gear, size: 19, color: pk.fg),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _hiColor(Pal p) {
    final s = p.sky;
    // the prototype's --hi: the theme's ink colour, light on the jade and night skies
    // contrast measured on each sky (≥ 4.5:1 at 14 px)
    return switch (s.key) {
      'giok' || 'giokm' => const Color(0xFF8FF0C8),
      'malam' => const Color(0xFFFFC2AE),
      'sore' => const Color(0xFF122A44),
      _ => const Color(0xFF782E1B),
    };
  }
}

/// the 护 coin: still (no pulse, no dot; donations stay honest)
class _Coin extends StatelessWidget {
  final double size;
  final Color color;
  const _Coin({required this.size, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(color, Colors.white, .35)!, color],
      ),
      border: Border.all(color: Color.lerp(color, Colors.black, .25)!, width: 1),
    ),
    alignment: Alignment.center,
    child: Text(
      '护',
      textScaler: TextScaler.noScaling,
      style: F.s(size * .58, family: F.brush, c: Color.lerp(color, Colors.black, .62), h: 1),
    ),
  );
}

/// HSK | BCT: a lens on a spring that can also be dragged
class WorldSwitch extends StatefulWidget {
  final bool bct;
  const WorldSwitch({super.key, required this.bct});
  @override
  State<WorldSwitch> createState() => _WorldSwitchState();
}

class _WorldSwitchState extends State<WorldSwitch> with SingleTickerProviderStateMixin {
  late final AnimationController _x = AnimationController.unbounded(vsync: this, value: widget.bct ? 1 : 0);
  static const segW = 58.0;

  @override
  void didUpdateWidget(WorldSwitch o) {
    super.didUpdateWidget(o);
    if (o.bct != widget.bct && !_x.isAnimating) springTo(_x, widget.bct ? 1 : 0, Spr.lens, calm: calmOf(context));
  }

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  void _pick(bool bct) {
    springTo(_x, bct ? 1 : 0, Spr.lens, calm: calmOf(context));
    // the whole screen changes world behind a wall of mist
    if (bct != app.bctMode) WorldShift.go(context, bct);
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final pk = p.skyInk();
    return NoPager(
      child: Semantics(
        label: app.t.worldL,
        child: Glass(
          radius: 16,
          height: 32,
          padding: const EdgeInsets.all(3),
          child: GestureDetector(
            onHorizontalDragUpdate: (d) => _x.value = (_x.value + d.delta.dx / segW).clamp(-.15, 1.15),
            onHorizontalDragEnd: (d) {
              final v = d.velocity.pixelsPerSecond.dx / segW;
              final to = (_x.value + v * .12).round().clamp(0, 1) == 1;
              _pick(to);
            },
            child: SizedBox(
              width: segW * 2,
              child: Stack(
                children: [
                  AnimatedBuilder(
                    animation: _x,
                    builder: (c, _) => Positioned(
                      left: _x.value.clamp(-.15, 1.15) * segW,
                      top: 0,
                      bottom: 0,
                      width: segW,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: th.acc,
                          borderRadius: BorderRadius.circular(13),
                          boxShadow: sh([
                            BoxShadow(
                              color: th.acc.withValues(alpha: .45),
                              offset: const Offset(0, 4),
                              blurRadius: 10,
                              spreadRadius: -4,
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (final (i, l) in [(0, 'HSK'), (1, 'BCT')])
                        Expanded(
                          child: Press(
                            onTap: () => _pick(i == 1),
                            scale: .94,
                            selected: (i == 1) == widget.bct,
                            label: l,
                            child: Center(
                              child: AnimatedBuilder(
                                animation: _x,
                                builder: (c, _) {
                                  final on = 1 - (_x.value - i).abs().clamp(0.0, 1.0);
                                  return Text(
                                    l,
                                    textScaler: TextScaler.noScaling,
                                    style: F.s(12.5, w: FontWeight.w700, c: Color.lerp(pk.fg, Pal.on(th.acc), on)),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- the orb where the sun was
class _HomeOrb extends StatelessWidget {
  final double size;
  const _HomeOrb({required this.size});
  @override
  Widget build(BuildContext context) {
    final r = app.lm.realm();
    final st = app.realmStage(r);
    final n = r == 0 ? 16 : 150, stage = st?.i ?? 0;
    final t = app.t;
    final copy = LaoshiCopy(app.lang);
    final sp = Th.of(context).p.sky;
    final showHint = !LaoshiEngine.hintSeen(app);
    return NoPager(
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          SizedBox.square(
            dimension: size,
            // the orb flies into Laoshi Huhu (Flight); it is hidden here while its copy is on the way
            child: ValueListenableBuilder<double?>(
              valueListenable: Flight.t,
              builder: (c, v, child) => Opacity(opacity: v == null ? 1 : 0, child: child),
              child: LaoshiOrbAura(
                mood: LaoshiEngine.moodOf(app),
                pad: 4,
                child: Builder(
                  builder: (c) => WordOrb(
                    count: n,
                    home: true,
                    realm: r,
                    stage: stage,
                    semanticsLabel: '${copy.brand}, ${t.orbL(app.fmt(n))}',
                    onTap: () {
                      LaoshiEngine.markHintSeen(app);
                      Flight.orbToLaoshi(c, realm: r, stage: stage, count: n);
                    },
                  ),
                ),
              ),
            ),
          ),
          if (showHint)
            Positioned(
              bottom: -24,
              left: -12,
              right: -12,
              // as wide as the orb at most and compact chrome at large text, so it never runs off the screen
              child: IgnorePointer(
                child: Center(
                  child: Compact(
                    max: 1.15,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: sp.pc,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: sp.primary, width: 1),
                      ),
                      child: Text(
                        copy.homeHint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: F.s(11, w: FontWeight.w700, c: sp.onPc, h: 1),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- the realm in brush, its stage seal
class _RealmMark extends StatelessWidget {
  final bool short;
  const _RealmMark({required this.short});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final pk = th.p.skyInk();
    final t = app.t;
    final r = app.lm.realm();
    final st = app.realmStage(r);
    final unst = r > 0 && !app.memo('stability', app.lm.stability).ok;
    final open = r > 0 && app.lm.btOpen() && app.lm.canTest();
    // a soft halo of the sky behind dark ink; light ink (giok, night) gets a soft shade instead, so the bright mist
    // and the orb's glow behind it never wash it out
    final lightInk = pk.fg.computeLuminance() > .5;
    final halo = lightInk ? const Color(0x66000000) : th.p.sky.sky3.withValues(alpha: .7);
    final shadow = th.low
        ? null
        : [
            Shadow(color: halo, blurRadius: 16),
            Shadow(color: lightInk ? const Color(0x4D000000) : th.p.sky.sky3.withValues(alpha: .4), blurRadius: 3),
          ];
    final meaning = L10.text(t.realmM[r]);
    final note = unst ? t.unstT : (open ? t.stOpen : null);
    return Align(
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: .62,
        alignment: Alignment.centerLeft,
        child: Press(
          onTap: () => app.openRealm?.call(context),
          scale: .97,
          label:
              '${t.realmL} ${app.rn[r]}, $meaning${st != null && r > 0 ? ', ${L10.text(t.stageM[st.i])}' : ''}${note != null ? '. $note' : ''}',
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        app.rn[r],
                        textScaler: TextScaler.noScaling,
                        style: F.s(short ? 46 : 56, family: F.brush, c: pk.fg, h: 1).copyWith(shadows: shadow),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meaning,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: F.s(14.5, w: FontWeight.w600, c: pk.fg, h: 1.25).copyWith(shadows: shadow),
                    ),
                    if (note != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: F
                            .s(12.5, w: FontWeight.w700, c: unst ? th.p.sky.primary : pk.fg)
                            .copyWith(shadows: shadow),
                      ),
                    ],
                  ],
                ),
              ),
              if (r > 0 && st != null) ...[const SizedBox(width: 10), StageSeal(stage: st.i)],
            ],
          ),
        ),
      ),
    );
  }
}

/// the small red seal of the stage: 初期 / 中期 / 后期 / 圆满, top to bottom, a little askew
class StageSeal extends StatelessWidget {
  final int stage;
  final double w;
  const StageSeal({super.key, required this.stage, this.w = 24});
  @override
  Widget build(BuildContext context) {
    const names = ['初期', '中期', '后期', '圆满'];
    final chars = names[stage.clamp(0, 3)].characters.toList();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Transform.rotate(
        angle: -.052,
        child: Container(
          width: w,
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFB4321F),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0x66FBEBDA), width: 1.5),
          ),
          child: Column(
            children: [
              for (final c in chars)
                Text(
                  c,
                  textScaler: TextScaler.noScaling,
                  style: F.s(12, w: FontWeight.w700, family: F.hz, c: const Color(0xFFFBEBDA), h: 1.15),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- integrated stage + 3D path strip (inside Today card)
class _StageStrip extends StatelessWidget {
  final ActivePathSnapshot snap;
  final bool short;
  const _StageStrip({required this.snap, required this.short});

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final copy = SyllabusCopy(app.lang);
    final r = app.lm.realm();
    final st = app.realmStage(r);
    final share = st?.share ?? 0;
    const seg = [(0.0, .25), (.25, .5), (.5, .8), (.8, .8001)];
    const zh = ['初', '中', '后', '圆'];
    final cur = st?.i ?? 0;

    final row = Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Pal.sealRedA, Pal.sealRedB]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              snap.levelTag,
              style: F.s(11.5, w: FontWeight.w800, c: Pal.sealInk),
            ),
          ),
          const SizedBox(width: 8),
          for (var k = 0; k < 4; k++) ...[
            if (k > 0) const SizedBox(width: 5),
            Opacity(
              opacity: k <= cur || r == 0 ? 1 : .48,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SegBar(
                    width: 18,
                    value: r == 0
                        ? (k == 0 ? (snap.stage0Done / SyllabusEngine.stage0Total).clamp(0.0, 1.0) : 0)
                        : ((share - seg[k].$1) / (seg[k].$2 - seg[k].$1)).clamp(0.0, 1.0),
                    track: p.line,
                    fill: p.gold,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    zh[k],
                    textScaler: TextScaler.noScaling,
                    style: F.s(11, family: F.hz, w: FontWeight.w700, c: p.fg),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(width: 8),
          // the button keeps to the right and shortens its name on a narrow phone ("Peta Bab" / "Chapter Map", v2.1)
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: Press(
                onTap: () => app.go('syllabus'),
                scale: .95,
                label: '${copy.titleHsk} · ${snap.levelTag}',
                child: Container(
                  constraints: const BoxConstraints(minHeight: 38),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: p.sky.pc,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          copy.mapBtn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: F.s(12, w: FontWeight.w800, c: p.sky.onPc),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon2(I.chevRight, size: 13, color: p.sky.onPc),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    // "Peta Bab" explained once, under the strip (v2.1)
    final note = TermHelp.show(app, TermHelp.map);
    return Padding(
      padding: EdgeInsets.only(bottom: short ? 8 : 10),
      child: !note
          ? row
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [row, const SizedBox(height: 6), TermLine(TermHelp.text(app, TermHelp.map))],
            ),
    );
  }
}

/// a stage segment that fills on a spring the first time it is seen (transform only)
class _SegBar extends StatelessWidget {
  final double value;
  final double width;
  final Color track, fill;
  const _SegBar({required this.value, required this.track, required this.fill, this.width = 28});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(2),
    child: SizedBox(
      width: width,
      height: 4,
      child: Stack(
        children: [
          Positioned.fill(child: ColoredBox(color: track)),
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value),
              duration: motion(context, 1200),
              curve: Curves.easeOutCubic,
              builder: (c, v, child) =>
                  FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: v, child: child),
              child: ColoredBox(color: fill),
            ),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------- unified curriculum & today's practice (paper)
class _Today extends StatelessWidget {
  final bool short;
  const _Today({required this.short});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final lm = app.lm;
    final part = app.dayPart();
    final copy = SyllabusCopy(app.lang);
    final snap = SyllabusEngine.activeSnapshot(app);

    Widget card(Widget child) =>
        Glass(radius: 24, padding: EdgeInsets.fromLTRB(16, short ? 10 : 14, 14, short ? 12 : 14), child: child);
    final title = Text(
      L10.text(t.sessP[part]),
      style: F.s(short ? 19 : 21, family: F.news, w: FontWeight.w500, c: p.fg, ls: -.2, h: 1.15),
    );

    if (app.isNewbie()) {
      return card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StageStrip(snap: snap, short: short),
            Divider(height: 1, color: p.line),
            SizedBox(height: short ? 8 : 10),
            Semantics(
              header: true,
              child: Text(
                t.nbT,
                style: F.s(short ? 19 : 21, family: F.news, w: FontWeight.w500, c: p.fg),
              ),
            ),
            const SizedBox(height: 8),
            _Way(
              pri: true,
              title: snap.inStage0 ? copy.ctaStage0(snap.stage0Done + 1) : t.nbZero,
              sub: snap.inStage0 ? copy.stage0Meta(snap.stage0Done, SyllabusEngine.stage0Total) : t.nbZeroS,
              onTap: () => launchSyllabusNextStep(context),
            ),
            const SizedBox(height: 8),
            _Way(pri: false, title: t.nbTest, sub: t.nbTestS, onTap: () => app.go('placement')),
          ],
        ),
      );
    }

    final P = app.memo('plan', () => lm.plan());
    final todo = !P.rest && P.newToday + P.revToday > 0;
    final min = math.max(1, ((P.revToday * P.sp.rev + P.newToday * P.sp.neu) / 60).round());
    app.syncWidget(todo ? '${P.revToday}·${P.newToday}' : t.planDone);
    app.syncReminder();
    final pillC = p.sky.pc, pillInk = p.sky.onPc;
    Widget pill(String s, {Color? bg, Color? ink, VoidCallback? onTap, String? label}) {
      final w = Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: bg ?? pillC, borderRadius: BorderRadius.circular(999)),
        alignment: Alignment.center,
        child: Text(
          s,
          style: F.s(12, w: FontWeight.w700, c: ink ?? pillInk),
        ),
      );
      return onTap == null
          ? w
          : Press(
              onTap: onTap,
              scale: .94,
              label: label ?? s,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Center(child: w),
              ),
            );
    }

    if (P.rest) {
      return card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StageStrip(snap: snap, short: short),
            Divider(height: 1, color: p.line),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '闭关 ',
                          style: F.s(20, family: F.brush, c: p.elWater),
                        ),
                        TextSpan(text: t.planRestT),
                      ],
                    ),
                    style: F.s(short ? 18 : 20, family: F.news, w: FontWeight.w500, c: p.fg),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const _Breath(size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(t.restLine, style: F.s(13, c: p.soft, h: 1.35)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Tonal(label: t.restLight, onTap: () => app.startSession(false, quick: true)),
          ],
        ),
      );
    }
    if (!todo) {
      final tm = app.memo('dueTomorrow', () => _dueTomorrow());
      return card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StageStrip(snap: snap, short: short),
            Divider(height: 1, color: p.line),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: title),
                pill('✓ ${t.doneT}', bg: p.sky.okBg, ink: p.good),
              ],
            ),
            const SizedBox(height: 6),
            Text(t.doneSub(tm), style: F.s(13, c: p.soft, h: 1.35)),
            const SizedBox(height: 10),
            Tonal(label: t.doneAdd, onTap: () => app.startSession(true)),
          ],
        ),
      );
    }

    final quick = min >= 4;
    // 2.1: the chapter's guided lesson until it is played to the end; a revisit due takes the meta line
    final lessonCh = lessonNext(app, snap);
    final rvId = LessonMarks.dueRevisit(app);
    final rvCh = rvId == null ? null : lessonChapter(app, rvId);
    final ctaLabel = lessonCh != null ? lessonCta(app, lessonCh.id).$1 : switch (snap.nextKind) {
      NextPillarKind.stage0 => copy.ctaStage0(snap.stage0Done + 1),
      NextPillarKind.words => copy.ctaWords(snap.chapterTag, P.newToday, P.revToday),
      NextPillarKind.grammar => copy.ctaGrammar(snap.chapterTag),
      NextPillarKind.mission => copy.ctaMission(snap.chapterTag),
      NextPillarKind.realmExam => copy.ctaRealmExam,
      NextPillarKind.nextChapter => copy.ctaNextChapter(snap.chapterTag),
    };

    return card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StageStrip(snap: snap, short: short),
          Divider(height: 1, color: p.line),
          SizedBox(height: short ? 7 : 9),
          // Active chapter title + exam/time goal pill
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    '${snap.chapterTag} · ${snap.chapterTitle}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: F.s(short ? 15.5 : 16.5, w: FontWeight.w800, c: p.fg, h: 1.2),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Builder(
                builder: (c) {
                  final ex = examPill(c);
                  final s = ex?.text ?? t.todoMin(min);
                  return pill(
                    s,
                    bg: ex?.bg,
                    ink: ex?.ink,
                    onTap: () => app.openGoal?.call(context, false),
                    label: '$s · ${app.goalChip()}',
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Slim 3-segment pillar mastery bar (safe at 360px & 1.6x text scale)
          Row(
            children: [
              for (var k = 0; k < snap.pillarsTotal; k++) ...[
                if (k > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: k < snap.pillarsDone
                          ? p.good
                          : (k == snap.pillarsDone ? p.gold : p.line),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          if (rvCh != null)
            Press(
              onTap: () => LessonNav.open(app, rvCh.id, revisit: true),
              label: t.lsBackTo(rvCh.titleOf(app.lang)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 32),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '回 · ${t.lsBackTo(rvCh.titleOf(app.lang))}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: F.s(13, w: FontWeight.w700, c: Th.of(context).acc),
                  ),
                ),
              ),
            )
          else
            Text(
              copy.chapterMeta(snap.pillarsDone, P.newToday, P.revToday, min),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: F.s(12, c: p.soft),
            ),
          SizedBox(height: short ? 8 : 11),
          // 1-Click Direct Execution CTA + 2-minute quick option
          Row(
            children: [
              if (quick) ...[
                Press(
                  onTap: () => app.startSession(false, quick: true),
                  scale: .92,
                  label: t.quickL,
                  child: Container(
                    width: short ? 44 : 48,
                    height: short ? 44 : 48,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: p.sky.pc),
                    alignment: Alignment.center,
                    child: Text(
                      '2′',
                      style: F.s(15, w: FontWeight.w800, c: p.sky.onPc, feat: F.tab),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Press(
                  onTap: () => launchSyllabusNextStep(context),
                  scale: .97,
                  label: ctaLabel,
                  child: Container(
                    height: short ? 44 : 48,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: p.sky.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            ctaLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: F.s(13, w: FontWeight.w800, c: p.sky.onPrimary),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon2(I.chevRight, size: 15, color: p.sky.onPrimary),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static int _dueTomorrow() {
    final lm = app.lm;
    final t = lm.now() + 1440, r = lm.dr();
    var n = 0;
    lm.mem.forEach((id, e) {
      if (lm.idx[id] != null && lm.rEff(id, e, t) < r) n++;
    });
    return n;
  }
}

/// one of the two ways in for a new learner
class _Way extends StatelessWidget {
  final bool pri;
  final String title, sub;
  final VoidCallback onTap;
  const _Way({required this.pri, required this.title, required this.sub, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final bg = pri ? th.acc : p.sky.pc;
    final fg = pri ? onAccOf(th) : p.sky.onPc;
    return Press(
      onTap: onTap,
      scale: .98,
      label: '$title. $sub',
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: F.s(15.5, w: FontWeight.w800, c: fg),
                  ),
                  Text(sub, style: F.s(12.5, c: fg)),
                ],
              ),
            ),
            pri
                ? Icon2(I.play, size: 16, color: fg)
                : Transform.rotate(
                    angle: -math.pi / 2,
                    child: Icon2(I.chev, size: 16, color: fg),
                  ),
          ],
        ),
      ),
    );
  }
}

/// the meditation day's breathing circle: in for 4 s, out for 4 s
class _Breath extends StatefulWidget {
  final double size;
  const _Breath({required this.size});
  @override
  State<_Breath> createState() => _BreathState();
}

class _BreathState extends State<_Breath> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 8));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (calmOf(context) || !qiOn) {
      _a.stop();
      _a.value = .5;
    } else if (!_a.isAnimating) {
      _a.repeat();
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final t = app.t;
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _a,
        builder: (c, _) {
          final v = _a.value;
          final s = .72 + .28 * math.sin(v * math.pi);
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: s,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.elWater.withValues(alpha: .18),
                    border: Border.all(color: p.elWater.withValues(alpha: .5), width: 1.5),
                  ),
                ),
              ),
              Text(
                L10.text(t.restBreath[v < .5 ? 0 : 1]),
                textAlign: TextAlign.center,
                style: F.s(10.5, w: FontWeight.w700, c: p.soft),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- the four pastel tiles
/// Cards · Quiz · Grammar · List, each with a live line (waiting cards, accuracy, points held, words)
class _Tiles extends StatelessWidget {
  final bool short;
  const _Tiles({required this.short});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final copy = SyllabusCopy(app.lang);
    final t = app.t;
    final subs = [for (final x in t.tileSub) L10.text(x)];
    final live = app.memo('tileLive', app.tileLive);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
          child: Text(
            copy.freePracticeHead,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: F.s(11.5, w: FontWeight.w700, c: p.soft),
          ),
        ),
        TileGrid(
      short: short,
      label: t.studyL,
      tiles: [
        HanTile(
          han: '卡',
          name: t.card,
          sub: live.due > 0 ? t.tileDue(live.due) : subs[0],
          tone: Pastel.lav,
          short: short,
          onTap: () => app.go('card'),
        ),
        HanTile(
          han: '问',
          name: t.quiz,
          sub: live.acc >= 0 ? t.tileAcc(live.acc) : subs[1],
          tone: Pastel.mint,
          short: short,
          onTap: () => app.go('quiz'),
        ),
        HanTile(
          han: '语',
          name: t.gram,
          sub: live.gTotal > 0 ? t.tileGram(live.gHeld, live.gTotal) : subs[2],
          tone: Pastel.pea,
          short: short,
          onTap: () => app.go('grammar'),
        ),
        HanTile(
          han: '词',
          name: t.list,
          sub: t.tileWords(app.fmt(live.words)),
          tone: Pastel.sky,
          short: short,
          onTap: () => app.go('list'),
        ),
      ],
    ),
      ],
    );
  }
}
