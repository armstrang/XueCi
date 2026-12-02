/// Sheets: frosted glass from the bottom (a centred card on wide screens), a title row
/// with a close button, the back button closes them.
library;


import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../app/app.dart';
import 'glass.dart';
import 'icons.dart';
import 'theme.dart';

Future<T?> openSheet<T>(
  BuildContext context,
  Widget Function(BuildContext) body, {
  bool dismissible = true,
  bool? draggable,
  String? name,
}) {
  final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: app.t.close,
    barrierColor: const Color.fromRGBO(8, 10, 16, .34),
    transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 280),
    routeSettings: RouteSettings(name: name),
    // the route sits under the app's Th (MaterialApp.builder), so a theme change mid-sheet shows at once
    pageBuilder: (c, a1, a2) => _SheetFrame(
      drag: draggable ?? dismissible,
      routeAnim: a1,
      child: ListenableBuilder(listenable: app, builder: (c, _) => Builder(builder: body)),
    ),
    transitionBuilder: (c, a, _, child) {
      if (MediaQuery.maybeDisableAnimationsOf(c) ?? false) return child;
      final wide = MediaQuery.sizeOf(c).width >= 600;
      final curved = CurvedAnimation(parent: a, curve: const Cubic(.2, .9, .25, 1), reverseCurve: Curves.easeInCubic);
      final e = curved.value;
      if (wide) {
        return Opacity(opacity: a.value, child: Transform.scale(scale: .92 + .08 * e, child: child));
      }
      return FractionalTranslation(translation: Offset(0, 1 - e), child: child);
    },
  );
}

/// the sheet: pulled down by its header it follows the finger, and goes when let go far or fast enough; otherwise it
/// springs back (iOS)
class _SheetFrame extends StatefulWidget {
  final Widget child;
  final bool drag;
  final Animation<double> routeAnim;
  const _SheetFrame({required this.child, required this.routeAnim, this.drag = true});
  @override
  State<_SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<_SheetFrame> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController.unbounded(vsync: this);
  late final Listenable _motion = Listenable.merge([_a, widget.routeAnim]);
  bool _closing = false;

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  void _end(double v) {
    if (_closing) return;
    if (_a.value > 110 || v > 800) {
      _closing = true;
      Navigator.of(context).maybePop();
      return;
    }
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _a.value = 0;
      return;
    }
    // Positive dy is downward; pass +v so the spring matches finger momentum instead of inverting it.
    _a.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 420, damping: 30), _a.value, 0, v));
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final th = Th.themeOf(context);
    final mq = MediaQuery.of(context);
    final wide = mq.size.width >= 600;
    final r = wide ? BorderRadius.circular(32) : const BorderRadius.vertical(top: Radius.circular(32));
    Widget box = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 560, maxHeight: mq.size.height * (wide ? .9 : .92)),
      child: Glass(
        frost: true,
        borderRadius: r,
        radius: 32,
        // a sheet carries reading: more body than the bars, so the page behind never reads through
        // without blur (low effects) it is nearly solid, or Home's words would show through the sheet's text
        color: th.p.dark
            ? th.p.bg.withValues(alpha: th.low ? .95 : .72)
            : Colors.white.withValues(alpha: th.low ? .9 : .42),
        shadow: th.low
            ? const []
            : const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .35), offset: Offset(0, -20), blurRadius: 60, spreadRadius: -24)],
        child: ClipRRect(borderRadius: r, child: child),
      ),
    );
    if (widget.drag && !wide) {
      box = GestureDetector(
        onVerticalDragUpdate: (d) {
          if (_closing) return;
          _a.value = math.max(0, _a.value + d.delta.dy);
        },
        onVerticalDragEnd: (d) => _end(d.velocity.pixelsPerSecond.dy),
        onVerticalDragCancel: () => _end(0),
        child: AnimatedBuilder(
          animation: _motion,
          child: box,
          builder: (c, child) {
            // While closing via route exit, bleed the drag offset down proportionally to routeAnim so
            // it combines smoothly with FractionalTranslation instead of double-translating past the bottom.
            final dy = _closing ? _a.value * widget.routeAnim.value : _a.value;
            return Transform.translate(offset: Offset(0, dy), child: child);
          },
        ),
      );
    }
    return Align(
      alignment: wide ? Alignment.center : Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.only(bottom: wide ? 0 : mq.viewInsets.bottom),
        child: Material(type: MaterialType.transparency, child: box),
      ),
    );
  }
}

/// the usual sheet body: title row, scrolling content
class SheetBody extends StatelessWidget {
  final String? title;
  final Widget? titleW;
  final List<Widget> children;
  final Widget? lead;
  final EdgeInsets padding;
  final bool close;
  final ScrollController? controller;
  const SheetBody({
    super.key,
    this.title,
    this.titleW,
    required this.children,
    this.lead,
    this.padding = const EdgeInsets.fromLTRB(20, 0, 20, 20),
    this.close = true,
    this.controller,
  });
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null || titleW != null || close)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 6),
            child: Row(
              children: [
                if (lead != null) ...[lead!, const SizedBox(width: 10)],
                Expanded(
                  child: Semantics(
                    header: true,
                    child: titleW ?? Text(title ?? '', style: F.s(19, w: FontWeight.w800, c: p.fg, h: 1.25)),
                  ),
                ),
                if (close) CloseBtn(onTap: () => Navigator.of(context).maybePop()),
              ],
            ),
          ),
        Flexible(
          child: SingleChildScrollView(
            controller: controller,
            padding: padding + EdgeInsets.only(bottom: bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ],
    );
  }
}

class CloseBtn extends StatelessWidget {
  final VoidCallback onTap;
  const CloseBtn({super.key, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    return Press(
      onTap: onTap,
      scale: 1.06,
      label: app.t.close,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Glass(
            radius: 999,
            width: 36,
            height: 36,
            child: Center(child: Icon2(I.close, size: 16, color: p.fg)),
          ),
        ),
      ),
    );
  }
}

/// a lead paragraph in a sheet
class Lead extends StatelessWidget {
  final String text;
  const Lead(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text, style: F.s(14, c: Th.themePal(context).soft, h: 1.45)),
  );
}
