/// The HSK simulation from the written bank (content/mock/LEVEL.txt → assets/data/mock.json, make_mock.py): each
/// paper has the real paper's sections and parts (汉考国际, 新版HSK（1–6级）考试结构与样题, 2025-12), questions that share
/// a recording, a text, pictures or a word bank sit on one page, and every question has one right answer. Levels the
/// bank does not cover yet keep the older paper built from the word list (LM.mockExam).
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../engine/learn.dart';
import 'app.dart';
import 'speech.dart' show isHan;

/// one option: its letter, its text (or a picture's name) and, on HSK 1–2 papers, its pinyin
class POpt {
  final String a, z, p;
  const POpt(this.a, this.z, [this.p = '']);
  static List<POpt> list(Object? v) => [
    for (final o in (v as List? ?? const [])) POpt('${(o as List)[0]}', '${o[1]}', o.length > 2 ? '${o[2]}' : ''),
  ];
}

/// a line of a recording: who says it (男 / 女 / 问, '' = one voice) and what
class PLine {
  final String w, z, p;
  const PLine(this.w, this.z, this.p);
}

/// one question of a page
class PQ {
  final String z, zp, ask, askp, ans, hz, py;
  final List<POpt> opt;
  final Map<String, String> tr;
  const PQ({
    this.z = '',
    this.zp = '',
    this.ask = '',
    this.askp = '',
    this.ans = '',
    this.hz = '',
    this.py = '',
    this.opt = const [],
    this.tr = const {},
  });
}

/// one page of the paper: a group of questions sharing what is heard or read
class PUnit {
  final String k, id, text, tp, ans, word;
  final List<POpt> img, opt;
  final List<PLine> say;
  final List<String> ex;
  final List<PQ> qs;
  final Map<String, String> tr;
  const PUnit({
    required this.k,
    required this.id,
    this.text = '',
    this.tp = '',
    this.ans = '',
    this.word = '',
    this.img = const [],
    this.opt = const [],
    this.say = const [],
    this.ex = const [],
    this.qs = const [],
    this.tr = const {},
  });

  /// a page of one question (dq, pq, mk) counts as one; the others as many as they have
  int get n => qs.isEmpty ? 1 : qs.length;

  static Map<String, String> _tr(Object? v) => {for (final e in ((v as Map?) ?? const {}).entries) '${e.key}': '${e.value}'};

  factory PUnit.fromJson(Map j) => PUnit(
    k: '${j['k']}',
    id: '${j['id']}',
    text: '${j['text'] ?? ''}',
    tp: '${j['tp'] ?? ''}',
    ans: '${j['ans'] ?? ''}',
    word: '${j['word'] ?? ''}',
    img: POpt.list(j['img']),
    opt: POpt.list(j['opt']),
    say: [for (final l in (j['say'] as List? ?? const [])) PLine('${l['w']}', '${l['z']}', '${l['p'] ?? ''}')],
    ex: [for (final x in (j['ex'] as List? ?? const [])) '$x'],
    qs: [
      for (final q in (j['qs'] as List? ?? const []))
        PQ(
          z: '${q['z'] ?? ''}',
          zp: '${q['zp'] ?? ''}',
          ask: '${q['ask'] ?? ''}',
          askp: '${q['askp'] ?? ''}',
          ans: '${q['ans'] ?? ''}',
          hz: '${q['hz'] ?? ''}',
          py: '${q['py'] ?? ''}',
          opt: POpt.list(q['opt']),
          tr: _tr(q['tr']),
        ),
    ],
    tr: _tr(j['tr']),
  );
}

class MockBank {
  final Map<int, List<PUnit>> by;
  const MockBank(this.by);
  bool has(int l) => paperPlan[l] != null && (by[l]?.isNotEmpty ?? false);
  List<PUnit> of(int l, String k) => [for (final u in by[l] ?? const <PUnit>[]) if (u.k == k) u];

  static MockBank parse(String raw) {
    final j = json.decode(raw) as Map;
    return MockBank({
      for (final e in j.entries) int.parse('${e.key}'): [for (final u in e.value as List) PUnit.fromJson(u as Map)],
    });
  }

