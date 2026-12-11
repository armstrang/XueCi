/// Pure, unit-testable HSK 1–6 Daily Conversation bank & Local AI multi-turn session engine.
/// Loads compressed `assets/data/daily_talk.bin` (120 curated scenarios: 20 per level × 4 turns,
/// randomized detail variants, 4 languages, graduated difficulty: pinyin on HSK 1–3, Hanzi-only on HSK 4–6).
library;

import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:math' as math;

import 'package:flutter/services.dart' show AssetBundle;

import 'speaking_i18n.dart';
import 'voice_pack.dart' show VoiceLine;
import 'talk/nlu.dart' show TalkNlu;

/// Graduated difficulty profile for HSK 1–6 Daily Conversation & Shadowing.
class DailyDifficulty {
  final int level;
  final bool showPinyin;
  final bool showTransByDefault;
  final bool showHintPinyin;
  final int minCjk;
  final int richCjk;

  const DailyDifficulty({
    required this.level,
    required this.showPinyin,
    required this.showTransByDefault,
    required this.showHintPinyin,
    required this.minCjk,
    required this.richCjk,
  });

  factory DailyDifficulty.forLevel(int lv) {
    final l = lv.clamp(1, 6);
    if (l <= 2) {
      return DailyDifficulty(
        level: l,
        showPinyin: true,
        showTransByDefault: true,
        showHintPinyin: true,
        minCjk: l == 1 ? 2 : 4,
        richCjk: l == 1 ? 5 : 8,
      );
    }
    if (l == 3) {
      return const DailyDifficulty(
        level: 3,
        showPinyin: true,
        showTransByDefault: false,
        showHintPinyin: true,
        minCjk: 5,
        richCjk: 10,
      );
    }
    // HSK 4–6: NO pinyin, tap-to-peek translation, Hanzi-only keywords, richer response expectations.
    return DailyDifficulty(
      level: l,
      showPinyin: false,
      showTransByDefault: false,
      showHintPinyin: false,
      minCjk: l == 4 ? 7 : (l == 5 ? 10 : 12),
      richCjk: l == 4 ? 12 : (l == 5 ? 16 : 20),
    );
  }
}

class DailyVariantVal {
  final String zh;
  final String py;
  final Map<String, String> tr;
  const DailyVariantVal({required this.zh, required this.py, required this.tr});

  factory DailyVariantVal.fromJson(Map<String, dynamic> j) => DailyVariantVal(
    zh: j['zh'] as String,
    py: (j['py'] as String?) ?? '',
    tr: (j['tr'] as Map).cast<String, String>(),
  );

  String trIn(String lang) => tr[lang] ?? tr['en'] ?? tr['id'] ?? '';
}

class DailyTurn {
  final String zh;
  final String py;
  final Map<String, String> tr;
  final Map<String, String> hint;
  final RegExp accept;
  final String sampleZh;
  final Map<String, String> sampleTr;
  final List<String> keywords;

  DailyTurn({
    required this.zh,
    required this.py,
    required this.tr,
    required this.hint,
    required String pattern,
    required this.sampleZh,
    required this.sampleTr,
    required this.keywords,
  }) : accept = RegExp(pattern);

