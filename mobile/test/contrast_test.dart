// Readability: every piece of text on every main screen and sheet, in every theme (v14: pagi, sore, malam, giok,
// giok malam, true black), must
// stand out from what is really behind it (WCAG: 4.5:1 for normal text, 3:1 for large text). The screen is rendered,
// and for each text the background is measured from the pixels around the letters.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/ui/backup_sheet.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/sheet.dart' show SheetOpen;
import 'package:xueci/ui/qi.dart';
import 'package:xueci/ui/shell.dart';

import 'screens_test.dart' show bootApp, loadFonts, sample;

double _lin(double c) => c <= .04045 ? c / 12.92 : math.pow((c + .055) / 1.055, 2.4).toDouble();
double lum(double r, double g, double b) => .2126 * _lin(r) + .7152 * _lin(g) + .0722 * _lin(b);
double ratio(double a, double b) => (math.max(a, b) + .05) / (math.min(a, b) + .05);

class Finding {
  final String text, where;
  final double ratio, need, size;
  Finding(this.text, this.where, this.ratio, this.need, this.size);
  @override
  String toString() => '$where: "${text.length > 40 ? '${text.substring(0, 40)}…' : text}" ${ratio.toStringAsFixed(2)} < $need (${size.toStringAsFixed(0)}px)';
}

/// the colour a span is drawn in (the longest piece of text decides)
Color? textColor(InlineSpan span, Color? inherited) {
  Color? best;
  var bestLen = -1;
  void walk(InlineSpan s, Color? c) {
    final col = s.style?.color ?? c;
    if (s is TextSpan) {
      final t = s.text ?? '';
      if (t.trim().isNotEmpty && t.length > bestLen && col != null) {
        best = col;
        bestLen = t.length;
      }
      for (final ch in s.children ?? const <InlineSpan>[]) {
        walk(ch, col);
      }
    }
  }

  walk(span, inherited);
  return best;
}

/// the size of the longest piece of text (the one whose colour is checked), with sizes inherited from the parents
double fontSize(InlineSpan span) {
  var best = 14.0;
  var bestLen = -1;
  void walk(InlineSpan s, double size) {
    final fs = s.style?.fontSize ?? size;
    if (s is TextSpan) {
      final t = s.text ?? '';
      if (t.trim().isNotEmpty && t.length > bestLen) {
        best = fs;
        bestLen = t.length;
      }
      for (final ch in s.children ?? const <InlineSpan>[]) {
        walk(ch, fs);
      }
    }
  }

  walk(span, 14);
  return best;
}
bool bold(InlineSpan s) => (s.style?.fontWeight?.value ?? 400) >= 700;

bool hidden(RenderObject r) {
  RenderObject? o = r;
  while (o != null) {
    if (o is RenderOpacity && o.opacity < .99) return true;
    if (o is RenderAnimatedOpacity && o.opacity.value < .99) return true;
    if (o is RenderExcludeSemantics && o.excluding) return false;
    o = o.parent;
  }
  return false;
}