  static MockBank? _cache;
  static Future<MockBank> load() async {
    if (_cache != null) return _cache!;
    try {
      _cache = parse(await rootBundle.loadString('assets/data/mock.json'));
    } catch (_) {
      _cache = const MockBank({});
    }
    return _cache!;
  }

  /// tests set the bank directly
  static set testBank(MockBank b) => _cache = b;
}

/// one part of the real paper: its section, number, instruction (as printed), the kinds of page it takes and how
/// many questions
class PPart {
  final String sec, zh, k;
  final int no, n;
  const PPart(this.sec, this.no, this.zh, this.k, this.n);
}

/// the papers the bank covers (the others keep LM.mockExam); minutes per section come from LM.mockPaper
const Map<int, List<PPart>> paperPlan = {
  1: [
    PPart('listen', 1, '听句子，选择对应的图片', 'pq', 5),
    PPart('listen', 2, '听问题，选择正确的图片', 'pq2', 5),
    PPart('listen', 3, '听对话，选择对应的图片', 'pic', 5),
    PPart('listen', 4, '听一段话，选择正确答案', 'dq', 5),
    PPart('read', 1, '选出与句子对应的图片', 'picr', 5),
    PPart('read', 2, '选出合适的回答', 'pair', 5),
    PPart('read', 3, '选词填空', 'gap', 5),
    PPart('read', 4, '阅读短文，选择正确答案', 'rq', 5),
  ],
  2: [
    PPart('listen', 1, '听句子，选择对应的图片', 'pq', 5),
    PPart('listen', 2, '听对话，选择对应的图片', 'pic', 10),
    PPart('listen', 3, '听对话，选择正确答案', 'dq', 10),
    PPart('read', 1, '选出与句子对应的图片', 'picr', 5),
    PPart('read', 2, '选词填空', 'gap', 5),
    PPart('read', 3, '选出合适的句子，完成对话', 'pair', 10),
    PPart('read', 4, '阅读短文，选择正确答案', 'rq', 5),
    PPart('write', 1, '选词完成句子', 'gapw', 5),
    PPart('write', 2, '根据拼音写汉字', 'py', 5),
  ],
  3: [
    PPart('listen', 1, '听对话，选择最匹配的图片', 'pic', 10),
    PPart('listen', 2, '听对话，选择正确答案', 'dq', 10),
    PPart('listen', 3, '听一段话，选择正确答案', 'mq', 10),
    PPart('read', 1, '选出对应的句子', 'pair', 10),
    PPart('read', 2, '选词填空', 'gap', 10),
    PPart('read', 3, '阅读理解', 'rq', 10),
    PPart('write', 1, '根据拼音写汉字', 'py', 5),
    PPart('write', 2, '看图，用词造句', 'mk', 5),
  ],
};

/// the kinds of page where five questions share one list of pictures, replies or words
const paperGroups = {'pic', 'picr', 'pair', 'gap', 'gapw'};

/// a page of the paper being sat: its part, its page from the bank, the questions of it asked (a short paper may
/// ask fewer of a page of writing) and the number of its first question
class PPage {
  final PPart part;
  final PUnit u;
  final List<int> qi;
  int first = 0;
  PPage(this.part, this.u, this.qi);
  int get n => qi.length;
  String key(int i) => '${u.id}#$i';
}

class PSec {
  final String k;
  final List<PPage> pages;
  final int sec;
  PSec(this.k, this.pages, this.sec);
  int get n => pages.fold(0, (a, p) => a + p.n);
}

/// the paper being sat and what was answered
class PaperRun {
  final int L;
  final bool short;
  final List<PSec> secs;
  final Map<String, String> ans = {};
  int si = 0, pi = 0;
  bool started = false, finished = false;
  int secT0 = 0; // when the open section started (ms)
  int used = 0; // seconds used in the sections before
  bool saved = false;
  PaperRun(this.L, this.short, this.secs);

  PSec get sec => secs[si];
  PPage get page => sec.pages[pi];
  int get total => secs.fold(0, (a, s) => a + s.n);
}

/// the minimum hanzi of a sentence written with a given word, per level
int mkMinChars(int l) => l <= 3 ? 6 : (l == 4 ? 8 : 10);

String _hanOnly(String s) => s.runes.map(String.fromCharCode).where(isHan).join();

