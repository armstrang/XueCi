/// Visual effects (glass.js): the frame watcher that steps "automatic" down to light effects once when screen changes
/// keep running slowly on this phone. (The v14 painted sky replaced the drifting light.)
library;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app/app.dart';

/// a touch anywhere wakes the ambient qi clock (Shell's Listener bumps it)
final fxWake = ValueNotifier<int>(0);

// ---------------------------------------------------------------- the frame watcher
final _fw = (spans: <double>[], n: <int>[0], done: <bool>[false]);

/// called on every screen change: watches the frames of the next 320 ms
void watchFrames() {
  if (_fw.done[0] || app.fxPref != 'auto' || app.fx == 'low' || app.fxDown) return;
  final start = DateTime.now();
  late final TimingsCallback cb;
  cb = (List<FrameTiming> ts) {
    for (final f in ts) {
      _fw.spans.add(f.totalSpan.inMicroseconds / 1000);
    }
    if (DateTime.now().difference(start).inMilliseconds < 320) return;
    SchedulerBinding.instance.removeTimingsCallback(cb);
    if (++_fw.n[0] >= 4 && _fw.spans.length >= 30) {
      final s = [..._fw.spans]..sort();
      if (s[s.length >> 1] > 30) {
        _fw.done[0] = true;
        app.fxDown = true;
        app.store.set('xc_fxd', 1);
        app.changed();
        app.toast(app.t.fxDown);
      } else if (_fw.n[0] >= 12) {
        _fw.done[0] = true; // it ran well: stop watching for this session
      }
    }
  };
  SchedulerBinding.instance.addTimingsCallback(cb);
}
