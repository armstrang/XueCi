/// XueCi 3D Winding Syllabus Path (Peta Silabus 3D):
/// - Symmetrical for HSK 1–6 (plus Stage 0 Foundation) & BCT A–B Career Curriculum
/// - Tactile 1-node-per-row S-curve stepping stones with Huhu (虎虎) mascot, Lacquered Gift Boxes,
///   classical Pailou phase gates (初期 · 中期 · 后期 · 圆满), and 1 focused cracked Test-Out stone (破)
/// - Interactive Stage 0 lesson modal, 3-Pillar Chapter sheet (+ optional Root Stroke boost),
///   interactive Chapter Test-Out quiz (>= 80% unlock), and 14-day Realm Jump valve
library;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/syllabus.dart';
import '../app/syllabus_i18n.dart';
import 'daily_talk.dart' show dailyStart;
import 'glass.dart';
import 'huhu_art.dart';
import 'icons.dart';
import 'theme.dart';

/// Shared 1-click direct execution used by Home's Unified Card, Laoshi Huhu, and the Syllabus Path.
/// Launches the learner straight into the next uncompleted pillar without extra intermediate screens.
Future<void> launchSyllabusNextStep(BuildContext context) async {
  final snap = SyllabusEngine.activeSnapshot(app);
  final copy = SyllabusCopy(app.lang);

  if (snap.inStage0) {
    final flags = SyllabusEngine.stage0Flags(app);
    final nextIdx = flags.indexWhere((x) => !x);
    if (nextIdx >= 0) {
      openStage0LessonSheet(context, nextIdx);
    } else {
      app.go('syllabus');
    }
    return;
  }

  if (snap.isBct) {
    final mod = snap.bctModule;
    switch (snap.nextKind) {
      case NextPillarKind.realmExam:
        app.go('exam');
      case NextPillarKind.words:
        app.go('home'); // BCT study screen hosts cards/quiz directly
      case NextPillarKind.grammar:
        app.gramBook = 'bct';
        app.gramLevel = snap.level;
        if (mod != null) SyllabusEngine.markGrammarDone(app, mod.id);
        app.go('grammar');
      case NextPillarKind.mission:
        if (mod != null) SyllabusEngine.markMissionDone(app, mod.id);
        app.go('talk');
      case NextPillarKind.nextChapter || NextPillarKind.stage0:
        app.go('syllabus');
    }
    return;
  }

  final ch = snap.hskChapter;
  switch (snap.nextKind) {
    case NextPillarKind.realmExam:
      app.go('bt');
    case NextPillarKind.words:
      app.startSession(false);
    case NextPillarKind.grammar:
      if (ch != null) {
        app.gramBook = 'h3';
        app.gramLevel = ch.level;
        if (ch.grammar.isNotEmpty) app.gramPoint = ch.grammar.first.id;
        SyllabusEngine.markGrammarDone(app, ch.id);
      }
      app.go('grammar');
    case NextPillarKind.mission:
      if (ch != null) {
        dailyStart = ch.dailyId;
        await app.ensureDailyTalk();
        SyllabusEngine.markMissionDone(app, ch.id);
        app.go('dailytalk');
      } else {
        app.go('hskk');
      }
    case NextPillarKind.nextChapter:
      app.toast(copy.crackUnlockedLabel);
      app.go('syllabus');
    case NextPillarKind.stage0:
      app.go('syllabus');
  }
}

/// Opens the interactive Stage 0 mini-lesson sheet (short reading + 1 instant check question).
void openStage0LessonSheet(BuildContext context, int index) {
  final copy = SyllabusCopy(app.lang);
  final lesson = copy.stage0Lesson(index);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _Stage0LessonSheet(index: index, lesson: lesson),
  );
}

class _Stage0LessonSheet extends StatefulWidget {
  final int index;
  final (String, String, String, String, List<String>, int) lesson;
  const _Stage0LessonSheet({required this.index, required this.lesson});
  @override
  State<_Stage0LessonSheet> createState() => _Stage0LessonSheetState();
}

