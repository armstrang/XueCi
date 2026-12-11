// The content rules of v2.1 (Ultra Prompt doc 10), checked on the generated assets the app ships. The full checker,
// with the level and secret rules over content/, is mobile/tool/check_content.py (CI: content-check.yml).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/syllabus.dart';

import 'screens_test.dart' show bootApp;

const langs = ['id', 'en', 'th', 'vi'];

Future<App> _boot() async {
  SyllabusEngine.clearCache();
  await bootApp({});
  return app;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every chapter\'s patterns are used in its own dialogues', () async {
    final a = await _boot();
    final bank = (await a.ensureDailyTalk())!;
    final byId = {for (final s in bank.all) s.id: s};
    final missing = <String>[];
    for (var lv = 1; lv <= 6; lv++) {
      for (final ch in SyllabusEngine.chaptersFor(a, lv)) {
        expect(ch.grammar, isNotEmpty, reason: '${ch.id} has no pattern');
        final sents = <String>[
          for (final id in ch.talks)
            if (byId[id] case final s?) ...[
              for (final t in s.turns) ...[t.zh, t.sampleZh],
              s.closeZh,
            ],
        ];
        expect(sents, isNotEmpty, reason: '${ch.id} has no dialogue');
        for (final g in ch.grammar) {
          if (!sents.any(g.fits)) missing.add('${ch.id} ${g.id}');
        }
      }
    }
    expect(missing, isEmpty, reason: 'patterns no dialogue of their chapter uses');
  });

  test('no two dialogues share a title, in any language', () async {
    final a = await _boot();
    final bank = (await a.ensureDailyTalk())!;
    for (final lang in langs) {
      final seen = <String, String>{};
      for (final s in bank.all) {
        final t = (s.title[lang] ?? '').trim().toLowerCase();
        expect(t, isNotEmpty, reason: '${s.id} has no $lang title');
        expect(seen[t], isNull, reason: '${s.id} and ${seen[t]} share the $lang title "$t"');
        seen[t] = s.id;
      }
    }
  });

  test('every core word of a chapter has its meaning in all four languages', () async {
    final a = await _boot();
    final core = jsonDecode(File('assets/data/core.json').readAsStringSync()) as Map;
    final cols = (core['cols'] as List).cast<String>();
    final rows = core['rows'] as List;
    final li = cols.indexOf('l'), hi = cols.indexOf('h');
    final byLang = {
      for (final lang in langs) lang: (jsonDecode(File('assets/data/$lang.json').readAsStringSync()) as Map)['rows'] as List,
    };
    // (level, hanzi) -> the rows of that word
    final at = <String, List<int>>{};
    for (var i = 0; i < rows.length; i++) {
      final r = rows[i] as List;
      at.putIfAbsent('${r[li]}:${r[hi]}', () => []).add(i);
    }
    for (var lv = 1; lv <= 6; lv++) {
      for (final ch in SyllabusEngine.chaptersFor(a, lv)) {
        for (final w in ch.words.take(ch.core)) {
          final idx = at['$lv:${w.h}'] ?? const <int>[];
          expect(idx, isNotEmpty, reason: '${ch.id}: ${w.h} is not in core.json');
          for (final i in idx) {
            for (final lang in langs) {
              final m = ((byLang[lang]![i] as List).first as String?) ?? '';
              expect(m.trim(), isNotEmpty, reason: '${ch.id}: ${w.h} has no $lang meaning');
            }
          }
        }
      }
    }
  });
}
