/// Laoshi Huhu (老师): Kabut Hidup zero-scroll click-click pavilion UI, subtle living orb aura,
/// 5-axis radial ink radar, 7-day forgetting weather chart with comfort threshold, continuous
/// ink-bead timeline, calligraphic 田字格 leech dissector, 10 mastery scrolls, and post-session
/// closure strip. Zero AI branding, zero TTS voice, zero chat box.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/laoshi.dart';
import '../app/laoshi_counsel.dart';
import '../app/laoshi_i18n.dart';
import '../app/syllabus.dart';
import '../app/syllabus_i18n.dart';
import '../data/words.dart' show Word;
import 'backup_sheet.dart';
import 'flight.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'laoshi_counsel_sheet.dart';
import 'motion.dart';
import 'orb.dart';
import 'qi.dart';
import 'theme.dart';
import 'word_ui.dart';
import 'write_sheet.dart';

/// Subtle mood-breathing aura around the Home / Laoshi / BCT Orb driven by the shared `qiT` clock.
class LaoshiOrbAura extends StatelessWidget {
  final LaoshiMood mood;
  final Widget child;
  final double pad;

  const LaoshiOrbAura({
    super.key,
    required this.mood,
    required this.child,
    this.pad = 6,
  });

  @override
  Widget build(BuildContext context) {
    final sp = Th.of(context).p.sky;
    final tint = switch (mood) {
      LaoshiMood.calm => sp.skytInk,
      LaoshiMood.alert => sp.primary,
      LaoshiMood.gentle => sp.mintInk,
      LaoshiMood.triumph => sp.goldBar,
      LaoshiMood.warm => sp.goldBar,
    };
    final calm = calmOf(context) || noBlur;
    return ValueListenableBuilder<double>(
      valueListenable: qiT,
      builder: (c, t, ch) {
        final phase = calm ? 0.5 : (0.5 + 0.5 * math.sin(t * 1.45));
        final alpha = 0.16 + 0.14 * phase;
        return Container(
          padding: EdgeInsets.all(pad),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: tint.withValues(alpha: 0.34 + 0.22 * phase), width: 1.5),
            boxShadow: noBlur
                ? null
                : [
                    BoxShadow(
                      color: tint.withValues(alpha: alpha),
                      blurRadius: 12 + 6 * phase,
                      spreadRadius: 1.5 * phase,
                    ),
                  ],
          ),
          child: ch,
        );
      },
      child: child,
    );
  }
}

/// Calibrated post-session reflection strip embedded cleanly inside HSK & BCT Done summaries.
class LaoshiClosingStrip extends StatelessWidget {
  final int ok;
  final int total;
  final bool bct;

  const LaoshiClosingStrip({
    super.key,
    required this.ok,
    required this.total,
    this.bct = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final sp = p.sky;
    final copy = LaoshiCopy(app.lang);
    final res = LaoshiEngine.closureRemark(app, ok: ok, total: total, bct: bct);
    final badgeBg = switch (res.mood) {
      LaoshiMood.triumph => sp.pc,
      LaoshiMood.gentle => sp.mint,
      _ => sp.skyt,
    };
    final badgeInk = switch (res.mood) {
      LaoshiMood.triumph => sp.onPc,
      LaoshiMood.gentle => sp.mintInk,
      _ => sp.skytInk,
    };
    return Press(
      onTap: () => app.go('laoshi'),
      scale: 0.975,
      label: '${copy.brand}: ${res.text}',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: p.sunk,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line, width: 1),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badgeBg,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  copy.sealZh,
                  textScaler: TextScaler.noScaling,
                  style: F.s(13, family: F.hz, w: FontWeight.w700, c: badgeInk, h: 1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      copy.brand,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: F.s(12, w: FontWeight.w700, c: p.fg),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      res.text,
                      style: F.s(12.5, c: p.soft, h: 1.35),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon2(I.chevRight, size: 16, color: p.soft),
            ],
          ),
        ),
      ),
    );
  }
}

class LaoshiScreen extends StatefulWidget {
  const LaoshiScreen({super.key});

  @override
  State<LaoshiScreen> createState() => _LaoshiScreenState();
}

class _LaoshiScreenState extends State<LaoshiScreen> {
  int _tab = 0; // 0=Racikan, 1=Cermin, 2=Ingatan, 3=Gulungan
  int? _budget;
  int _mirrorSub = 0; // 0=5 Pilar Radar, 1=7 Hari Weather
  int _leechIdx = 0;
  int _chapter = 0; // 0=Dasar, 1=Suara, 2=Kerja
  late bool _bct;
  String? _focusEl;

  @override
  void initState() {
    super.initState();
    _bct = app.bctMode;
    _consumeHooks();
    app.addListener(_onApp);
  }

  @override
  void didUpdateWidget(covariant LaoshiScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _consumeHooks();
  }

  @override
  void dispose() {
    app.removeListener(_onApp);
    super.dispose();
  }

  void _onApp() {
    if (!mounted) return;
    _consumeHooks();
    setState(() {});
  }

  void _consumeHooks() {
    if (app.laoshiFocusEl != null) {
      _focusEl = app.laoshiFocusEl;
      app.laoshiFocusEl = null;
      _bct = false;
    }
    if (app.laoshiInitTab != null) {
      _tab = app.laoshiInitTab!.clamp(0, 3);
      app.laoshiInitTab = null;
    }
  }

