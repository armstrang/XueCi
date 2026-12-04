/// Sheets: frosted glass from the bottom (a centred card on wide screens), a title row
/// with a close button, the back button closes them.
library;


import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import 'glass.dart';
import 'icons.dart';
import 'motion.dart';
import 'theme.dart';

Future<T?> openSheet<T>(
  BuildContext context,
  Widget Function(BuildContext) body, {
  bool dismissible = true,
  bool? draggable,
  String? name,
}) {
  final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  Hx.sheet();
  // v14 · sutra: blur rests and the stage is pictured from the sheet's first frame (the frame takes it over; the
  // count is let go when the sheet ends, whatever happened to its frame)
  final count = _SheetCount(!reduce);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: app.t.close,
    // v14: the frame dims the page itself, following the sheet's position
    barrierColor: Colors.transparent,
    transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 380),
    routeSettings: RouteSettings(name: name),
    // the route sits under the app's Th (MaterialApp.builder), so a theme change mid-sheet shows at once
    pageBuilder: (c, a1, a2) => _SheetFrame(
      count: count,
      drag: draggable ?? dismissible,
      routeAnim: a1,
      child: ListenableBuilder(listenable: app, builder: (c, _) => Builder(builder: body)),
    ),
    transitionBuilder: (c, a, _, child) => child,
  ).whenComplete(() {
    count.set(false);
    Hx.unsheet();
  });
}

/// one sheet's place in [sheetHold]
class _SheetCount {
  bool _on = false;
  _SheetCount(bool on) {
    set(on);
  }
  void set(bool on) {
    if (on == _on) return;
    _on = on;
    sheetHold.value += on ? 1 : -1;
  }
}

/// how far a sheet is open (0 → 1); its content opens a step behind it
class SheetOpen extends InheritedWidget {
  final ValueListenable<double> open;
  const SheetOpen({super.key, required this.open, required super.child});
  static ValueListenable<double>? of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<SheetOpen>()?.open;
  @override
  bool updateShouldNotify(SheetOpen o) => o.open != open;
}

