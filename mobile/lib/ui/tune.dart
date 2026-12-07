/// v14 · hidup (Josh: "too many units, people are lazy to tap; everyone wants it instant and measured"): Quiz and Cards
/// start at once on every unit of the level. One quiet line under the title says what the round is ("HSK 2 · Arti ·
/// 10 soal"); a tap on it opens the 'Atur' sheet: the question type, the level, every unit or one of them, and the
/// round's length. Start applies it and begins a new round.
library;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'run_view.dart' show qtIcon, qtNames;
import 'sheet.dart';
import 'theme.dart';

/// the line under the Quiz / Cards title: what this round is, and the way to change it
class ScopeChip extends StatelessWidget {
  final String mode; // quiz | card
  const ScopeChip({super.key, required this.mode});
  @override
  Widget build(BuildContext context) {
    final t = app.t;
    final quiz = mode == 'quiz';
    final qt = qtNames();
    final parts = [
      'HSK ${app.level}',
      if (app.qUnit != 0) '${t.unit} ${app.qUnit}',
      if (quiz) (qt[app.qType] ?? qt['m']!).$1,
      quiz ? t.tuneQs(app.qN) : t.tuneCs(app.cN),
    ];
    final text = parts.join(' · ');
    return Press(
      onTap: () => openTune(context, mode),
      scale: .96,
      label: '${quiz ? t.tuneT : t.tuneTc}: $text',
      child: Glass(
        radius: 999,
        height: 40,
        padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
        // inside the glass the page's ink applies again (the line sits on the painting)
        child: Builder(
          builder: (c) {
            final p = Th.pal(c);
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (quiz) ...[
                  qtIcon(app.qType, p.fg, size: 18),
                  const SizedBox(width: 6),
                ] else
                  const SizedBox(width: 6),
                Text(
                  text,
                  maxLines: 1,
                  style: F.s(13.5, w: FontWeight.w600, c: p.fg, feat: F.tab),
                ),
                const SizedBox(width: 6),
                Icon2(I.chev, size: 13, color: p.mute),
              ],
            );
          },
        ),
      ),
    );
  }
}

Future<void> openTune(BuildContext context, String mode) => openSheet(context, name: 'tune', (c) => _Tune(mode: mode));

class _Tune extends StatefulWidget {
  final String mode;
  const _Tune({required this.mode});
  @override
  State<_Tune> createState() => _TuneState();
}

class _TuneState extends State<_Tune> {
  late int _lv = app.level;
  late int _unit = app.qUnit;
  late int _n = widget.mode == 'quiz' ? app.qN : app.cN;
  late String _type = app.qType;

  bool get _quiz => widget.mode == 'quiz';

  void _go() {
    Hx.tick();
    if (_lv != app.level) app.setLevel(_lv);
    app.setRun(unit: _unit, n: _quiz ? _n : null, c: _quiz ? null : _n, type: _quiz ? _type : null);
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final qt = qtNames();
    final levels = app.vocab.levels.toList();
    final units = app.vocab.units[_lv] ?? 1;
    final sizes = _quiz ? App.qSizes : App.cSizes;
    // large text: fewer, taller cells
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.8);
    Widget label(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Text(
        s,
        style: F.s(13, w: FontWeight.w600, c: p.soft),
      ),
    );
    Widget unitCell(int u) {
      final s = app.summary(u == 0 ? app.by(_lv) : app.by(_lv).where((d) => d.u == u).toList());
      final on = _unit == u;
      return Press(
        onTap: () {
          Hx.tick();
          setState(() => _unit = u);
        },
        scale: .95,
        selected: on,
        label: u == 0 ? '${t.allU}, ${app.pctTxt(s.p)}' : '${t.unit} $u, ${app.pctTxt(s.p)}',
        child: AnimatedContainer(
          duration: motion(context, 200),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: on ? p.sky.pc : p.sunk.withValues(alpha: .6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? th.acc : p.line, width: on ? 1.6 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  u == 0 ? t.allU : '${t.uS}${u.toString().padLeft(2, '0')}',
                  maxLines: 1,
                  style: F.s(14, w: FontWeight.w700, c: on ? p.sky.onPc : p.fg),
                ),
              ),
              const SizedBox(height: 6),
              FillBar(value: s.p / 100, color: th.acc, height: 4),
            ],
          ),
        ),
      );
    }

    return SheetBody(
      title: _quiz ? t.tuneT : t.tuneTc,
      children: [
        if (_quiz) ...[
          label(t.tuneType),
          GridView.count(
            crossAxisCount: scale >= 1.3 ? 3 : 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: (.95 / scale).clamp(.62, .95),
            children: [
              for (final e in qt.entries)
                Press(
                  onTap: () {
                    Hx.tick();
                    setState(() => _type = e.key);
                  },
                  scale: .94,
                  selected: _type == e.key,
                  label: '${e.value.$1}. ${e.value.$2}',
                  child: AnimatedContainer(
                    duration: motion(context, 200),
                    decoration: BoxDecoration(
                      color: _type == e.key ? p.sky.pc : p.sunk.withValues(alpha: .6),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _type == e.key ? th.acc : p.line, width: _type == e.key ? 1.6 : 1),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        qtIcon(e.key, _type == e.key ? p.sky.onPc : p.fg, size: 24),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            e.value.$1,
                            maxLines: 1,
                            style: F.s(12, w: FontWeight.w600, c: _type == e.key ? p.sky.onPc : p.fg),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          // Sharp Ear: words that sound alike, a practice of its own (ear_screen.dart)
          const SizedBox(height: 10),
          Press(
            onTap: () {
              Navigator.of(context).maybePop();
              app.go('ear');
            },
            scale: .97,
            label: '${t.earTune}, ${t.earTuneSub}',
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              decoration: BoxDecoration(
                color: p.sunk.withValues(alpha: .6),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.line),
              ),
              child: Row(
                children: [
                  Text('耳', style: F.s(24, family: F.brush, c: th.acc)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.earTune, style: F.s(14.5, w: FontWeight.w700, c: p.fg)),
                        Text(t.earTuneSub, style: F.s(12.5, c: p.soft)),
                      ],
                    ),
                  ),
                  Icon2(I.chevRight, size: 17, color: p.soft),
                ],
              ),
            ),
          ),
        ],
        label(t.tuneLv),
        SegPill(
          items: [for (final l in levels) '$l'],
          selected: levels.indexOf(_lv).clamp(0, levels.length - 1),
          label: t.tuneLv,
          onSelect: (i) => setState(() {
            if (levels[i] != _lv) _unit = 0;
            _lv = levels[i];
          }),
        ),
        label(t.tuneFrom),
        unitCell(0),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: scale >= 1.3 ? 4 : 5,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: (1.3 / scale).clamp(.8, 1.3),
          children: [for (var u = 1; u <= units; u++) unitCell(u)],
        ),
        label(t.tuneLen),
        SegPill(
          items: [for (final n in sizes) _quiz ? t.tuneQs(n) : t.tuneCs(n)],
          selected: sizes.indexOf(_n).clamp(0, sizes.length - 1),
          label: t.tuneLen,
          onSelect: (i) => setState(() => _n = sizes[i]),
        ),
        const SizedBox(height: 20),
        GoBtn(label: t.tuneGo, wide: true, onTap: _go),
      ],
    );
  }
}