  void _onWorldChanged(bool bct) {
    setState(() {
      _bct = bct;
      _focusEl = null;
      _leechIdx = 0;
    });
    if (bct) {
      app.ensureBct().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  Future<void> _runAction(LaoshiAction action, {String? payload, List<Word> words = const []}) async {
    switch (action) {
      case LaoshiAction.session:
        app.setStudy('hsk');
        app.startSession(false);
      case LaoshiAction.quick:
        app.setStudy('hsk');
        app.startSession(false, quick: true);
      case LaoshiAction.preempt:
        app.setStudy('hsk');
        app.startPreemptReview();
      case LaoshiAction.leechDrill:
        if (words.isNotEmpty) {
          app.setStudy('hsk');
          app.startTargetedCards(words);
        } else if (!_bct) {
          app.setStudy('hsk');
          app.go('card');
        } else {
          app.setStudy('bct');
          app.bctPendingAct = 'review';
          app.go('home');
        }
      case LaoshiAction.ear:
        app.go('ear');
      case LaoshiAction.quiz:
        app.setStudy('hsk');
        if (words.isNotEmpty) {
          app.startTargetedQuiz(words);
        } else {
          app.go('quiz');
        }
      case LaoshiAction.grammar:
        await app.ensureGram();
        app.gramLevel = app.lm.baseLevel().clamp(1, 6);
        app.go('grammar');
      case LaoshiAction.shadowHsk:
        app.go('shadowing');
      case LaoshiAction.dailyTalk:
        await app.ensureDailyTalk();
        app.go('dailytalk');
      case LaoshiAction.hskk:
        app.setStudy('hsk');
        app.go('hskk');
      case LaoshiAction.placement:
        app.setStudy('hsk');
        app.go('placement');
      case LaoshiAction.bt:
        app.setStudy('hsk');
        app.go('bt');
      case LaoshiAction.exam:
        app.setStudy('hsk');
        app.mockMode = true;
        app.mockPick = 'hsk';
        app.go('quiz');
      case LaoshiAction.writeSheet:
        final snap = LaoshiEngine.compute(app, bctMode: _bct, budgetMin: _budget, focusElOverride: _focusEl);
        final item = snap.leeches.isNotEmpty ? snap.leeches.first : null;
        if (item != null && mounted) {
          await openWriteSheet(context, hanzi: item.hanzi, pinyin: item.pinyin, meaning: item.meaning);
        } else if (mounted) {
          final lvWords = app.by(app.lm.baseLevel().clamp(1, 6));
          if (lvWords.isNotEmpty) {
            final w = lvWords.first;
            await openWriteSheet(context, hanzi: w.h, pinyin: w.p, meaning: app.m1(w));
          }
        }
      case LaoshiAction.stats:
        if (_bct) {
          app.setStudy('bct');
          app.go('bctstats');
        } else {
          app.setStudy('hsk');
          app.go('stats');
        }
      case LaoshiAction.bctReview:
        await app.ensureBct();
        app.setStudy('bct');
        app.bctPendingAct = 'review';
        app.go('home');
      case LaoshiAction.bctNew:
        await app.ensureBct();
        app.setStudy('bct');
        app.bctPendingAct = 'cards';
        app.go('home');
      case LaoshiAction.bctTopic:
        await app.ensureBct();
        app.setStudy('bct');
        if (payload != null && payload.isNotEmpty) {
          app.bctPendingTopic = payload;
        } else {
          app.bctPendingAct = 'cards';
        }
        app.go('home');
      case LaoshiAction.bctTalk:
        app.setStudy('bct');
        app.go('talk');
      case LaoshiAction.shadowBct:
        app.setStudy('bct');
        app.go('bctshadow');
      case LaoshiAction.bctMock:
        await app.ensureBct();
        app.setStudy('bct');
        app.mockMode = true;
        app.mockPick = 'bct';
        app.mockSec = null;
        app.go('quiz');
      case LaoshiAction.backup:
        if (mounted) openBackup(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final pk = p.skyInk();
    final sp = p.sky;
    final copy = LaoshiCopy(app.lang);
    final snap = LaoshiEngine.compute(
      app,
      bctMode: _bct,
      budgetMin: _budget,
      focusElOverride: _focusEl,
    );
    final mq = MediaQuery.of(context);
    final textScale = mq.textScaler.scale(14) / 14.0;

    return LayoutBuilder(
      builder: (context, bc) {
        final useScroll = bc.maxHeight < 720 || textScale > 1.25;
        final orbSize = useScroll ? 58.0 : 72.0;

        final header = SkyZone(
          mist: true,
          child: Row(
            children: [
              RoundBtn(
                icon: I.back,
                label: app.t.back,
                size: 44,
                onTap: () => app.go(app.backTarget()),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            copy.brand,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: F.s(18, family: F.news, w: FontWeight.w600, c: pk.fg, h: 1.1),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: sp.pc,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            copy.sealZh,
                            textScaler: TextScaler.noScaling,
                            style: F.s(12, family: F.hz, w: FontWeight.w700, c: sp.onPc, h: 1),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      snap.subTag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: F.s(12, w: FontWeight.w600, c: pk.fg, h: 1.2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _WorldToggle(
                bct: _bct,
                copy: copy,
                onSelect: _onWorldChanged,
              ),
            ],
          ),
        );

        final hero = _HeroBanner(
          snap: snap,
          copy: copy,
          orbSize: orbSize,
          onEnergyTap: (e) {
            LaoshiEngine.setEnergy(app, e);
            setState(() {});
          },
          onOpenCounsel: () {
            openLaoshiCounseling(
              context,
              snap: snap,
              onRun: _runAction,
              onChanged: () {
                if (mounted) setState(() {});
              },
            );
          },
        );

        final seals = _FourSeals(
          active: _tab,
          discoveredCount: snap.discoveredCount,
          copy: copy,
          onSelect: (idx) => setState(() => _tab = idx),
        );

        final stageContent = AnimatedSwitcher(
          duration: motion(context, 220),
          transitionBuilder: inkSwap,
          child: KeyedSubtree(
            key: ValueKey('${_bct ? 'bct' : 'hsk'}_$_tab'),
            child: switch (_tab) {
              0 => _PlanStage(
                  snap: snap,
                  copy: copy,
                  scrollable: !useScroll,
                  onBudget: (m) => setState(() => _budget = m),
                  onRun: _runAction,
                ),
              1 => _MirrorStage(
                  snap: snap,
                  copy: copy,
                  subTab: _mirrorSub,
                  scrollable: !useScroll,
                  onSubTab: (i) => setState(() => _mirrorSub = i),
                  onSwitchToMemory: () => setState(() => _tab = 2),
                  onRun: _runAction,
                ),
              2 => _MemoryStage(
                  snap: snap,
                  copy: copy,
                  selectedIdx: _leechIdx.clamp(0, math.max(0, snap.leeches.length - 1)),
                  scrollable: !useScroll,
                  onSelect: (i) => setState(() => _leechIdx = i),
                  onWrite: (l) => openWriteSheet(context, hanzi: l.hanzi, pinyin: l.pinyin, meaning: l.meaning),
                  onRun: _runAction,
                ),
              _ => _ScrollsStage(
                  snap: snap,
                  copy: copy,
                  chapter: _chapter,
                  scrollable: !useScroll,
                  onChapter: (c) => setState(() => _chapter = c),
                  onOpenScroll: (s) {
                    LaoshiEngine.markScrollSeen(app, s.id);
                    _runAction(s.action);
                  },
                  onSnooze: (s) {
                    LaoshiEngine.snoozeScroll(app, s.id);
                    setState(() {});
                  },
                ),
            },
          ),
        );

        final topPad = mq.padding.top + 8;
        final botPad = mq.padding.bottom + 94;

        final innerColumn = useScroll
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  const SizedBox(height: 10),
                  hero,
                  const SizedBox(height: 10),
                  seals,
                  const SizedBox(height: 10),
                  Paper(
                    radius: 24,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: stageContent,
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  const SizedBox(height: 10),
                  hero,
                  const SizedBox(height: 10),
                  seals,
                  const SizedBox(height: 10),
                  Expanded(
                    child: Paper(
                      radius: 24,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: stageContent,
                    ),
                  ),
                ],
              );

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: useScroll
                ? SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(16, topPad, 16, botPad),
                    child: innerColumn,
                  )
                : Padding(
                    padding: EdgeInsets.fromLTRB(16, topPad, 16, botPad),
                    child: innerColumn,
                  ),
          ),
        );
      },
    );
  }
}

class _WorldToggle extends StatelessWidget {
  final bool bct;
  final LaoshiCopy copy;
  final ValueChanged<bool> onSelect;

  const _WorldToggle({
    required this.bct,
    required this.copy,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p.paper ?? Th.of(context).p;
    final sp = p.sky;
    return Container(
      height: 44,
      padding: EdgeInsets.zero,
      decoration: BoxDecoration(
        color: p.cardC,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.line, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (isBct, label) in [(false, copy.worldHsk), (true, copy.worldBct)])
            Press(
              onTap: () => onSelect(isBct),
              scale: 0.94,
              selected: bct == isBct,
              label: label,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 46, minHeight: 44),
                child: Container(
                  margin: const EdgeInsets.all(3),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: bct == isBct ? sp.pc : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    label,
                    style: F.s(12.5, w: FontWeight.w700, c: bct == isBct ? sp.onPc : p.soft, h: 1),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  final LaoshiSnapshot snap;
  final LaoshiCopy copy;
  final double orbSize;
  final ValueChanged<LaoshiEnergy> onEnergyTap;
  final VoidCallback onOpenCounsel;

  const _HeroBanner({
    required this.snap,
    required this.copy,
    required this.orbSize,
    required this.onEnergyTap,
    required this.onOpenCounsel,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final pk = p.skyInk();
    final sp = p.sky;
    final r = app.lm.realm();
    final st = app.realmStage(r);
    final stageIdx = st?.i ?? 0;

    final landingOrb = KeyedSubtree(
      key: Flight.laoshiOrb,
      child: SizedBox.square(
        dimension: orbSize,
        child: ValueListenableBuilder<double?>(
          valueListenable: Flight.t,
          builder: (c, v, child) {
            final op = v == null ? 1.0 : ((v - 0.62) / 0.28).clamp(0.0, 1.0);
            return Opacity(opacity: op, child: child);
          },
          child: LaoshiOrbAura(
            mood: snap.mood,
            pad: 4,
            child: snap.bct
                ? Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: sp.pc,
                      border: Border.all(color: sp.primary, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      copy.sealZh,
                      textScaler: TextScaler.noScaling,
                      style: F.s(orbSize * 0.34, family: F.hz, w: FontWeight.w700, c: sp.onPc, h: 1),
                    ),
                  )
                : WordOrb(
                    count: 42,
                    home: false,
                    realm: r,
                    stage: stageIdx,
                    semanticsLabel: copy.orbSemantics,
                  ),
          ),
        ),
      ),
    );

    final energySpecs = <(LaoshiEnergy e, String seal, String label)>[
      (LaoshiEnergy.fresh, '清', copy.energyFresh),
      (LaoshiEnergy.normal, '平', copy.energyNormal),
      (LaoshiEnergy.tired, '倦', copy.energyTired),
    ];

    return SkyZone(
      mist: true,
      child: Glass(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                landingOrb,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        snap.greeting,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: F.s(12.5, w: FontWeight.w700, c: pk.fg, h: 1.2),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        snap.verdict,
                        style: F.s(13.5, w: FontWeight.w500, c: pk.fg, h: 1.38),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${copy.energyLabel}:',
                  style: F.s(12, w: FontWeight.w700, c: pk.fg),
                ),
                for (final spec in energySpecs)
                  Press(
                    onTap: () => onEnergyTap(spec.$1),
                    scale: 0.94,
                    selected: snap.energy == spec.$1,
                    label: '${copy.energyLabel} ${spec.$3}',
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                      child: Center(
                        widthFactor: 1,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                          decoration: BoxDecoration(
                            color: snap.energy == spec.$1 ? sp.pc : p.cardC,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: snap.energy == spec.$1 ? sp.primary : p.line,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                spec.$2,
                                textScaler: TextScaler.noScaling,
                                style: F.s(
                                  12.5,
                                  family: F.hz,
                                  w: FontWeight.w700,
                                  c: snap.energy == spec.$1 ? sp.onPc : p.soft,
                                  h: 1,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                spec.$3,
                                style: F.s(
                                  12,
                                  w: FontWeight.w700,
                                  c: snap.energy == spec.$1 ? sp.onPc : p.fg,
                                  h: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (!snap.hideMilestone && snap.milestoneLine != null) ...[
              const SizedBox(height: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    snap.milestoneLine!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: F.s(12, w: FontWeight.w700, c: pk.fg, feat: F.tab),
                  ),
                  const SizedBox(height: 5),
                  FillBar(
                    value: snap.milestonePct,
                    color: sp.goldBar,
                    track: sp.bandHi,
                    height: 4,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Builder(
              builder: (context) {
                final cc = CounselCopy(app.lang);
                final pact = snap.activePact;
                final hasPact = pact != null;
                final title = hasPact
                    ? cc.heroPactLine(snap.activePactDay, cc.pactName(pact.kind))
                    : cc.heroBtnTitle;
                return Press(
                  onTap: onOpenCounsel,
                  scale: 0.975,
                  label: title,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                      decoration: BoxDecoration(
                        color: hasPact ? sp.mint : p.cardC,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: hasPact ? sp.mintInk.withValues(alpha: 0.35) : p.line,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: hasPact ? p.cardC : sp.pc,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              cc.sealZh,
                              textScaler: TextScaler.noScaling,
                              style: F.s(
                                13.5,
                                family: F.hz,
                                w: FontWeight.w700,
                                c: hasPact ? sp.mintInk : sp.onPc,
                                h: 1,
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: F.s(
                                12.5,
                                w: FontWeight.w700,
                                c: hasPact ? sp.mintInk : p.fg,
                                h: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon2(I.chevRight, size: 15, color: hasPact ? sp.mintInk : p.soft),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
            Builder(
              builder: (context) {
                final sc = SyllabusCopy(app.lang);
                final active = SyllabusEngine.activeSnapshot(app);
                return Press(
                  onTap: () => app.go('syllabus'),
                  scale: 0.975,
                  label: '${sc.mapBtn} · ${active.chapterTag} ${active.chapterTitle}',
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                      decoration: BoxDecoration(
                        color: p.cardC,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.line, width: 1),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: sp.pc,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              active.levelTag,
                              style: F.s(11.5, w: FontWeight.w800, c: sp.onPc, h: 1.1),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${active.chapterTag} · ${active.chapterTitle}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: F.s(12.5, w: FontWeight.w700, c: p.fg, h: 1.2),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            sc.mapBtn,
                            style: F.s(12, w: FontWeight.w800, c: p.soft, h: 1.1),
                          ),
                          const SizedBox(width: 2),
                          Icon2(I.chevRight, size: 14, color: p.soft),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FourSeals extends StatelessWidget {
  final int active;
  final int discoveredCount;
  final LaoshiCopy copy;
  final ValueChanged<int> onSelect;

  const _FourSeals({
    required this.active,
    required this.discoveredCount,
    required this.copy,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final sp = p.sky;
    final items = [
      (0, '策', copy.sealPlan, null),
      (1, '镜', copy.sealMirror, null),
      (2, '字', copy.sealMemory, null),
      (3, '秘', copy.sealScrolls, '$discoveredCount/10'),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Press(
              onTap: () => onSelect(items[i].$1),
              scale: 0.95,
              selected: active == items[i].$1,
              label: items[i].$4 == null ? items[i].$3 : '${items[i].$3} ${items[i].$4}',
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                  decoration: BoxDecoration(
                    color: active == items[i].$1 ? sp.pc : p.cardC,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: active == items[i].$1 ? sp.primary : p.line,
                      width: active == items[i].$1 ? 1.5 : 1,
                    ),
                    boxShadow: active == items[i].$1 && !noBlur
                        ? sh([
                            BoxShadow(
                              color: sp.shadow.withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ])
                        : null,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (active == items[i].$1)
                        Positioned(
                          right: 4,
                          top: 0,
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: sp.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                items[i].$2,
                                textScaler: TextScaler.noScaling,
                                style: F.s(
                                  16,
                                  family: F.hz,
                                  w: FontWeight.w700,
                                  c: active == items[i].$1 ? sp.onPc : p.fg,
                                  h: 1.05,
                                ),
                              ),
                              if (items[i].$4 != null) ...[
                                const SizedBox(width: 4),
                                Text(
                                  items[i].$4!,
                                  style: F.s(
                                    10.5,
                                    w: FontWeight.w700,
                                    c: active == items[i].$1 ? sp.onPc : p.soft,
                                    feat: F.tab,
                                    h: 1,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              items[i].$3,
                              maxLines: 1,
                              style: F.s(
                                11.5,
                                w: FontWeight.w700,
                                c: active == items[i].$1 ? sp.onPc : p.soft,
                                feat: F.tab,
                                h: 1.1,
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
        ],
      ],
    );
  }
}

class _PlanStage extends StatelessWidget {
  final LaoshiSnapshot snap;
  final LaoshiCopy copy;
  final bool scrollable;
  final ValueChanged<int> onBudget;
  final Future<void> Function(LaoshiAction action, {String? payload, List<Word> words}) onRun;

  const _PlanStage({
    required this.snap,
    required this.copy,
    required this.scrollable,
    required this.onBudget,
    required this.onRun,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final sp = p.sky;
    final isCalm = snap.energy == LaoshiEnergy.tired || snap.mood == LaoshiMood.gentle || snap.mood == LaoshiMood.calm;
    final primaryStep = snap.steps.isNotEmpty ? snap.steps.first : null;

    final listBody = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < snap.steps.length; i++)
          _StepRow(
            step: snap.steps[i],
            copy: copy,
            isFirst: i == 0,
            isLast: i == snap.steps.length - 1,
            onTap: () => onRun(snap.steps[i].action, payload: snap.steps[i].payload, words: snap.steps[i].targetWords),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: scrollable ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final m in snap.budgetOptions)
                  Press(
                    onTap: () => onBudget(m),
                    scale: 0.94,
                    selected: snap.budgetMin == m,
                    label: copy.minLabel(m),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 50, minHeight: 44),
                      child: Center(
                        widthFactor: 1,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: snap.budgetMin == m ? sp.pc : p.sunk,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: snap.budgetMin == m ? sp.primary : p.line, width: 1),
                          ),
                          child: Text(
                            copy.minLabel(m),
                            style: F.s(13, w: FontWeight.w700, c: snap.budgetMin == m ? sp.onPc : p.fg, feat: F.tab, h: 1),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: p.sunk,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.line, width: 1),
              ),
              child: Text(
                'FSRS-6 · ${snap.steps.length}×',
                style: F.s(11.5, w: FontWeight.w700, c: p.soft, feat: F.tab, h: 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (scrollable)
          Expanded(
            child: SingleChildScrollView(
              child: listBody,
            ),
          )
        else
          listBody,
        const SizedBox(height: 12),
        if (primaryStep != null)
          GoBtn(
            label: isCalm ? copy.startCalmCta(snap.budgetMin) : copy.startCta(snap.budgetMin),
            wide: true,
            onTap: () => onRun(primaryStep.action, payload: primaryStep.payload, words: primaryStep.targetWords),
          ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  final LaoshiStep step;
  final LaoshiCopy copy;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onTap;

  const _StepRow({
    required this.step,
    required this.copy,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final sp = p.sky;
    final activeColor = step.done ? p.good : sp.primary;

    final bead = step.done
        ? Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.good,
            ),
            child: Center(child: Icon2(I.check, size: 11, color: Pal.on(p.good))),
          )
        : isFirst
            ? Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: sp.primary,
                ),
                child: Center(
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: sp.onPrimary,
                    ),
                  ),
                ),
              )
            : Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.cardC,
                  border: Border.all(color: activeColor, width: 2),
                ),
              );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Expanded(
                  child: isFirst
                      ? const SizedBox()
                      : Center(child: Container(width: 1.5, color: p.line)),
                ),
                bead,
                Expanded(
                  child: isLast
                      ? const SizedBox()
                      : Center(child: Container(width: 1.5, color: p.line)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
              child: Press(
                onTap: onTap,
                scale: 0.975,
                label: '${step.title}. ${step.detail}',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 54),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      color: p.sunk,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: isFirst ? sp.primary : p.line, width: 1),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      step.title,
                                      style: F.s(13.5, w: FontWeight.w700, c: p.fg, h: 1.2),
                                    ),
                                  ),
                                  if (step.done)
                                    Container(
                                      margin: const EdgeInsets.only(left: 6),
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(color: sp.mint, borderRadius: BorderRadius.circular(8)),
                                      child: Text(copy.doneTag, style: F.s(11, w: FontWeight.w700, c: sp.mintInk, h: 1)),
                                    )
                                  else if (step.isNew)
                                    Container(
                                      margin: const EdgeInsets.only(left: 6),
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(color: sp.lav, borderRadius: BorderRadius.circular(8)),
                                      child: Text(copy.newTag, style: F.s(11, w: FontWeight.w700, c: sp.lavInk, h: 1)),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                step.detail,
                                style: F.s(12, c: p.soft, h: 1.3),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          copy.minLabel(step.minutes),
                          style: F.s(12, w: FontWeight.w700, c: p.soft, feat: F.tab),
                        ),
                        const SizedBox(width: 4),
                        Icon2(I.chevRight, size: 16, color: p.soft),
                      ],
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

class _MirrorStage extends StatelessWidget {
  final LaoshiSnapshot snap;
  final LaoshiCopy copy;
  final int subTab;
  final bool scrollable;
  final ValueChanged<int> onSubTab;
  final VoidCallback onSwitchToMemory;
  final Future<void> Function(LaoshiAction action, {String? payload, List<Word> words}) onRun;

  const _MirrorStage({
    required this.snap,
    required this.copy,
    required this.subTab,
    required this.scrollable,
    required this.onSubTab,
    required this.onSwitchToMemory,
    required this.onRun,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final sp = p.sky;
    final radarSummary = snap.pillars.map((e) => '${e.label} ${e.score}%').join(', ');
    final weatherSummary = [
      for (var i = 0; i < math.min(snap.forecast7.length, snap.dayLabels.length); i++)
        '${snap.dayLabels[i]} ${snap.forecast7[i]}',
    ].join(', ');

    final innerContent = subTab == 0
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: '${copy.subRadar}: $radarSummary',
                child: SizedBox(
                  height: 174,
                  child: CustomPaint(
                    painter: _RadarPainter(
                      pillars: snap.pillars,
                      weakIdx: snap.weakPillarIndex,
                      lineColor: p.line,
                      fillColor: sp.primary,
                      dotBg: p.cardC,
                      labelColor: p.fg,
                      subColor: p.soft,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _ForensicBox(
                forensic: snap.forensic,
                onTapAction: () {
                  if (snap.forensic.kind == ForensicKind.visualTwin) {
                    onSwitchToMemory();
                  } else if (snap.forensic.action != null) {
                    onRun(snap.forensic.action!);
                  }
                },
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: '${copy.subWeather}: $weatherSummary',
                child: SizedBox(
                  height: 146,
                  child: CustomPaint(
                    painter: _WeatherPainter(
                      counts: snap.forecast7,
                      labels: snap.dayLabels,
                      cliffDay: snap.cliffDay,
                      barColor: sp.primary,
                      cliffColor: sp.goldBar,
                      mutedBarColor: p.sunk,
                      textColor: p.fg,
                      subColor: p.soft,
                      gridColor: p.line,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: p.sunk,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.line, width: 1),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            snap.cliffDay > 0 && snap.cliffDay < snap.dayLabels.length
                                ? copy.weatherCliffMsg(snap.cliffCount, snap.dayLabels[snap.cliffDay])
                                : copy.weatherBalanced,
                            style: F.s(13, w: FontWeight.w700, c: p.fg, h: 1.25),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            copy.peakHourLine(snap.peakHour, snap.fsrsPersonalized, snap.fsrsReviewCount),
                            style: F.s(12, c: p.soft, h: 1.3),
                          ),
                        ],
                      ),
                    ),
                    if (snap.cliffDay > 0 && !snap.bct) ...[
                      const SizedBox(width: 8),
                      Press(
                        onTap: () => onRun(LaoshiAction.preempt),
                        scale: 0.94,
                        label: copy.preemptBtn(math.min(10, (snap.cliffCount / 3).ceil().clamp(6, 12))),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 64, minHeight: 44),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: sp.pc,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: sp.primary, width: 1),
                            ),
                            child: Text(
                              copy.preemptBtn(math.min(10, (snap.cliffCount / 3).ceil().clamp(6, 12))),
                              style: F.s(12.5, w: FontWeight.w700, c: sp.onPc, h: 1),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: scrollable ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Row(
          children: [
            for (final (idx, label) in [(0, copy.subRadar), (1, copy.subWeather)]) ...[
              if (idx > 0) const SizedBox(width: 8),
              Expanded(
                child: Press(
                  onTap: () => onSubTab(idx),
                  scale: 0.95,
                  selected: subTab == idx,
                  label: label,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: subTab == idx ? sp.pc : p.sunk,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: subTab == idx ? sp.primary : p.line, width: 1),
                      ),
                      child: Text(
                        label,
                        style: F.s(12.5, w: FontWeight.w700, c: subTab == idx ? sp.onPc : p.fg, h: 1),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (scrollable)
          Expanded(
            child: SingleChildScrollView(child: innerContent),
          )
        else
          innerContent,
        const SizedBox(height: 10),
        Tonal(
          height: 44,
          label: snap.bct ? copy.openBctStats : copy.openSoulStats,
          onTap: () {
            if (snap.bct) {
              app.setStudy('bct');
              app.go('bctstats');
            } else {
              app.soulPendingEl = snap.weakSoulEl;
              app.setStudy('hsk');
              app.go('soul');
            }
          },
        ),
      ],
    );
  }
}

class _ForensicBox extends StatelessWidget {
  final LaoshiForensic forensic;
  final VoidCallback onTapAction;

  const _ForensicBox({
    required this.forensic,
    required this.onTapAction,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final sp = p.sky;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: p.sunk,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  forensic.headline,
                  style: F.s(13, w: FontWeight.w700, c: p.fg, h: 1.25),
                ),
              ),
              if (forensic.actionLabel != null) ...[
                const SizedBox(width: 8),
                Press(
                  onTap: onTapAction,
                  scale: 0.94,
                  label: forensic.actionLabel!,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: sp.pc,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        forensic.actionLabel!,
                        style: F.s(11.5, w: FontWeight.w700, c: sp.onPc, h: 1),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            forensic.detail,
            style: F.s(12, c: p.soft, h: 1.35),
          ),
        ],
      ),
    );
  }
}

class _MemoryStage extends StatelessWidget {
  final LaoshiSnapshot snap;
  final LaoshiCopy copy;
  final int selectedIdx;
  final bool scrollable;
  final ValueChanged<int> onSelect;
  final Future<void> Function(LaoshiLeech leech) onWrite;
  final Future<void> Function(LaoshiAction action, {String? payload, List<Word> words}) onRun;

  const _MemoryStage({
    required this.snap,
    required this.copy,
    required this.selectedIdx,
    required this.scrollable,
    required this.onSelect,
    required this.onWrite,
    required this.onRun,
  });

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final sp = p.sky;
    if (snap.leeches.isEmpty) {
      return Center(child: Text(copy.fxFreshHeadline, style: F.s(13.5, c: p.soft)));
    }
    final cur = snap.leeches[selectedIdx];
    final hskDrillWords = [
      if (cur.word != null) cur.word!,
      for (final l in snap.leeches)
        if (l.word != null && l.word!.id != cur.word?.id) l.word!,
    ];

    final detailCard = AnimatedSwitcher(
      duration: motion(context, 180),
      transitionBuilder: inkSwap,
      child: Container(
        key: ValueKey(cur.hanzi),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: p.sunk,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.line, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: p.cardC,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.line, width: 1),
                  ),
                  child: CustomPaint(
                    painter: _TianGridPainter(p.line),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            cur.hanzi,
                            style: F.s(26, family: F.hz, w: FontWeight.w700, c: p.fg, h: 1),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cur.pinyin,
                        style: F.s(14, w: FontWeight.w700, c: p.fg, h: 1.2),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        cur.meaning,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: F.s(13, w: FontWeight.w500, c: p.soft, h: 1.25),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Spk(cur.hanzi, pinyin: cur.pinyin, size: 44),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                SoftPill(
                  cur.isStarter ? copy.starterBadge : copy.recallBadge(cur.recallPct),
                  bg: cur.isStarter ? sp.mint : sp.pc,
                  ink: cur.isStarter ? sp.mintInk : sp.onPc,
                ),
                if (cur.confusedWith != null)
                  SoftPill(
                    copy.confusedTwinBadge(cur.confusedWith!),
                    bg: sp.lav,
                    ink: sp.lavInk,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              cur.tip,
              style: F.s(12.5, c: p.fg, h: 1.38),
            ),
            if (cur.morphemeAnchor != null && cur.morphemeSiblings.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                decoration: BoxDecoration(
                  color: p.cardC,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.line, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: sp.skyt,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '构',
                            textScaler: TextScaler.noScaling,
                            style: F.s(11, family: F.hz, w: FontWeight.w700, c: sp.skytInk, h: 1),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            copy.morphemeFamilyLabel(cur.morphemeAnchor!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: F.s(11.5, w: FontWeight.w700, c: p.soft, h: 1.2),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        for (final sib in cur.morphemeSiblings)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: p.sunk,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: p.line, width: 1),
                            ),
                            child: Text(
                              '${sib.hanzi} · ${sib.meaning}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: F.s(11.5, w: FontWeight.w600, c: p.fg, h: 1.15),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Tonal(
                    height: 46,
                    label: copy.writeGridBtn,
                    onTap: () => onWrite(cur),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Press(
                    onTap: () {
                      if (hskDrillWords.isNotEmpty) {
                        onRun(LaoshiAction.leechDrill, words: hskDrillWords);
                      } else if (cur.bctWord != null && cur.bctWord!.s.isNotEmpty) {
                        onRun(LaoshiAction.bctTopic, payload: cur.bctWord!.s);
                      } else {
                        onRun(LaoshiAction.bctReview);
                      }
                    },
                    scale: 0.955,
                    ripple: 999,
                    rippleColor: onAccOf(th),
                    label: copy.slowDrillBtn,
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: th.acc,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: sh([
                          BoxShadow(
                            color: th.acc.withValues(alpha: 0.35),
                            offset: const Offset(0, 8),
                            blurRadius: 18,
                            spreadRadius: -10,
                          ),
                        ]),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon2(I.play, size: 12, color: onAccOf(th), width: 2.3),
                          const SizedBox(width: 7),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                copy.slowDrillBtn,
                                maxLines: 1,
                                style: F.s(14, w: FontWeight.w700, c: onAccOf(th), h: 1),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: scrollable ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Row(
          children: [
            for (var i = 0; i < snap.leeches.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Press(
                  onTap: () => onSelect(i),
                  scale: 0.94,
                  selected: i == selectedIdx,
                  label: snap.leeches[i].hanzi,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 58),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.fromLTRB(6, 8, 6, 7),
                      decoration: BoxDecoration(
                        color: i == selectedIdx ? sp.pc : p.sunk,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: i == selectedIdx ? sp.primary : p.line, width: 1),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              snap.leeches[i].hanzi,
                              style: F.s(
                                18,
                                family: F.hz,
                                w: FontWeight.w700,
                                c: i == selectedIdx ? sp.onPc : p.fg,
                                h: 1,
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            width: 24,
                            height: 3,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              color: snap.leeches[i].isStarter
                                  ? p.good
                                  : (snap.leeches[i].recallPct >= 85
                                      ? p.good
                                      : (snap.leeches[i].recallPct >= 65 ? sp.goldBar : p.bad)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (scrollable)
          Expanded(
            child: SingleChildScrollView(child: detailCard),
          )
        else
          detailCard,
      ],
    );
  }
}

class _ScrollsStage extends StatelessWidget {
  final LaoshiSnapshot snap;
  final LaoshiCopy copy;
  final int chapter;
  final bool scrollable;
  final ValueChanged<int> onChapter;
  final ValueChanged<LaoshiScroll> onOpenScroll;
  final ValueChanged<LaoshiScroll> onSnooze;

  const _ScrollsStage({
    required this.snap,
    required this.copy,
    required this.chapter,
    required this.scrollable,
    required this.onChapter,
    required this.onOpenScroll,
    required this.onSnooze,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final sp = p.sky;
    final list = snap.scrolls.where((s) => s.chapter == chapter).toList();

    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _ScrollRow(
            item: list[i],
            copy: copy,
            onOpen: () => onOpenScroll(list[i]),
            onSnooze: () => onSnooze(list[i]),
          ),
        ],
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: scrollable ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Row(
          children: [
            for (var i = 0; i < copy.chapters.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Press(
                  onTap: () => onChapter(i),
                  scale: 0.94,
                  selected: i == chapter,
                  label: copy.chapters[i],
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: i == chapter ? sp.pc : p.sunk,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: i == chapter ? sp.primary : p.line, width: 1),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          copy.chapters[i],
                          style: F.s(12, w: FontWeight.w700, c: i == chapter ? sp.onPc : p.fg, h: 1),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (scrollable)
          Expanded(
            child: SingleChildScrollView(child: rows),
          )
        else
          rows,
      ],
    );
  }
}

class _ScrollRow extends StatelessWidget {
  final LaoshiScroll item;
  final LaoshiCopy copy;
  final VoidCallback onOpen;
  final VoidCallback onSnooze;

  const _ScrollRow({
    required this.item,
    required this.copy,
    required this.onOpen,
    required this.onSnooze,
  });

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final sp = p.sky;
    final tag = item.discovered
        ? copy.discoveredTag
        : (item.snoozed ? copy.snoozedTag : (item.recommended ? copy.recommendedTag : null));
    final tagBg = item.discovered ? sp.mint : (item.recommended ? sp.lav : p.surface);
    final tagInk = item.discovered ? sp.mintInk : (item.recommended ? sp.lavInk : p.soft);

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: p.sunk,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: item.recommended ? sp.primary : p.line, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: item.discovered ? sp.mint : sp.pc,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              item.seal,
              textScaler: TextScaler.noScaling,
              style: F.s(15, family: F.hz, w: FontWeight.w700, c: item.discovered ? sp.mintInk : sp.onPc, h: 1),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: F.s(13, w: FontWeight.w700, c: p.fg, h: 1.2),
                ),
                const SizedBox(height: 2),
                Text(
                  item.why,
                  style: F.s(11.5, c: p.soft, h: 1.3),
                ),
                if (tag != null) ...[
                  const SizedBox(height: 4),
                  SoftPill(tag, bg: tagBg, ink: tagInk),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Press(
                onTap: onOpen,
                scale: 0.94,
                label: '${copy.openToolBtn} ${item.title}',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 56, minHeight: 44),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: sp.pc,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      copy.openToolBtn,
                      style: F.s(12, w: FontWeight.w700, c: sp.onPc, h: 1),
                    ),
                  ),
                ),
              ),
              if (!item.discovered && !item.snoozed)
                Press(
                  onTap: onSnooze,
                  scale: 0.94,
                  label: '${copy.snoozeBtn} ${item.title}',
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 56, minHeight: 44),
                    child: Center(
                      child: Text(
                        copy.snoozeBtn,
                        style: F.s(11.5, w: FontWeight.w600, c: p.soft, h: 1),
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
}

class _TianGridPainter extends CustomPainter {
  final Color lineColor;
  const _TianGridPainter(this.lineColor);

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0;
    final midX = s.width / 2;
    final midY = s.height / 2;
    for (double y = 4; y < s.height - 4; y += 6) {
      c.drawLine(Offset(midX, y), Offset(midX, math.min(s.height - 4, y + 3)), p);
    }
    for (double x = 4; x < s.width - 4; x += 6) {
      c.drawLine(Offset(x, midY), Offset(math.min(s.width - 4, x + 3), midY), p);
    }
  }

  @override
  bool shouldRepaint(covariant _TianGridPainter old) => old.lineColor != lineColor;
}

class _RadarPainter extends CustomPainter {
  final List<LaoshiPillar> pillars;
  final int weakIdx;
  final Color lineColor;
  final Color fillColor;
  final Color dotBg;
  final Color labelColor;
  final Color subColor;

  const _RadarPainter({
    required this.pillars,
    required this.weakIdx,
    required this.lineColor,
    required this.fillColor,
    required this.dotBg,
    required this.labelColor,
    required this.subColor,
  });

  @override
  void paint(Canvas c, Size s) {
    if (pillars.length < 3 || s.width <= 0 || s.height <= 0) return;
    final n = pillars.length;
    final center = Offset(s.width / 2, s.height / 2 + 2);
    final rMax = math.min(s.width, s.height) * 0.31;

    Offset pointAt(int i, double frac) {
      final ang = -math.pi / 2 + (2 * math.pi * i / n);
      return Offset(center.dx + rMax * frac * math.cos(ang), center.dy + rMax * frac * math.sin(ang));
    }

    final gridPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final ring in const [0.33, 0.66, 1.0]) {
      final poly = Path()..moveTo(pointAt(0, ring).dx, pointAt(0, ring).dy);
      for (var i = 1; i < n; i++) {
        final pt = pointAt(i, ring);
        poly.lineTo(pt.dx, pt.dy);
      }
      poly.close();
      c.drawPath(poly, gridPaint);
    }

    for (var i = 0; i < n; i++) {
      c.drawLine(center, pointAt(i, 1.0), gridPaint);
    }

    final dataPath = Path();
    for (var i = 0; i < n; i++) {
      final frac = (pillars[i].score.clamp(8, 100)) / 100.0;
      final pt = pointAt(i, frac);
      if (i == 0) {
        dataPath.moveTo(pt.dx, pt.dy);
      } else {
        dataPath.lineTo(pt.dx, pt.dy);
      }
    }
    dataPath.close();

    c.drawPath(
      dataPath,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          rMax,
          [fillColor.withValues(alpha: 0.32), fillColor.withValues(alpha: 0.08)],
        )
        ..style = PaintingStyle.fill,
    );
    c.drawPath(
      dataPath,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    final fillDot = Paint()..style = PaintingStyle.fill;
    final coreDot = Paint()
      ..color = dotBg
      ..style = PaintingStyle.fill;
    final weakHalo = Paint()
      ..color = fillColor.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;

    for (var i = 0; i < n; i++) {
      final frac = (pillars[i].score.clamp(8, 100)) / 100.0;
      final pt = pointAt(i, frac);
      if (i == weakIdx) {
        c.drawCircle(pt, 7.5, weakHalo);
      }
      fillDot.color = i == weakIdx ? labelColor : fillColor;
      c.drawCircle(pt, i == weakIdx ? 4.4 : 3.4, fillDot);
      c.drawCircle(pt, 1.5, coreDot);

      final ang = -math.pi / 2 + (2 * math.pi * i / n);
      final lx = center.dx + (rMax + 26) * math.cos(ang);
      final ly = center.dy + (rMax + 20) * math.sin(ang);
      final tp = TextPainter(
        text: TextSpan(
          text: '${pillars[i].label}\n${pillars[i].score}%',
          style: F.s(
            11,
            w: i == weakIdx ? FontWeight.w700 : FontWeight.w600,
            c: i == weakIdx ? labelColor : subColor,
            feat: F.tab,
            h: 1.15,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 74);
      tp.paint(
        c,
        Offset(
          (lx - tp.width / 2).clamp(0.0, math.max(0.0, s.width - tp.width)),
          (ly - tp.height / 2).clamp(0.0, math.max(0.0, s.height - tp.height)),
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) =>
      old.pillars != pillars ||
      old.weakIdx != weakIdx ||
      old.fillColor != fillColor ||
      old.dotBg != dotBg ||
      old.lineColor != lineColor;
}

class _WeatherPainter extends CustomPainter {
  final List<int> counts;
  final List<String> labels;
  final int cliffDay;
  final Color barColor;
  final Color cliffColor;
  final Color mutedBarColor;
  final Color textColor;
  final Color subColor;
  final Color gridColor;

  const _WeatherPainter({
    required this.counts,
    required this.labels,
    required this.cliffDay,
    required this.barColor,
    required this.cliffColor,
    required this.mutedBarColor,
    required this.textColor,
    required this.subColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas c, Size s) {
    if (counts.isEmpty || s.width <= 0 || s.height <= 0) return;
    final n = math.min(counts.length, 7);
    final maxV = math.max(10, counts.take(n).fold<int>(0, math.max));
    const topPad = 20.0;
    const botPad = 24.0;
    final chartH = math.max(24.0, s.height - topPad - botPad);
    final colW = s.width / n;
    final barW = math.min(26.0, colW * 0.56);

    final basePaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    c.drawLine(Offset(4, topPad + chartH), Offset(s.width - 4, topPad + chartH), basePaint);

    // Subtle comfort threshold guide line at 25 cards.
    if (maxV >= 25) {
      final thY = topPad + chartH - (25 / maxV) * chartH;
      final dashPaint = Paint()
        ..color = gridColor.withValues(alpha: 0.85)
        ..strokeWidth = 1;
      for (double x = 6; x < s.width - 6; x += 8) {
        c.drawLine(Offset(x, thY), Offset(math.min(s.width - 6, x + 4), thY), dashPaint);
      }
    }

    for (var i = 0; i < n; i++) {
      final v = counts[i];
      final h = math.max(4.0, (v / maxV) * chartH);
      final cx = colW * i + colW / 2;
      final left = cx - barW / 2;
      final top = topPad + chartH - h;
      final isCliff = i == cliffDay;
      final barFill = v == 0 ? mutedBarColor : (isCliff ? cliffColor : barColor);

      final rect = Rect.fromLTWH(left, top, barW, h);
      final barPaint = Paint();
      if (v > 0) {
        barPaint.shader = ui.Gradient.linear(
          Offset(cx, top),
          Offset(cx, top + h),
          [barFill, barFill.withValues(alpha: 0.72)],
        );
      } else {
        barPaint.color = mutedBarColor;
      }

      c.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        ),
        barPaint,
      );

      final numTp = TextPainter(
        text: TextSpan(
          text: '$v',
          style: F.s(11, w: FontWeight.w700, c: isCliff ? textColor : subColor, feat: F.tab),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      numTp.paint(c, Offset(cx - numTp.width / 2, math.max(0.0, top - numTp.height - 2)));

      if (i < labels.length) {
        final lblTp = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: F.s(11, w: (isCliff || i == 0) ? FontWeight.w700 : FontWeight.w600, c: (isCliff || i == 0) ? textColor : subColor),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final lblY = topPad + chartH + 4;
        lblTp.paint(c, Offset(cx - lblTp.width / 2, lblY));
        if (i == 0) {
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(cx, lblY + lblTp.height + 2.5), width: 12, height: 2),
              const Radius.circular(1),
            ),
            Paint()..color = barColor,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WeatherPainter old) =>
      old.counts != counts || old.cliffDay != cliffDay || old.barColor != barColor || old.cliffColor != cliffColor;
}
