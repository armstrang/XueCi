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
  final String z, zp, ask, askp, ans, hz, py, img; // img: a true/false item's picture (BCT A listening 1)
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
    this.img = '',
    this.opt = const [],
    this.tr = const {},
  });
}

/// a chart printed on a BCT page (bar / line with series, or pie): rows of a label and its values
class PChart {
  final String t, unit;
  final List<String> series;
  final List<({String label, List<double> v})> rows;
  const PChart(this.t, this.unit, this.series, this.rows);
  static PChart? of(Object? v) {
    if (v is! Map) return null;
    return PChart('${v['t']}', '${v['unit'] ?? ''}', [for (final x in (v['series'] as List? ?? const [])) '$x'], [
      for (final r in (v['rows'] as List? ?? const []))
        (label: '${(r as List)[0]}', v: [for (final x in r[1] as List) (x as num).toDouble()]),
    ]);
  }

  /// every number in words, for TalkBack (the printed chart has none on its bars)
  String spoken() => [
    unit,
    for (final r in rows) '${r.label} ${[for (final (i, x) in r.v.indexed) '${series.length > i ? '${series[i]} ' : ''}${_n(x)}'].join('，')}',
  ].where((x) => x.isNotEmpty).join('；');
  static String _n(double x) => x == x.roundToDouble() ? '${x.round()}' : '$x';
}

