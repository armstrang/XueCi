/// Laoshi Huhu Counseling Sheet (问 Konseling):
/// Calm, native Kabut Hidup 3-tap guided counseling space opened from Laoshi Huhu's Hero card.
/// Zero typing chat box, zero AI branding, zero academic jargon on screen, 100% click-click.
library;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/laoshi.dart';
import '../app/laoshi_counsel.dart';
import '../data/words.dart' show Word;
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'motion.dart';
import 'sheet.dart';
import 'theme.dart';

Future<void> openLaoshiCounseling(
  BuildContext context, {
  required LaoshiSnapshot snap,
  required Future<void> Function(LaoshiAction action, {String? payload, List<Word> words}) onRun,
  required VoidCallback onChanged,
}) {
  return openSheet<void>(
    context,
    name: 'laoshi-counsel',
    (c) => _LaoshiCounselSheet(
      initialSnap: snap,
      onRun: onRun,
      onChanged: onChanged,
    ),
  );
}

class _LaoshiCounselSheet extends StatefulWidget {
  final LaoshiSnapshot initialSnap;
  final Future<void> Function(LaoshiAction action, {String? payload, List<Word> words}) onRun;
  final VoidCallback onChanged;

  const _LaoshiCounselSheet({
    required this.initialSnap,
    required this.onRun,
    required this.onChanged,
  });

  @override
  State<_LaoshiCounselSheet> createState() => _LaoshiCounselSheetState();
}

class _LaoshiCounselSheetState extends State<_LaoshiCounselSheet> {
  CounselTrack _track = CounselTrack.progress;
  String? _topicId;
  String? _optionId;

  int get _step => _topicId == null ? 0 : (_optionId == null ? 1 : 2);

  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    final sp = p.sky;
    final cc = CounselCopy(app.lang);
    final snap = LaoshiEngine.compute(
      app,
      bctMode: widget.initialSnap.bct,
      budgetMin: widget.initialSnap.budgetMin,
    );
    final pact = snap.activePact;
    final stepIdx = _step;

