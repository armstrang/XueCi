// The progress store: v1.x's data moves in on the first start, and again when an earlier move failed.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/data/store.dart';

void main() {
  test('v1.x data fills an empty store and gets migrated', () {
    final be = MemoryBackend({});
    final s = Store(be)..open(legacy: {'mm_stats': '{"1:爱":[3,1]}', 'hsk16_theme': '"dark"'});
    expect(s.version(), 1);
    s.migrate({'1:爱'});
    expect(s.get('xc_schema', 0), Store.schema);
    expect((s.get('mm_stats', {}) as Map)['1:爱'], hasLength(3));
    s.flush();
    expect(be.loadAll()['hsk16_theme'], '"dark"');
  });

  test('a store that already moved ignores v1.x data', () {
    final be = MemoryBackend({'xc_schema': '3', 'mm_stats': '{"1:八":[1,0,2]}'});
    final s = Store(be)..open(legacy: {'mm_stats': '{"1:爱":[3,1,4]}'});
    expect((s.get('mm_stats', {}) as Map).keys, ['1:八']);
  });

  test('after a failed move, v1.x data is adopted and its own schema decides', () {
    final be = MemoryBackend({'xc_schema': '3', 'xc_onb': '1', 'mm_stats': '{}'});
    final s = Store(be)..open(legacy: {'mm_stats': '{"1:爱":[3,1]}'}, adopt: true);
    expect(s.version(), 1); // recognised from the v1.7 keys, not the new store's schema
    s.migrate({'1:爱'});
    expect((s.get('mm_stats', {}) as Map)['1:爱'], hasLength(3));
    expect(s.get('xc_onb', 0), 0); // the near-empty start is replaced
  });

  test('the guided lesson keeps its marks inside xc_note (no new progress key)', () {
    final be = MemoryBackend({});
    final s = Store(be)..open();
    s.set('xc_note', {
      'sl': {
        'h1-01': {'st': 4, 'd': 300},
      },
      'sp': {
        '1-036': [300],
      },
    });
    s.flush();
    final again = Store(be)..open();
    final note = again.get('xc_note', {}) as Map;
    expect((note['sl'] as Map)['h1-01'], {'st': 4, 'd': 300});
    expect((note['sp'] as Map)['1-036'], [300]);
    expect(be.loadAll().keys.where((k) => k.contains('lesson')), isEmpty);
  });

  // v2.0.8 (audit, finding 2): going to the background flushes at once while a background batch may still be
  // writing the same keys. With the real files: the newer values must be what is on disk afterwards, the files must
  // stay whole JSON, and no temp file may be left over.
  group('FileBackend with a pause flush during a background write', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('xc_store_'));
    tearDown(() => dir.deleteSync(recursive: true));

    Future<void> waitWriting(Store s) async {
      for (var i = 0; i < 200 && !s.writing; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(s.writing, isTrue, reason: 'the background batch should have started');
    }

    test('the older background batch lands after the flush and does not replace newer values', () async {
      final be = FileBackend(dir);
      final gate = Completer<void>();
      var held = 0;
      be.beforeSettle = () {
        held++;
        return gate.future;
      };
      final s = Store(be)..open();
      s.set('xc_log', [1]);
      s.set('xc_mem', {'a': 1});
      s.set('mm_stats', {'a': [1, 0, 1]});
      await waitWriting(s); // the batch with the first values is on its way (temp files written, renames held)
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(held, 1);
      s.set('xc_log', [1, 2]); // the answer given just before the app went to the background
      s.set('xc_mem', {'a': 2});
      s.flush(); // AppLifecycleState.paused / inactive
      gate.complete(); // only now does the older batch try to rename its files
      await s.idle();

      final disk = FileBackend(dir).loadAll();
      expect(jsonDecode(disk['xc_log']!), [1, 2]);
      expect(jsonDecode(disk['xc_mem']!), {'a': 2});
      expect(jsonDecode(disk['mm_stats']!), {'a': [1, 0, 1]}); // only in the background batch: still saved
      expect(dir.listSync().where((f) => f.path.endsWith('.tmp')), isEmpty);
    });

    test('a flush with no new answers still writes the keys of a batch that is not on disk yet', () async {
      final be = FileBackend(dir);
      final gate = Completer<void>();
      be.beforeSettle = () => gate.future;
      final s = Store(be)..open();
      s.set('xc_log', [7]);
      await waitWriting(s);
      s.flush(); // nothing new is dirty, but the background batch has not renamed its file yet
      expect(jsonDecode(FileBackend(dir).loadAll()['xc_log']!), [7]); // already on disk, even if the app dies now
      gate.complete();
      await s.idle();
      expect(jsonDecode(FileBackend(dir).loadAll()['xc_log']!), [7]);
    });

    test('many writes and flushes in a row leave every key whole and at its last value', () async {
      final be = FileBackend(dir);
      final s = Store(be)..open();
      for (var i = 0; i < 30; i++) {
        s.set('xc_log', [for (var j = 0; j <= i; j++) j]);
        s.set('xc_mem', {'n': i});
        if (i % 3 == 0) await Future<void>.delayed(const Duration(milliseconds: 460));
        if (i % 4 == 0) s.flush();
      }
      s.flush();
      await s.idle();
      final disk = FileBackend(dir).loadAll();
      expect((jsonDecode(disk['xc_log']!) as List).length, 30);
      expect(jsonDecode(disk['xc_mem']!), {'n': 29});
      expect(dir.listSync().where((f) => f.path.endsWith('.tmp')), isEmpty);
    });

    test('a temp file left by a write the app did not finish is removed and never read as a key', () {
      File('${dir.path}/xc_log.json').writeAsStringSync('[1]');
      File('${dir.path}/xc_log.json.12.tmp').writeAsStringSync('[1,2');
      final saved = FileBackend(dir).loadAll();
      expect(saved, {'xc_log': '[1]'});
      expect(dir.listSync().where((f) => f.path.endsWith('.tmp')), isEmpty);
    });
  });
}
