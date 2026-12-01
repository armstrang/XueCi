/// Glass: light from the top left; clear panels with a bright rim
/// (strongest top-left and bottom-right), a glossy highlight along the top and a soft shadow. Real frosting (blur)
/// only on layers that float over scrolling content: the tab bar, sheets, menus, toasts.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app.dart';
import 'theme.dart';

/// Tests: Flutter's test renderer draws blurred shadows sharp, so screenshots leave them out.
bool noBlur = false;
List<BoxShadow>? sh(List<BoxShadow>? s) => noBlur ? null : s;
MaskFilter? blur(BlurStyle st, double sigma) =>
    noBlur ? const MaskFilter.blur(BlurStyle.normal, 0.01) : MaskFilter.blur(st, sigma);

/// Motion duration helper respecting OS "Remove animations".
Duration motion(BuildContext context, int ms) =>
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? Duration.zero : Duration(milliseconds: ms);

enum ThAspect { theme, state }

/// The palette and accent of the moment, for every widget below the shell.
/// Pure visual/leaf widgets call [Th.themeOf] so they only rebuild on palette/accent/effects/text-scale changes,
/// while screens reading mutable app state call [Th.of] / [Th.pal].
class Th extends InheritedModel<ThAspect> {
  final Pal p;
  final Color acc; // the chosen HSK level's colour (or BCT gold in BCT mode)
  final Color rc; // the realm's colour
  final bool low; // visual effects: low (no blur, no glow)
  final bool full;
  final double fs; // the phone's text size (0.85–1.6)
  final int tick; // App.tick: any change of the app's state
  const Th({
    super.key,
    required this.p,
    required this.acc,
    required this.rc,
    required this.low,
    required this.full,
    required this.fs,
    this.tick = 0,
    required super.child,
  });

  static Th of(BuildContext c) => InheritedModel.inheritFrom<Th>(c, aspect: ThAspect.state)!;
  static Th themeOf(BuildContext c) => InheritedModel.inheritFrom<Th>(c, aspect: ThAspect.theme)!;
  static Pal pal(BuildContext c) => of(c).p;
  static Pal themePal(BuildContext c) => themeOf(c).p;

  /// display text grows half as much as body text (the web app's --fsd)
  double get fsd => 1 + (fs - 1) / 2;

  bool _themeChanged(Th o) => o.p != p || o.acc != acc || o.rc != rc || o.low != low || o.full != full || o.fs != fs;

  @override
  bool updateShouldNotify(Th o) => _themeChanged(o) || o.tick != tick;

  @override
  bool updateShouldNotifyDependent(Th o, Set<ThAspect> deps) {
    if (_themeChanged(o)) return true;
    if (o.tick != tick && deps.contains(ThAspect.state)) return true;
    return false;
  }
}

/// How deep a glass layer sits: 0 = on the background, 1+ = inside a panel or a sheet.
class GlassDepth extends InheritedWidget {
  final int d;
  const GlassDepth({super.key, required this.d, required super.child});
  static int of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<GlassDepth>()?.d ?? 0;
  @override
  bool updateShouldNotify(GlassDepth o) => o.d != d;
}

/// Inside a grouped list (iOS settings style) the rows share one glass: the next Glass below this scope is drawn
/// flat (no fill, no rim), and glass inside that row is normal again.
class GlassFlat extends InheritedWidget {
  final bool on;
  const GlassFlat({super.key, this.on = true, required super.child});
  static bool of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<GlassFlat>()?.on ?? false;
  @override
  bool updateShouldNotify(GlassFlat o) => o.on != on;
}

/// the kinds of glass: a panel on the background, an element inside one, a floating frosted layer, a lens
enum GK { panel, inner, frost, lens }