  factory DailyTurn.fromJson(Map<String, dynamic> j) => DailyTurn(
    zh: j['zh'] as String,
    py: (j['py'] as String?) ?? '',
    tr: (j['tr'] as Map).cast<String, String>(),
    hint: (j['hint'] as Map).cast<String, String>(),
    pattern: j['re'] as String,
    sampleZh: j['ex'] as String,
    sampleTr: (j['exTr'] as Map).cast<String, String>(),
    keywords: [for (final k in (j['kw'] as List? ?? const [])) '$k'],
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
  final String closePy;
  final Map<String, String> closeTr;
  final List<Map<String, DailyVariantVal>> variants;

  /// a BCT module's speaking mission (ba-01 … bb-08): opened from the syllabus, not listed with the HSK levels
  final bool bct;

  const DailyScenario({
    required this.id,
    required this.level,
    required this.title,
    required this.role,
    required this.turns,
    required this.closeZh,
    required this.closePy,
    required this.closeTr,
    required this.variants,
    this.bct = false,
  });

  factory DailyScenario.fromJson(Map<String, dynamic> j) {
    final cl = (j['close'] as Map).cast<String, dynamic>();
    final rawVars = (j['vars'] as List?) ?? const [];
    final vars = <Map<String, DailyVariantVal>>[
      for (final v in rawVars)
        {
          for (final e in (v as Map).entries)
            '${e.key}': DailyVariantVal.fromJson((e.value as Map).cast<String, dynamic>()),
        },
    ];
    return DailyScenario(
      id: j['id'] as String,
      level: (j['lv'] as num).toInt(),
      title: (j['title'] as Map).cast<String, String>(),
      role: (j['role'] as Map).cast<String, String>(),
      turns: [for (final t in j['turns'] as List) DailyTurn.fromJson((t as Map).cast<String, dynamic>())],
      closeZh: cl['zh'] as String,
      closePy: (cl['py'] as String?) ?? '',
      closeTr: (cl['tr'] as Map).cast<String, String>(),
      variants: vars,
      bct: j['bct'] == true,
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
      if (s.bct) continue;
      m.putIfAbsent(s.level, () => []).add(s);
    }
    return m;
  }

  List<DailyScenario> byLevel(int lv) => _byLv[lv] ?? const [];

  /// [fill] fills 你's tokens (`Me.fillTree`) before the lines are read
  static Future<DailyBank> load(AssetBundle bundle, {Object? Function(Object?)? fill}) async {
    final raw = (await bundle.load('assets/data/daily_talk.bin')).buffer.asUint8List();
    final jsonStr = utf8.decode(zlib.decode(raw));
    var decoded = json.decode(jsonStr);
    if (fill != null) decoded = fill(decoded);
    final list = decoded as List;
    return DailyBank([for (final e in list) DailyScenario.fromJson((e as Map).cast<String, dynamic>())]);
  }
}

/// On-device Local AI coaching evaluation for a single spoken turn.
class DailyTurnEval {
  final int score; // 0..10
  final int relevance; // 0..100
  final int fluency; // 0..100
  final int politeness; // 0..100
  final List<String> hitKw;
  final List<String> missedKw;
  final String tip;
  final bool needsClarify;

  const DailyTurnEval({
    required this.score,
    required this.relevance,
    required this.fluency,
    required this.politeness,
    required this.hitKw,
    required this.missedKw,
    required this.tip,
    required this.needsClarify,
  });
}

class DailyMessage {
  final bool mine;
  final String zh, py, tr;
  final int? score;
  final DailyTurnEval? eval;

  /// the dialogue line this message says word for word (its recorded voice, when the pack has it)
  final VoiceLine? voice;
  const DailyMessage.npc(this.zh, this.tr, {this.py = '', this.voice}) : mine = false, score = null, eval = null;
  const DailyMessage.mine(this.zh, this.score, {this.eval}) : mine = true, py = '', tr = '', voice = null;
}

class DailySession {
  final DailyScenario scenario;
  final String lang;
  final DailyDifficulty difficulty;
  final Map<String, DailyVariantVal> variant;
  final TalkNlu? nlu;
  final List<DailyMessage> messages = [];
  final List<int> scores = [];
  final List<DailyTurnEval> evals = [];
  int turnIndex = 0;
  bool _clarifiedOnTurn = false;
  bool over = false;

  static final _cjkRe = RegExp(r'[\u4E00-\u9FFF]');
  static final _cjkTermRe = RegExp(r'[\u4E00-\u9FFF]{2,6}');
  static final _placeholderRe = RegExp(r'\{(\w+)\}');
  static final _politeRe = RegExp(r'请|您|谢谢|不好意思|麻烦|抱歉|感谢|你好|您好|辛苦|客气|荣幸');
  static final _questionRe = RegExp(r'吗|呢|什么|多少|几|怎么|哪|能否|可以.*吗|请问');
  static final _contrastRe = RegExp(r'不过|但是|可是|还是|换|另|其实|虽然|如果|前提');
  static final _numberRe = RegExp(r'[零一二两三四五六七八九十百千万0-9]+');

