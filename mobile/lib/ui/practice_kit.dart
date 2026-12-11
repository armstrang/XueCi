/// Small pieces shared by the listening practices inside Sharp Ear (Tone Pairs, Dictation): what a practice tells the
/// screen's header, the round play button, the loading skeleton, a coloured mark under a syllable.
library;

import 'package:flutter/material.dart';

import '../app/app.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'theme.dart';

/// what a practice shows in the screen's capsule: a progress line ("3 / 10") and how to leave its run (null: none)
class PracticeHead {
  final String? sub;
  final VoidCallback? onBack;
  const PracticeHead(this.sub, this.onBack);
}

/// the big round "hear it" button of a question
class PlayDisc extends StatelessWidget {
  final VoidCallback onTap;
  final double size;
  const PlayDisc({super.key, required this.onTap, this.size = 96});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    return Press(
      onTap: onTap,
      scale: .94,
      label: app.t.earPlay,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: p.sky.pc, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Icon2(I.speaker, size: size * .46, color: p.sky.onPc),
      ),
    );
  }
}

/// the shape of a practice's first card while its data loads (no spinner): a title line, two text lines, a button
class PracticeSkeleton extends StatelessWidget {
  const PracticeSkeleton({super.key});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(color: p.sunk, borderRadius: BorderRadius.circular(h / 2)),
    );
    return Paper(
      child: Semantics(
        label: app.t.pkLoading,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                bar(44, 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [bar(double.infinity, 12), const SizedBox(height: 8), bar(180, 12)],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            bar(140, 10),
            const SizedBox(height: 22),
            bar(double.infinity, 56),
          ],
        ),
      ),
    );
  }
}

/// a small legend dot with its word
class MarkKey extends StatelessWidget {
  final Color color;
  final String text;
  const MarkKey(this.color, this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(text, style: F.s(12.5, c: p.soft)),
      ],
    );
  }
}