/// v14: the sheet rises on the `sheet` spring and the page behind dims with it. Dragged down it follows the finger
/// (up: a 50 dp rubber band); let go past 32 % of its height or faster than 1.4 heights a second it goes down with the
/// finger's speed, otherwise it springs back. Closing by the button or Back slides it down too.
class _SheetFrame extends StatefulWidget {
  final Widget child;
  final bool drag;
  final _SheetCount count;
  final Animation<double> routeAnim;
  const _SheetFrame({required this.child, required this.routeAnim, required this.count, this.drag = true});
  @override
  State<_SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<_SheetFrame> with SingleTickerProviderStateMixin {
  // the sheet's offset as a share of its height: 1 = below the screen, 0 = open
  late final AnimationController _y = AnimationController.unbounded(vsync: this, value: 1);
  late final Listenable _motion = Listenable.merge([_y, widget.routeAnim]);
  final _open = ValueNotifier<double>(0);
  final _key = GlobalKey();
  bool _closing = false;
  bool _ticked = false;
  bool _dragging = false;

  /// v14 · sutra: while the sheet moves, blur rests and the stage behind is drawn from a picture
  void _hold(bool on) => widget.count.set(on);

  double get _h => (_key.currentContext?.size?.height ?? 400).clamp(120.0, 2000.0);

  bool _started = false;

  @override
  void initState() {
    super.initState();
    _y.addListener(_sync);
    widget.routeAnim.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // started while the first frame is built, so the spring's clock starts with that frame
    if (_started) return;
    _started = true;
    if (calmOf(context)) {
      _y.value = 0;
    } else {
      // (it comes in from below the screen: a long first frame only shows it a little further in)
      springTo(_y, 0, Spr.sheet);
    }
  }

  void _sync() {
    final y = math.max(
      _y.value,
      _closing || widget.routeAnim.status == AnimationStatus.reverse
          ? 1 - Curves.easeIn.transform(widget.routeAnim.value)
          : 0.0,
    );
    _open.value = (1 - y).clamp(0.0, 1.0);
    _hold(_y.isAnimating || widget.routeAnim.isAnimating || _dragging);
  }

  @override
  void dispose() {
    _hold(false);
    widget.routeAnim.removeListener(_sync);
    _y.dispose();
    _open.dispose();
    super.dispose();
  }

  void _end(double v) {
    _dragging = false;
    if (_closing) return;
    final vh = v / _h;
    if (_y.value > .32 || vh > 1.4) {
      _closing = true;
      springTo(_y, 1.05, Spr.close, v: vh, calm: calmOf(context));
      Navigator.of(context).maybePop();
      return;
    }
    springTo(_y, 0, Spr.bounce, v: vh, calm: calmOf(context));
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final th = Th.themeOf(context);
    final mq = MediaQuery.of(context);
    final wide = mq.size.width >= 600;
    final r = wide ? BorderRadius.circular(32) : const BorderRadius.vertical(top: Radius.circular(32));
    Widget box = ConstrainedBox(
      key: _key,
      constraints: BoxConstraints(maxWidth: 560, maxHeight: mq.size.height * (wide ? .9 : .92)),
      child: Glass(
        frost: true,
        borderRadius: r,
        radius: 32,
        // a sheet carries reading: paper under the frost, so the page behind never reads through its text
        color: th.p.cardC.withValues(alpha: th.low ? .98 : (th.p.dark ? .92 : .96)),
        shadow: th.low
            ? const []
            : [BoxShadow(color: th.p.sky.shadow, offset: const Offset(0, -20), blurRadius: 60, spreadRadius: -24)],
        child: ClipRRect(
          borderRadius: r,
          child: SheetOpen(
            open: _open,
            child: widget.drag && !wide
                // v14: a grab handle says the sheet can be pulled down
                ? Stack(
                    children: [
                      child,
                      Positioned(
                        top: 7,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: Center(
                            child: Container(
                              width: 38,
                              height: 4,
                              decoration: BoxDecoration(
                                color: th.p.fg.withValues(alpha: th.p.dark ? .28 : .18),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : child,
          ),
        ),
      ),
    );
    if (widget.drag && !wide) {
      box = GestureDetector(
        onVerticalDragStart: (_) {
          _ticked = false;
          _dragging = true;
          _hold(true);
        },
        onVerticalDragUpdate: (d) {
          if (_closing) return;
          final h = _h;
          final px = _y.value * h + d.delta.dy;
          // down: with the finger; up: a 50 dp rubber band
          _y.value = (px >= 0 ? px : -rubber(-px, 50)) / h;
          if (!_ticked && _y.value > .32) {
            _ticked = true;
            Hx.tick();
          } else if (_ticked && _y.value < .3) {
            _ticked = false;
          }
        },
        onVerticalDragEnd: (d) => _end(d.velocity.pixelsPerSecond.dy),
        onVerticalDragCancel: () => _end(0),
        child: box,
      );
    }
    final dimTo = th.p.dark ? .5 : .34;
    return Stack(
      children: [
        // the page behind dims as the sheet rises (and lightens as it is pulled down)
        Positioned.fill(
          child: IgnorePointer(
            child: ValueListenableBuilder<double>(
              valueListenable: _open,
              builder: (c, o, _) => ColoredBox(color: Color.fromRGBO(10, 8, 12, dimTo * o.clamp(0.0, 1.0))),
            ),
          ),
        ),
        Align(
          alignment: wide ? Alignment.center : Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(bottom: wide ? 0 : mq.viewInsets.bottom),
            child: Material(
              type: MaterialType.transparency,
              child: AnimatedBuilder(
                animation: _motion,
                child: box,
                builder: (c, child) {
                  final back = widget.routeAnim.status == AnimationStatus.reverse || _closing;
                  final routeY = back ? 1 - Curves.easeIn.transform(widget.routeAnim.value) : 0.0;
                  final y = math.max(_y.value, routeY);
                  if (wide) {
                    final o = (1 - y).clamp(0.0, 1.0);
                    return Opacity(
                      opacity: o,
                      child: Transform.scale(scale: .92 + .08 * o, child: child),
                    );
                  }
                  return FractionalTranslation(translation: Offset(0, y), child: child);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// a sheet's piece that opens a step behind the sheet itself (opacity and a short rise; v14 stagger)
class SheetStagger extends StatelessWidget {
  final int i, n;
  final Widget child;
  const SheetStagger({super.key, required this.i, required this.n, required this.child});
  @override
  Widget build(BuildContext context) {
    final open = SheetOpen.of(context);
    if (open == null || calmOf(context)) return child;
    final step = math.min(.04, .26 / math.max(1, n));
    final a0 = .35 + i * step;
    return ValueListenableBuilder<double>(
      valueListenable: open,
      child: child,
      builder: (c, o, child) {
        final k = ((o - a0) / (1 - a0)).clamp(0.0, 1.0);
        if (k >= 1) return child!;
        return Opacity(
          opacity: k,
          child: Transform.translate(offset: Offset(0, (1 - k) * 14), child: child),
        );
      },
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
            padding: const EdgeInsets.fromLTRB(20, 20, 12, 8),
            child: Row(
              children: [
                if (lead != null) ...[lead!, const SizedBox(width: 10)],
                Expanded(
                  child: Semantics(
                    header: true,
                    child:
                        titleW ??
                        Text(
                          title ?? '',
                          style: F.s(24, family: F.news, w: FontWeight.w500, c: p.fg, h: 1.2, ls: -.2),
                        ),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < children.length; i++) SheetStagger(i: i, n: children.length, child: children[i]),
              ],
            ),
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
    child: Text(text, style: F.s(13.5, c: Th.themePal(context).soft, h: 1.5)),
  );
}