  DailySession(this.scenario, {this.lang = 'id', int? seed, this.nlu})
      : difficulty = DailyDifficulty.forLevel(scenario.level),
        variant = scenario.variants.isEmpty
            ? const {}
            : scenario.variants[(seed ?? math.Random().nextInt(1 << 20)) % scenario.variants.length] {
    if (scenario.turns.isNotEmpty) {
      final first = scenario.turns.first;
      messages.add(
        DailyMessage.npc(
          fillZh(first.zh),
          fillTr(first.trIn(lang)),
          py: difficulty.showPinyin ? fillPy(first.py) : '',
          voice: voiceOf(0),
        ),
      );
    } else {
      over = true;
    }
  }

  String fillZh(String s) => s.replaceAllMapped(_placeholderRe, (m) => variant[m.group(1)]?.zh ?? m.group(0)!);
  String fillPy(String s) => s.replaceAllMapped(_placeholderRe, (m) => variant[m.group(1)]?.py ?? m.group(0)!);
  String fillTr(String s) => s.replaceAllMapped(_placeholderRe, (m) => variant[m.group(1)]?.trIn(lang) ?? m.group(0)!);

  /// which of the scenario's variants this session uses (null: none), as numbered in the voice clips
  int? get variantIx {
    final i = scenario.variants.indexOf(variant);
    return i < 0 ? null : i;
  }

  /// the recorded voice of turn [turn]'s line ([part] 'ex' = its model answer; turn == turns.length = the close)
  VoiceLine voiceOf(int turn, {String part = 'zh'}) => VoiceLine(scenario.id, turn, part: part, variant: variantIx);

  DailyTurn? get currentTurn => !over && turnIndex < scenario.turns.length ? scenario.turns[turnIndex] : null;

  String get currentHint => currentTurn?.hintIn(lang) ?? '';

  /// Extracts relevant Mandarin vocabulary hotwords for the current turn (including active variant terms) for offline ASR.
  List<String> currentHotwords() {
    final t = currentTurn;
    if (t == null) return const [];
    final out = <String>[];
    void addFrom(String s) {
      for (final m in _cjkTermRe.allMatches(s)) {
        final w = m[0]!;
        if (!out.contains(w) && out.length < 28) out.add(w);
      }
    }
    for (final k in t.keywords) {
      if (!out.contains(k)) out.add(k);
    }
    for (final v in variant.values) {
      addFrom(v.zh);
    }
    addFrom(t.hintIn('id'));
    addFrom(t.accept.pattern);
    addFrom(fillZh(t.sampleZh));
    return out;
  }

