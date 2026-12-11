// v2.1 你: the learner's own recordings of 你's lines; the dialogue plays back with the pack's voices for the
// others, the learner's own voice for 你, and the phone's voice for a line with neither.
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/lesson.dart';
import 'package:xueci/app/native.dart';
import 'package:xueci/app/own_voice.dart';
import 'package:xueci/app/voice_pack.dart';

DLine _line(int turn, bool mine, String part) =>
    DLine(talkId: 'h1-01', turn: turn, part: part, learner: mine, zh: '$turn$part');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    Native.callTest = null;
    VoicePack.debugClips = null;
    OwnVoice.instance.reset();
  });

  test('names: one recording per line, a pick has its own', () {
    expect(OwnVoice.nameOf(_line(2, true, 'ex')), 'h1-01-2');
    expect(OwnVoice.nameOf(_line(2, true, 'ex'), pick: 1), 'h1-01-2-p1');
  });

  test('playback: own voice for 你, the pack for the others, the phone for the rest', () async {
    VoicePack.debugClips = {'h1-01-0-zh', 'h1-01-1-re0'};
    final asked = <String>[];
    Native.callTest = (m, a) async {
      switch (m) {
        case 'ownList':
          return ['h1-01-0'];
        case 'ownPlay':
        case 'voicePlay':
          asked.add('$m:${a is Map ? a['name'] : a}');
          return true;
      }
      return null;
    };
    final said = <String>[];
    await playBack([
      PlaybackLine(_line(0, false, 'zh')),
      PlaybackLine(_line(0, true, 'ex'), own: 'h1-01-0'),
      PlaybackLine(_line(1, false, 'zh')),
      PlaybackLine(_line(1, true, 'ex'), own: 'h1-01-1'),
      PlaybackLine(_line(1, false, 're0')),
    ], (d) async => said.add(d.zh), () => false);
    // OwnVoice.play reads only what known() found: load it first as the screen does
    expect(asked, ['voicePlay:h1-01-0-zh', 'voicePlay:h1-01-1-re0']);
    expect(said, ['0ex', '1zh', '1ex']);
    asked.clear();
    said.clear();
    await OwnVoice.instance.known();
    await playBack([PlaybackLine(_line(0, true, 'ex'), own: 'h1-01-0')], (d) async => said.add(d.zh), () => false);
    expect(asked, ['ownPlay:h1-01-0']);
    expect(said, isEmpty);
  });

  test('keep adds the line; delete all forgets every one', () async {
    final calls = <String>[];
    Native.callTest = (m, a) async {
      calls.add(m);
      return switch (m) {
        'ownList' => <Object?>[],
        'ownKeep' => true,
        'ownDelete' => true,
        _ => null,
      };
    };
    expect(await OwnVoice.instance.keep('h1-01-2'), isTrue);
    expect(OwnVoice.instance.has('h1-01-2'), isTrue);
    await OwnVoice.instance.deleteAll();
    expect(OwnVoice.instance.has('h1-01-2'), isFalse);
    expect(calls, containsAllInOrder(['ownKeep', 'ownList', 'ownDelete']));
  });
}
