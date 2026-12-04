// v14 · cepat: frame times while a page opens and while it closes back to Home (PERF=1; debug-mode numbers, compare
// them with each other, not with a phone).
//   PERF=1 flutter test --no-pub test/perf_nav_probe_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/shell.dart';
import 'package:xueci/ui/splash.dart' show splashOn;

import 'screens_test.dart' show bootApp, loadFonts, sample;

Future<List<int>> frames(WidgetTester t, int n) async {
  final out = <int>[];
  for (var i = 0; i < n; i++) {
    final sw = Stopwatch()..start();
    await t.pump(const Duration(milliseconds: 16));
    out.add(sw.elapsedMicroseconds);
  }
  return out;
}

String fmt(String name, List<int> f) {
  final s = [...f]..sort();
  return '$name: worst ${(s.last / 1000).toStringAsFixed(1)} ms, '
      'median ${(s[s.length ~/ 2] / 1000).toStringAsFixed(1)} ms, '
      'first3 ${f.take(3).map((v) => (v / 1000).toStringAsFixed(1)).join('/')}';
}

void main() {
  setUpAll(() async {
    noBlur = true;
    splashOn = false;
    await loadFonts();
  });
  testWidgets('frames while opening and closing pages', skip: Platform.environment['PERF'] == null, (t) async {
    await t.runAsync(() => bootApp({...sample(), 'xc_onb': '1', 'hsk16_theme': '"dark"'}));
    t.view.physicalSize = const Size(412, 892);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(seconds: 2));
    final out = <String>[];
    for (var round = 0; round < 3; round++) {
      for (final s in ['quiz', 'list', 'card', 'grammar']) {
        app.go(s);
        final open = await frames(t, 40);
        app.go('home');
        final close = await frames(t, 40);
        if (round == 2) {
          out.add(fmt('home→$s', open));
          out.add(fmt('$s→home', close));
        }
        await t.pump(const Duration(seconds: 1));
      }
    }
    // ignore: avoid_print
    print(out.join('\n'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 100));
  });
}