  /// Evaluates a spoken reply locally on-device across Relevance, Fluency, Politeness, and Target Keywords.
  static DailyTurnEval evaluateTurn(
    DailyTurn turn,
    String text, {
    int level = 1,
    String lang = 'id',
    TalkNlu? nlu,
  }) {
    final diff = DailyDifficulty.forLevel(level);
    final copy = SpeakingCopy(lang);
    final norm = TalkNlu.repair(text, protectAmounts: true).trim();
    final cjkCount = _cjkRe.allMatches(norm).length;
    if (cjkCount == 0) {
      return DailyTurnEval(
        score: 0,
        relevance: 0,
        fluency: 0,
        politeness: 0,
        hitKw: const [],
        missedKw: turn.keywords,
        tip: copy.aiTipRetry,
        needsClarify: true,
      );
    }

    final matched = turn.accept.hasMatch(norm);
    final polite = _politeRe.hasMatch(norm);
    final frames = nlu?.parse([norm]) ?? const [];
    final foldedNorm = TalkNlu.fold(norm);
    final hitKw = <String>[];
    final missedKw = <String>[];
    for (final kw in turn.keywords) {
      if (norm.contains(kw) || (kw.length >= 2 && foldedNorm.contains(TalkNlu.fold(kw)))) {
        hitKw.add(kw);
      } else {
        missedKw.add(kw);
      }
    }

    final kwRatio = turn.keywords.isEmpty ? (matched ? 1.0 : 0.0) : hitKw.length / turn.keywords.length;
    final hasNluSignal = frames.isNotEmpty;

    final relevance = matched
        ? (82 + (kwRatio * 18).round()).clamp(0, 100)
        : (hasNluSignal ? 55 : (hitKw.isNotEmpty ? 52 : (cjkCount >= diff.minCjk ? 38 : 22)));
    final fluency = ((cjkCount / diff.richCjk) * 100).round().clamp(matched ? 50 : 20, 100);
    final politeness = polite ? 96 : (level <= 2 ? 78 : (hasNluSignal ? 76 : 64));

    int score;
    String tip;
    var needsClarify = false;

    if (matched) {
      score = 8;
      if (polite || level <= 2) score += 1;
      if (cjkCount >= diff.richCjk || (level >= 4 && hitKw.isNotEmpty && cjkCount >= diff.minCjk)) {
        score += 1;
      } else if (level >= 4 && cjkCount < diff.minCjk) {
        score = 7;
      }
      score = score.clamp(0, 10);
      if (score >= 9) {
        tip = copy.aiTipGreat;
      } else if (cjkCount < diff.richCjk) {
        tip = copy.aiTipExpand;
      } else {
        tip = copy.aiTipPolite;
      }
    } else if (hitKw.isNotEmpty || (hasNluSignal && cjkCount >= diff.minCjk)) {
      score = (polite ? 6 : 5);
      tip = copy.aiTipPartial;
    } else {
      score = cjkCount >= diff.minCjk ? 4 : 2;
      tip = copy.aiTipRetry;
      needsClarify = true;
    }

    return DailyTurnEval(
      score: score,
      relevance: relevance,
      fluency: fluency,
      politeness: politeness,
      hitKw: hitKw,
      missedKw: missedKw,
      tip: tip,
      needsClarify: needsClarify,
    );
  }

  /// Convenience scalar scorer (0..10) compatible with unit tests.
  static int scoreTurn(DailyTurn turn, String text, {int level = 1}) =>
      evaluateTurn(turn, text, level: level).score;

  /// Generates a short contextual Mandarin lead-in from Local AI based on user intent before the next turn.
  ({String zh, String py, String tr}) _adaptiveBridge(String userText, DailyTurnEval ev) {
    final norm = TalkNlu.repair(userText, protectAmounts: true);
    final isQ = _questionRe.hasMatch(norm);
    final isContrast = _contrastRe.hasMatch(norm);
    final isPolite = _politeRe.hasMatch(norm);
    final hasNum = _numberRe.hasMatch(norm);

    if (isQ) {
      return (
        zh: '好问题！',
        py: difficulty.showPinyin ? 'Hǎo wèntí! ' : '',
        tr: spkText(lang, 'Pertanyaan bagus! ', 'Good question! ', 'คำถามดีเลย! ', 'Câu hỏi hay đấy! '),
      );
    }
    if (isContrast) {
      return (
        zh: '嗯，很有道理。',
        py: difficulty.showPinyin ? 'Èn, hěn yǒu dàolǐ. ' : '',
        tr: spkText(lang, 'Hmm, masuk akal juga. ', 'Good point. ', 'อืม มีเหตุผลเลยนะ ', 'Ừ, có lý đấy. '),
      );
    }
    if (isPolite && ev.score >= 9) {
      return (
        zh: '太客气了！',
        py: difficulty.showPinyin ? 'Tài kèqi le! ' : '',
        tr: spkText(lang, 'Sopan sekali! ', 'How thoughtful! ', 'สุภาพจังเลย! ', 'Bạn lịch sự quá! '),
      );
    }
    if (hasNum && ev.score >= 8) {
      return (
        zh: '记住了！',
        py: difficulty.showPinyin ? 'Jìzhù le! ' : '',
        tr: spkText(lang, 'Dicatat! ', 'Noted! ', 'จำไว้แล้วครับ! ', 'Ghi nhớ rồi! '),
      );
    }
    return (zh: '', py: '', tr: '');
  }

