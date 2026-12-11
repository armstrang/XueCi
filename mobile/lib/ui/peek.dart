/// v14 word peek (prototype openPeek): a due word on Home, tapped or held, grows out of its chip into a card in the
/// middle of the screen (hanzi, pinyin in tone colours, meaning, its sentence with the word marked, the translation);
/// the page dims behind it. Held: letting go closes it. Tapped: a tap anywhere closes it. On the bounce spring, back on
/// the close spring into the chip.
library;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../data/words.dart';
import 'art_img.dart';
import 'glass.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

class Peek {
  static OverlayEntry? _e;
  static SpringValue? _t;
  static final hidden = ValueNotifier<String?>(null); // the chip that has grown into the card (hidden meanwhile)

  static bool get open => _e != null;

  static void show(BuildContext context, Word w, {bool hold = false}) {
    if (_e != null) return;
    final rb = context.findRenderObject() as RenderBox?;
    if (rb == null || !rb.hasSize) return;
    final from = rb.localToGlobal(Offset.zero) & rb.size;
    final calm = calmOf(context);
    final t = _t = SpringValue(0);
    Hx.grab();
    hidden.value = w.id;
    final ov = Overlay.of(context, rootOverlay: true);
    final th = Th.of(context);
    _e = OverlayEntry(
      builder: (c) => Th(
        p: th.p,
        acc: th.acc,
        rc: th.rc,
        low: th.low,
        full: th.full,
        fs: th.fs,
        tick: th.tick,
        // (an overlay has no text style of its own: without one Flutter underlines every line in yellow)
        child: DefaultTextStyle(
          style: _noLine,
          child: _PeekView(w: w, from: from, t: t, hold: hold),
        ),
      ),
    );
    ov.insert(_e!);
    t.to(1, Spr.bounce, calm: calm);
    app.backHook = () {
      close();
      return true;
    };
  }

  static void close() {
    final t = _t, e = _e;
    if (t == null || e == null) return;
    app.backHook = null;
    t.to(
      0,
      Spr.close,
      done: () {
        e.remove();
        t.dispose();
        if (_e == e) {
          _e = null;
          _t = null;
          hidden.value = null;
        }
      },
    );
  }
}

class _PeekView extends StatelessWidget {
  final Word w;
  final Rect from;
  final SpringValue t;
  final bool hold;
  const _PeekView({required this.w, required this.from, required this.t, required this.hold});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final t10 = app.t;
    final size = MediaQuery.sizeOf(context);
    final card = Glass(
      radius: 30,
      inner: false,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ArtImg.hasWord(w)) ...[ArtImg.word(w, size: _artPeek), const SizedBox(height: 12)],
          Text(
            w.h,
            locale: const Locale('zh', 'CN'),
            style: F.s(58, family: F.hz, w: FontWeight.w500, c: p.fg, h: 1),
          ),
          const SizedBox(height: 10),
          Py(w, size: 19, weight: FontWeight.w500),
          const SizedBox(height: 8),
          Text(
            app.m(w),
            textAlign: TextAlign.center,
            style: F.s(24, family: F.news, w: FontWeight.w500, c: p.fg, h: 1.2),
          ),
          if (w.z.isNotEmpty) ...[
            const SizedBox(height: 14),
            _Sentence(w: w),
            const SizedBox(height: 4),
            Text(
              app.tr(w),
              textAlign: TextAlign.center,
              style: F.s(13, c: p.soft, h: 1.35),
            ),
          ],
          const SizedBox(height: 14),
          Text(hold ? t10.peekHold : t10.peekTap, style: F.s(12, c: p.mute)),
        ],
      ),
    );
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: Peek.close,
        child: Semantics(
          scopesRoute: true,
          explicitChildNodes: true,
          label: t10.peekL,
          child: AnimatedBuilder(
            animation: t,
            builder: (c, child) {
              final v = t.value;
              final cx = size.width / 2, cy = size.height * .44;
              final cardW = size.width - 48;
              final s0 = (from.width / cardW).clamp(.05, 1.0);
              final s = lerpD(s0, 1, v);
              final dx = lerpD(from.center.dx, cx, v) - cx, dy = lerpD(from.center.dy, cy, v) - cy;
              return Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ColoredBox(color: Colors.black.withValues(alpha: (.32 * v).clamp(0.0, .32))),
                    ),
                  ),
                  Positioned(
                    left: 24,
                    right: 24,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Transform.translate(
                        offset: Offset(dx, dy + (cy - size.height / 2)),
                        child: Transform.scale(
                          scale: s,
                          child: Opacity(opacity: ss(0, .18, v), child: child),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
            child: RepaintBoundary(child: card),
          ),
        ),
      ),
    );
  }
}

/// the example sentence with the word in the theme's colour
class _Sentence extends StatelessWidget {
  final Word w;
  const _Sentence({required this.w});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final st = F.s(17, family: F.hz, w: FontWeight.w500, c: p.fg, h: 1.4);
    final i = w.z.indexOf(w.h);
    return Text.rich(
      TextSpan(
        children: i < 0
            ? [TextSpan(text: w.z)]
            : [
                TextSpan(text: w.z.substring(0, i)),
                TextSpan(
                  text: w.h,
                  style: st.copyWith(color: p.sky.primary, fontWeight: FontWeight.w700),
                ),
                TextSpan(text: w.z.substring(i + w.h.length)),
              ],
      ),
      style: st,
      textAlign: TextAlign.center,
      locale: const Locale('zh', 'CN'),
    );
  }
}

/// an overlay's own text style (without one Flutter underlines every line in yellow)
const _noLine = TextStyle(decoration: TextDecoration.none, color: Color(0xFFFFFFFF), fontSize: 14);

/// the word's picture above its hanzi (art_img.dart), when it has one
const _artPeek = 104.0;