class _Stage0LessonSheetState extends State<_Stage0LessonSheet> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final copy = SyllabusCopy(app.lang);
    final (title, sub, body, qPrompt, opts, ans) = widget.lesson;
    final right = _picked == ans;

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        decoration: BoxDecoration(
          color: p.cardC,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.line),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: p.sky.pc, borderRadius: BorderRadius.circular(999)),
                    child: Text('0.${widget.index + 1}', style: F.s(12, w: FontWeight.w800, c: p.sky.onPc)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(title, style: F.s(16, w: FontWeight.w800, c: p.fg)),
                  ),
                  Press(
                    onTap: () => Navigator.of(context).pop(),
                    label: copy.closeBtn,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(child: Icon2(I.close, size: 18, color: p.soft)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(sub, style: F.s(12.5, w: FontWeight.w600, c: p.soft)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.line),
                ),
                child: Text(body, style: F.s(13.5, c: p.fg, h: 1.5)),
              ),
              const SizedBox(height: 14),
              Text(qPrompt, style: F.s(13, w: FontWeight.w700, c: p.fg)),
              const SizedBox(height: 8),
              for (var i = 0; i < opts.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                Press(
                  onTap: () => setState(() => _picked = i),
                  label: opts[i],
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: _picked == i
                          ? (i == ans ? p.good.withValues(alpha: 0.16) : p.bad.withValues(alpha: 0.16))
                          : p.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _picked == i ? (i == ans ? p.good : p.bad) : p.line,
                        width: _picked == i ? 1.6 : 1,
                      ),
                    ),
                    alignment: Alignment.centerLeft,
                    child: Text(opts[i], style: F.s(13.5, w: FontWeight.w700, c: p.fg)),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  if (widget.index == 0) ...[
                    Expanded(
                      child: Press(
                        onTap: () {
                          Navigator.of(context).pop();
                          app.go('ear');
                        },
                        label: 'Audio',
                        child: Container(
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: p.line),
                          ),
                          child: Text(copy.skillName(0), style: F.s(13, w: FontWeight.w700, c: p.fg)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    flex: 2,
                    child: Press(
                      onTap: () {
                        SyllabusEngine.completeStage0Lesson(app, widget.index);
                        Navigator.of(context).pop();
                        if (SyllabusEngine.isStage0Done(app)) {
                          app.toast(copy.stage0CompleteToast);
                        } else {
                          app.toast('0.${widget.index + 1} ${copy.doneChip}');
                        }
                      },
                      label: right ? copy.doneChip : copy.markDoneAction,
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: right ? p.good : p.sky.primary,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          right ? copy.doneChip : copy.markDoneAction,
                          style: F.s(13.5, w: FontWeight.w800, c: right ? Colors.white : p.sky.onPrimary),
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
    );
  }
}

/// Main 3D Winding Syllabus Path Screen (HSK 1–6 + Stage 0, and BCT A–B).
class SyllabusScreen extends StatefulWidget {
  const SyllabusScreen({super.key});
  @override
  State<SyllabusScreen> createState() => _SyllabusScreenState();
}

class _SyllabusScreenState extends State<SyllabusScreen> {
  late int _selectedLv;
  late String _selectedBct;

  @override
  void initState() {
    super.initState();
    _syncDefaultLevel();
  }

  void _syncDefaultLevel() {
    final snap = SyllabusEngine.activeSnapshot(app);
    _selectedLv = snap.inStage0 ? 0 : (snap.isBct ? 1 : snap.level.clamp(1, 6));
    _selectedBct = app.bctBook == 'b' ? 'b' : 'a';
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final copy = SyllabusCopy(app.lang);
    final mq = MediaQuery.of(context);
    final isBct = app.bctMode;

    return ColoredBox(
      color: p.bg,
      child: Column(
        children: [
          // Top Sticky Header
          Container(
            padding: EdgeInsets.fromLTRB(14, mq.padding.top + 8, 14, 10),
            decoration: BoxDecoration(
              color: p.cardC,
              border: Border(bottom: BorderSide(color: p.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Press(
                      onTap: () => app.go(app.backTarget()),
                      label: copy.backHome,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.line),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon2(I.back, size: 16, color: p.fg),
                            const SizedBox(width: 4),
                            Text(copy.backHome, style: F.s(12.5, w: FontWeight.w700, c: p.fg)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          isBct ? copy.titleBct : copy.titleHsk,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: F.s(15, w: FontWeight.w800, c: p.fg),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Press(
                      onTap: () => _openRealmJumpSheet(context),
                      label: copy.realmJumpBtn,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        decoration: BoxDecoration(
                          color: p.sky.pc,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(copy.realmJumpBtn, style: F.s(12, w: FontWeight.w800, c: p.sky.onPc)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Level selector strip
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: isBct
                        ? [
                            for (final bk in const ['a', 'b']) ...[
                              if (bk != 'a') const SizedBox(width: 8),
                              _levelChip(
                                p,
                                label: 'BCT ${bk.toUpperCase()}',
                                active: _selectedBct == bk,
                                onTap: () => setState(() => _selectedBct = bk),
                              ),
                            ],
                          ]
                        : [
                            for (var lv = 0; lv <= 6; lv++) ...[
                              if (lv > 0) const SizedBox(width: 6),
                              _levelChip(
                                p,
                                label: lv == 0 ? copy.stage0Tab : 'HSK $lv',
                                active: _selectedLv == lv,
                                credited: (lv == 0 && SyllabusEngine.isStage0Done(app)) ||
                                    (lv > 0 && app.lm.realm() >= 2 && lv < app.lm.baseLevel()),
                                onTap: () => setState(() => _selectedLv = lv),
                              ),
                            ],
                          ],
                  ),
                ),
              ],
            ),
          ),

          // Scrollable 3D Winding Stepping-Stone Path
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, mq.padding.bottom + 36),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: isBct
                      ? _buildBctPath(context, p, copy)
                      : (_selectedLv == 0 ? _buildStage0Path(context, p, copy) : _buildHskPath(context, p, copy)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _levelChip(Pal p, {required String label, required bool active, bool credited = false, required VoidCallback onTap}) =>
      Press(
        onTap: onTap,
        label: label,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: active ? p.sky.primary : p.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? p.sky.primary : p.line),
          ),
          alignment: Alignment.center,
          child: Text(
            credited ? '$label ✓' : label,
            style: F.s(12.5, w: FontWeight.w700, c: active ? p.sky.onPrimary : p.fg),
          ),
        ),
      );

  // ---- Stage 0 3D Path ----
  Widget _buildStage0Path(BuildContext context, Pal p, SyllabusCopy copy) {
    final flags = SyllabusEngine.stage0Flags(app);
    final doneN = SyllabusEngine.stage0DoneCount(app);
    final credited = SyllabusEngine.isStage0Credited(app) || SyllabusEngine.isStage0Skipped(app);
    const xSwing = [0.0, -0.52, 0.52, -0.25];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.cardC,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.line),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(copy.stage0Header, style: F.s(14.5, w: FontWeight.w800, c: p.fg)),
                    const SizedBox(height: 3),
                    Text(copy.stage0Meta(doneN, SyllabusEngine.stage0Total), style: F.s(12, c: p.soft)),
                  ],
                ),
              ),
              if (!credited) ...[
                const SizedBox(width: 8),
                Press(
                  onTap: () {
                    SyllabusEngine.skipStage0(app);
                    app.toast(copy.stage0SkippedToast);
                    setState(() => _selectedLv = 1);
                  },
                  label: copy.stage0Skip,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.line),
                    ),
                    alignment: Alignment.center,
                    child: Text(copy.stage0Skip, style: F.s(12, w: FontWeight.w700, c: p.fg)),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: PathTrailPainter(color: p.gold.withValues(alpha: 0.30), xFractions: xSwing, rowPitch: 112),
              ),
            ),
            Column(
              children: [
                for (var i = 0; i < SyllabusEngine.stage0Total; i++) ...[
                  _stage0Row(context, p, copy, i, xSwing[i], credited || flags[i], !credited && !flags[i] && (i == 0 || flags[i - 1])),
                  const SizedBox(height: 16),
                ],
                PailouGate(zhLabel: 'HSK 1', subLabel: copy.phaseName(0)),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _stage0Row(BuildContext context, Pal p, SyllabusCopy copy, int i, double xFrac, bool done, bool active) {
    final lesson = copy.stage0Lesson(i);
    return SizedBox(
      height: 100,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (i == 1)
            Align(
              alignment: const Alignment(0.75, 0),
              child: const HuhuMascot(pose: HuhuPose.study, size: 74),
            ),
          Align(
            alignment: Alignment(xFrac, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (active) _floatingStartTag(copy.startBadge, bct: false),
                Medallion3D(
                  tone: done ? MedallionTone.jade : (active ? MedallionTone.gold : MedallionTone.locked),
                  activeAura: active,
                  semanticLabel: '0.${i + 1} ${lesson.$1}',
                  onTap: (done || active)
                      ? () => openStage0LessonSheet(context, i)
                      : () => app.toast(copy.lockedLabel),
                  child: done
                      ? const Icon(Icons.check_rounded, size: 28)
                      : (active ? Text('0.${i + 1}') : const Icon(Icons.lock_rounded, size: 22)),
                ),
                if (active) ...[
                  const SizedBox(height: 4),
                  _activeTitlePill(p, '0.${i + 1} · ${lesson.$1}'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---- HSK 1–6 Spacious 1-Node-Per-Row 3D Path ----
  Widget _buildHskPath(BuildContext context, Pal p, SyllabusCopy copy) {
    final list = SyllabusEngine.progressFor(app, _selectedLv);
    final creditedLv = app.lm.realm() >= 2 && _selectedLv < app.lm.baseLevel();
    const phaseZh = ['初期', '中期', '后期', '圆满'];
    const swing = [0.0, -0.52, -0.20, 0.52, 0.20, -0.48, 0.0, 0.48];
    final xFractions = [for (var i = 0; i < list.length; i++) swing[i % swing.length]];

    final rows = <Widget>[];
    if (creditedLv) {
      rows.add(
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: p.good.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.good.withValues(alpha: 0.5)),
          ),
          child: Text(copy.creditedBanner(_selectedLv), style: F.s(12.5, w: FontWeight.w700, c: p.fg), textAlign: TextAlign.center),
        ),
      );
    }

    int lastPhase = -1;
    final dueN = app.memo('plan', () => app.lm.plan()).revToday;
    var showedHuhuStudy = false;
    var showedHuhuGate = false;

    for (var i = 0; i < list.length; i++) {
      final cp = list[i];
      final ch = cp.ch;

      // Classical Pailou gate at every phase boundary (中期 · 后期 · 圆满)
      if (ch.phase != lastPhase) {
        if (lastPhase >= 0) {
          rows.add(const SizedBox(height: 6));
          rows.add(
            Center(
              child: PailouGate(
                zhLabel: phaseZh[ch.phase.clamp(0, 3)],
                subLabel: copy.phaseName(ch.phase),
              ),
            ),
          );
          rows.add(const SizedBox(height: 10));
        }
        lastPhase = ch.phase;
      }

      // Optional FSRS-6 Memory Forge review node right before the active chapter when reviews are due
      if (cp.state == ChapterState.active && dueN > 0) {
        rows.add(
          _singleNodeRow(
            xFrac: -xFractions[i] * 0.65,
            node: Medallion3D(
              tone: MedallionTone.review,
              semanticLabel: copy.reviewNodeTitle,
              onTap: () => _openReviewPopover(context, dueN),
              child: const Icon(Icons.local_fire_department_rounded, size: 26),
            ),
            companion: !showedHuhuStudy
                ? _huhuSideTap(
                    context,
                    HuhuPose.study,
                    false,
                    copy.huhuStudyQuote(ch.titleOf(app.lang), (3 - cp.pillarsDone).clamp(0, 3)),
                  )
                : null,
            companionOnRight: xFractions[i] <= 0,
          ),
        );
        showedHuhuStudy = true;
        rows.add(const SizedBox(height: 14));
      }

      // Companion placement in empty opposite space (Fix #4: never crowds horizontally!)
      Widget? sideWidget;
      final sideRight = xFractions[i] <= 0;
      if (cp.state == ChapterState.active) {
        final chestKey = 'h${ch.level}-${ch.phase}';
        final opened = SyllabusEngine.isChestOpened(app, chestKey);
        sideWidget = Press(
          onTap: () => _openCultureChest(context, chestKey, ch.level, ch.phase, bct: false),
          label: copy.chestBadge,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: LacqueredChest(opened: opened),
          ),
        );
      } else if (cp.state == ChapterState.testOut && !showedHuhuGate) {
        showedHuhuGate = true;
        sideWidget = _huhuSideTap(context, HuhuPose.gate, false, copy.huhuGateQuote);
      } else if (i == 0 && !showedHuhuStudy) {
        showedHuhuStudy = true;
        sideWidget = _huhuSideTap(context, HuhuPose.study, false, copy.huhuStudyQuote(ch.titleOf(app.lang), 3));
      }

      rows.add(
        _singleNodeRow(
          xFrac: xFractions[i],
          companion: sideWidget,
          companionOnRight: sideRight,
          node: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (cp.state == ChapterState.active) _floatingStartTag(copy.startBadge, bct: false),
              Medallion3D(
                tone: _toneFor(cp.state, bct: false),
                activeAura: cp.state == ChapterState.active,
                semanticLabel: '${ch.index}. ${ch.titleOf(app.lang)}',
                onTap: () => _onTapHskNode(context, cp, i > 0 ? list[i - 1].ch : null),
                child: _iconFor(cp.state, ch.index),
              ),
              if (cp.state == ChapterState.active) ...[
                const SizedBox(height: 5),
                _activeTitlePill(p, '${ch.index}. ${ch.titleOf(app.lang)}'),
              ] else if (cp.state == ChapterState.testOut) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: p.sky.pc, borderRadius: BorderRadius.circular(999)),
                  child: Text(copy.crackLabel, style: F.s(11.5, w: FontWeight.w800, c: p.sky.onPc)),
                ),
              ],
            ],
          ),
        ),
      );
      rows.add(const SizedBox(height: 14));
    }

    // Realm Exam Gate at the summit of 圆满
    final btReady = app.lm.btOpen() && app.lm.canTest() && _selectedLv == app.lm.baseLevel();
    rows.add(const SizedBox(height: 8));
    rows.add(
      Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Medallion3D(
              tone: btReady ? MedallionTone.gold : MedallionTone.stacked,
              activeAura: btReady,
              semanticLabel: copy.realmExamGateHsk,
              onTap: () => _openRealmExamPopover(context, btReady, bct: false),
              child: const Text('劫'),
            ),
            const SizedBox(height: 6),
            _activeTitlePill(p, copy.realmExamGateHsk),
          ],
        ),
      ),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: PathTrailPainter(
              color: p.gold.withValues(alpha: 0.24),
              xFractions: xFractions,
              rowPitch: 106,
            ),
          ),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
      ],
    );
  }

  // ---- BCT A & B Symmetrical 3D Path ----
  Widget _buildBctPath(BuildContext context, Pal p, SyllabusCopy copy) {
    final list = SyllabusEngine.bctProgressFor(app, _selectedBct);
    const phaseZh = ['初期', '中期', '后期', '圆满'];
    const swing = [0.0, -0.50, 0.50, -0.35, 0.35, -0.50, 0.45, 0.0];
    final xFractions = [for (var i = 0; i < list.length; i++) swing[i % swing.length]];
    final rows = <Widget>[];
    int lastPhase = -1;

    for (var i = 0; i < list.length; i++) {
      final mp = list[i];
      final mod = mp.mod;
      if (mod.phase != lastPhase) {
        if (lastPhase >= 0) {
          rows.add(const SizedBox(height: 6));
          rows.add(Center(child: PailouGate(zhLabel: phaseZh[mod.phase.clamp(0, 3)], subLabel: copy.bctPhaseName(mod.phase), bct: true)));
          rows.add(const SizedBox(height: 10));
        }
        lastPhase = mod.phase;
      }

      Widget? side;
      final sideRight = xFractions[i] <= 0;
      if (mp.state == ChapterState.active) {
        final key = 'b${mod.book}-${mod.phase}';
        side = Press(
          onTap: () => _openCultureChest(context, key, 1, mod.phase, bct: true),
          label: copy.chestBadge,
          child: Padding(padding: const EdgeInsets.all(6), child: LacqueredChest(opened: SyllabusEngine.isChestOpened(app, key))),
        );
      } else if (mp.state == ChapterState.testOut) {
        side = _huhuSideTap(context, HuhuPose.gate, true, copy.huhuGateQuote);
      } else if (i == 0) {
        side = _huhuSideTap(context, HuhuPose.study, true, copy.huhuStudyQuote(mod.titleOf(app.lang), (3 - mp.pillarsDone).clamp(0, 3)));
      }

      rows.add(
        _singleNodeRow(
          xFrac: xFractions[i],
          companion: side,
          companionOnRight: sideRight,
          node: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (mp.state == ChapterState.active) _floatingStartTag(copy.startBadge, bct: true),
              Medallion3D(
                tone: _toneFor(mp.state, bct: true),
                activeAura: mp.state == ChapterState.active,
                semanticLabel: 'M${mod.index} ${mod.titleOf(app.lang)}',
                onTap: () => _onTapBctNode(context, mp, i > 0 ? list[i - 1].mod : null),
                child: _iconFor(mp.state, mod.index),
              ),
              if (mp.state == ChapterState.active) ...[
                const SizedBox(height: 5),
                _activeTitlePill(p, 'M${mod.index} · ${mod.titleOf(app.lang)}'),
              ] else if (mp.state == ChapterState.testOut) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: p.sky.pc, borderRadius: BorderRadius.circular(999)),
                  child: Text(copy.crackLabel, style: F.s(11.5, w: FontWeight.w800, c: p.sky.onPc)),
                ),
              ],
            ],
          ),
        ),
      );
      rows.add(const SizedBox(height: 14));
    }

    final examReady = app.bctInfo.waitExam;
    rows.add(const SizedBox(height: 8));
    rows.add(
      Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Medallion3D(
              tone: examReady ? MedallionTone.gold : MedallionTone.stacked,
              activeAura: examReady,
              semanticLabel: copy.realmExamGateBct,
              onTap: () => _openRealmExamPopover(context, examReady, bct: true),
              child: const Text('考'),
            ),
            const SizedBox(height: 6),
            _activeTitlePill(p, copy.realmExamGateBct),
          ],
        ),
      ),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: PathTrailPainter(color: p.gold.withValues(alpha: 0.24), xFractions: xFractions, rowPitch: 106),
          ),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
      ],
    );
  }

  /// Fix #4: Strictly 1 main node per row; optional companion (Huhu or Chest) rests in opposite empty space.
  Widget _singleNodeRow({
    required double xFrac,
    required Widget node,
    Widget? companion,
    bool companionOnRight = true,
  }) =>
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 92),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (companion != null)
              Align(
                alignment: Alignment(companionOnRight ? 0.80 : -0.80, 0),
                child: companion,
              ),
            Align(
              alignment: Alignment(xFrac, 0),
              child: node,
            ),
          ],
        ),
      );

  Widget _huhuSideTap(BuildContext context, HuhuPose pose, bool bct, String quote) => Press(
    onTap: () => _openSimplePopover(
      context,
      badge: 'Laoshi Huhu · 虎虎',
      title: '虎虎',
      body: quote,
      cta: 'Laoshi Huhu',
      onCta: () {
        Navigator.of(context).pop();
        app.go('laoshi');
      },
    ),
    label: 'Huhu',
    child: HuhuMascot(pose: pose, bct: bct, size: 74),
  );

  Widget _floatingStartTag(String label, {required bool bct}) => Container(
    margin: const EdgeInsets.only(bottom: 4),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: bct
            ? const [Color(0xFF246DA8), Color(0xFF164770)]
            : const [Pal.sealRedA, Pal.sealRedB],
      ),
      borderRadius: BorderRadius.circular(10),
      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
    ),
    child: Text(label, style: F.s(11.5, w: FontWeight.w800, c: Pal.sealInk, ls: 0.6)),
  );

  Widget _activeTitlePill(Pal p, String text) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 210),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: p.cardC,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.line),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: F.s(11.5, w: FontWeight.w800, c: p.fg),
      ),
    ),
  );

  MedallionTone _toneFor(ChapterState st, {required bool bct}) => switch (st) {
    ChapterState.done || ChapterState.credited => bct ? MedallionTone.bctDone : MedallionTone.jade,
    ChapterState.active => MedallionTone.gold,
    ChapterState.testOut => MedallionTone.crack,
    ChapterState.locked => MedallionTone.locked,
  };

  Widget _iconFor(ChapterState st, int index) => switch (st) {
    ChapterState.done || ChapterState.credited => const Icon(Icons.check_rounded, size: 28),
    ChapterState.active => const Icon(Icons.star_rounded, size: 28),
    ChapterState.testOut => const Icon(Icons.bolt_rounded, size: 26),
    ChapterState.locked => const Icon(Icons.lock_rounded, size: 22),
  };

  // ---- Interactive Popovers & Sheets ----
  void _onTapHskNode(BuildContext context, ChapterProgress cp, SyllabusChapter? prev) {
    final copy = SyllabusCopy(app.lang);
    if (cp.state == ChapterState.testOut) {
      _openChapterTestOut(context, cp.ch);
      return;
    }
    if (cp.state == ChapterState.locked) {
      _openSimplePopover(
        context,
        badge: copy.lockedLabel,
        title: '${cp.ch.index}. ${cp.ch.titleOf(app.lang)}',
        body: copy.lockedDesc(prev?.titleOf(app.lang) ?? ''),
      );
      return;
    }
    _openHskChapterSheet(context, cp);
  }

  void _onTapBctNode(BuildContext context, BctModuleProgress mp, BctModule? prev) {
    final copy = SyllabusCopy(app.lang);
    if (mp.state == ChapterState.testOut) {
      _openBctTestOut(context, mp.mod);
      return;
    }
    if (mp.state == ChapterState.locked) {
      _openSimplePopover(
        context,
        badge: copy.lockedLabel,
        title: 'M${mp.mod.index} · ${mp.mod.titleOf(app.lang)}',
        body: copy.lockedDesc(prev?.titleOf(app.lang) ?? ''),
      );
      return;
    }
    _openBctModuleSheet(context, mp);
  }

  void _openHskChapterSheet(BuildContext context, ChapterProgress cp) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _HskChapterDetailSheet(
        cp: cp,
        onRefresh: () {
          if (mounted) setState(() {});
        },
      ),
    );
  }

  void _openBctModuleSheet(BuildContext context, BctModuleProgress mp) {
    final copy = SyllabusCopy(app.lang);
    final mod = mp.mod;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = Th.of(ctx).p;
        return SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.cardC,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: p.sky.pc, borderRadius: BorderRadius.circular(999)),
                      child: Text('BCT ${mod.book.toUpperCase()} · M${mod.index}', style: F.s(12, w: FontWeight.w800, c: p.sky.onPc)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(mod.titleOf(app.lang), style: F.s(15.5, w: FontWeight.w800, c: p.fg))),
                    Press(
                      onTap: () => Navigator.of(ctx).pop(),
                      label: copy.closeBtn,
                      child: SizedBox(width: 44, height: 44, child: Center(child: Icon2(I.close, size: 18, color: p.soft))),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(copy.pillarProgress(mp.pillarsDone), style: F.s(12.5, c: p.soft)),
                const SizedBox(height: 12),
                _pillarTile(
                  p,
                  title: '${copy.pillar1Title} (${mp.wordsHeld}/${mp.wordsTotal})',
                  done: mp.wordsDone,
                  cta: copy.goAction,
                  doneLabel: copy.doneChip,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    app.bctBook = mod.book;
                    app.go('home');
                  },
                ),
                const SizedBox(height: 8),
                _pillarTile(
                  p,
                  title: copy.pillar2Title,
                  done: mp.grammarDone,
                  cta: copy.goAction,
                  doneLabel: copy.doneChip,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    app.gramBook = 'bct';
                    app.gramLevel = mod.book == 'b' ? 2 : 1;
                    SyllabusEngine.markGrammarDone(app, mod.id);
                    app.go('grammar');
                  },
                ),
                const SizedBox(height: 8),
                _pillarTile(
                  p,
                  title: copy.pillar3Title,
                  done: mp.missionDone,
                  cta: copy.goAction,
                  doneLabel: copy.doneChip,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    SyllabusEngine.markMissionDone(app, mod.id);
                    app.go('talk');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openChapterTestOut(BuildContext context, SyllabusChapter ch) {
    final qs = SyllabusEngine.buildChapterTestOut(app, ch, count: 8);
    if (qs.isEmpty) {
      SyllabusEngine.passChapterTestOut(app, ch);
      setState(() {});
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TestOutSheet(
        questions: qs,
        onPass: () {
          SyllabusEngine.passChapterTestOut(app, ch);
          if (mounted) setState(() {});
        },
      ),
    );
  }

  void _openBctTestOut(BuildContext context, BctModule mod) {
    final qs = SyllabusEngine.buildBctTestOut(app, mod, count: 8);
    if (qs.isEmpty) {
      SyllabusEngine.passBctModuleTestOut(app, mod);
      setState(() {});
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TestOutSheet(
        questions: qs,
        onPass: () {
          SyllabusEngine.passBctModuleTestOut(app, mod);
          if (mounted) setState(() {});
        },
      ),
    );
  }

  void _openReviewPopover(BuildContext context, int dueN) {
    final copy = SyllabusCopy(app.lang);
    _openSimplePopover(
      context,
      badge: 'FSRS-6',
      title: copy.reviewNodeTitle,
      body: copy.reviewNodeSub(dueN),
      cta: copy.reviewNodeCta,
      onCta: () {
        Navigator.of(context).pop();
        app.startPreemptReview(count: 10);
      },
    );
  }

  void _openCultureChest(BuildContext context, String key, int lv, int phase, {required bool bct}) {
    final copy = SyllabusCopy(app.lang);
    SyllabusEngine.openChest(app, key);
    setState(() {});
    final (title, body) = copy.cultureGift(lv, phase, bct: bct);
    _openSimplePopover(
      context,
      badge: copy.chestBadge,
      title: title,
      body: body,
      cta: copy.chestSaveCta,
      onCta: () {
        Navigator.of(context).pop();
        app.toast(copy.chestSavedToast);
      },
    );
  }

  void _openRealmExamPopover(BuildContext context, bool ready, {required bool bct}) {
    final copy = SyllabusCopy(app.lang);
    _openSimplePopover(
      context,
      badge: bct ? 'BCT' : '圆满',
      title: bct ? copy.realmExamGateBct : copy.realmExamGateHsk,
      body: ready ? copy.realmExamReadyDesc : copy.realmExamWaitDesc,
      cta: ready ? copy.realmExamGo : copy.realmJumpBtn,
      onCta: () {
        Navigator.of(context).pop();
        if (ready) {
          app.go(bct ? 'exam' : 'bt');
        } else {
          _openRealmJumpSheet(context);
        }
      },
    );
  }

  void _openRealmJumpSheet(BuildContext context) {
    final copy = SyllabusCopy(app.lang);
    final waitDays = SyllabusEngine.realmJumpDaysLeft(app);
    final canGo = waitDays == 0;
    _openSimplePopover(
      context,
      badge: canGo ? copy.realmJumpBtn : copy.realmJumpWait(waitDays),
      title: copy.realmJumpTitle,
      body: copy.realmJumpDesc,
      cta: canGo ? copy.realmJumpGo : null,
      onCta: canGo
          ? () {
              Navigator.of(context).pop();
              SyllabusEngine.recordRealmJump(app);
              app.go('placement');
            }
          : null,
    );
  }

  void _openSimplePopover(
    BuildContext context, {
    required String badge,
    required String title,
    required String body,
    String? cta,
    VoidCallback? onCta,
  }) {
    final copy = SyllabusCopy(app.lang);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = Th.of(ctx).p;
        return SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.cardC,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: p.sky.pc, borderRadius: BorderRadius.circular(999)),
                      child: Text(badge, style: F.s(12, w: FontWeight.w800, c: p.sky.onPc)),
                    ),
                    const Spacer(),
                    Press(
                      onTap: () => Navigator.of(ctx).pop(),
                      label: copy.closeBtn,
                      child: SizedBox(width: 44, height: 44, child: Center(child: Icon2(I.close, size: 18, color: p.soft))),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(title, style: F.s(16, w: FontWeight.w800, c: p.fg)),
                const SizedBox(height: 8),
                Text(body, style: F.s(13.5, c: p.soft, h: 1.5)),
                if (cta != null && onCta != null) ...[
                  const SizedBox(height: 14),
                  Press(
                    onTap: onCta,
                    label: cta,
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: p.sky.primary, borderRadius: BorderRadius.circular(16)),
                      child: Text(cta, style: F.s(13.5, w: FontWeight.w800, c: p.sky.onPrimary)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 3-Pillar HSK Chapter Detail Sheet (+ L1 Tip + Root Characters optional writing boost).
class _HskChapterDetailSheet extends StatefulWidget {
  final ChapterProgress cp;
  final VoidCallback onRefresh;
  const _HskChapterDetailSheet({required this.cp, required this.onRefresh});
  @override
  State<_HskChapterDetailSheet> createState() => _HskChapterDetailSheetState();
}

class _HskChapterDetailSheetState extends State<_HskChapterDetailSheet> {
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final copy = SyllabusCopy(app.lang);
    final list = SyllabusEngine.progressFor(app, widget.cp.ch.level);
    final live = list.where((x) => x.ch.id == widget.cp.ch.id).firstOrNull ?? widget.cp;
    final ch = live.ch;

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        decoration: BoxDecoration(
          color: p.cardC,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.line),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: p.sky.pc, borderRadius: BorderRadius.circular(999)),
                    child: Text('HSK ${ch.level} · ${ch.zhTag}', style: F.s(12, w: FontWeight.w800, c: p.sky.onPc)),
                  ),
                  const Spacer(),
                  Press(
                    onTap: () => Navigator.of(context).pop(),
                    label: copy.closeBtn,
                    child: SizedBox(width: 44, height: 44, child: Center(child: Icon2(I.close, size: 18, color: p.soft))),
                  ),
                ],
              ),
              Text('${ch.index}. ${ch.titleOf(app.lang)}', style: F.s(17, w: FontWeight.w800, c: p.fg)),
              const SizedBox(height: 4),
              Text(copy.pillarProgress(live.pillarsDone), style: F.s(12.5, c: p.soft)),
              const SizedBox(height: 12),
              // L1 Contrastive Tip (BFSU — zero academic jargon)
              if (ch.tipOf(app.lang).isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(copy.tipL1Label, style: F.s(12, w: FontWeight.w800, c: p.gold)),
                      const SizedBox(height: 3),
                      Text(ch.tipOf(app.lang), style: F.s(12.5, c: p.fg, h: 1.45)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              // 3 Core Pillars
              _pillarTile(
                p,
                title: '${copy.pillar1Title} (${live.wordsSeen}/${live.wordsTotal})',
                done: live.wordsDone,
                cta: copy.goAction,
                doneLabel: copy.doneChip,
                onTap: () {
                  Navigator.of(context).pop();
                  final unlearned = [for (final w in ch.words) if (!app.lm.mem.containsKey(w.id)) w];
                  app.startTargetedCards((unlearned.isNotEmpty ? unlearned : ch.words).take(12).toList());
                },
              ),
              const SizedBox(height: 8),
              _pillarTile(
                p,
                title: '${copy.pillar2Title} (${ch.grammar.length})',
                done: live.grammarDone,
                cta: copy.goAction,
                doneLabel: copy.doneChip,
                onTap: () {
                  Navigator.of(context).pop();
                  app.gramBook = 'h3';
                  app.gramLevel = ch.level;
                  if (ch.grammar.isNotEmpty) app.gramPoint = ch.grammar.first.id;
                  SyllabusEngine.markGrammarDone(app, ch.id);
                  app.go('grammar');
                },
              ),
              const SizedBox(height: 8),
              _pillarTile(
                p,
                title: copy.pillar3Title,
                done: live.missionDone,
                cta: copy.goAction,
                doneLabel: copy.doneChip,
                onTap: () async {
                  Navigator.of(context).pop();
                  dailyStart = ch.dailyId;
                  await app.ensureDailyTalk();
                  SyllabusEngine.markMissionDone(app, ch.id);
                  app.go('dailytalk');
                },
              ),
              // Optional Root Stroke Boost (BNU 认写分流 — never blocks speaking learners)
              if (ch.rootChars.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.line),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(copy.bonusStrokeTitle, style: F.s(12.5, w: FontWeight.w700, c: p.fg)),
                            const SizedBox(height: 3),
                            Text(copy.bonusStrokeDesc(ch.rootChars.join(' · ')), style: F.s(12, c: p.soft, h: 1.4)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Press(
                        onTap: () {
                          SyllabusEngine.markStrokeBonusDone(app, ch.id);
                          setState(() {});
                          widget.onRefresh();
                          app.toast('${ch.rootChars.join(' · ')} ${copy.doneChip}');
                        },
                        label: live.strokeBonusDone ? copy.doneChip : copy.goAction,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: live.strokeBonusDone ? p.good.withValues(alpha: 0.16) : p.cardC,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: live.strokeBonusDone ? p.good : p.line),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            live.strokeBonusDone ? copy.doneChip : copy.goAction,
                            style: F.s(12, w: FontWeight.w800, c: live.strokeBonusDone ? p.good : p.fg),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Widget _pillarTile(
  Pal p, {
  required String title,
  required bool done,
  required String cta,
  required String doneLabel,
  required VoidCallback onTap,
}) =>
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: done ? p.good.withValues(alpha: 0.5) : p.line),
      ),
      child: Row(
        children: [
          Expanded(child: Text(title, style: F.s(13, w: FontWeight.w700, c: p.fg))),
          const SizedBox(width: 8),
          Press(
            onTap: onTap,
            label: done ? doneLabel : cta,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: done ? p.good.withValues(alpha: 0.16) : p.sky.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                done ? doneLabel : cta,
                style: F.s(12, w: FontWeight.w800, c: done ? p.good : p.sky.onPrimary),
              ),
            ),
          ),
        ],
      ),
    );