Future<List<Finding>> check(WidgetTester t, GlobalKey key, String where, {RenderObject? only}) async {
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final img = (await t.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
  final data = (await t.runAsync(() => img.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
  if (Platform.environment['CDUMP'] != null) {
    final png = (await t.runAsync(() => img.toByteData(format: ui.ImageByteFormat.png)))!;
    Directory('test/cdump').createSync(recursive: true);
    File('test/cdump/${where.replaceAll('/', '-')}.png').writeAsBytesSync(png.buffer.asUint8List());
  }
  final px = data.buffer.asUint8List();
  final w = img.width, h = img.height;
  final out = <Finding>[];
  // the floating tab bar and the Soul Sea seal cover the page's bottom: what scrolls under them is not shown there
  final covers = <(RenderObject, Rect)>[
    if (only == null)
      for (final e in [...find.byType(TabBar2).evaluate(), ...find.byType(SoulOrbButton).evaluate()])
        if (e.renderObject case final RenderBox b when b.hasSize)
          (b, b.localToGlobal(Offset.zero, ancestor: boundary) & b.size),
  ];
  bool under(RenderObject r, RenderObject c) {
    for (RenderObject? o = r; o != null; o = o.parent) {
      if (o == c) return true;
    }
    return false;
  }

  void visit(RenderObject r) {
    if (r is RenderParagraph) {
      final txt = r.text.toPlainText().trim();
      final col = textColor(r.text, null);
      if (txt.isNotEmpty && col != null && col.a > .05 && !hidden(r)) {
        final tl = r.localToGlobal(Offset.zero, ancestor: boundary);
        var rect = (tl & r.size).intersect(Offset.zero & Size(w.toDouble(), h.toDouble()));
        // only what is really shown: a text scrolled out of a sheet or list is clipped away
        for (RenderObject? o = r.parent; o != null && o != boundary; o = o.parent) {
          if (o is RenderViewportBase || o is RenderClipRRect || o is RenderClipRect) {
            final b = o as RenderBox;
            rect = rect.intersect(b.localToGlobal(Offset.zero, ancestor: boundary) & b.size);
          }
        }
        for (final (c, cr) in covers) {
          if (!under(r, c) && rect.overlaps(cr)) {
            rect = cr.top > rect.top
                ? Rect.fromLTRB(rect.left, rect.top, rect.right, math.min(rect.bottom, cr.top))
                : Rect.zero;
          }
        }
        if (rect.width >= 4 && rect.height >= 4) {
          final ls = <double>[];
          for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
            for (var x = rect.left.ceil(); x < rect.right.floor(); x++) {
              final i = (y * w + x) * 4;
              ls.add(lum(px[i] / 255, px[i + 1] / 255, px[i + 2] / 255));
            }
          }
          if (ls.length > 20) {
            // the background: the half of the pixels farthest from the letters' colour
            final bgGuess = ls.toList()..sort();
            final lo = bgGuess[bgGuess.length ~/ 10], hi = bgGuess[bgGuess.length * 9 ~/ 10];
            final lt0 = lum(col.r, col.g, col.b);
            final bg = (lt0 - lo).abs() > (lt0 - hi).abs() ? lo : hi;
            // a see-through text colour shows the background through it
            final lt = col.a >= .99 ? lt0 : lt0 * col.a + bg * (1 - col.a);
            final fs = fontSize(r.text) * (r.textScaler.scale(1));
            final large = fs >= 24 || (fs >= 18.5 && bold(r.text));
            final need = large ? 3.0 : 4.5;
            final cr = ratio(lt, bg);
            if (cr < need) out.add(Finding(txt, where, cr, need, fs));
          }
        }
      }
    }
    r.visitChildren(visit);
  }

  // with a sheet open, only the sheet is read: the page under it is dimmed and inactive (and partly covered)
  if (only != null) {
    visit(only);
  } else {
    boundary.visitChildren(visit);
  }
  img.dispose();
  return out;
}

void main() {
  setUpAll(() async {
    noBlur = true;
    qiOn = false;
    await loadFonts();
  });

  final all = <Finding>[];
  tearDownAll(() {
    // ignore: avoid_print
    print('CONTRAST ${all.length} findings\n${all.join('\n')}');
  });

  for (final theme in ['light', 'sore', 'dark', 'giok', 'giokm', 'black']) {
    for (final (name, go) in <(String, void Function())>[
      ('home', () => app.go('home')),
      ('home-new', () => app.go('home')),
      ('list', () => app.go('list')),
      ('quiz', () => app.go('quiz')),
      ('card', () => app.go('card')),
      ('stats', () => app.go('stats')),
      ('soul', () => app.go('soul')),
      ('laoshi', () => app.go('laoshi')),
      ('syllabus', () => app.go('syllabus')),
      ('hskk', () => app.go('hskk')),
      ('exam', () => app.go('exam')),
      ('settings', () {}),
      ('realm', () {}),
      ('goal', () {}),
      ('info', () {}),
      ('streak', () {}),
      ('backup', () {}),
      ('placement', () => app.go('placement')),
      ('bt', () => app.go('bt')),
      (
        'bctstats',
        () {
          app.setStudy('bct');
          app.go('bctstats');
        },
      ),
      (
        'bctexam',
        () {
          app.setStudy('bct');
          app.go('exam');
        },
      ),
      (
        'bcthome',
        () {
          app.setStudy('bct');
          app.go('home');
        },
      ),
    ]) {
      testWidgets('contrast $theme $name', (t) async {
        final saved = name == 'home-new' || name == 'placement' ? <String, String>{'xc_onb': '1'} : {...sample(strong: name == 'bt'), 'xc_onb': '1'};
        saved['hsk16_theme'] = '"$theme"';
        await t.runAsync(() => bootApp(saved));
        t.view.physicalSize = Size(
          412,
          name == 'soul' || name == 'stats' || name == 'info' || name == 'bctstats' ? 2400 : 892,
        );
        t.view.devicePixelRatio = 1;
        go();
        final key = GlobalKey();
        await t.pumpWidget(RepaintBoundary(key: key, child: const XueCiApp()));
        await t.pump(const Duration(milliseconds: 700));
        final c = navKey.currentContext!;
        if (name == 'settings') app.openSettings!(c);
        if (name == 'realm') app.openRealm!(c);
        if (name == 'goal') app.openGoal!(c, false);
        if (name == 'info') app.openInfo!(c, 'realm');
        if (name == 'streak') app.openStreak!(c);
        if (name == 'backup') openBackup(c);
        await t.pump(const Duration(milliseconds: 700));
        // a sheet rises on a spring that starts with the frame that builds it: one more frame shows it in place
        await t.pump(const Duration(milliseconds: 700));
        final sheet = find.byType(SheetOpen);
        final f = await check(
          t,
          key,
          '$theme/$name',
          only: sheet.evaluate().isEmpty ? null : t.renderObject(sheet.last),
        );
        all.addAll(f);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 8));
        expect(f, isEmpty, reason: f.join('\n'));
      });
    }
  }
}

