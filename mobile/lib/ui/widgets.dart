/// Small shared pieces: buttons, chips, hanzi in tone colours, text with <b>, the grade badge.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../data/pinyin.dart';
import '../data/words.dart';
import '../i18n/l10.dart';
import 'glass.dart';
import 'icons.dart';
import 'splash.dart' show splashPlaying;
import 'theme.dart';

final _pyAposRe = RegExp(r'^[aeoāáǎàēéěèōóǒò]');

/// text with `<b>` from the interface texts
class Rich extends StatelessWidget {
  final String text;
  final TextStyle style;
  final TextAlign align;
  final int? maxLines;
  final Color? boldColor;
  const Rich(this.text, {super.key, required this.style, this.align = TextAlign.start, this.maxLines, this.boldColor});
  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      style: style,
      children: richSpans(text, bold: TextStyle(fontWeight: FontWeight.w800, color: boldColor)),
    ),
    textAlign: align,
    maxLines: maxLines,
    overflow: maxLines != null ? TextOverflow.ellipsis : null,
    semanticsLabel: plainText(text),
  );
}

/// the hanzi of a word, each character in its tone's colour (when the pinyin has one syllable per character)
class Hz extends StatelessWidget {
  final Word d;
  final double size;
  final FontWeight weight;
  final String family;
  final bool tones;
  const Hz(this.d, {super.key, this.size = 28, this.weight = FontWeight.w700, this.family = F.zh, this.tones = true});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    final ch = d.h.runes.map(String.fromCharCode).toList();
    final style = F.s(size, w: weight, family: family, h: 1.15, c: p.fg);
    if (!tones || ch.length != d.s.length) return Text(d.h, style: style, locale: const Locale('zh', 'CN'));
    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < ch.length; i++)
            TextSpan(text: ch[i], style: style.copyWith(color: p.t(tone(d.s[i])))),
        ],
      ),
      locale: const Locale('zh', 'CN'),
      semanticsLabel: d.h,
    );
  }
}

/// pinyin of a word, syllables in tone colours
class Py extends StatelessWidget {
  final Word d;
  final double size;
  final FontWeight weight;
  const Py(this.d, {super.key, this.size = 15, this.weight = FontWeight.w600});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    final st = F.s(size, w: weight, c: p.fg);
    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < d.s.length; i++) ...[
            if (i > 0 && _pyAposRe.hasMatch(d.s[i])) TextSpan(text: "'", style: st),
            TextSpan(text: d.s[i], style: st.copyWith(color: p.t(tone(d.s[i])))),
          ],
        ],
      ),
      semanticsLabel: d.p,
    );
  }
}

/// the fill of a coloured button: tinted liquid glass; on dark themes a deep, saturated drop of the colour (the
/// mockup), on light a rich one
Color tintFill(Th th, Color c) {
  if (!th.p.dark) return Color.lerp(c, Colors.black, .2)!.withValues(alpha: .78);
  // dark: the colour itself, deep and saturated (the mockup's rgba(22,120,124,.62) for the HSK 2 teal)
  final h = HSLColor.fromColor(c);
  return h.withLightness(.29).withSaturation(math.min(.5, h.saturation * 1.15)).toColor().withValues(alpha: .88);
}

/// whether [text] fits in one line of [maxW] at the phone's text size (to show a shorter form, never a cut-off word)
bool textFits(BuildContext context, String text, TextStyle style, double maxW) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    maxLines: 1,
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final w = tp.width;
  tp.dispose();
  return w <= maxW;
}

/// the main button (planbtn / next): solid in the level's colour
class MainBtn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Ic? icon;
  final Widget? lead;
  final bool wide;
  final Color? color;
  final double radius;
  final EdgeInsets padding;
  final double fontSize;
  final String? semantics;

  /// the screen's main action (Next, Start): 56 tall, larger text
  final bool big;

  /// one line that shrinks to fit (a narrow button with large text) instead of breaking inside a word
  final bool fit;
  const MainBtn(
    this.label, {
    super.key,
    this.onTap,
    this.icon,
    this.lead,
    this.wide = false,
    this.color,
    this.radius = 20,
    this.padding = const EdgeInsets.fromLTRB(15, 12, 18, 12),
    this.fontSize = 15,
    this.semantics,
    this.big = false,
    this.fit = false,
  });
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final c = color ?? th.acc;
    // v14 (prototype): a solid pill of the theme's ink colour, its own text colour on it, a soft coloured shadow
    final padding = big ? const EdgeInsets.symmetric(horizontal: 22, vertical: 17) : this.padding;
    final fontSize = big ? 16.5 : this.fontSize;
    final on = onTap != null;
    final fg = color == null && th.acc == th.p.sky.primary ? th.p.sky.onPrimary : Pal.on(c);
    final body = Container(
      width: wide ? double.infinity : null,
      padding: padding,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(999),
        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .22), width: 1)),
        boxShadow: th.low
            ? null
            : sh([
                BoxShadow(
                  color: c.withValues(alpha: .45),
                  offset: const Offset(0, 12),
                  blurRadius: 24,
                  spreadRadius: -14,
                ),
              ]),
      ),
      child: Row(
        mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon2(icon!, size: 15, color: fg), const SizedBox(width: 7)],
          ?lead,
          Flexible(
            child: fit
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, style: F.s(fontSize, w: FontWeight.w700, c: fg), maxLines: 1),
                  )
                : Text(
                    label,
                    style: F.s(fontSize, w: FontWeight.w700, c: fg),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                  ),
          ),
        ],
      ),
    );
    return Opacity(
      opacity: on ? 1 : .45,
      child: Press(onTap: onTap, scale: .955, ripple: 999, rippleColor: fg, label: semantics ?? label, child: body),
    );
  }
}