/// Paints glass into [path] (bounds [b]): milky fill, a tint, the light from the top left, a soft white glow inside
/// the edge (Galaxy's fluid glass) and a bright rim strongest at the top-left and bottom-right (Liquid Glass).
/// A rounded rectangle ([rr]) takes the fast paths (clipRRect, drawRRect); other shapes use [path].
void paintGlass(Canvas c, Path path, Rect b, Pal p, GK k, {Color? tint, bool low = false, bool rim = true, RRect? rr}) {
  final w = b.width, h = b.height;
  if (w <= 0 || h <= 0) return;
  void draw(Paint pt) => rr != null ? c.drawRRect(rr, pt) : c.drawPath(path, pt);
  void clip() => rr != null ? c.clipRRect(rr) : c.clipPath(path);
  if (p.dark) {
    _darkGlass(c, b, p, k, tint, low, rim, draw, clip);
    return;
  }
  final fill = switch (k) {
    GK.panel => [p.glassA, p.glassB],
    GK.inner => [p.innerA, p.innerB],
    // without blur (low effects) the floating layers still let the aurora through a little
    GK.frost => [
      low ? p.surface.withValues(alpha: .9) : p.frostC,
      low ? p.surface.withValues(alpha: .86) : p.frostC,
    ],
    GK.lens => [Colors.white.withValues(alpha: .34), Colors.white.withValues(alpha: .16)],
  };
  // without effects the glass needs body to read on the background
  final lowBoost = low && k != GK.frost && k != GK.lens ? .22 : 0.0;
  draw(
    Paint()
      ..shader = ui.Gradient.linear(b.topLeft, b.bottomRight, [
        fill[0].withValues(alpha: (fill[0].a + lowBoost).clamp(0, 1)),
        fill[1].withValues(alpha: (fill[1].a + lowBoost).clamp(0, 1)),
      ]),
  );
  if (tint != null) draw(Paint()..color = tint);
  c.save();
  clip();
  // the light from the top left
  final sheen = k == GK.lens ? .6 : (k == GK.inner ? p.sheen * .6 : (k == GK.frost ? p.sheen * .3 : p.sheen));
  if (sheen > 0 && !low) {
    final ctr = Offset(b.left + w * .15, b.top - h * .35);
    final rx = math.max(w, h) * 1.2;
    c.save();
    c.translate(ctr.dx, ctr.dy);
    c.scale(1, math.min(1, (h * 1.1) / rx));
    c.drawCircle(
      Offset.zero,
      rx,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          rx,
          [Colors.white.withValues(alpha: sheen), Colors.white.withValues(alpha: 0)],
          [0, .6],
        ),
    );
    c.restore();
  }
  // the glow inside the edge: strokes of growing width, so the light is strongest at the rim and fades inwards
  if (!low) {
    final reach = math.min(
      switch (k) {
        GK.panel => 16.0,
        GK.frost => 12.0,
        GK.lens => 10.0,
        GK.inner => 9.0,
      },
      math.max(3.0, math.min(w, h) * .14),
    );
    final a = switch (k) {
      GK.lens => 1.0,
      GK.inner => p.glowIn * .75,
      GK.frost => p.glowIn * .45,
      _ => p.glowIn,
    };
    const n = 4;
    final gp = Paint()
      ..style = PaintingStyle.stroke
      ..shader = ui.Gradient.linear(b.topCenter, Offset(b.center.dx, b.top + math.min(h * .55, 160.0)), [
        Colors.white.withValues(alpha: a / n),
        Colors.white.withValues(alpha: a / n * .8),
      ]);
    for (var i = 1; i <= n; i++) {
      draw(gp..strokeWidth = 2 * reach * i / n);
    }
    if (k != GK.panel) {
      final e = math.max(2.0, math.min(reach, 6.0));
      draw(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * e
          ..shader = ui.Gradient.linear(Offset(b.left, b.center.dy), b.bottomLeft, [
            const Color(0x00283040),
            const Color(0x1a283040),
          ]),
      );
    }
    draw(
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..shader = ui.Gradient.linear(Offset(b.left, b.bottom - math.min(h * .5, 40.0)), b.bottomLeft, [
          const Color(0x00283048),
          const Color(0x14283048),
        ]),
    );
  }
  c.restore();
  if (rim) {
    final hi = k == GK.lens ? 1.0 : p.rimHi, lo = k == GK.lens ? .5 : p.rimLo;
    final top = b.top, span = math.min(b.height * .6, 90.0);
    draw(
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = k == GK.lens ? 1.5 : 1.2
        ..shader = ui.Gradient.linear(
          Offset(b.left, top),
          Offset(b.left, top + span),
          [
            Colors.white.withValues(alpha: hi),
            Colors.white.withValues(alpha: hi * .3),
            Colors.white.withValues(alpha: lo),
          ],
          const [0, .35, 1],
        ),
    );
    if (b.height > 24 && !low) {
      draw(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = ui.Gradient.radial(b.bottomRight, math.min(math.max(b.width, b.height) * .35, 90.0), [
            Colors.white.withValues(alpha: hi * .5),
            Colors.white.withValues(alpha: 0),
          ]),
      );
    }
  }
}

