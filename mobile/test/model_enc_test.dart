// v2.0.7: the answer log, word memories and mm_stats are saved by re-using each entry's JSON. The text must stay
// exactly what jsJson of the whole value gives, also after entries change in place, are replaced or removed.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/data/store.dart';
import 'package:xueci/engine/js.dart';
import 'package:xueci/engine/model.dart';

void main() {
  final rnd = math.Random(7);
  double d() => switch (rnd.nextInt(5)) {
    0 => rnd.nextInt(30).toDouble(), // whole: written as an int
    1 => -0.0,
    2 => rnd.nextDouble() * 100,
    _ => (rnd.nextInt(1000) / 7),
  };
  List<double> l(int n) => [for (var i = 0; i < n; i++) d()];
  Mem mem(int i) => Mem(
    w: l(3),
    i: 1765000000000 + i,
    L: rnd.nextBool() ? null : 1 + rnd.nextInt(2),
    p: rnd.nextBool() ? null : 1,
    k: rnd.nextBool() ? null : 1765000000000,
    m: rnd.nextBool() ? null : l(5),
    f: rnd.nextBool() ? null : l(5),
    s: rnd.nextBool() ? null : l(5),
  );
  String memWhole(Map<String, Mem> m) => jsJson(m.map((k, v) => MapEntry(k, v.toJson())));
  String logWhole(List<LogE> g) => jsJson(g.map((e) => e.toJson()).toList());

  test('encodeLog equals jsJson of the whole log, as entries are added and rolled over', () {
    expect(encodeLog(const []), logWhole(const []));
    final log = <LogE>[];
    for (var i = 0; i < 300; i++) {
      log.add(LogE(1765000000000 + i * 977, '${1 + i % 6}:字$i "q"', 'mfslcp'[i % 6], 1 + i % 4, i * 3, i % 5 == 0 ? '2:错' : null, i % 64));
      if (i % 37 == 0) expect(encodeLog(log), logWhole(log));
    }
    final tail = log.sublist(120);
    expect(encodeLog(tail), logWhole(tail));
    log.removeLast();
    expect(encodeLog(log), logWhole(log));
  });

  test('encodeMem equals jsJson of the whole map after in-place changes, swaps and removals', () {
    expect(encodeMem({}), memWhole({}));
    final m = <String, Mem>{for (var i = 0; i < 400; i++) '${1 + i % 6}:词$i': mem(i)};
    expect(encodeMem(m), memWhole(m));
    final keys = m.keys.toList();
    for (var round = 0; round < 40; round++) {
      final e = m[keys[rnd.nextInt(keys.length)]]!;
      switch (round % 6) {
        case 0:
          e.w[rnd.nextInt(3)] = d();
        case 1:
          e.setSk('mfs'[rnd.nextInt(3)], l(5));
        case 2:
          e.L = e.L == null ? 2 : null;
        case 3:
          e.k = 1765000099999;
        case 4:
          m[keys[rnd.nextInt(keys.length)]] = mem(round); // replaced by a new object (undo)
        case 5:
          m.remove(keys[rnd.nextInt(keys.length)]);
          m['9:新$round'] = mem(round);
      }
      if (e.m != null) e.m![0] = d(); // a change inside a list, not a new list
      expect(encodeMem(m), memWhole(m), reason: 'round $round');
    }
    final weird = Mem(w: [double.nan, double.infinity, 1.5], i: 1);
    final wm = {'x': weird};
    expect(encodeMem(wm), memWhole(wm));
    expect(encodeMem(wm), memWhole(wm));
  });

  test('encodeNumRows equals jsJson of mm_stats after rows change', () {
    expect(encodeNumRows({}), jsJson(<String, List<num>>{}));
    final st = <String, List<num>>{for (var i = 0; i < 300; i++) 'w$i': [i % 7, i % 3, (i % 20).toDouble()]};
    expect(encodeNumRows(st), jsJson(st));
    for (var i = 0; i < 50; i++) {
      final r = st['w${rnd.nextInt(300)}']!;
      r[rnd.nextInt(3)] = rnd.nextBool() ? rnd.nextInt(9) : rnd.nextDouble();
      if (i % 10 == 0) st['n$i'] = [1, 0];
      expect(encodeNumRows(st), jsJson(st), reason: 'step $i');
    }
  });

  test('predecode hands out the background-parsed value once, and never a stale one', () async {
    final big = jsJson({for (var i = 0; i < 2000; i++) 'w$i': [i, 1, 2]});
    final be = MemoryBackend({'mm_stats': big, 'xc_log': '[]'});
    final s = Store(be)..open();
    await s.predecode(['mm_stats', 'xc_log', 'xc_none']);
    expect(s.get('mm_stats', null), jsonOrNullStrict(big));
    expect(s.get('mm_stats', null), jsonOrNullStrict(big)); // the second get parses the text itself
    await s.predecode(['mm_stats']);
    s.put('mm_stats', '{"a":[1,0,1]}');
    expect(s.get('mm_stats', null), {'a': [1, 0, 1]});
  });

  // v2.0.8 (audit, finding 11): a field added to Mem must also go into _MemEnc, or a change to only that field is
  // never saved. This catches a forgotten one: every field the constructor takes must be written by toJson and
  // compared by _MemEnc.same, and changing any one field alone must change what encodeMem writes.
  test('every Mem field is written by toJson and noticed by the encodeMem cache', () {
    final src = File('lib/engine/model.dart').readAsStringSync();
    final ctor = RegExp(r'Mem\(\{([^}]*)\}\)').firstMatch(src)!.group(1)!;
    final fields = {
      for (final m in RegExp(r'(?:this\.|List<double>\?\s+)(\w+)').allMatches(ctor)) m.group(1)!,
    };
    const known = {'w', 'i', 'L', 'p', 'k', 'm', 'f', 's'};
    expect(fields, known, reason: 'Mem changed: add the new field to _MemEnc (its copy and same) and to this test');
    final same = RegExp(r'bool same\(Mem e\) =>([^;]*);').firstMatch(src)!.group(1)!;
    for (final f in fields) {
      expect(same, contains('e.$f'), reason: '_MemEnc.same does not compare $f');
    }

    Mem full() => Mem(w: [1, 2, 3], i: 5, L: 1, p: 1, k: 7, m: [1, 2, 3, 4, 5], f: [2, 3, 4, 5, 6], s: [3, 4, 5, 6, 7]);
    expect(full().toJson().keys.toSet(), known);
    for (final key in known) {
      for (final inPlace in [true, false]) {
        final e = full();
        final m = {'x': e};
        final before = encodeMem(m);
        expect(before, memWhole(m));
        final v = e.toJson()[key];
        if (v is List<double>) {
          if (inPlace) {
            v[0] += 1; // the same list, changed inside
          } else {
            final l = [for (final x in v) x + 1];
            switch (key) {
              case 'w':
                e.w = l;
              default:
                e.setSk(key, l);
            }
          }
        } else {
          switch (key) {
            case 'i':
              e.i += 1;
            case 'L':
              e.L = 2;
            case 'p':
              e.p = null;
            case 'k':
              e.k = 8;
            default:
              fail('no way to change $key here: add it to this test');
          }
        }
        final after = encodeMem(m);
        expect(after, isNot(before), reason: 'a change to only $key was not encoded again');
        expect(after, memWhole(m), reason: key);
      }
    }
  });
}
