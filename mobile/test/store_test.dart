// The progress store: v1.x's data moves in on the first start, and again when an earlier move failed.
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
}