/// Interactive 8–10 question Chapter Test-Out sheet (>= 80% unlocks the locked chapter).
class _TestOutSheet extends StatefulWidget {
  final List<TestOutQuestion> questions;
  final VoidCallback onPass;
  const _TestOutSheet({required this.questions, required this.onPass});
  @override
  State<_TestOutSheet> createState() => _TestOutSheetState();
}

class _TestOutSheetState extends State<_TestOutSheet> {
  int _idx = 0;
  int _right = 0;
  bool _finished = false;
  bool _applied = false;

  void _pick(int optIdx) {
    if (_finished) return;
    if (optIdx == widget.questions[_idx].answerIndex) _right++;
    if (_idx + 1 >= widget.questions.length) {
      final pct = (_right * 100 / widget.questions.length).round();
      setState(() => _finished = true);
      if (pct >= 80 && !_applied) {
        _applied = true;
        widget.onPass();
      }
    } else {
      setState(() => _idx++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final copy = SyllabusCopy(app.lang);
    final total = widget.questions.length;

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: p.cardC,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.line),
        ),
        child: _finished
            ? _buildResult(p, copy, total)
            : _buildQuestion(p, copy, total, widget.questions[_idx]),
      ),
    );
  }

  Widget _buildQuestion(Pal p, SyllabusCopy copy, int total, TestOutQuestion q) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Text(copy.testOutHeader(_idx + 1, total), style: F.s(13, w: FontWeight.w800, c: p.gold)),
          const Spacer(),
          Press(
            onTap: () => Navigator.of(context).pop(),
            label: copy.closeBtn,
            child: SizedBox(width: 44, height: 44, child: Center(child: Icon2(I.close, size: 18, color: p.soft))),
          ),
        ],
      ),
      Text(q.isPinyin ? copy.testOutPromptPinyin : copy.testOutPromptMeaning, style: F.s(12.5, c: p.soft)),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.line),
        ),
        child: Column(
          children: [
            Text(q.prompt, locale: const Locale('zh', 'CN'), style: F.s(26, family: F.hz, w: FontWeight.w700, c: p.fg)),
            if (q.sub.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(q.sub, style: F.s(13, c: p.soft)),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < q.options.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        Press(
          onTap: () => _pick(i),
          label: q.options[i],
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.line),
            ),
            alignment: Alignment.centerLeft,
            child: Text(q.options[i], style: F.s(14, w: FontWeight.w700, c: p.fg)),
          ),
        ),
      ],
      const SizedBox(height: 10),
      Text(copy.testOutNeed, textAlign: TextAlign.center, style: F.s(12, c: p.soft)),
    ],
  );

  Widget _buildResult(Pal p, SyllabusCopy copy, int total) {
    final pct = (total > 0 ? (_right * 100 / total).round() : 0);
    final pass = pct >= 80;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: pass ? Pal.sealRedA : p.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          alignment: Alignment.center,
          child: Text(pass ? '破' : '再', style: F.s(22, family: F.hz, w: FontWeight.w800, c: pass ? Pal.sealInk : p.soft)),
        ),
        const SizedBox(height: 12),
        Text(pass ? copy.testOutPass(pct) : copy.testOutFail(pct), style: F.s(16, w: FontWeight.w800, c: p.fg)),
        const SizedBox(height: 6),
        Text(pass ? copy.testOutPassDesc : copy.testOutFailDesc, textAlign: TextAlign.center, style: F.s(13, c: p.soft, h: 1.45)),
        const SizedBox(height: 16),
        Press(
          onTap: () => Navigator.of(context).pop(),
          label: copy.closeBtn,
          child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.sky.primary, borderRadius: BorderRadius.circular(16)),
            child: Text(copy.closeBtn, style: F.s(13.5, w: FontWeight.w800, c: p.sky.onPrimary)),
          ),
        ),
      ],
    );
  }
}