  /// Submits a spoken reply, evaluates via Local AI, optionally asks 1 natural clarification if off-topic,
  /// otherwise advances with a contextual NPC bridge, and returns the turn score (0..10).
  int submit(String text, {bool allowClarify = true}) {
    final t = currentTurn;
    if (t == null) return 0;
    final cleaned = text.trim();
    final ev = evaluateTurn(t, cleaned, level: scenario.level, lang: lang, nlu: nlu);

    // Local AI adaptive clarification: if clearly off-topic on first try, gently nudge in-character once!
    if (allowClarify && ev.needsClarify && !_clarifiedOnTurn) {
      _clarifiedOnTurn = true;
      messages.add(DailyMessage.mine(cleaned, ev.score, eval: ev));
      final kw = t.keywords.isNotEmpty ? t.keywords.first : '';
      final nudgeZh = kw.isNotEmpty ? '不好意思，我没太听清，你能试着用「$kw」再说一遍吗？' : '不好意思，我没太听清，你能再说详细一点吗？';
      final nudgePy = difficulty.showPinyin
          ? (kw.isNotEmpty
                ? 'Bù hǎoyìsi, wǒ méi tài tīngqīng, nǐ néng shìzhe yòng "$kw" zài shuō yíbiàn ma?'
                : 'Bù hǎoyìsi, wǒ méi tài tīngqīng, nǐ néng zài shuō xiángxì yìdiǎn ma?')
          : '';
      final nudgeTr = kw.isNotEmpty
          ? spkText(
              lang,
              'Maaf kurang jelas, coba ulangi sekali lagi memakai kata 「$kw」 ya?',
              'Sorry I didn\'t quite catch that—could you try again using "$kw"?',
              'ขอโทษครับ ฟังไม่ค่อยชัด ลองพูดอีกครั้งโดยใช้คำว่า "$kw" ได้ไหมครับ',
              'Xin lỗi tôi nghe chưa rõ, bạn thử nói lại có từ "$kw" nhé?',
            )
          : spkText(
              lang,
              'Maaf kurang jelas, bisa diulangi lebih lengkap sedikit?',
              'Sorry I didn\'t quite catch that—could you say a bit more?',
              'ขอโทษครับ ฟังไม่ค่อยชัด ช่วยพูดละเอียดขึ้นอีกนิดได้ไหมครับ',
              'Xin lỗi tôi nghe chưa rõ, bạn nói cụ thể hơn một chút được không?',
            );
      messages.add(DailyMessage.npc(nudgeZh, nudgeTr, py: nudgePy));
      return ev.score;
    }

    _clarifiedOnTurn = false;
    scores.add(ev.score);
    evals.add(ev);
    messages.add(DailyMessage.mine(cleaned, ev.score, eval: ev));
    turnIndex++;
    if (turnIndex < scenario.turns.length) {
      final next = scenario.turns[turnIndex];
      final bridge = _adaptiveBridge(cleaned, ev);
      messages.add(
        DailyMessage.npc(
          '${bridge.zh}${fillZh(next.zh)}',
          '${bridge.tr}${fillTr(next.trIn(lang))}',
          py: difficulty.showPinyin ? '${bridge.py}${fillPy(next.py)}' : '',
          // a clip says the line alone: with a bridge in front the phone's TTS says the whole message
          voice: bridge.zh.isEmpty ? voiceOf(turnIndex) : null,
        ),
      );
    } else {
      over = true;
      messages.add(
        DailyMessage.npc(
          fillZh(scenario.closeZh),
          fillTr(scenario.closeTrIn(lang)),
          py: difficulty.showPinyin ? fillPy(scenario.closePy) : '',
          voice: voiceOf(scenario.turns.length),
        ),
      );
    }
    return ev.score;
  }

  /// Overall session score 0..100.
  int get totalScore {
    if (scores.isEmpty) return 0;
    final sum = scores.fold<int>(0, (a, b) => a + b);
    return ((sum / (scores.length * 10)) * 100).round().clamp(0, 100);
  }

  int get avgRelevance => evals.isEmpty ? 0 : (evals.fold<int>(0, (a, e) => a + e.relevance) / evals.length).round();
  int get avgFluency => evals.isEmpty ? 0 : (evals.fold<int>(0, (a, e) => a + e.fluency) / evals.length).round();
  int get avgPoliteness => evals.isEmpty ? 0 : (evals.fold<int>(0, (a, e) => a + e.politeness) / evals.length).round();
}