/// the quiet button (ghost): glass with a label
class GhostBtn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool wide;
  final bool pri;
  final bool big;
  final Widget? lead;
  final double fontSize;
  final EdgeInsets padding;
  const GhostBtn(
    this.label, {
    super.key,
    this.onTap,
    this.wide = false,
    this.pri = false,
    this.big = false,
    this.lead,
    this.fontSize = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final on = onTap != null;
    final pad = big ? const EdgeInsets.symmetric(horizontal: 20, vertical: 16) : padding;
    final fs = big ? 16.5 : fontSize;
    final s = th.p.sky;
    final bg = pri ? th.acc : s.pc;
    final fg = pri ? (th.acc == s.primary ? s.onPrimary : Pal.on(th.acc)) : s.onPc;
    final child = Row(
      mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (lead != null) ...[lead!, const SizedBox(width: 6)],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: F.s(fs, w: FontWeight.w700, c: fg),
          ),
        ),
      ],
    );
    return Opacity(
      opacity: on ? 1 : .45,
      child: Press(
        onTap: onTap,
        scale: .97,
        ripple: 999,
        rippleColor: fg,
        label: label,
        child: Container(
          width: wide ? double.infinity : null,
          padding: pad,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
          child: child,
        ),
      ),
    );
  }
}

/// a small glass chip (goal chip, trial chip)
class GChip extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final double height;
  const GChip({super.key, required this.child, this.onTap, this.label, this.height = 32});
  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    scale: 1.05,
    label: label,
    child: Builder(
      builder: (c) {
        final th = Th.themeOf(c);
        return Glass(
          inner: true,
          radius: 999,
          height: height,
          color: th.acc.withValues(alpha: th.p.dark ? .07 : .06),
          shadow: const [],
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(widthFactor: 1, child: child),
        );
      },
    ),
  );
}

/// foundation quality badge (道基): 下品 中品 上品 完美
class GradeBadge extends StatelessWidget {
  final int g;
  final bool small;
  const GradeBadge(this.g, {super.key, this.small = true});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final gc = switch (g) {
      2 => p.l(3),
      3 => p.l(5),
      4 => p.gold,
      _ => p.mute,
    };
    final name = LMNames.grades[g];
    return Container(
      padding: small ? const EdgeInsets.symmetric(horizontal: 8, vertical: 1) : const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      decoration: BoxDecoration(
        color: gc.withValues(alpha: .10),
        border: Border.all(color: gc, width: small ? 1 : 1.5),
        borderRadius: BorderRadius.circular(small ? 999 : 16),
        boxShadow: sh(g == 4 ? [BoxShadow(color: p.gold.withValues(alpha: .18), spreadRadius: 3)] : null),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(name, style: F.s(small ? 13 : 24, w: FontWeight.w900, family: F.hz, c: gc, ls: small ? 0 : 1)),
          if (!small) Text(L10.text(app.t.gradeM[g]), style: F.s(11.5, c: p.soft)),
        ],
      ),
    );
  }
}

class LMNames {
  static const grades = ['', '下品', '中品', '上品', '完美'];
}

/// a section title in the sheets: 指点 zhǐdiǎn · Guidance
class Shd extends StatelessWidget {
  final String hz, py, t;
  final double top;
  const Shd(this.hz, this.py, this.t, {super.key, this.top = 14});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 8),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: hz, style: F.s(16, w: FontWeight.w900, family: F.hz, c: p.fg)),
            TextSpan(text: '  $py', style: F.s(12, c: p.soft)),
            TextSpan(text: '  ·  ', style: F.s(13, c: p.mute)),
            TextSpan(text: t, style: F.s(15, w: FontWeight.w800, c: p.fg)),
          ],
        ),
      ),
    );
  }
}

