/// Recorded (generated "versi 2") voices for the chapter dialogues, delivered in the Play pack `:voice_pack`
/// (docs/bab-hidup.md). Stub: nothing is available yet, so callers fall back to the phone's TTS.
library;

class VoicePack {
  VoicePack._();
  static final instance = VoicePack._();

  /// whether a clip exists for this dialogue line ([part] 'zh' = the line, 'ex' = the model answer)
  bool has(String talkId, int turn, {String part = 'zh'}) => false;

  /// plays the clip; false = not available (speak with the phone's TTS instead)
  Future<bool> play(String talkId, int turn, {String part = 'zh'}) async => false;

  /// stops a clip that is playing
  Future<void> stop() async {}
}