/// Dark and true black (the mockup Josh chose, iOS dark glass): a thin veil of white over the blurred page (brighter
/// at the top), one even hairline all round, a bright line along the top edge and a dark one along the bottom; no
/// milky glow, so the glass stays clear and the text crisp — including in low-effects mode without jumping styles.
void _darkGlass(
  Canvas c,
  Rect b,
  Pal p,
  GK k,
  Color? tint,
  bool low,
  bool rim,
  void Function(Paint) draw,
  void Function() clip,
) {
  final (Color c0, Color c1) = switch (k) {
    GK.panel => (p.glassA, p.glassB),
    GK.inner => (p.innerA, p.innerB),
    GK.frost => (Colors.white.withValues(alpha: .085), Colors.white.withValues(alpha: .045)),
    GK.lens => (Colors.white.withValues(alpha: .12), Colors.white.withValues(alpha: .07)),
  };
  if (k == GK.frost) {
    draw(Paint()..color = low ? p.surface.withValues(alpha: .94) : p.frostC);
  }
  final boost = low && k != GK.frost && k != GK.lens ? .025 : 0.0;
  draw(
    Paint()
      ..shader = ui.Gradient.linear(b.topCenter, b.bottomCenter, [
        c0.withValues(alpha: (c0.a + boost).clamp(0, 1)),
        c1.withValues(alpha: (c1.a + boost).clamp(0, 1)),
      ]),
  );
  if (tint != null) draw(Paint()..color = tint);
  if (!rim) return;
  draw(
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: k == GK.lens ? .2 : (k == GK.inner ? .12 : .15)),
  );
  if (low) return;
  c.save();
  clip();
  final top = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..shader = ui.Gradient.linear(b.topCenter, Offset(b.center.dx, b.top + math.min(14.0, b.height * .3)), [
      Colors.white.withValues(alpha: k == GK.inner ? .18 : .26),
      Colors.white.withValues(alpha: 0),
    ]);
  draw(top);
  final bot = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..shader = ui.Gradient.linear(Offset(b.center.dx, b.bottom - math.min(12.0, b.height * .3)), b.bottomCenter, [
      Colors.black.withValues(alpha: 0),
      Colors.black.withValues(alpha: .3),
    ]);
  draw(bot);
  c.restore();
}

/// A glass panel: fill, glow, rim, shadow. Inside another panel (or a sheet) it becomes the brighter inner glass.
class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool solid;
  final bool frost; // real blur (floating layers only)
  final Color? color; // a tint over the glass (a chosen or marked state)
  final List<BoxShadow>? shadow;
  final bool rim;
  final bool? inner; // force panel (false) or inner (true) glass
  final double? width, height;
  const Glass({
    super.key,
    required this.child,
    this.radius = 24,
    this.borderRadius,
    this.padding,
    this.solid = false,
    this.frost = false,
    this.color,
    this.shadow,
    this.rim = true,
    this.inner,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final p = th.p;
    final depth = GlassDepth.of(context);
    final br = borderRadius ?? BorderRadius.circular(radius);
    if (!frost && GlassFlat.of(context)) {
      Widget body = Padding(padding: padding ?? EdgeInsets.zero, child: child);
      if (color != null) {
        body = DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: br), child: body);
      }
      return SizedBox(
        width: width,
        height: height,
        child: GlassFlat(
          on: false,
          child: GlassDepth(d: depth + 1, child: body),
        ),
      );
    }
    final k = frost ? GK.frost : ((inner ?? depth > 0) ? GK.inner : GK.panel);
    Widget box = CustomPaint(
      painter: _GlassPainter(p, k, br, color, th.low, rim, solid),
      child: GlassDepth(
        d: depth + 1,
        child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
      ),
    );
    if (frost && !th.low) {
      // the floating layers of a screen (tab bar, header, sheets) share one backdrop read (BackdropGroup in MaterialApp)
      final f = ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16, tileMode: TileMode.clamp);
      box = ClipRRect(
        borderRadius: br,
        child: BackdropGroup.of(context) != null
            ? BackdropFilter.grouped(filter: f, child: box)
            : BackdropFilter(filter: f, child: box),
      );
    }
    final shd = shadow ?? (th.low && frost ? const <BoxShadow>[] : (k == GK.inner ? p.dropIn : p.drop));
    final list = sh(shd);
    return SizedBox(
      width: width,
      height: height,
      child: list == null || list.isEmpty
          ? box
          : CustomPaint(
              painter: OuterShadow(list, radius, br: br, clip: k != GK.inner),
              child: box,
            ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  final Pal p;
  final GK k;
  final BorderRadius br;
  final Color? tint;
  final bool low, rim, solid;
  _GlassPainter(this.p, this.k, this.br, this.tint, this.low, this.rim, this.solid);
  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    final rr = br.toRRect(r).deflate(.6);
    final path = Path()..addRRect(rr);
    if (solid && k != GK.frost) {
      // a little more body: text-heavy pieces (answers, lists)
      if (!p.dark) c.drawRRect(rr, Paint()..color = Colors.white.withValues(alpha: .06));
    }
    paintGlass(c, path, r, p, k, tint: tint, low: low, rim: rim, rr: rr);
  }

  @override
  bool shouldRepaint(_GlassPainter o) =>
      o.p != p || o.k != k || o.br != br || o.tint != tint || o.low != low || o.rim != rim || o.solid != solid;
}