/// one page of the paper: a group of questions sharing what is heard or read
class PUnit {
  final String k, id, text, tp, ans, word, ask;
  final String look; // a BCT page's material: email, sms, web, notice, card, table, sign, chart, article ('' = text)
  final List<String> head; // the lines over it (sender, subject, a notice's title…)
  final PChart? chart;
  final int min; // an essay: the least characters
  final List<POpt> img, opt;
  final List<PLine> say;
  final List<String> ex, words;
  final List<String> need; // what a good BCT answer covers (groups, alternatives split by |): the guide mark only
  final List<PQ> qs;
  final Map<String, String> tr;
  const PUnit({
    required this.k,
    required this.id,
    this.text = '',
    this.tp = '',
    this.ans = '',
    this.word = '',
    this.ask = '',
    this.look = '',
    this.head = const [],
    this.chart,
    this.need = const [],
    this.min = 0,
    this.words = const [],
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
    ask: '${j['ask'] ?? ''}',
    look: '${j['look'] ?? ''}',
    head: [for (final x in (j['head'] as List? ?? const [])) '$x'],
    chart: PChart.of(j['chart']),
    need: [for (final x in (j['need'] as List? ?? const [])) '$x'],
    min: (j['min'] as num?)?.toInt() ?? 0,
    words: [for (final x in (j['words'] as List? ?? const [])) '$x'],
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
          img: '${q['img'] ?? ''}',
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

/// the BCT papers sit in the bank as levels 101 (BCT A) and 102 (BCT B), like their saved results
bool paperBct(int L) => L >= 101;

/// How many times a recording of the paper may be played. The full paper keeps the official rule (the HSK papers
/// say 每题听两次 at HSK 1–3 and 每题听一次 at HSK 4–6; BCT（A） twice, BCT（B） once). The short paper is practice and
/// more forgiving, since the phone's voice is harder than a studio recording (Josh, Dec 2026): HSK 1–3 as often as
/// the section's time allows ([paperPlaysFree]), HSK 4 three times, HSK 5 twice, HSK 6 once.
int paperPlaysOfficial(int L) => L == 101 ? 2 : (L == 102 ? 1 : (L <= 3 ? 2 : 1));
const paperPlaysFree = 99;
int paperPlays(int L, {bool short = false}) {
  if (!short || paperBct(L)) return paperPlaysOfficial(L);
  return L <= 3 ? paperPlaysFree : (L == 4 ? 3 : (L == 5 ? 2 : 1));
}

/// minutes per section (listen, read, write): LM.mockPaper's, except the HSK 5–6 writing, which is two essays on the
/// new paper (40 and 45 minutes; the engine's own mock keeps its six sentences in 30), and the BCT papers (sample
/// papers BCTA0001 / BCTB0001: A listening about 20, reading 30, writing 10; B about 35, 60, 40)
List<int> paperMinutes(int L) => switch (L) {
  5 => const [25, 35, 40],
  6 => const [30, 40, 45],
  101 => const [20, 30, 10],
  102 => const [35, 60, 40],
  _ => LM.mockPaper[L]!.min,
};

/// questions and minutes per section as the Tests screen shows them: the written paper's where there is one
({List<int> n, List<int> min}) paperShape(int L) {
  final plan = paperPlan[L];
  if (plan == null) return paperBct(L) ? LM.bctPaper[L]! : LM.mockPaper[L]!;
  return (
    n: [for (final k in LM.mockSections) plan.where((p) => p.sec == k).fold(0, (a, p) => a + p.n)],
    min: [for (final (i, k) in LM.mockSections.indexed) plan.any((p) => p.sec == k) ? paperMinutes(L)[i] : 0],
  );
}

/// the papers the bank covers (the others keep LM.mockExam); minutes per section from paperMinutes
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
  4: [
    PPart('listen', 1, '听对话，选择正确答案', 'dq', 14),
    PPart('listen', 2, '听对话或讲话，选择正确答案', 'mq', 18),
    PPart('read', 1, '选词填空', 'gap', 10),
    PPart('read', 2, '阅读理解', 'rq', 15),
    PPart('read', 3, '选句填空', 'cz', 7),
    PPart('write', 1, '连词成句', 'ord', 5),
    PPart('write', 2, '根据题目写短文', 'es', 1),
  ],
  5: [
    PPart('listen', 1, '听对话，选择正确答案', 'dq', 19),
    PPart('listen', 2, '听对话或讲话，选择正确答案', 'mq', 16),
    PPart('read', 1, '选择正确答案填空', 'cz', 10),
    PPart('read', 2, '排列顺序', 'po', 10),
    PPart('read', 3, '阅读理解', 'rq', 15),
    PPart('write', 1, '用所给词语写短文', 'es', 1),
    PPart('write', 2, '根据题目写文章', 'el', 1),
  ],
  6: [
    PPart('listen', 1, '听对话，选择正确答案', 'dq', 8),
    PPart('listen', 2, '听访谈，选择正确答案', 'mq', 20),
    PPart('listen', 3, '听讲话，选择正确答案', 'ml', 12),
    PPart('read', 1, '选择正确答案填空', 'cz', 10),
    PPart('read', 2, '选句填空', 'ins', 10),
    PPart('read', 3, '阅读理解', 'rq', 20),
    PPart('write', 1, '用所给词语写短文', 'es', 1),
    PPart('write', 2, '根据题目写文章', 'el', 1),
  ],
  // BCT（A）: 30 / 30 / 10, every recording twice; the real paper prints no instruction, only 第N部分 and the numbers
  101: [
    PPart('listen', 1, '看图片，听词语，判断对错', 'tf', 10),
    PPart('listen', 2, '听句子，选择对应的图片', 'pq', 10),
    PPart('listen', 3, '听对话，选择正确答案', 'dq', 10),
    PPart('read', 1, '选词填空', 'gap', 5),
    PPart('read', 1, '选词填表', 'form', 5),
    PPart('read', 2, '阅读材料，选择正确答案', 'rq', 20),
    PPart('write', 1, '看拼音，写汉字', 'py', 10),
  ],
  // BCT（B）: 50 / 40 / 2, every recording once, four options; writing: a chart (80 字) and a letter (150 字)
  102: [
    PPart('listen', 1, '听对话，选择正确答案', 'dq2', 20),
    PPart('listen', 2, '听较长的对话，选择正确答案', 'dq4', 15),
    PPart('listen', 3, '听对话或讲话，选择正确答案', 'mq', 15),
    PPart('read', 1, '阅读材料，选择正确答案', 'rq', 20),
    PPart('read', 2, '选句填空', 'ins', 10),
    PPart('read', 3, '请确定哪个句子和哪段文字有关系', 'mt', 10),
    PPart('write', 1, '看图写短文', 'es', 1),
    PPart('write', 2, '写信', 'el', 1),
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
const paperGroups = {'pic', 'picr', 'pair', 'gap', 'gapw', 'ins', 'po', 'form'};

/// pages with a recording and several questions (a dialogue or a talk)
const paperTalks = {'mq', 'ml'};

/// pages with a text and its questions, each with its own options
const paperTexts = {'rq', 'cz'};

/// an essay page (short or long)
bool paperEssay(String k) => k == 'es' || k == 'el';

/// a page of one dialogue and its question (dq2 / dq4: BCT B's two- and four-line dialogues)
bool paperOne(String k) => k == 'dq' || k == 'dq2' || k == 'dq4';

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
  final Set<String> flags = {}; // questions marked to come back to (the star), for this sitting only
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
    case 'es' || 'el':
      // a guide too: every given word is used, what the task asks for is there (BCT) and it is long enough
      return u.words.every(got.contains) &&
          u.need.every((g) => g.split('|').any(got.contains)) &&
          _hanOnly(got).length >= u.min;
    case 'ord':
      final h = _hanOnly(got);
      return u.qs[i].ans.split('；').any((a) => _hanOnly(a) == h);
    case 'dq' || 'dq2' || 'dq4' || 'pq' || 'pq2':
      return got == u.ans;
    default:
      return got == u.qs[i].ans;
  }
}

String paperAnswer(PPage pg, int i) => switch (pg.u.k) {
  'py' => pg.u.qs[i].hz,
  'mk' || 'es' || 'el' => pg.u.ex.isEmpty ? '' : pg.u.ex.first,
  'ord' => pg.u.qs[i].ans.split('；').first,
  'dq' || 'dq2' || 'dq4' || 'pq' || 'pq2' => pg.u.ans,
  _ => pg.u.qs[i].ans,
};

class PaperScore {
  final List<({String k, int n, int right, int score})> parts;
  final int total, max;
  const PaperScore(this.parts, this.total, this.max);
  bool get pass => total >= max * 0.6; // HSK's guide line; the BCT has no pass mark and shows none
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
      ({List<PPage> pages, int got}) fill(List<PUnit> order) {
        final out = <PPage>[];
        var got = 0;
        for (final u in order) {
          if (got >= want) break;
          if (u.k == 'py' || short) {
            final take = math.min(u.n, want - got);
            out.add(PPage(part, u, [for (var i = 0; i < take; i++) i]));
            got += take;
            continue;
          }
          // a page stays whole; one that would overrun the part is left for another paper
          if (got + u.n > want && got > 0) continue;
          out.add(PPage(part, u, [for (var i = 0; i < u.n; i++) i]));
          got += u.n;
        }
        return (pages: out, got: got);
      }

      var best = fill(pool);
      // pages of different lengths (a text of three questions, one of four): other orders until they add up
      for (var k = 0; k < 40 && best.got != want; k++) {
        final o = [...pool];
        final cut = o.where((u) => !recent.contains(u.id)).length;
        final head = o.sublist(0, cut)..shuffle(r);
        final tail = o.sublist(cut)..shuffle(r);
        final f = fill([...head, ...tail]);
        if ((f.got - want).abs() < (best.got - want).abs()) best = f;
      }
      pages.addAll(best.pages);
      asked += best.got;
    }
    final minutes = paperMinutes(L)[LM.mockSections.indexOf(sk)];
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
