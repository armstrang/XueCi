/// v14 · mulus (Josh: "still lags" on a Snapdragon 8s Gen 4; tests here cannot measure a phone's GPU): a hidden
/// frame meter. Help › About: tap the "About" heading 5× to turn it on (off the same way). Each page change records the time
/// the phone spent per frame (build on the UI thread, raster on the GPU thread, from Flutter's own frame timings)
/// and a small pill at the top shows the last few: worst / median, so a screenshot tells where the time goes, and how
/// many frames were late for the screen's refresh rate (v14 · sutra: 60 or 120 Hz, read from the display).
library;


import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app/app.dart';
import 'theme.dart';

class FrameMeter {
  static final on = ValueNotifier<bool>(false);
  static final lines = ValueNotifier<List<String>>(const []);
  static String? _name;
  static final _frames = <FrameTiming>[];
  static bool _hooked = false;

  /// v14 · tinta (Josh: measure on the phone): on by default in the measuring alphas, off once he taps it off
  /// (note['fm'] = 0). Turn the default off before a Play release.
  static bool get defaultOn => kReleaseMode;

  static void boot() {
    final n = app.note['fm'];
    on.value = n == 1 || (n == null && defaultOn);
    if (on.value) _hook();
  }

  static void toggle() {
    on.value = !on.value;
    app.note['fm'] = on.value ? 1 : 0;
    app.saveNote();
    if (on.value) _hook();
  }

  static void _hook() {
    if (_hooked) return;
    _hooked = true;
    SchedulerBinding.instance.addTimingsCallback((ts) {
      if (_name != null) _frames.addAll(ts);
    });
  }

  /// a page change starts
  static void mark(String name) {
    if (!on.value) return;
    _end();
    _name = name;
    _frames.clear();
  }

  /// the page change has come to rest (timings arrive a little later, so the result is taken then)
  static void rest() {
    if (!on.value || _name == null) return;
    Future<void>.delayed(const Duration(milliseconds: 400), _end);
  }

  static void _end() {
    final n = _name;
    if (n == null) return;
    _name = null;
    if (_frames.isEmpty) return;
    double ms(Duration d) => d.inMicroseconds / 1000;
    final total = [for (final f in _frames) ms(f.totalSpan)]..sort();
    final ui = [for (final f in _frames) ms(f.buildDuration)]..sort();
    final gpu = [for (final f in _frames) ms(f.rasterDuration)]..sort();
    String w(List<double> v) => v.last.toStringAsFixed(0);
    String m(List<double> v) => v[v.length ~/ 2].toStringAsFixed(0);
    // v14 · sutra: late against the screen's own refresh (8.3 ms at 120 Hz, 16.7 ms at 60 Hz)
    var hz = 60.0;
    try {
      final r = SchedulerBinding.instance.platformDispatcher.views.first.display.refreshRate;
      if (r >= 30 && r <= 240) hz = r;
    } catch (_) {}
    final budget = 1000 / hz;
    // a frame is late when the UI or the GPU took longer than one refresh (the two run side by side, so the total
    // span from vsync to the screen is longer than either without the frame being late)
    final late = [
      for (final f in _frames) math.max(ms(f.buildDuration), ms(f.rasterDuration)),
    ].where((v) => v > budget * 1.05).length;
    final line =
        '$n ${hz.round()}Hz ${_frames.length}f · all ${w(total)}/${m(total)} · ui ${w(ui)}/${m(ui)} · gpu ${w(gpu)}/${m(gpu)} ms · late: $late';
    lines.value = [line, ...lines.value].take(6).toList();
    _frames.clear();
  }
}

/// the pill at the top of the screen while the meter is on
class FrameMeterView extends StatelessWidget {
  const FrameMeterView({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: FrameMeter.on,
    builder: (c, on, _) => !on
        ? const SizedBox.shrink()
        : IgnorePointer(
            child: SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ValueListenableBuilder<List<String>>(
                  valueListenable: FrameMeter.lines,
                  builder: (c, ls, _) => Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xE0101418),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      ls.isEmpty ? 'frame meter on: open a page' : ls.join('\n'),
                      style: F.s(9.5, c: const Color(0xFFE8F0EC), feat: F.tab, h: 1.3),
                    ),
                  ),
                ),
              ),
            ),
          ),
  );
}
