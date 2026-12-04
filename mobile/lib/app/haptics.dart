/// v14 · sutra (Josh: haptics "intuitive and magical, like Apple", never two buzzes where one is meant): one place that
/// decides when the phone moves. Every touch, page, sheet, answer and test speaks one word of [Hx]; Haptics.kt plays it
/// with the motor's own primitives.
///
/// Rules:
/// - one word per moment: within 90 ms only a stronger word may follow;
/// - a press says "tap" only when its action said nothing itself: [Hx.touch] runs the action and waits for the end of
///   the next frame, so a button that opens a page buzzes once ("open"), never "tap" + "open";
/// - after a tap, the same gesture's small words (tick, snap) are not said again;
/// - Settings › Haptics: full, soft (60 %) or off; the phone's own touch-vibration setting is followed too.
library;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'native.dart';

enum Hx {
  tap(0),
  tick(1),
  snap(1),
  sheet(2),
  unsheet(2),
  close(2),
  open(3),
  grab(3),
  ok(4),
  no(4),
  streak(5),
  seal(5),
  win(6),
  lose(6);

  final int rank;
  const Hx(this.rank);

  static int _lastAt = 0, _lastRank = -1, _touchAt = 0;
  static bool _pending = false;

  /// a press: run its action; if the action (or the frame it starts) says no word of its own, say "tap"
  static void touch(void Function() action) {
    _pending = true;
    try {
      action();
    } finally {
      if (_pending) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (!_pending) return;
          _pending = false;
          Hx.tap.play();
        });
        SchedulerBinding.instance.ensureVisualUpdate();
      }
    }
  }

  /// in tests: every word that would have been played
  static final played = <Hx>[];
  static bool record = false;

  /// in tests: a new moment (tests run faster than a finger)
  static void fresh() {
    _lastAt = _touchAt = 0;
    _lastRank = -1;
    _pending = false;
    played.clear();
  }

  void call() => play();

  void play() {
    if (this != Hx.tap) _pending = false;
    final mode = app.hx;
    if (mode == 'off') return;
    final now = DateTime.now().millisecondsSinceEpoch;
    // the lifting finger of a touch that already ticked: no second small word
    if (rank <= 1 && this != Hx.tap && now - _touchAt < 450) return;
    // one word per moment: a second word close behind is dropped, unless it is an answer or a result that outranks it
    if (now - _lastAt < 120 && (rank <= _lastRank || rank < 4)) return;
    _lastAt = now;
    _lastRank = rank;
    if (this == Hx.tap) _touchAt = now;
    if (record) {
      played.add(this);
      return;
    }
    final scale = mode == 'soft' ? .6 : 1.0;
    if (Native.I.haptic(name, scale)) return;
    // no phone side: the nearest of Flutter's own
    switch (this) {
      case Hx.tap || Hx.tick || Hx.snap || Hx.sheet || Hx.unsheet || Hx.close:
        HapticFeedback.selectionClick();
      case Hx.open || Hx.grab || Hx.ok:
        HapticFeedback.lightImpact();
      case Hx.no || Hx.streak || Hx.seal:
        HapticFeedback.mediumImpact();
      case Hx.win || Hx.lose:
        HapticFeedback.heavyImpact();
    }
  }
}
