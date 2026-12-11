import 'app.dart';

/// The interface's plain names (v2.1, Josh's content review): "Peta Bab" for the chapter map, "Pindah level" for the
/// level test, "Selesai" for a finished chapter; the cultivation words stay in realms and seals, not on buttons. Each
/// name gets a one-line explanation under it the first time it is on screen; it stays for that run of the app and
/// is not shown again. The names explained are kept in `note['tm']` (no new progress key).
class TermHelp {
  static const map = 'map';
  static const jump = 'jump';
  static const done = 'done';

  /// explained during this run: the line stays until the app starts again
  static final _now = <String>{};

  /// Whether [term]'s line shows now (never while the learner is brand new: it waits until they have started).
  static bool show(App a, String term) {
    if (_now.contains(term)) return true;
    if (a.isNewbie()) return false;
    final seen = <String>{...?(a.note['tm'] as List?)?.whereType<String>()};
    if (!seen.add(term)) return false;
    a.note['tm'] = seen.toList()..sort();
    a.saveNote(); // no changed(): this runs while a screen is being built
    _now.add(term);
    return true;
  }

  static String text(App a, String term) => switch (term) {
    map => a.t.termMap,
    jump => a.t.termJump,
    _ => a.t.termDone,
  };

  /// for tests: forget this run's lines
  static void reset() => _now.clear();
}