    final leadSeal = Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: sp.pc,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: sp.primary, width: 1.2),
      ),
      child: Text(
        cc.sealZh,
        textScaler: TextScaler.noScaling,
        style: F.s(16, family: F.hz, w: FontWeight.w700, c: sp.onPc, h: 1),
      ),
    );

    return SheetBody(
      lead: leadSeal,
      title: cc.sheetTitle,
      children: [
        // 3-step progress ribbon
        Row(
          children: [
            for (final (idx, label) in [(0, cc.step1Tag), (1, cc.step2Tag), (2, cc.step3Tag)]) ...[
              if (idx > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: stepIdx == idx ? sp.pc : p.sunk,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: stepIdx == idx ? sp.primary : p.line, width: 1),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: F.s(
                        11.5,
                        w: stepIdx == idx ? FontWeight.w700 : FontWeight.w600,
                        c: stepIdx == idx ? sp.onPc : p.soft,
                        h: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        // Active 3-day pact strip (if one is already active)
        if (pact != null && stepIdx == 0) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            decoration: BoxDecoration(
              color: sp.mint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: sp.mintInk.withValues(alpha: 0.28), width: 1),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cc.heroPactLine(snap.activePactDay, cc.pactName(pact.kind)),
                        style: F.s(12.5, w: FontWeight.w700, c: sp.mintInk, h: 1.25),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        cc.pactEffect(pact.kind),
                        style: F.s(11.5, c: sp.mintInk, h: 1.35),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Press(
                  onTap: () {
                    LaoshiCounsel.clearPact(app);
                    widget.onChanged();
                    setState(() {});
                  },
                  scale: 0.94,
                  label: cc.clearPactBtn,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 52, minHeight: 44),
                    child: Center(
                      widthFactor: 1,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: p.cardC,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: sp.mintInk.withValues(alpha: 0.35), width: 1),
                        ),
                        child: Text(
                          cc.clearPactBtn,
                          style: F.s(11.5, w: FontWeight.w700, c: p.fg, h: 1),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        AnimatedSwitcher(
          duration: motion(context, 200),
          transitionBuilder: inkSwap,
          child: KeyedSubtree(
            key: ValueKey('c_${stepIdx}_${_track.name}_${_topicId ?? ''}_${_optionId ?? ''}'),
            child: switch (stepIdx) {
              0 => _buildTopicStep(context, snap, cc, p, sp),
              1 => _buildClarifyStep(context, snap, cc, p, sp),
              _ => _buildPrescriptionStep(context, snap, cc, p, sp),
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTopicStep(BuildContext context, LaoshiSnapshot snap, CounselCopy cc, Pal p, SkyPal sp) {
    final opening = LaoshiCounsel.openingNote(app, snap, bct: snap.bct);
    final allTopics = LaoshiCounsel.topics(app, snap, bct: snap.bct);
    final list = allTopics.where((t) => t.track == _track).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Personalized teacher opening observation
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: p.sunk,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line, width: 1),
          ),
          child: Text(
            opening,
            style: F.s(13.5, c: p.fg, h: 1.45),
          ),
        ),
        const SizedBox(height: 12),

        // 2-track segmented selector
        Row(
          children: [
            for (final (tr, seal, label) in [
              (CounselTrack.progress, '心', cc.trackProgress),
              (CounselTrack.lesson, '文', cc.trackLesson),
            ]) ...[
              if (tr == CounselTrack.lesson) const SizedBox(width: 8),
              Expanded(
                child: Press(
                  onTap: () => setState(() => _track = tr),
                  scale: 0.95,
                  selected: _track == tr,
                  label: label,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _track == tr ? sp.pc : p.sunk,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _track == tr ? sp.primary : p.line, width: 1),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            seal,
                            textScaler: TextScaler.noScaling,
                            style: F.s(13, family: F.hz, w: FontWeight.w700, c: _track == tr ? sp.onPc : p.soft, h: 1),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                style: F.s(12.5, w: FontWeight.w700, c: _track == tr ? sp.onPc : p.fg, h: 1),
                              ),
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
        const SizedBox(height: 10),

        // Topic list
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Press(
            onTap: () => setState(() {
              _topicId = list[i].id;
              _optionId = null;
            }),
            scale: 0.975,
            label: '${list[i].title}. ${list[i].subtitle}',
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: p.cardC,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: list[i].suggested ? sp.primary : p.line, width: 1),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: list[i].suggested ? sp.pc : p.sunk,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        list[i].seal,
                        textScaler: TextScaler.noScaling,
                        style: F.s(
                          15,
                          family: F.hz,
                          w: FontWeight.w700,
                          c: list[i].suggested ? sp.onPc : p.fg,
                          h: 1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                list[i].title,
                                style: F.s(13.5, w: FontWeight.w700, c: p.fg, h: 1.25),
                              ),
                              if (list[i].suggested)
                                SoftPill(cc.suggestedBadge, bg: sp.lav, ink: sp.lavInk),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            list[i].subtitle,
                            style: F.s(12, c: p.soft, h: 1.32),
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
          ),
        ],
      ],
    );
  }

  Widget _buildClarifyStep(BuildContext context, LaoshiSnapshot snap, CounselCopy cc, Pal p, SkyPal sp) {
    final cl = LaoshiCounsel.clarify(app, snap, _topicId!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Press(
              onTap: () => setState(() {
                _topicId = null;
                _optionId = null;
              }),
              scale: 0.94,
              label: cc.backStep,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon2(I.back, size: 15, color: p.fg),
                    const SizedBox(width: 5),
                    Text(cc.backStep, style: F.s(13, w: FontWeight.w700, c: p.fg)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                cl.title,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: F.s(12.5, w: FontWeight.w600, c: p.soft),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // Data mirror box
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: p.sunk,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                cc.dataHeading,
                style: F.s(11.5, w: FontWeight.w700, c: p.soft, h: 1.2),
              ),
              const SizedBox(height: 4),
              Text(
                cl.dataMirror,
                style: F.s(13.5, c: p.fg, h: 1.45),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        Text(
          cl.question,
          style: F.s(15, w: FontWeight.w700, c: p.fg, h: 1.35),
        ),
        const SizedBox(height: 10),

        for (var i = 0; i < cl.options.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Press(
            onTap: () => setState(() => _optionId = cl.options[i].id),
            scale: 0.975,
            label: cl.options[i].label,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                decoration: BoxDecoration(
                  color: p.cardC,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.line, width: 1),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        cl.options[i].label,
                        style: F.s(13.5, w: FontWeight.w600, c: p.fg, h: 1.35),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon2(I.chevRight, size: 16, color: p.soft),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPrescriptionStep(BuildContext context, LaoshiSnapshot snap, CounselCopy cc, Pal p, SkyPal sp) {
    final rx = LaoshiCounsel.prescribe(app, snap, _topicId!, _optionId!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Press(
              onTap: () => setState(() => _optionId = null),
              scale: 0.94,
              label: cc.backStep,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon2(I.back, size: 15, color: p.fg),
                    const SizedBox(width: 5),
                    Text(cc.backStep, style: F.s(13, w: FontWeight.w700, c: p.fg)),
                  ],
                ),
              ),
            ),
            const Spacer(),
            Press(
              onTap: () => setState(() {
                _topicId = null;
                _optionId = null;
              }),
              scale: 0.94,
              label: cc.changeTopic,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: Center(
                  widthFactor: 1,
                  child: Text(cc.changeTopic, style: F.s(12.5, w: FontWeight.w700, c: p.soft)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // Layer 1: Empathy + Personalized Strategy
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: p.sunk,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                cc.empathyHeading,
                style: F.s(11.5, w: FontWeight.w700, c: p.soft, h: 1.2),
              ),
              const SizedBox(height: 5),
              Text(
                rx.empathy,
                style: F.s(13.5, w: FontWeight.w600, c: p.fg, h: 1.45),
              ),
              const SizedBox(height: 8),
              Text(
                rx.diagnosis,
                style: F.s(13, c: p.soft, h: 1.45),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Layer 2: Chinese Language & Culture Key
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: p.cardC,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line, width: 1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: sp.lav,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '语',
                  textScaler: TextScaler.noScaling,
                  style: F.s(14, family: F.hz, w: FontWeight.w700, c: sp.lavInk, h: 1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cc.langCultureHeading,
                      style: F.s(11.5, w: FontWeight.w700, c: p.soft, h: 1.2),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      rx.langCultureTip,
                      style: F.s(13, c: p.fg, h: 1.42),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Layer 3: 3-Day Study Agreement Card
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: sp.pc,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: sp.primary, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${cc.pactHeading} · ${rx.pactTitle}',
                style: F.s(12.5, w: FontWeight.w700, c: sp.onPc, h: 1.25),
              ),
              const SizedBox(height: 4),
              Text(
                rx.pactEffect,
                style: F.s(12.5, c: sp.onPc, h: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Primary CTA: Agree & Launch Action Immediately
        GoBtn(
          label: rx.actionLabel,
          wide: true,
          onTap: () {
            LaoshiCounsel.setPact(app, rx.pactKind, rx.topicId);
            widget.onChanged();
            Navigator.of(context).pop();
            widget.onRun(rx.action, payload: rx.payload, words: rx.targetWords);
          },
        ),
        const SizedBox(height: 8),

        // Secondary CTA: Save 3-Day Pact Only (Autonomy-supportive)
        Tonal(
          height: 44,
          label: cc.savePactOnly,
          onTap: () {
            LaoshiCounsel.setPact(app, rx.pactKind, rx.topicId);
            widget.onChanged();
            app.toast(cc.pactSavedToast, 3200);
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}
