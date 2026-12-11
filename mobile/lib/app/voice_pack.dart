/// Recorded (generated "versi 2") voices for the chapter dialogues, delivered in the Play pack `:voice_pack`
/// (docs/bab-hidup.md, VoicePack.kt, mobile/tool/make_voice.py). One clip per line of every HSK 1–6 chapter dialogue:
/// `<talkId>-<turn>-<part>` (turn 0..3, 4 = the closing line; part 'zh' = the counterpart's line, 'ex' = the model
/// answer), and `…-<variant>` for a line with a {slot} (one clip per variant of the dialogue). A line spoken by
/// someone of 你's own gender (the unnamed flatmate 室友) has two clips, `…-m` and `…-f`; the one for [gender] plays.
/// When a clip is not there (pack not downloaded yet, a line that changed, tests), [play] answers false and the
/// caller speaks with the phone's TTS, as before. Clips are never pitch-shifted; slow = time-stretched.
library;

import 'dart:async';
import 'dart:convert';

import 'native.dart';

class VoicePack {
  VoicePack._();
  static final instance = VoicePack._();

  /// the clip names on the phone (null until the phone answered with an index)
  Set<String>? _clips;
  Future<void>? _asking;

  /// in tests: the clip names, as if the pack were on the phone (null = ask the phone)
  static Set<String>? debugClips;

  Set<String> get _known => debugClips ?? _clips ?? const {};

  /// 你's gender, 'm' or 'f' (set at boot from the profile; '' = none chosen yet, the male clip then)
  static String Function() gender = () => '';

  /// Asks the phone which clips it has (cheap; once it answered with an index it is not asked again). On a Play
  /// install without the pack this also lets the phone start a quiet download for a later visit.
  Future<void> prepare() {
    if (_clips != null || debugClips != null) return Future.value();
    return _asking ??= _ask().whenComplete(() => _asking = null);
  }

  Future<void> _ask() async {
    final raw = await Native.I.voiceIndex();
    if (raw == null || raw.isEmpty) return;
    try {
      final j = json.decode(raw) as Map;
      _clips = {for (final c in (j['clips'] as List? ?? const [])) '$c'};
    } catch (_) {}
  }

  /// the clip's name for this line, or null when there is none
  String? clipFor(String talkId, int turn, {String part = 'zh', int? variant}) {
    final base = '$talkId-$turn-$part';
    final known = _known;
    final g = gender() == 'f' ? 'f' : 'm';
    for (final n in [if (variant != null) ...['$base-$variant-$g', '$base-$variant'], '$base-$g', base]) {
      if (known.contains(n)) return n;
    }
    return null;
  }

  /// whether a clip exists for this dialogue line ([part] 'zh' = the line, 'ex' = the model answer; [variant] = the
  /// dialogue's variant for a line with a {slot})
  bool has(String talkId, int turn, {String part = 'zh', int? variant}) =>
      clipFor(talkId, turn, part: part, variant: variant) != null;

  /// plays the clip and completes once it has been heard (or stopped); false = not available (speak with the
  /// phone's TTS instead)
  Future<bool> play(String talkId, int turn, {String part = 'zh', int? variant, bool slow = false}) async {
    await prepare();
    final name = clipFor(talkId, turn, part: part, variant: variant);
    if (name == null) return false;
    return Native.I.voicePlay(name, slow: slow);
  }

  /// stops a clip that is playing
  Future<void> stop() => Native.I.voiceStop();
}

/// One spoken line of a chapter dialogue, for a speaker button ([Spk.voice]): plays its clip when the pack has it.
class VoiceLine {
  final String talkId;
  final int turn;
  final String part;
  final int? variant;
  const VoiceLine(this.talkId, this.turn, {this.part = 'zh', this.variant});

  bool get available => VoicePack.instance.has(talkId, turn, part: part, variant: variant);

  Future<bool> play({bool slow = false}) =>
      VoicePack.instance.play(talkId, turn, part: part, variant: variant, slow: slow);
}
