/// Pure, unit-testable HSK 1–6 Daily Conversation bank & multi-turn session engine.
/// Loads compressed `assets/data/daily_talk.bin` (60 curated scenarios: 10 per level × 3 turns, 4 languages).
library;

import 'dart:convert';
import 'dart:io' show zlib;

import 'package:flutter/services.dart' show AssetBundle;

import 'talk/nlu.dart' show TalkNlu;

class DailyTurn {
  final String zh;
  final Map<String, String> tr;
  final Map<String, String> hint;
  final RegExp accept;
  final String sampleZh;
  final Map<String, String> sampleTr;

  DailyTurn({
    required this.zh,
    required this.tr,
    required this.hint,
    required String pattern,
    required this.sampleZh,
    required this.sampleTr,
  }) : accept = RegExp(pattern);

  factory DailyTurn.fromJson(Map<String, dynamic> j) => DailyTurn(
    zh: j['zh'] as String,
    tr: (j['tr'] as Map).cast<String, String>(),
    hint: (j['hint'] as Map).cast<String, String>(),
    pattern: j['re'] as String,
    sampleZh: j['ex'] as String,
    sampleTr: (j['exTr'] as Map).cast<String, String>(),
  );

  String trIn(String lang) => tr[lang] ?? tr['en'] ?? tr['id'] ?? '';
  String hintIn(String lang) => hint[lang] ?? hint['en'] ?? hint['id'] ?? '';
  String sampleTrIn(String lang) => sampleTr[lang] ?? sampleTr['en'] ?? sampleTr['id'] ?? '';
}

class DailyScenario {
  final String id;
  final int level;
  final Map<String, String> title;
  final Map<String, String> role;
  final List<DailyTurn> turns;
  final String closeZh;
  final Map<String, String> closeTr;

  const DailyScenario({
    required this.id,
    required this.level,
    required this.title,
    required this.role,
    required this.turns,
    required this.closeZh,
    required this.closeTr,
  });

  factory DailyScenario.fromJson(Map<String, dynamic> j) {
    final cl = (j['close'] as Map).cast<String, dynamic>();
    return DailyScenario(
      id: j['id'] as String,
      level: (j['lv'] as num).toInt(),
      title: (j['title'] as Map).cast<String, String>(),
      role: (j['role'] as Map).cast<String, String>(),
      turns: [for (final t in j['turns'] as List) DailyTurn.fromJson((t as Map).cast<String, dynamic>())],
      closeZh: cl['zh'] as String,
      closeTr: (cl['tr'] as Map).cast<String, String>(),
    );
  }

  String titleIn(String lang) => title[lang] ?? title['en'] ?? title['id'] ?? '';
  String roleIn(String lang) => role[lang] ?? role['en'] ?? role['id'] ?? '';
  String closeTrIn(String lang) => closeTr[lang] ?? closeTr['en'] ?? closeTr['id'] ?? '';
}

class DailyBank {
  final List<DailyScenario> all;
  final Map<int, List<DailyScenario>> _byLv;

  DailyBank(this.all) : _byLv = _index(all);

  static Map<int, List<DailyScenario>> _index(List<DailyScenario> items) {
    final m = <int, List<DailyScenario>>{};
    for (final s in items) {
      m.putIfAbsent(s.level, () => []).add(s);
    }
    return m;
  }

  List<DailyScenario> byLevel(int lv) => _byLv[lv] ?? const [];

  static Future<DailyBank> load(AssetBundle bundle) async {
    final raw = (await bundle.load('assets/data/daily_talk.bin')).buffer.asUint8List();
    final jsonStr = utf8.decode(zlib.decode(raw));
    final list = json.decode(jsonStr) as List;
    return DailyBank([for (final e in list) DailyScenario.fromJson((e as Map).cast<String, dynamic>())]);
  }
}

class DailyMessage {
  final bool mine;
  final String zh, tr;
  final int? score;
  const DailyMessage.npc(this.zh, this.tr) : mine = false, score = null;
  const DailyMessage.mine(this.zh, this.score) : mine = true, tr = '';
}

class DailySession {
  final DailyScenario scenario;
  final String lang;
  final List<DailyMessage> messages = [];
  final List<int> scores = [];
  int turnIndex = 0;
  bool over = false;

  static final _cjkRe = RegExp(r'[\u4E00-\u9FFF]');
  static final _cjkTermRe = RegExp(r'[\u4E00-\u9FFF]{2,6}');
  static final _politeRe = RegExp(r'请|您|谢谢|不好意思|麻烦|抱歉|感谢|你好|您好');

  DailySession(this.scenario, {this.lang = 'id'}) {
    if (scenario.turns.isNotEmpty) {
      final first = scenario.turns.first;
      messages.add(DailyMessage.npc(first.zh, first.trIn(lang)));
    } else {
      over = true;
    }
  }

  DailyTurn? get currentTurn => !over && turnIndex < scenario.turns.length ? scenario.turns[turnIndex] : null;

  String get currentHint => currentTurn?.hintIn(lang) ?? '';

  /// Extracts relevant Mandarin vocabulary hotwords for the current turn to aid offline ASR.
  List<String> currentHotwords() {
    final t = currentTurn;
    if (t == null) return const [];
    final out = <String>[];
    void addFrom(String s) {
      for (final m in _cjkTermRe.allMatches(s)) {
        final w = m[0]!;
        if (!out.contains(w) && out.length < 24) out.add(w);
      }
    }
    addFrom(t.hintIn('id'));
    addFrom(t.accept.pattern);
    addFrom(t.sampleZh);
    return out;
  }

  /// Scores a spoken reply for [turn] on a 0..10 scale.
  static int scoreTurn(DailyTurn turn, String text) {
    final norm = TalkNlu.repair(text, protectAmounts: true).trim();
    final cjkCount = _cjkRe.allMatches(norm).length;
    if (cjkCount == 0) return 0;
    final matched = turn.accept.hasMatch(norm);
    final polite = _politeRe.hasMatch(norm);
    if (matched) {
      var s = 8;
      if (polite) s += 1;
      if (cjkCount >= 6) s += 1;
      return s.clamp(0, 10);
    }
    // Partial credit for genuine Chinese response that missed the target keywords.
    if (cjkCount >= 5) return polite ? 5 : 4;
    return cjkCount >= 2 ? 3 : 2;
  }

  /// Submits a spoken reply, appends user + next NPC message, and returns the turn score (0..10).
  int submit(String text) {
    final t = currentTurn;
    if (t == null) return 0;
    final cleaned = text.trim();
    final sc = scoreTurn(t, cleaned);
    scores.add(sc);
    messages.add(DailyMessage.mine(cleaned, sc));
    turnIndex++;
    if (turnIndex < scenario.turns.length) {
      final next = scenario.turns[turnIndex];
      messages.add(DailyMessage.npc(next.zh, next.trIn(lang)));
    } else {
      over = true;
      messages.add(DailyMessage.npc(scenario.closeZh, scenario.closeTrIn(lang)));
    }
    return sc;
  }

  /// Overall session score 0..100.
  int get totalScore {
    if (scores.isEmpty) return 0;
    final sum = scores.fold<int>(0, (a, b) => a + b);
    return ((sum / (scores.length * 10)) * 100).round().clamp(0, 100);
  }
}