/// Compact 2-way harmony card shared by Soul Sea (识海) and BCT Stats (商海):
/// displays Syllabus chapter completion + 5-skill balance + 1-tap Peta 3D button.
class SyllabusSoulCard extends StatelessWidget {
  const SyllabusSoulCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final copy = SyllabusCopy(app.lang);
    final snap = SyllabusEngine.activeSnapshot(app);
    final skills = SyllabusEngine.computeFiveSkills(app);
    final vals = skills.asList;

    return Glass(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(copy.soulCardTitle, style: F.s(14.5, w: FontWeight.w800, c: p.fg)),
                    const SizedBox(height: 2),
                    Text(
                      copy.soulChaptersStat(snap.chaptersDone, snap.chaptersTotal, snap.levelTag),
                      style: F.s(12, c: p.soft),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Press(
                onTap: () => app.go('syllabus'),
                label: copy.mapBtn,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(color: p.sky.pc, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(copy.mapBtn, style: F.s(12, w: FontWeight.w800, c: p.sky.onPc)),
                      const SizedBox(width: 2),
                      Icon2(I.chevRight, size: 13, color: p.sky.onPc),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < 5; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              children: [
                SizedBox(
                  width: 116,
                  child: Text(
                    copy.skillName(i),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: F.s(12, w: FontWeight.w700, c: p.fg),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 7,
                      child: Stack(
                        children: [
                          Positioned.fill(child: ColoredBox(color: p.line)),
                          FractionallySizedBox(
                            widthFactor: (vals[i] / 100.0).clamp(0.0, 1.0),
                            child: ColoredBox(color: vals[i] >= 75 ? p.good : p.gold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 34,
                  child: Text(
                    '${vals[i]}%',
                    textAlign: TextAlign.right,
                    style: F.s(12, w: FontWeight.w700, c: p.soft, feat: F.tab),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