bool _sameShadows(List<BoxShadow> a, List<BoxShadow> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// A shadow drawn only outside a shape (CSS box-shadow): Flutter's BoxShadow also paints under the box, which shows
/// through translucent glass and makes it look murky. Uses an O(1) even-odd hole path instead of Path.combine CSG.
class OuterShadow extends CustomPainter {
  final List<BoxShadow> shadows;
  final double radius;
  final BorderRadius? br;
  final Path Function(Size)? shape;
  final bool clip; // false: a faint shadow may sit under the glass too (cheaper: no clip)
  OuterShadow(this.shadows, this.radius, {this.shape, this.br, this.clip = true});
  @override
  void paint(Canvas c, Size s) {
    if (shadows.isEmpty || noBlur || s.width <= 0 || s.height <= 0) return;
    final bounds = Offset.zero & s;
    RRect rr(Rect r) => br != null ? br!.toRRect(r) : RRect.fromRectAndRadius(r, Radius.circular(radius));
    final customPath = shape?.call(s);
    c.save();
    if (clip) {
      final outer = bounds.inflate(400);
      if (customPath != null) {
        c.clipPath(Path.combine(PathOperation.difference, Path()..addRect(outer), customPath));
      } else {
        final hole = Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(outer)
          ..addRRect(rr(bounds));
        c.clipPath(hole);
      }
    }
    for (final b in shadows) {
      final paint = Paint()
        ..color = b.color
        ..maskFilter = b.blurRadius > 0 ? MaskFilter.blur(BlurStyle.normal, b.blurSigma) : null;
      if (customPath == null) {
        c.drawRRect(rr(bounds).inflate(b.spreadRadius).shift(b.offset), paint);
      } else {
        c.drawPath(customPath.shift(b.offset), paint);
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(OuterShadow o) =>
      o.radius != radius || o.br != br || o.clip != clip || !_sameShadows(o.shadows, shadows);
}

/// the thin bright rim of glass: 135°, bright at the top-left and bottom-right corners
class GlassRim extends CustomPainter {
  final Pal p;
  final double radius;
  final double width;
  GlassRim(this.p, this.radius, {this.width = 1});
  @override
  void paint(Canvas c, Size s) {
    final rr = RRect.fromRectAndRadius((Offset.zero & s).deflate(width / 2), Radius.circular(radius));
    final hi = p.rimHi, lo = p.rimLo;
    c.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(s.width, s.height),
          [
            for (final x in [hi, hi * .35, lo, lo, hi * .3, hi * .75]) Colors.white.withValues(alpha: x),
          ],
          const [0, .14, .32, .72, .9, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(GlassRim o) => o.p != p || o.radius != radius || o.width != width;
}

/// a tap target that springs (transform only): shrinks a little while pressed
class Press extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final String? label;
  final bool button;
  final bool selected;
  final HitTestBehavior behavior;
  const Press({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = .965,
    this.label,
    this.button = true,
    this.selected = false,
    this.behavior = HitTestBehavior.opaque,
  });
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // the spring repaints only this piece, not the whole screen around it
    Widget w = RepaintBoundary(
      child: AnimatedScale(
        scale: _down && !reduce ? widget.scale : 1,
        duration: reduce ? Duration.zero : Duration(milliseconds: _down ? 120 : 260),
        curve: _down ? Curves.easeOut : const Cubic(.34, 1.4, .64, 1),
        child: widget.child,
      ),
    );
    w = GestureDetector(
      behavior: widget.behavior,
      onTapDown: on ? (_) => setState(() => _down = true) : null,
      onTapUp: on ? (_) => setState(() => _down = false) : null,
      onTapCancel: on ? () => setState(() => _down = false) : null,
      onTap: on
          ? () {
              HapticFeedback.selectionClick();
              widget.onTap!();
            }
          : null,
      onLongPress: widget.onLongPress,
      child: w,
    );
    return Semantics(
      button: widget.button && on,
      selected: widget.selected,
      label: widget.label,
      enabled: on,
      excludeSemantics: widget.label != null,
      child: w,
    );
  }
}

/// a static background: an aurora (Galaxy's fluid colour) of the level's tone high on the left, a warm light low on
/// the right and a cool one on the left, over a soft gradient; it fades to a new colour when the level changes
class GlowBackground extends StatelessWidget {
  final Color tone;
  const GlowBackground({super.key, required this.tone});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    return RepaintBoundary(
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: tone),
        duration: motion(context, 600),
        builder: (c, col, _) =>
            CustomPaint(painter: _BgPainter(th.p, col ?? tone, th.low), size: Size.infinite, isComplex: true),
      ),
    );
  }
}

class _BgPainter extends CustomPainter {
  final Pal p;
  final Color tone;
  final bool low;
  _BgPainter(this.p, this.tone, this.low);
  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    c.drawRect(r, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), [p.bgTop, p.bgBot]));
    final vmax = math.max(s.width, s.height);
    // the tone, lightened on light themes so the glass above it stays milky
    final tn = p.dark ? Color.lerp(tone, Colors.black, .3)! : Color.lerp(tone, Colors.white, .42)!;
    void blob(Offset ctr, double rad, Color col, double a, {double sy = 1}) {
      if (a <= 0) return;
      c.save();
      c.translate(ctr.dx, ctr.dy);
      c.scale(1, sy);
      c.drawCircle(
        Offset.zero,
        rad,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            rad,
            [col.withValues(alpha: a), col.withValues(alpha: a * .45), col.withValues(alpha: 0)],
            const [0, .45, 1],
          ),
      );
      c.restore();
    }

    if (p.dark) {
      blob(Offset(0, s.height * .08), vmax * .40, tone, p.auroraTone, sy: .9);
      blob(Offset(s.width, s.height * .55), vmax * .40, p.auroraCool, p.auroraCool.a, sy: 1.1);
      if (!low) blob(Offset(s.width * .3, s.height), vmax * .38, p.auroraWarm, p.auroraWarm.a, sy: .85);
      return;
    }
    blob(Offset(s.width * .18, s.height * .06), vmax * .62, tn, p.auroraTone, sy: .8);
    blob(
      Offset(s.width * 1.02, s.height * .66),
      vmax * .55,
      p.auroraWarm,
      low ? p.auroraWarm.a * .6 : p.auroraWarm.a,
      sy: .75,
    );
    if (!low) {
      blob(Offset(-s.width * .05, s.height * .42), vmax * .42, p.auroraCool, p.auroraCool.a, sy: .9);
      blob(Offset(s.width * .78, s.height * .2), vmax * .3, tn, p.auroraTone * .5);
      blob(Offset(s.width * .3, s.height * 1.02), vmax * .45, tn, p.auroraTone * .6, sy: .6);
    }
  }

  @override
  bool shouldRepaint(_BgPainter o) => o.p != p || o.tone != tone || o.low != low;
}

/// text that keeps the phone's text size only half-way (compact chrome)
class Compact extends StatelessWidget {
  final Widget child;
  final double max;
  const Compact({super.key, required this.child, this.max = 99});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final f = th.fsd < max ? th.fsd : max;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(f)),
      child: child,
    );
  }
}

/// a small round status dot (green / yellow / red / none)
class Dot extends StatelessWidget {
  final Color color;
  final double size;
  const Dot(this.color, {super.key, this.size = 9});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// app-wide: the current palette (theme setting + the phone's dark mode)
Pal palFor(String theme, Brightness platform) => switch (theme) {
  'light' => Pal.lightP,
  'dark' => Pal.darkP,
  'black' => Pal.blackP,
  _ => platform == Brightness.dark ? Pal.darkP : Pal.lightP,
};

bool get fxLow => app.fx == 'low';
