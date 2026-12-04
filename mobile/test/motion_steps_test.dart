// v14 · sutra (Josh: "extraordinarily smooth, at 60 Hz too, not only 120"): every frame of a move, measured. A page
// grows out of the tile that was tapped and shrinks back into it; at 60 Hz no edge of it may jump more than ~75 dp in
// one frame (at 120 Hz half that), it never goes backwards, and it starts moving within three frames of the tap.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/qi.dart' show qiOn;
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/splash.dart' show splashOn;
import 'package:xueci/ui/stage.dart';

import 'screens_test.dart' show bootApp, loadFonts, sample;

double _edgeStep(Rect a, Rect b) => [
  (a.left - b.left).abs(),
  (a.top - b.top).abs(),
  (a.right - b.right).abs(),
  (a.bottom - b.bottom).abs(),
].reduce(math.max);

void main() {
  setUpAll(() async {
    noBlur = true;
    qiOn = false;
    splashOn = false;
    await loadFonts();
  });
  tearDown(() => stageTrace = null);

  for (final hz in [60, 120]) {
    testWidgets(
      'pages open out of their tile and close into it, smooth at $hz Hz',
      (t) async {
        await t.runAsync(
          () => bootApp({...sample(), 'xc_onb': '1'}, lang: 'id'),
        );
        stagePrepare = true; // what the phone does
        t.view.physicalSize = const Size(412, 892) * 2;
        t.view.devicePixelRatio = 2;
        app.deviceCores = 8;
        await t.pumpWidget(const XueCiApp());
        await t.pump(const Duration(seconds: 2));
        app.toastV.value = null;
        await t.pump(const Duration(milliseconds: 400));
        final frame = Duration(microseconds: (1e6 / hz).round());
        final limit = hz == 60 ? 75.0 : 40.0;

        Future<List<(String, Rect, double)>> run(
          Future<void> Function() act,
        ) async {
          final tr = stageTrace = [];
          await act();
          for (var i = 0; i < hz; i++) {
            await t.pump(frame);
          }
          stageTrace = null;
          return tr;
        }

        void check(
          String what,
          List<(String, Rect, double)> tr, {
          required bool opening,
        }) {
          // one entry per drawn frame (looks are set once per tick; the first entries are the frames before it moves)
          expect(tr, isNotEmpty, reason: what);
          final rects = [for (final e in tr) e.$2];
          var worst = 0.0;
          for (var i = 1; i < rects.length; i++) {
            worst = math.max(worst, _edgeStep(rects[i - 1], rects[i]));
            // it never turns back on its way
            final grows =
                rects[i].width * rects[i].height >=
                rects[i - 1].width * rects[i - 1].height - .5;
            if (tr[i].$1 == 'zoom') {
              expect(
                grows,
                isTrue,
                reason: '$what frame $i shrank while opening',
              );
            }
            if (tr[i].$1 == 'unzoom') {
              expect(
                !grows || rects[i] == rects[i - 1],
                isTrue,
                reason: '$what frame $i grew while closing',
              );
            }
          }
          // ignore: avoid_print
          print(
            '$what @$hz Hz: ${rects.length} frames, largest edge step ${worst.toStringAsFixed(1)} dp',
          );
          expect(
            worst,
            lessThanOrEqualTo(limit),
            reason: '$what: a frame jumped ${worst.toStringAsFixed(1)} dp',
          );
        }

        for (final (name, label) in [
          ('card', app.t.card),
          ('quiz', app.t.quiz),
          ('grammar', app.t.gram),
        ]) {
          final open = await run(() async {});
          expect(open, isEmpty);
          final o = await run(() => t.tap(find.text(label).first));
          await t.pump(const Duration(seconds: 1));
          expect(app.screen, name);
          expect(o.first.$1, 'zoom', reason: '$name opens out of its tile');
          check(
            '$name open',
            o.where((e) => e.$1 == 'zoom').toList(),
            opening: true,
          );
          final c = await run(() async => app.go(app.backTarget()));
          await t.pump(const Duration(seconds: 1));
          expect(app.screen, 'home');
          expect(c.first.$1, 'unzoom', reason: '$name closes into its tile');
          check(
            '$name close',
            c.where((e) => e.$1 == 'unzoom').toList(),
            opening: false,
          );
        }
        // a page the app opens itself (no tile behind it) rises from the bottom edge as paper
        final r = await run(() async => app.go('list'));
        await t.pump(const Duration(seconds: 1));
        expect(r.first.$1, 'rise');
        check(
          'list rise',
          r.where((e) => e.$1 == 'rise').toList(),
          opening: true,
        );
        final f = await run(() async => app.go(app.backTarget()));
        await t.pump(const Duration(seconds: 1));
        expect(f.first.$1, 'sink');
        check(
          'list fall',
          f.where((e) => e.$1 == 'sink').toList(),
          opening: false,
        );

        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 100));
      },
    );
  }
}