/// the result of one question
bool? paperRight(PaperRun r, PPage pg, int i) {
  final u = pg.u;
  final got = r.ans[pg.key(i)];
  if (got == null || got.trim().isEmpty) return false;
  switch (u.k) {
    case 'py':
      return _hanOnly(got) == u.qs[i].hz;
    case 'mk':
      // a guide, not an examiner's mark: the word is used, the sentence is long enough, it is Chinese
      final h = _hanOnly(got);
      return got.contains(u.word) && h.length >= mkMinChars(r.L);
    case 'dq' || 'pq' || 'pq2':
      return got == u.ans;
    default:
      return got == u.qs[i].ans;
  }
}

String paperAnswer(PPage pg, int i) => switch (pg.u.k) {
  'py' => pg.u.qs[i].hz,
  'mk' => pg.u.ex.isEmpty ? '' : pg.u.ex.first,
  'dq' || 'pq' || 'pq2' => pg.u.ans,
  _ => pg.u.qs[i].ans,
};

class PaperScore {
  final List<({String k, int n, int right, int score})> parts;
  final int total, max;
  const PaperScore(this.parts, this.total, this.max);
  bool get pass => total >= max * 0.6;
}

PaperScore paperScore(PaperRun r) {
  final parts = <({String k, int n, int right, int score})>[];
  for (final s in r.secs) {
    var n = 0, ok = 0;
    for (final pg in s.pages) {
      for (var i = 0; i < pg.n; i++) {
        n++;
        if (paperRight(r, pg, pg.qi[i]) == true) ok++;
      }
    }
    parts.add((k: s.k, n: n, right: ok, score: (ok / math.max(1, n) * 100).round()));
  }
  final total = parts.fold<int>(0, (a, p) => a + p.score);
  return PaperScore(parts, total, parts.length * 100);
}

/// builds a paper: pages the learner has not seen lately first (app.note['mku']), each part filled to its count
PaperRun buildPaper(MockBank bank, int L, {bool short = false, math.Random? rnd}) {
  final r = rnd ?? math.Random();
  final recent = <String>{for (final x in (app.note['mku'] as List? ?? const [])) '$x'};
  final plan = paperPlan[L]!;
  final secs = <PSec>[];
  for (final sk in LM.mockSections) {
    final parts = plan.where((p) => p.sec == sk).toList();
    if (parts.isEmpty) continue;
    final pages = <PPage>[];
    var asked = 0, full = 0;
    for (final part in parts) {
      full += part.n;
      final pool = bank.of(L, part.k)..shuffle(r);
      pool.sort((a, b) => (recent.contains(a.id) ? 1 : 0) - (recent.contains(b.id) ? 1 : 0));
      // a short paper asks about a third of each part (at least two), a page cut to what is left of it
      final want = short ? math.max(2, (part.n / 3).round()) : part.n;
      var got = 0;
      for (final u in pool) {
        if (got >= want) break;
        if (u.k == 'py' || short) {
          final take = math.min(u.n, want - got);
          pages.add(PPage(part, u, [for (var i = 0; i < take; i++) i]));
          got += take;
          continue;
        }
        // a group of five stays whole; a two-question text is kept if it still fits
        if (got + u.n > want && got > 0) continue;
        pages.add(PPage(part, u, [for (var i = 0; i < u.n; i++) i]));
        got += u.n;
      }
      asked += got;
    }
    final minutes = LM.mockPaper[L]!.min[LM.mockSections.indexOf(sk)];
    final sec = short ? math.max(180, (minutes * 60 * asked / math.max(1, full) / 60).round() * 60) : minutes * 60;
    secs.add(PSec(sk, pages, sec));
  }
  // numbering runs across the paper, like the printed one
  var no = 1;
  for (final s in secs) {
    for (final p in s.pages) {
      p.first = no;
      no += p.n;
    }
  }
  return PaperRun(L, short, secs);
}

/// remember the pages of a paper as seen (the next papers take others first)
void paperSeen(PaperRun r) {
  final ids = [for (final s in r.secs) for (final p in s.pages) p.u.id];
  final prev = [for (final x in (app.note['mku'] as List? ?? const [])) '$x'];
  final all = [...prev.where((x) => !ids.contains(x)), ...ids];
  app.note['mku'] = all.length > 240 ? all.sublist(all.length - 240) : all;
  app.saveNote();
}
