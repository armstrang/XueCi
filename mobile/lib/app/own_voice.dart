/// The learner's own recordings of 你's lines in the chapter dialogues (v2.1 你). 你 has no voice in the pack: the
/// learner may record each of their lines in the role-play and play the whole dialogue back with the pack's voices
/// for the others and their own for 你. Files stay on the phone (OwnVoice.kt); they are not in the backup.
library;

import 'lesson.dart';
import 'native.dart';
import 'voice_pack.dart';

class OwnVoice {
  OwnVoice._();
  static final instance = OwnVoice._();

  Set<String>? _known;

  /// the recording's name for a learner line: `<talkId>-<turn>`, or `<talkId>-<turn>-p<k>` for the k-th pick
  static String nameOf(DLine d, {int? pick}) => pick == null ? '${d.talkId}-${d.turn}' : '${d.talkId}-${d.turn}-p$pick';

  Future<Set<String>> known() async => _known ??= (await Native.I.ownList()).toSet();

  bool has(String name) => _known?.contains(name) ?? false;

  /// keeps the recording just made (Native.talkRecord) as [name]
  Future<bool> keep(String name) async {
    final ok = await Native.I.ownKeep(name);
    if (ok) (await known()).add(name);
    return ok;
  }

  Future<bool> play(String name) async => has(name) && await Native.I.ownPlay(name);

  Future<void> deleteAll() async {
    await Native.I.ownDelete();
    _known = {};
  }

  /// forgets what it read (tests)
  void reset() => _known = null;
}

/// one line of a dialogue played back: the learner's own recording for 你's lines when there is one, the voice pack
/// (or the phone's voice through [say]) for the others
class PlaybackLine {
  final DLine line;
  final String? own;
  const PlaybackLine(this.line, {this.own});
}

/// plays [lines] one after another; [say] speaks a line with no clip; [stopped] ends it early
Future<void> playBack(List<PlaybackLine> lines, Future<void> Function(DLine d) say, bool Function() stopped) async {
  for (final p in lines) {
    if (stopped()) return;
    final own = p.own;
    if (own != null && await OwnVoice.instance.play(own)) continue;
    if (!p.line.learner && await VoicePack.instance.play(p.line.talkId, p.line.turn, part: p.line.part)) continue;
    if (stopped()) return;
    await say(p.line);
  }
}