/// a progress bar of segments (mastery bands)
class StackBar extends StatelessWidget {
  final List<(double, Color)> parts; // share 0–1, colour
  final double height;
  final double gap;
  final Color? track;
  const StackBar(this.parts, {super.key, this.height = 8, this.gap = 2, this.track});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: track ?? p.fgA(.09),
        // wait until splash finishes so the bar visibly sweeps in on cold start
        child: ValueListenableBuilder<bool>(
          valueListenable: splashPlaying,
          builder: (c, playing, _) => TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: playing ? 0.0 : 1.0),
            duration: playing ? Duration.zero : motion(c, 520),
            curve: Curves.easeOutCubic,
            builder: (c, k, _) => LayoutBuilder(
              builder: (c, bc) => Row(
                children: [
                  for (final (s, col) in parts)
                    if (s > 0)
                      Container(
                        width: (bc.maxWidth * s * k - gap).clamp(0, bc.maxWidth),
                        margin: EdgeInsets.only(right: gap),
                        color: col,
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

/// a labelled bar: label · bar · value
class SkRow extends StatelessWidget {
  final Widget label;
  final double frac;
  final Color color;
  final String value;
  final double valueW;
  final Color? valueColor;
  const SkRow({super.key, required this.label, required this.frac, required this.color, required this.value, this.valueW = 44, this.valueColor});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    return Row(
      children: [
        label,
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: Container(
              height: 7,
              color: p.sunk,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(widthFactor: frac.clamp(0, 1).toDouble(), heightFactor: 1, child: ColoredBox(color: color)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: valueW,
          child: Text(value, textAlign: TextAlign.right, maxLines: 1, style: F.s(12.5, w: FontWeight.w700, c: valueColor ?? p.fg, feat: F.tab)),
        ),
      ],
    );
  }
}

/// a small tile of inner glass (numbers, notes), with a margin like a Container
class Tile extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? margin, padding;
  final double radius;
  final Color? color;
  const Tile({super.key, required this.child, this.margin, this.padding, this.radius = 14, this.color});
  @override
  Widget build(BuildContext context) => Padding(
    padding: margin ?? EdgeInsets.zero,
    child: Glass(inner: true, solid: true, radius: radius, padding: padding, color: color, shadow: const [], child: child),
  );
}

/// Smoothly rolls an integer counter toward [value] while respecting OS reduced-motion preferences.
class RollNum extends StatelessWidget {
  final int value;
  final TextStyle style;
  final String Function(int)? format;
  final TextAlign align;
  const RollNum(this.value, {super.key, required this.style, this.format, this.align = TextAlign.start});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value.toDouble()),
    duration: motion(context, 420),
    curve: Curves.easeOutCubic,
    builder: (_, v, _) {
      final n = v.round();
      return Text(format != null ? format!(n) : '$n', textAlign: align, style: style);
    },
  );
}

/// Calm, tactile flow-state combo indicator shown during active practice when consecutive right answers >= 2.
class ComboPill extends StatelessWidget {
  final int combo;
  const ComboPill(this.combo, {super.key});
  @override
  Widget build(BuildContext context) {
    if (combo < 2) return const SizedBox.shrink();
    final th = Th.themeOf(context);
    final p = th.p;
    final hot = combo >= 5;
    final tint = hot ? p.sYellow : th.acc;
    final fg = p.dark ? Color.lerp(tint, Colors.white, .52)! : Color.lerp(tint, Colors.black, .22)!;
    return TweenAnimationBuilder<double>(
      key: ValueKey(combo),
      tween: Tween(begin: .84, end: 1.0),
      duration: motion(context, 260),
      curve: Curves.easeOutBack,
      builder: (_, s, child) => Transform.scale(scale: s, child: child),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: tint.withValues(alpha: p.dark ? .22 : .14),
          border: Border.all(color: tint.withValues(alpha: p.dark ? .55 : .36), width: 1.1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: fg),
            ),
            const SizedBox(width: 5),
            Text(
              app.t.comboN(combo),
              style: F.s(12, w: FontWeight.w800, c: fg, feat: F.tab, h: 1.1),
            ),
          ],
        ),
      ),
    );
  }
}

/// Serene one-shot concentric jade/gold ring pulse behind a completed session headline (zero lightning, respects motion).
class CalmRing extends StatelessWidget {
  final Widget child;
  final Color? color;
  final bool active;
  const CalmRing({super.key, required this.child, this.color, this.active = true});
  @override
  Widget build(BuildContext context) {
    if (!active || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) return child;
    final th = Th.themeOf(context);
    final c = color ?? th.acc;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, t, ch) => Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (t < 0.99)
            IgnorePointer(
              child: CustomPaint(
                size: const Size(124, 72),
                painter: _CalmRingPainter(t: t, color: c),
              ),
            ),
          ch!,
        ],
      ),
      child: child,
    );
  }
}

class _CalmRingPainter extends CustomPainter {
  final double t;
  final Color color;
  const _CalmRingPainter({required this.t, required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) * 0.72;
    for (var i = 0; i < 2; i++) {
      final k = ((t - i * 0.18) / 0.82).clamp(0.0, 1.0);
      if (k <= 0 || k >= 1) continue;
      final r = 18.0 + maxR * k;
      final alpha = (1.0 - k) * (1.0 - k) * (i == 0 ? 0.34 : 0.22);
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 - k * 1.1
          ..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CalmRingPainter old) => old.t != t || old.color != color;
}
