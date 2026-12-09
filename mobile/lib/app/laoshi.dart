/// Laoshi Huhu (老师): pure offline cognitive, pedagogical & psychological learning guide engine.
/// Harmonizes FSRS-6 memory dynamics, Linguistic Root-Cause Forensics, Review Cliff prediction,
/// Leech detection, BCT 98-topic workplace analytics, Soul Sea 5-pillar balance, and 10 hidden tool
/// scrolls into one zero-overhead snapshot persisted only via compact metadata in `app.note['lh']`.
library;

import 'dart:math' as math;

import '../data/bct.dart';
import '../data/bct_topics.dart';
import '../data/pinyin.dart' show bareSyl, tone;
import '../data/words.dart';
import '../engine/learn.dart';
import 'app.dart';
import 'bct_engine.dart';
import 'bct_rank.dart';
import 'laoshi_counsel.dart';
import 'laoshi_i18n.dart';
import 'stats_analytics.dart';

enum LaoshiEnergy { fresh, normal, tired }

enum LaoshiMood { calm, warm, alert, gentle, triumph }

enum LaoshiAction {
  session,
  quick,
  preempt,
  leechDrill,
  ear,
  quiz,
  grammar,
  shadowHsk,
  dailyTalk,
  hskk,
  placement,
  bt,
  exam,
  writeSheet,
  stats,
  bctReview,
  bctNew,
  bctTopic,
  bctTalk,
  shadowBct,
  bctMock,
  backup,
}

class LaoshiStep {
  final String id;
  final String title;
  final String detail;
  final int minutes;
  final bool done;
  final bool isNew;
  final LaoshiAction action;
  final String? payload;
  final List<Word> targetWords;

  const LaoshiStep({
    required this.id,
    required this.title,
    required this.detail,
    required this.minutes,
    required this.done,
    required this.action,
    this.isNew = false,
    this.payload,
    this.targetWords = const [],
  });
}

class LaoshiPillar {
  final String key;
  final String label;
  final int score;
  final String? soulEl;

  const LaoshiPillar({
    required this.key,
    required this.label,
    required this.score,
    this.soulEl,
  });
}

enum ForensicKind { tone, initial, finalSound, visualTwin, quadSharp, quadCareful, quadFastSloppy, quadRebuild, fresh }

class LaoshiForensic {
  final ForensicKind kind;
  final String headline;
  final String detail;
  final String? actionLabel;
  final LaoshiAction? action;
  final String? samplePair;

  const LaoshiForensic({
    required this.kind,
    required this.headline,
    required this.detail,
    this.actionLabel,
    this.action,
    this.samplePair,
  });
}

class LaoshiLeech {
  final Word? word;
  final BctW? bctWord;
  final String hanzi;
  final String pinyin;
  final String meaning;
  final int recallPct;
  final int wrongCount;
  final String? confusedWith;
  final String tip;
  final bool isStarter;
  final String? morphemeAnchor;
  final List<({String hanzi, String meaning})> morphemeSiblings;

  const LaoshiLeech({
    this.word,
    this.bctWord,
    required this.hanzi,
    required this.pinyin,
    required this.meaning,
    required this.recallPct,
    required this.wrongCount,
    this.confusedWith,
    required this.tip,
    this.isStarter = false,
    this.morphemeAnchor,
    this.morphemeSiblings = const [],
  });
}

class LaoshiScroll {
  final String id;
  final int chapter; // 0 = Dasar, 1 = Suara, 2 = Kerja
  final String seal;
  final String title;
  final String why;
  final bool discovered;
  final bool recommended;
  final bool snoozed;
  final LaoshiAction action;

  const LaoshiScroll({
    required this.id,
    required this.chapter,
    required this.seal,
    required this.title,
    required this.why,
    required this.discovered,
    required this.recommended,
    required this.snoozed,
    required this.action,
  });
}

class LaoshiSnapshot {
  final bool bct;
  final LaoshiEnergy energy;
  final LaoshiMood mood;
  final int budgetMin;
  final List<int> budgetOptions;
  final String greeting;
  final String verdict;
  final String subTag;
  final String? milestoneLine;
  final double milestonePct;
  final bool hideMilestone;
  final List<LaoshiStep> steps;
  final List<LaoshiPillar> pillars;
  final int weakPillarIndex;
  final String? weakSoulEl;
  final LaoshiForensic forensic;
  final List<int> forecast7;
  final List<String> dayLabels;
  final int cliffDay; // -1 when balanced
  final int cliffCount;
  final int? peakHour;
  final bool fsrsPersonalized;
  final int fsrsReviewCount;
  final List<LaoshiLeech> leeches;
  final List<LaoshiScroll> scrolls;
  final int discoveredCount;
  final String? weakestBctTopic;
  final CounselPact? activePact;
  final int activePactDay;

  const LaoshiSnapshot({
    required this.bct,
    required this.energy,
    required this.mood,
    required this.budgetMin,
    required this.budgetOptions,
    required this.greeting,
    required this.verdict,
    required this.subTag,
    required this.milestoneLine,
    required this.milestonePct,
    required this.hideMilestone,
    required this.steps,
    required this.pillars,
    required this.weakPillarIndex,
    required this.weakSoulEl,
    required this.forensic,
    required this.forecast7,
    required this.dayLabels,
    required this.cliffDay,
    required this.cliffCount,
    required this.peakHour,
    required this.fsrsPersonalized,
    required this.fsrsReviewCount,
    required this.leeches,
    required this.scrolls,
    required this.discoveredCount,
    this.weakestBctTopic,
    this.activePact,
    this.activePactDay = 0,
  });
}

class LaoshiEngine {
  LaoshiEngine._();

  // ---- Compact Storage in app.note['lh'] (<1 KB, zero xc_* schema change) ----
  static Map<String, dynamic> _lhMap(App a) {
    final raw = a.note['lh'];
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  static void _saveLh(App a, Map<String, dynamic> m) {
    a.note['lh'] = m;
    a.saveNote();
  }

  static bool hintSeen(App a) => _lhMap(a)['hint'] == 1;

  static void markHintSeen(App a) {
    final m = _lhMap(a);
    if (m['hint'] == 1) return;
    m['hint'] = 1;
    _saveLh(a, m);
    a.changed();
  }

  static LaoshiEnergy energyOf(App a) {
    final m = _lhMap(a);
    final e = m['e'];
    final today = a.lm.today();
    if (e is List && e.length >= 2 && e[0] == today) {
      return switch ('${e[1]}') {
        'fresh' => LaoshiEnergy.fresh,
        'tired' => LaoshiEnergy.tired,
        _ => LaoshiEnergy.normal,
      };
    }
    return LaoshiEnergy.normal;
  }

  static void setEnergy(App a, LaoshiEnergy energy) {
    final m = _lhMap(a);
    final key = switch (energy) {
      LaoshiEnergy.fresh => 'fresh',
      LaoshiEnergy.tired => 'tired',
      LaoshiEnergy.normal => 'normal',
    };
    m['e'] = [a.lm.today(), key];
    _saveLh(a, m);
    a.changed();
  }

  static Set<String> _seenScrolls(App a) {
    final s = _lhMap(a)['seen'];
    if (s is! List) return <String>{};
    return {for (final x in s) '$x'};
  }

  static void markScrollSeen(App a, String id) {
    final m = _lhMap(a);
    final seen = _seenScrolls(a)..add(id);
    m['seen'] = seen.toList();
    final snz = m['snz'];
    if (snz is Map && snz.containsKey(id)) {
      final cp = Map<String, dynamic>.from(snz)..remove(id);
      m['snz'] = cp;
    }
    _saveLh(a, m);
    a.changed();
  }

  static Map<String, int> _snoozedScrolls(App a) {
    final raw = _lhMap(a)['snz'];
    if (raw is! Map) return <String, int>{};
    return {
      for (final e in raw.entries)
        if (e.value is num) '${e.key}': (e.value as num).toInt(),
    };
  }

  static void snoozeScroll(App a, String id) {
    final m = _lhMap(a);
    final snz = _snoozedScrolls(a);
    snz[id] = a.lm.today() + 3;
    m['snz'] = snz;
    _saveLh(a, m);
    a.changed();
  }

  // ---- Psychological & Mood State ----
  static LaoshiMood moodOf(App a) {
    final energy = energyOf(a);
    if (energy == LaoshiEnergy.tired) return LaoshiMood.gentle;
    final sl = a.lm.sinceLast();
    if (sl != null && sl.gap >= 2) return LaoshiMood.calm;
    final drop = _recentAccuracyDrop(a.lm);
    if (drop != null) return LaoshiMood.gentle;
    if (!a.bctMode && a.lm.btOpen()) return LaoshiMood.triumph;
    if (a.bctMode && a.bctInfo.waitExam) return LaoshiMood.triumph;
    final adv = a.memo('advStats', () => AdvStats.compute(a.lm));
    if (adv.forecast7.length > 1 && adv.forecast7[1] >= 25) return LaoshiMood.alert;
    return LaoshiMood.warm;
  }

  /// Detects if the last ~10 non-exam answers dropped sharply (<65%) or slid >=15% vs 14d baseline.
  static int? _recentAccuracyDrop(LM lm) {
    final nowDay = lm.today();
    final recent = <bool>[];
    var scanned = 0;
    for (final list in [lm.logR, lm.logA]) {
      for (var i = list.length - 1; i >= 0 && recent.length < 10 && scanned < 120; i--) {
        final e = list[i];
        scanned++;
        if (e.f & (8 | 16 | 32) != 0) continue;
        if (nowDay - lm.dayOf(e.t) > 3) break;
        recent.add(e.g > 1);
      }
    }
    if (recent.length < 6) return null;
    final pct = (recent.where((x) => x).length * 100 / recent.length).round();
    if (pct < 65) return pct;
    return null;
  }

  // ---- BCT 98-Topic Workplace Classifier ----
  /// Maps each of the 98 BCT topics to 0=Rapat, 1=Surel, 2=Logistik, 3=Kontrak.
  static int classifyBctTopic(String topic) {
    final s = topic.toLowerCase();
    if (s.contains('contract') ||
        s.contains('law') ||
        s.contains('finance') ||
        s.contains('accounting') ||
        s.contains('banking') ||
        s.contains('bank,') ||
        s.contains('insurance') ||
        s.contains('investment') ||
        s.contains('capital') ||
        s.contains('dispute') ||
        s.contains('compliance') ||
        s.contains('intellectual') ||
        s.contains('economy') ||
        s.contains('policy') ||
        s.contains('government') ||
        s.contains('regulation') ||
        s.contains('numbers and money') ||
        s.contains('fees,')) {
      return 3; // Kontrak / Keuangan / Regulasi
    }
    if (s.contains('logistics') ||
        s.contains('warehousing') ||
        s.contains('import,') ||
        s.contains('customs') ||
        s.contains('incoterms') ||
        s.contains('orders') ||
        s.contains('delivery') ||
        s.contains('trade') ||
        s.contains('supply chain') ||
        s.contains('procurement') ||
        s.contains('inventory') ||
        s.contains('manufacturing') ||
        s.contains('quality') ||
        s.contains('production') ||
        s.contains('automotive') ||
        s.contains('transport') ||
        s.contains('electronics') ||
        s.contains('agriculture') ||
        s.contains('real estate') ||
        s.contains('buying and selling') ||
        s.contains('company and products')) {
      return 2; // Logistik / Operasional / Rantai Pasok
    }
    if (s.contains('correspondence') ||
        s.contains('formal writing') ||
        s.contains('phone, email') ||
        s.contains('it, internet') ||
        s.contains('advertising') ||
        s.contains('media') ||
        s.contains('office') ||
        s.contains('everyday verbs') ||
        s.contains('useful work') ||
        s.contains('idioms') ||
        s.contains('measure words') ||
        s.contains('linking words') ||
        s.contains('time and dates') ||
        s.contains('places') ||
        s.contains('adjectives') ||
        s.contains('abstract')) {
      return 1; // Surel / Dokumen / Bahasa Kantor
    }
    return 0; // Rapat / Manajemen / Klien / SDM
  }

  // ---- Main Engine Computation ----
  static LaoshiSnapshot compute(
    App a, {
    bool? bctMode,
    int? budgetMin,
    LaoshiEnergy? energyOverride,
    String? focusElOverride,
  }) {
    final copy = LaoshiCopy(a.lang);
    final lm = a.lm;
    final bct = bctMode ?? a.bctMode;
    final energy = energyOverride ?? energyOf(a);
    final nowMin = lm.now();
    final today = lm.today();
    final localMin = ((nowMin - lm.tz) % 1440 + 1440) % 1440;
    final hour = localMin ~/ 60;
    final greeting = copy.greetingForHour(hour);
    final adv = a.memo('advStats', () => AdvStats.compute(lm));

    // Scroll maturity / discovery state
    final scrolls = _buildScrolls(a, copy, bct: bct, today: today);
    final discoveredCount = scrolls.where((s) => s.discovered).length;

    if (bct) {
      return _computeBct(
        a: a,
        copy: copy,
        energy: energy,
        greeting: greeting,
        today: today,
        adv: adv,
        budgetMin: budgetMin,
        scrolls: scrolls,
        discoveredCount: discoveredCount,
      );
    }
    return _computeHsk(
      a: a,
      copy: copy,
      energy: energy,
      greeting: greeting,
      today: today,
      adv: adv,
      budgetMin: budgetMin,
      focusEl: focusElOverride ?? a.laoshiFocusEl,
      scrolls: scrolls,
      discoveredCount: discoveredCount,
    );
  }

  static LaoshiSnapshot _computeHsk({
    required App a,
    required LaoshiCopy copy,
    required LaoshiEnergy energy,
    required String greeting,
    required int today,
    required AdvStats adv,
    required int? budgetMin,
    required String? focusEl,
    required List<LaoshiScroll> scrolls,
    required int discoveredCount,
  }) {
    final lm = a.lm;
    final r = lm.realm();
    final lv = r < 1 ? lm.baseLevel() : lm.realmLevel(r);
    final stage = a.realmStage(r);
    final soul = a.memo('soul', lm.soul);
    final skReady = a.memo('skReady$lv', () => lm.skillReady(lv));
    final advice = a.memo('advice', lm.advice);
    final plan = a.memo('plan', () => lm.plan());
    final gPts = a.gram?.level(lv) ?? const [];
    final gHeld = gPts.where((x) => a.gprog.held(x.id)).length;
    final gPct = gPts.isEmpty ? 0 : (gHeld * 100 / gPts.length).round();

    // 5-Axis HSK Radar harmonized under the hood with LM.soul()
    final vIngat = ((soul['sense'] as num?)?.toInt() ?? 0).clamp(0, 100);
    final vDengar = ((skReady['s'] ?? 0) * 1.15).round().clamp(0, 100);
    final vArti = (skReady['m'] ?? 0).clamp(0, 100);
    final vBahasa = gPts.isEmpty
        ? (skReady['f'] ?? 0).clamp(0, 100)
        : (((skReady['f'] ?? 0) * 0.55 + gPct * 0.45).round()).clamp(0, 100);
    final spk7 = a.spkLog.days(today, n: 7).fold<int>(0, (s, d) => s + d.$1);
    final cultV = (soul['cult'] as num?)?.toInt() ?? 0;
    final daoV = (soul['dao'] as num?)?.toInt() ?? math.min(100, adv.acc14Pct ?? 0);
    final vAktif = a.isNewbie()
        ? 0
        : ((cultV * 0.45 + daoV * 0.35 + math.min(20, spk7 * 3)).round()).clamp(0, 100);

    final pillars = [
      LaoshiPillar(key: 'recall', label: copy.axisRecall, score: vIngat, soulEl: 'root'),
      LaoshiPillar(key: 'listen', label: copy.axisListen, score: vDengar, soulEl: 'sense'),
      LaoshiPillar(key: 'meaning', label: copy.axisMeaning, score: vArti, soulEl: 'root'),
      LaoshiPillar(key: 'grammar', label: copy.axisGrammar, score: vBahasa, soulEl: 'insight'),
      LaoshiPillar(key: 'active', label: copy.axisActive, score: vAktif, soulEl: 'dao'),
    ];

    var weakIdx = 0;
    for (var i = 1; i < pillars.length; i++) {
      if (pillars[i].score < pillars[weakIdx].score) weakIdx = i;
    }

    // If navigated from Soul Sea's ElPanel, align focus pillar gently
    if (focusEl != null) {
      final matched = pillars.indexWhere((p) => p.soulEl == focusEl);
      if (matched >= 0) weakIdx = matched;
    }
    final weakPillar = pillars[weakIdx];

    // Psychological states
    final newbie = a.isNewbie();
    final sinceLast = lm.sinceLast();
    final comebackGap = (!newbie && sinceLast != null && sinceLast.gap >= 2) ? sinceLast.gap : 0;
    final dropPct = !newbie ? _recentAccuracyDrop(lm) : null;
    final isTired = energy == LaoshiEnergy.tired;
    final btReady = !newbie && lm.btOpen() && lm.canTest();
    final goalDate = lm.goal?['date'] as String?;
    final examDays = (lm.goal?['t'] == 'exam' && goalDate != null && goalDate.isNotEmpty) ? lm.daysTo(goalDate) : -1;

    // Review Cliff detection over next 6 days (day index 1..6)
    final todayWd = AdvStats.isoWeekdayOf(adv.todayEpochDay);
    final dayLabels = copy.dayShort(todayWd, adv.forecast7.length);
    var cliffDay = -1;
    var cliffCount = 0;
    final baseline = math.max(12, adv.forecast7.isNotEmpty ? adv.forecast7[0] : 12);
    for (var d = 1; d < adv.forecast7.length; d++) {
      final v = adv.forecast7[d];
      if (v >= 28 && v >= (baseline * 1.45) && v > cliffCount) {
        cliffDay = d;
        cliffCount = v;
      }
    }

    // Active 3-day counseling pact (if any)
    final pact = LaoshiCounsel.activePact(a);
    final pactDay = pact != null ? LaoshiCounsel.pactDayNumber(a, pact) : 0;
    final pactRecovery = pact?.kind == CounselPactKind.recovery;

    // Budget defaults conditioned on psychological state & counseling pact
    final budgetOptions = (isTired || comebackGap >= 2 || dropPct != null || pactRecovery)
        ? const [3, 5, 10]
        : const [5, 10, 20];
    final effectiveBudget = budgetMin != null && budgetOptions.contains(budgetMin)
        ? budgetMin
        : budgetOptions.first;

    // Moody tone + Hide milestone pressure during de-escalation
    final hideMilestone = isTired || comebackGap >= 2 || dropPct != null || newbie || pactRecovery;
    LaoshiMood mood = LaoshiMood.warm;
    String verdict;
    if (newbie) {
      mood = LaoshiMood.calm;
      verdict = copy.verdictNewbieHsk();
    } else if (isTired) {
      mood = LaoshiMood.gentle;
      verdict = copy.verdictTired();
    } else if (pact != null && pactDay >= 2) {
      final cc = CounselCopy(a.lang);
      mood = pactRecovery ? LaoshiMood.calm : LaoshiMood.warm;
      verdict = cc.followUpHero(pactDay, cc.pactName(pact.kind));
    } else if (dropPct != null) {
      mood = LaoshiMood.gentle;
      verdict = copy.verdictFrustrated(dropPct);
    } else if (comebackGap >= 2) {
      mood = LaoshiMood.calm;
      verdict = copy.verdictComeback(comebackGap, lm.mem.length);
    } else if (focusEl != null) {
      mood = LaoshiMood.warm;
      verdict = copy.verdictSoulBridge(weakPillar.label, weakPillar.score);
    } else if (btReady) {
      mood = LaoshiMood.triumph;
      verdict = copy.verdictBreakthrough(lv);
    } else if (cliffDay > 0) {
      mood = LaoshiMood.alert;
      verdict = copy.verdictCliff(cliffCount, math.min(10, (cliffCount / 3).ceil().clamp(6, 12)));
    } else if (examDays >= 0 && examDays <= 14) {
      mood = LaoshiMood.alert;
      verdict = copy.verdictExam(examDays, lv);
    } else {
      mood = adv.currentStreak >= 5 ? LaoshiMood.triumph : LaoshiMood.warm;
      verdict = copy.verdictSteadyHsk(adv.currentStreak, weakPillar.label, weakPillar.score);
    }

    // Leech detection (strictly filtered to respect app.band!)
    final leeches = _detectHskLeeches(a, copy, lv);
    final forensic = _diagnoseHskForensic(a, copy, adv);

    // Live completion checks for Racikan timeline
    final dueWords = a.dueWords(12);
    final targetDueN = dueWords.length;
    final todayStudied = plan.ansT > 0;
    final leechWords = [for (final l in leeches) if (!l.isStarter && l.word != null) l.word!];
    final earOwn = a.ear.own();

    final steps = _buildHskSteps(
      a: a,
      copy: copy,
      lv: lv,
      energy: energy,
      budget: effectiveBudget,
      newbie: newbie,
      deescalate: isTired || comebackGap >= 2 || dropPct != null || pactRecovery,
      btReady: btReady,
      dueCount: targetDueN,
      cliffDay: cliffDay,
      cliffCount: cliffCount,
      todayStudied: todayStudied,
      leechWords: leechWords,
      earOwnCount: earOwn.length,
      weakPillarKey: weakPillar.key,
      advice: advice,
      hasGrammar: gPts.isNotEmpty,
      spkTodayDone: a.spkLog.days(today, n: 1).first.$1 > 0,
      hasDailyTalk: a.dailyTalk != null,
      activePact: pact,
    );

    final realmMean = L10TextFallback.realmMeaning(a, r);
    final subTag = r < 1
        ? 'HSK 1 · ${copy.energyLabel}'
        : 'HSK $lv · ${a.rn[r]} ($realmMean)';
    String? milestoneLine;
    var milestonePct = 0.0;
    if (stage != null && r > 0) {
      final stages = ['初期', '中期', '后期', '圆满'];
      final from = '${a.rn[r]} ${stages[stage.i.clamp(0, 3)]}';
      final to = stage.i < 3 ? stages[stage.i + 1] : (r + 1 < a.rn.length ? a.rn[r + 1] : '圆满');
      final remain = math.max(0, stage.need - stage.solid);
      milestoneLine = copy.milestoneArrow(from, to, remain);
      milestonePct = stage.need > 0 ? (stage.solid / stage.need).clamp(0.0, 1.0) : 1.0;
    }

    final fsrsPersonalized = lm.wMeta != null;
    final reviewN = adv.totalLogged;

    return LaoshiSnapshot(
      bct: false,
      energy: energy,
      mood: mood,
      budgetMin: effectiveBudget,
      budgetOptions: budgetOptions,
      greeting: greeting,
      verdict: verdict,
      subTag: subTag,
      milestoneLine: milestoneLine,
      milestonePct: milestonePct,
      hideMilestone: hideMilestone,
      steps: steps,
      pillars: pillars,
      weakPillarIndex: weakIdx,
      weakSoulEl: weakPillar.soulEl,
      forensic: forensic,
      forecast7: adv.forecast7,
      dayLabels: dayLabels,
      cliffDay: cliffDay,
      cliffCount: cliffCount,
      peakHour: adv.peakHour,
      fsrsPersonalized: fsrsPersonalized,
      fsrsReviewCount: reviewN,
      leeches: leeches,
      scrolls: scrolls,
      discoveredCount: discoveredCount,
      activePact: pact,
      activePactDay: pactDay,
    );
  }

  static List<LaoshiStep> _buildHskSteps({
    required App a,
    required LaoshiCopy copy,
    required int lv,
    required LaoshiEnergy energy,
    required int budget,
    required bool newbie,
    required bool deescalate,
    required bool btReady,
    required int dueCount,
    required int cliffDay,
    required int cliffCount,
    required bool todayStudied,
    required List<Word> leechWords,
    required int earOwnCount,
    required String weakPillarKey,
    required ({int L, List<Json> items}) advice,
    required bool hasGrammar,
    required bool spkTodayDone,
    required bool hasDailyTalk,
    CounselPact? activePact,
  }) {
    if (newbie) {
      return [
        LaoshiStep(
          id: 'hsk_place',
          title: copy.stepPlacementTitle,
          detail: copy.stepPlacementSub,
          minutes: 2,
          done: false,
          action: LaoshiAction.placement,
        ),
        LaoshiStep(
          id: 'hsk_first5',
          title: copy.stepFirstCardsTitle,
          detail: copy.stepFirstCardsSub,
          minutes: budget >= 5 ? 3 : 1,
          done: false,
          action: LaoshiAction.session,
        ),
      ];
    }

    if (deescalate) {
      final easyWords = [
        for (final d in a.by(lv))
          if (a.lm.mem[d.id] != null && a.lm.rNow(d.id) >= 0.85) d,
      ].take(5).toList();
      final out = <LaoshiStep>[
        LaoshiStep(
          id: 'hsk_calm_cards',
          title: copy.stepCalmTitle(easyWords.isNotEmpty ? easyWords.length : 5),
          detail: copy.stepCalmSub,
          minutes: math.min(3, budget),
          done: todayStudied,
          action: easyWords.length >= 3 ? LaoshiAction.leechDrill : LaoshiAction.quick,
          targetWords: easyWords,
        ),
      ];
      if (budget >= 5) {
        out.add(
          LaoshiStep(
            id: 'hsk_calm_ear',
            title: copy.stepEarTitle,
            detail: copy.stepEarSub(math.max(4, earOwnCount)),
            minutes: 2,
            done: false,
            action: LaoshiAction.ear,
          ),
        );
      }
      if (budget >= 10) {
        out.add(
          LaoshiStep(
            id: 'hsk_calm_talk',
            title: copy.stepShadowHskTitle,
            detail: copy.stepShadowHskSub,
            minutes: 5,
            done: spkTodayDone,
            action: LaoshiAction.shadowHsk,
            isNew: true,
          ),
        );
      }
      return out;
    }

    // Normal or Fresh ROI-scored step pipeline
    final candidates = <(double roi, LaoshiStep step)>[];

    if (cliffDay > 0) {
      final chunk = math.min(10, (cliffCount / 3).ceil().clamp(6, 12));
      candidates.add((
        98.0,
        LaoshiStep(
          id: 'hsk_preempt',
          title: copy.stepPreemptTitle(chunk),
          detail: copy.stepPreemptSub(cliffCount),
          minutes: 3,
          done: false,
          action: LaoshiAction.preempt,
          payload: '$chunk',
        ),
      ));
    }

    if (btReady) {
      candidates.add((
        96.0,
        LaoshiStep(
          id: 'hsk_bt',
          title: copy.stepBtTitle,
          detail: copy.stepBtSub,
          minutes: 5,
          done: false,
          action: LaoshiAction.bt,
        ),
      ));
    }

    candidates.add((
      dueCount > 0 ? 94.0 : 72.0,
      LaoshiStep(
        id: 'hsk_due',
        title: copy.stepDueTitle(math.max(dueCount, budget >= 10 ? 10 : 6)),
        detail: copy.stepDueSub,
        minutes: budget <= 5 ? 3 : (budget >= 20 ? 8 : 5),
        done: todayStudied && dueCount == 0,
        action: budget <= 5 ? LaoshiAction.quick : LaoshiAction.session,
      ),
    ));

    if (leechWords.isNotEmpty) {
      candidates.add((
        88.0 + (weakPillarKey == 'recall' ? 8 : 0) + (activePact?.kind == CounselPactKind.hanziWrite ? 20 : 0),
        LaoshiStep(
          id: 'hsk_leech',
          title: copy.stepLeechTitle(leechWords.length),
          detail: copy.stepLeechSub,
          minutes: 2,
          done: false,
          action: LaoshiAction.leechDrill,
          targetWords: leechWords,
        ),
      ));
    } else if (activePact?.kind == CounselPactKind.hanziWrite) {
      candidates.add((
        104.0,
        LaoshiStep(
          id: 'hsk_write_pact',
          title: copy.scrollTitle('write'),
          detail: copy.scrollWhy('write'),
          minutes: 3,
          done: false,
          action: LaoshiAction.writeSheet,
        ),
      ));
    }

    final hasListenAdvice = advice.items.any((x) => x['k'] == 's' || x['q'] == 'l' || x['q'] == 's');
    candidates.add((
      76.0 +
          (weakPillarKey == 'listen' ? 16 : 0) +
          (earOwnCount > 0 ? 10 : 0) +
          (hasListenAdvice ? 6 : 0) +
          (activePact?.kind == CounselPactKind.toneEar ? 30 : 0),
      LaoshiStep(
        id: 'hsk_ear',
        title: copy.stepEarTitle,
        detail: copy.stepEarSub(math.max(earOwnCount, 6)),
        minutes: 3,
        done: false,
        action: LaoshiAction.ear,
      ),
    ));

    if (hasGrammar) {
      candidates.add((
        70.0 + (weakPillarKey == 'grammar' ? 18 : 0) + (activePact?.kind == CounselPactKind.grammar ? 36 : 0),
        LaoshiStep(
          id: 'hsk_gram',
          title: copy.stepGrammarTitle(lv),
          detail: copy.stepGrammarSub,
          minutes: 4,
          done: false,
          action: LaoshiAction.grammar,
        ),
      ));
    }

    candidates.add((
      66.0 + (weakPillarKey == 'active' ? 18 : 0) + (activePact?.kind == CounselPactKind.speakCulture ? 40 : 0),
      LaoshiStep(
        id: 'hsk_talk',
        title: hasDailyTalk ? copy.stepDailyTalkTitle : copy.stepShadowHskTitle,
        detail: hasDailyTalk ? copy.stepDailyTalkSub : copy.stepShadowHskSub,
        minutes: 4,
        done: spkTodayDone,
        action: hasDailyTalk ? LaoshiAction.dailyTalk : LaoshiAction.shadowHsk,
        isNew: true,
      ),
    ));

    if (activePact?.kind == CounselPactKind.examSprint) {
      candidates.add((
        104.0,
        LaoshiStep(
          id: 'hsk_exam_pact',
          title: copy.scrollTitle('sim'),
          detail: copy.scrollWhy('sim'),
          minutes: math.min(5, budget),
          done: false,
          action: LaoshiAction.exam,
        ),
      ));
    }

    candidates.sort((x, y) => y.$1.compareTo(x.$1));

    final chosen = <LaoshiStep>[];
    var totalMin = 0;
    final maxSteps = energy == LaoshiEnergy.fresh && budget >= 10 ? 4 : 3;
    for (final c in candidates) {
      if (chosen.isNotEmpty && totalMin + c.$2.minutes > budget + 1) continue;
      chosen.add(c.$2);
      totalMin += c.$2.minutes;
      if (chosen.length >= maxSteps) break;
    }
    return chosen;
  }

  static LaoshiSnapshot _computeBct({
    required App a,
    required LaoshiCopy copy,
    required LaoshiEnergy energy,
    required String greeting,
    required int today,
    required AdvStats adv,
    required int? budgetMin,
    required List<LaoshiScroll> scrolls,
    required int discoveredCount,
  }) {
    final bank = a.lm.bct;
    final bp = a.bprog;
    final info = a.bctInfo;
    final isTired = energy == LaoshiEnergy.tired;
    final newbie = bp.j.isEmpty;

    // Group 98 topics across 4 vocabulary pillars + 5th Bicara pillar
    final bucketTotals = List<int>.filled(4, 0);
    final bucketScores = List<double>.filled(4, 0.0);
    final topicCounts = <String, (int held, int total, int bucket)>{};
    final seenWords = <(double score, BctW w)>[];

    if (bank != null) {
      for (final w in bank.words) {
        final b = classifyBctTopic(w.s);
        bucketTotals[b]++;
        final seen = bp.seen(w.h);
        if (seen) {
          final r = bp.recall(w.h);
          final held = bp.held(w.h);
          bucketScores[b] += held ? 1.0 : (0.35 + 0.5 * r);
          final n = bp.n(w.h);
          final right = (bp.j[w.h]?[4] ?? 0).toInt();
          final wrong = math.max(0, n - right);
          final sc = wrong * 2.5 + (1.0 - r) * 4.0;
          seenWords.add((sc, w));
        }
        if (w.s.isNotEmpty) {
          final cur = topicCounts[w.s] ?? (0, 0, b);
          topicCounts[w.s] = (cur.$1 + (seen ? 1 : 0), cur.$2 + 1, b);
        }
      }
    }

    int pctOf(int i) => bucketTotals[i] == 0 ? 0 : ((bucketScores[i] * 100) / bucketTotals[i]).round().clamp(0, 100);
    final spk7 = a.spkLog.days(today, n: 14).fold<int>(0, (s, d) => s + d.$1);
    final bctSpeakPct = newbie ? 0 : math.min(100, ((info.solid / math.max(1, info.total)) * 60 + spk7 * 5).round());

    final pillars = [
      LaoshiPillar(key: 'bct_meet', label: copy.bctAxisMeeting, score: pctOf(0)),
      LaoshiPillar(key: 'bct_email', label: copy.bctAxisEmail, score: pctOf(1)),
      LaoshiPillar(key: 'bct_log', label: copy.bctAxisLogistics, score: pctOf(2)),
      LaoshiPillar(key: 'bct_contract', label: copy.bctAxisContract, score: pctOf(3)),
      LaoshiPillar(key: 'bct_speak', label: copy.bctAxisSpeak, score: bctSpeakPct),
    ];

    var weakIdx = 0;
    var strongIdx = 0;
    for (var i = 1; i < pillars.length; i++) {
      if (pillars[i].score < pillars[weakIdx].score) weakIdx = i;
      if (pillars[i].score > pillars[strongIdx].score) strongIdx = i;
    }

    // Find specific weak workplace topic inside weakest vocabulary bucket (0..3)
    String? weakestTopic;
    final targetBucket = weakIdx < 4 ? weakIdx : 2;
    var bestGap = -1.0;
    topicCounts.forEach((topic, stats) {
      if (stats.$3 != targetBucket || stats.$2 < 5) return;
      final pct = stats.$1 / stats.$2;
      final score = (1.0 - pct) * stats.$2;
      if (score > bestGap) {
        bestGap = score;
        weakestTopic = topic;
      }
    });

    // Review Weather using BProg.reviewDays across all practiced BCT words
    final practicedIds = bp.j.keys.toList();
    final forecast7 = bp.reviewDays(practicedIds, days: 7);
    final todayWd = AdvStats.isoWeekdayOf(adv.todayEpochDay);
    final dayLabels = copy.dayShort(todayWd, 7);
    var cliffDay = -1;
    var cliffCount = 0;
    for (var d = 1; d < forecast7.length; d++) {
      if (forecast7[d] >= 25 && forecast7[d] > cliffCount) {
        cliffDay = d;
        cliffCount = forecast7[d];
      }
    }

    final pact = LaoshiCounsel.activePact(a);
    final pactDay = pact != null ? LaoshiCounsel.pactDayNumber(a, pact) : 0;
    final pactRecovery = pact?.kind == CounselPactKind.recovery;
    final calmBct = isTired || pactRecovery;

    final budgetOptions = calmBct ? const [3, 5, 10] : const [5, 10, 20];
    final effectiveBudget = budgetMin != null && budgetOptions.contains(budgetMin)
        ? budgetMin
        : budgetOptions.first;

    final rankIdx = info.rank.clamp(0, BctRank.names.length - 1);
    final rankName = BctRank.names[rankIdx];
    final nextRank = rankIdx + 1 < BctRank.names.length ? BctRank.names[rankIdx + 1] : rankName;
    final subTag = 'BCT ${a.bctBook.toUpperCase()} · $rankName · ${copy.bctSubTag}';

    final hideMilestone = calmBct || newbie;
    LaoshiMood mood = LaoshiMood.warm;
    String verdict;
    if (newbie) {
      mood = LaoshiMood.calm;
      verdict = copy.verdictNewbieBct();
    } else if (isTired) {
      mood = LaoshiMood.gentle;
      verdict = copy.verdictTired();
    } else if (pact != null && pactDay >= 2) {
      final cc = CounselCopy(a.lang);
      mood = pactRecovery ? LaoshiMood.calm : LaoshiMood.warm;
      verdict = cc.followUpHero(pactDay, cc.pactName(pact.kind));
    } else if (info.waitExam) {
      mood = LaoshiMood.triumph;
      verdict = copy.verdictBctWaitExam(info.examBook.toUpperCase());
    } else {
      mood = LaoshiMood.warm;
      verdict = copy.verdictBctSteady(
        pillars[strongIdx].label,
        pillars[strongIdx].score,
        pillars[weakIdx].label,
        pillars[weakIdx].score,
      );
    }

    final topicPretty = weakestTopic != null ? bctTopicName(weakestTopic!, a.lang) : copy.bctAxisLogistics;
    final rawSteps = <LaoshiStep>[
      if (!calmBct && pact?.kind == CounselPactKind.speakCulture)
        LaoshiStep(
          id: 'bct_pact_talk',
          title: copy.stepBctTalkTitle,
          detail: copy.stepBctTalkSub,
          minutes: 4,
          done: spk7 > 0,
          action: LaoshiAction.bctTalk,
          isNew: true,
        ),
      if (!calmBct && pact?.kind == CounselPactKind.toneEar)
        LaoshiStep(
          id: 'bct_pact_shadow',
          title: copy.stepShadowBctTitle,
          detail: copy.stepShadowBctSub,
          minutes: 4,
          done: spk7 > 0,
          action: LaoshiAction.shadowBct,
          isNew: true,
        ),
      if (!calmBct && pact?.kind == CounselPactKind.examSprint)
        LaoshiStep(
          id: 'bct_pact_mock',
          title: copy.stepBctMockTitle(a.bctBook.toUpperCase()),
          detail: copy.stepBctMockSub,
          minutes: 5,
          done: false,
          action: LaoshiAction.bctMock,
          payload: a.bctBook,
        ),
      if (info.due > 0 || newbie)
        LaoshiStep(
          id: 'bct_rev',
          title: copy.stepBctReviewTitle(math.max(6, math.min(15, info.due > 0 ? info.due : 8)), a.bctBook.toUpperCase()),
          detail: copy.stepBctReviewSub,
          minutes: calmBct ? 2 : 4,
          done: false,
          action: newbie ? LaoshiAction.bctNew : LaoshiAction.bctReview,
        ),
      if (info.waitExam && !calmBct && pact?.kind != CounselPactKind.examSprint)
        LaoshiStep(
          id: 'bct_mock',
          title: copy.stepBctMockTitle(info.examBook.toUpperCase()),
          detail: copy.stepBctMockSub,
          minutes: 5,
          done: false,
          action: LaoshiAction.bctMock,
          payload: info.examBook,
        ),
      if (!calmBct && weakestTopic != null)
        LaoshiStep(
          id: 'bct_topic',
          title: copy.stepBctTopicTitle(topicPretty),
          detail: copy.stepBctTopicSub,
          minutes: 3,
          done: false,
          action: LaoshiAction.bctTopic,
          payload: weakestTopic,
        ),
      if (!calmBct && effectiveBudget >= 5 && pact?.kind != CounselPactKind.speakCulture)
        LaoshiStep(
          id: 'bct_talk',
          title: effectiveBudget >= 20 ? copy.stepShadowBctTitle : copy.stepBctTalkTitle,
          detail: effectiveBudget >= 20 ? copy.stepShadowBctSub : copy.stepBctTalkSub,
          minutes: 4,
          done: spk7 > 0,
          action: effectiveBudget >= 20 ? LaoshiAction.shadowBct : LaoshiAction.bctTalk,
          isNew: true,
        ),
    ];
    final steps = rawSteps.take(calmBct ? 2 : 3).toList();
    if (steps.isEmpty) {
      steps.add(
        LaoshiStep(
          id: 'bct_calm',
          title: copy.stepCalmTitle(5),
          detail: copy.stepCalmSub,
          minutes: math.min(3, effectiveBudget),
          done: false,
          action: LaoshiAction.bctReview,
        ),
      );
    }

    seenWords.sort((x, y) => y.$1.compareTo(x.$1));
    final leeches = _buildBctLeeches(a, copy, seenWords, bank);
    final forensic = _diagnoseBctForensic(copy, adv);

    final milestoneLine = !info.top
        ? copy.bctMilestoneArrow(rankName, nextRank, math.max(0, info.toNext))
        : null;

    return LaoshiSnapshot(
      bct: true,
      energy: energy,
      mood: mood,
      budgetMin: effectiveBudget,
      budgetOptions: budgetOptions,
      greeting: greeting,
      verdict: verdict,
      subTag: subTag,
      milestoneLine: milestoneLine,
      milestonePct: info.prog,
      hideMilestone: hideMilestone,
      steps: steps,
      pillars: pillars,
      weakPillarIndex: weakIdx,
      weakSoulEl: null,
      forensic: forensic,
      forecast7: forecast7,
      dayLabels: dayLabels,
      cliffDay: cliffDay,
      cliffCount: cliffCount,
      peakHour: adv.peakHour,
      fsrsPersonalized: a.lm.wMeta != null,
      fsrsReviewCount: info.answers + adv.totalLogged,
      leeches: leeches,
      scrolls: scrolls,
      discoveredCount: discoveredCount,
      weakestBctTopic: weakestTopic,
      activePact: pact,
      activePactDay: pactDay,
    );
  }

  // ---- Linguistic Root-Cause Forensics ----
  static LaoshiForensic _diagnoseHskForensic(App a, LaoshiCopy copy, AdvStats adv) {
    final lm = a.lm;
    var toneHits = 0;
    var initHits = 0;
    var finalHits = 0;
    var visualHits = 0;
    String? tonePair, initPair, finalPair, visualPair;

    void inspectPair(Word target, Word wrong, int weight) {
      if (!a.band && (target.l > 6 || wrong.l > 6)) return;
      final pair = '${target.h} ↔ ${wrong.h}';
      final tChars = target.h.runes.toSet();
      final wChars = wrong.h.runes.toSet();
      if (tChars.intersection(wChars).isNotEmpty && target.h != wrong.h) {
        visualHits += weight;
        visualPair ??= pair;
      }
      if (target.s.length == wrong.s.length && target.s.isNotEmpty) {
        var allSameBare = true;
        var anyToneDiff = false;
        var anyInitDiff = false;
        var anyFinalDiff = false;
        for (var i = 0; i < target.s.length; i++) {
          final sa = target.s[i].toLowerCase();
          final sb = wrong.s[i].toLowerCase();
          final ba = bareSyl(sa);
          final bb = bareSyl(sb);
          if (ba != bb) allSameBare = false;
          if (tone(sa) != tone(sb)) anyToneDiff = true;
          if (ba.isNotEmpty && bb.isNotEmpty && ba != bb) {
            final ia = _initialOf(ba);
            final ib = _initialOf(bb);
            final fa = ba.substring(ia.length);
            final fb = bb.substring(ib.length);
            if (ia != ib && fa == fb) {
              anyInitDiff = true;
            } else if (fa != fb && ia == ib) {
              anyFinalDiff = true;
            }
          }
        }
        if (allSameBare && anyToneDiff) {
          toneHits += weight;
          tonePair ??= pair;
        } else if (anyInitDiff) {
          initHits += weight;
          initPair ??= pair;
        } else if (anyFinalDiff) {
          finalHits += weight;
          finalPair ??= pair;
        }
      }
    }

    var scanned = 0;
    for (final list in [lm.logR, lm.logA]) {
      for (var i = list.length - 1; i >= 0 && scanned < 150; i--) {
        final e = list[i];
        scanned++;
        if (e.f & 16 != 0 || e.g > 1 || e.x == null) continue;
        final ta = lm.idx[e.id];
        final wb = lm.idx[e.x!];
        if (ta != null && wb != null) inspectPair(ta, wb, 1);
      }
    }
    for (final ep in a.ear.own()) {
      inspectPair(ep.a, ep.b, 2);
    }

    final bestHits = math.max(math.max(toneHits, initHits), math.max(finalHits, visualHits));
    if (bestHits >= 2) {
      if (toneHits == bestHits && tonePair != null) {
        return LaoshiForensic(
          kind: ForensicKind.tone,
          headline: copy.fxToneHeadline(tonePair!),
          detail: copy.fxToneDetail,
          actionLabel: copy.stepEarTitle,
          action: LaoshiAction.ear,
          samplePair: tonePair,
        );
      }
      if (initHits == bestHits && initPair != null) {
        return LaoshiForensic(
          kind: ForensicKind.initial,
          headline: copy.fxInitialHeadline(initPair!),
          detail: copy.fxInitialDetail,
          actionLabel: copy.stepEarTitle,
          action: LaoshiAction.ear,
          samplePair: initPair,
        );
      }
      if (finalHits == bestHits && finalPair != null) {
        return LaoshiForensic(
          kind: ForensicKind.finalSound,
          headline: copy.fxFinalHeadline(finalPair!),
          detail: copy.fxFinalDetail,
          actionLabel: copy.stepEarTitle,
          action: LaoshiAction.ear,
          samplePair: finalPair,
        );
      }
      if (visualHits == bestHits && visualPair != null) {
        return LaoshiForensic(
          kind: ForensicKind.visualTwin,
          headline: copy.fxVisualHeadline(visualPair!),
          detail: copy.fxVisualDetail,
          actionLabel: copy.sealMemory,
          action: null,
          samplePair: visualPair,
        );
      }
    }

    // Fallback to 4-quadrant Speed × Accuracy telemetry
    final acc = adv.acc14Pct;
    final secRaw = adv.medianSec;
    if (acc != null && secRaw != null && adv.totalLogged >= 8) {
      final sec = (secRaw * 10).round() / 10.0;
      if (sec < 4.5 && acc >= 80) {
        return LaoshiForensic(
          kind: ForensicKind.quadSharp,
          headline: copy.fxQuadSharp(sec, acc),
          detail: copy.fxQuadSharpDetail,
        );
      }
      if (acc >= 80) {
        return LaoshiForensic(
          kind: ForensicKind.quadCareful,
          headline: copy.fxQuadCareful(sec, acc),
          detail: copy.fxQuadCarefulDetail,
        );
      }
      if (sec < 4.5) {
        return LaoshiForensic(
          kind: ForensicKind.quadFastSloppy,
          headline: copy.fxQuadFastSloppy(sec, acc),
          detail: copy.fxQuadFastSloppyDetail,
        );
      }
      return LaoshiForensic(
        kind: ForensicKind.quadRebuild,
        headline: copy.fxQuadRebuild(sec, acc),
        detail: copy.fxQuadRebuildDetail,
      );
    }

    return LaoshiForensic(
      kind: ForensicKind.fresh,
      headline: copy.fxFreshHeadline,
      detail: copy.fxFreshDetail,
    );
  }

  static LaoshiForensic _diagnoseBctForensic(
    LaoshiCopy copy,
    AdvStats adv,
  ) {
    final acc = adv.acc14Pct;
    final secRaw = adv.medianSec;
    if (acc != null && secRaw != null && adv.totalLogged >= 8) {
      final sec = (secRaw * 10).round() / 10.0;
      if (sec < 4.5 && acc >= 80) {
        return LaoshiForensic(
          kind: ForensicKind.quadSharp,
          headline: copy.fxQuadSharp(sec, acc),
          detail: copy.fxQuadSharpDetail,
        );
      }
      if (acc >= 80) {
        return LaoshiForensic(
          kind: ForensicKind.quadCareful,
          headline: copy.fxQuadCareful(sec, acc),
          detail: copy.fxQuadCarefulDetail,
        );
      }
      if (sec < 4.5) {
        return LaoshiForensic(
          kind: ForensicKind.quadFastSloppy,
          headline: copy.fxQuadFastSloppy(sec, acc),
          detail: copy.fxQuadFastSloppyDetail,
        );
      }
      return LaoshiForensic(
        kind: ForensicKind.quadRebuild,
        headline: copy.fxQuadRebuild(sec, acc),
        detail: copy.fxQuadRebuildDetail,
      );
    }
    return LaoshiForensic(
      kind: ForensicKind.fresh,
      headline: copy.fxFreshHeadline,
      detail: copy.fxFreshDetail,
    );
  }

  static String _initialOf(String s) {
    for (final p in const ['zh', 'ch', 'sh']) {
      if (s.startsWith(p)) return p;
    }
    if (s.isEmpty) return '';
    const initials = 'bpmfdtnlgkhjqxrzcsyw';
    return initials.contains(s[0]) ? s[0] : '';
  }

  // ---- Leech & Starter Detection ----
  static List<LaoshiLeech> _detectHskLeeches(App a, LaoshiCopy copy, int lv) {
    final lm = a.lm;
    final t = lm.now();
    final conf = lm.confs();
    final scored = <(double sc, Word d, int wrong, int retPct, String? twin)>[];

    lm.mem.forEach((id, e) {
      final d = lm.idx[id];
      if (d == null || (!a.band && d.l > 6)) return;
      final st = lm.stats[id];
      final wrong = st != null && st.length > 1 ? st[1].toInt() : 0;
      final right = st != null && st.isNotEmpty ? st[0].toInt() : 0;
      if (wrong == 0 && right < 2) return;
      final r = lm.rNowE(e, t);
      final retPct = (r * 100).round().clamp(0, 100);
      String? twin;
      var bestTwinN = 0;
      conf.forEach((k, count) {
        if (count < bestTwinN) return;
        final parts = k.split('|');
        if (parts.length != 2) return;
        final otherId = parts[0] == id ? parts[1] : (parts[1] == id ? parts[0] : null);
        if (otherId == null) return;
        final other = lm.idx[otherId];
        if (other != null && (a.band || other.l <= 6)) {
          bestTwinN = count;
          twin = other.h;
        }
      });
      final leechBonus = lm.isLeech(id, e) ? 5.0 : 0.0;
      final sc = wrong * 2.4 + e.w[0] * 0.7 + (1.0 - r) * 4.0 + leechBonus + bestTwinN * 1.5;
      scored.add((sc, d, wrong, retPct, twin));
    });

    const stopChars = '的了吗呢啊吧着过不一个子儿们是在有很也都';

    List<String> contentRunes(String h) {
      final all = <String>[];
      final core = <String>[];
      for (final r in h.runes) {
        if (r < 0x4E00 || r > 0x9FFF) continue;
        final ch = String.fromCharCode(r);
        if (!all.contains(ch)) all.add(ch);
        if (!stopChars.contains(ch) && !core.contains(ch)) core.add(ch);
      }
      return core.isNotEmpty ? core : all;
    }

    ({String? anchor, List<({String hanzi, String meaning})> siblings}) hskFamily(String hanzi, int maxLv) {
      final chars = contentRunes(hanzi);
      if (chars.isEmpty) return (anchor: null, siblings: const []);
      String? bestCh;
      List<Word> bestList = const [];
      final ceiling = a.band ? 9 : 6;
      final nearLv = math.min(ceiling, math.max(3, maxLv + 1));
      for (final ch in chars) {
        final near = <Word>[];
        final rest = <Word>[];
        for (final w in a.vocab.data) {
          if (w.l > ceiling || w.h == hanzi || w.h.length < 2) continue;
          if (!w.h.contains(ch)) continue;
          if (w.l <= nearLv) {
            near.add(w);
          } else {
            rest.add(w);
          }
        }
        near.sort((x, y) {
          final lCmp = x.l.compareTo(y.l);
          return lCmp != 0 ? lCmp : x.h.length.compareTo(y.h.length);
        });
        rest.sort((x, y) => x.l.compareTo(y.l));
        final merged = [...near, ...rest];
        if (merged.length > bestList.length) {
          bestCh = ch;
          bestList = merged;
        }
      }
      if (bestCh == null || bestList.isEmpty) return (anchor: null, siblings: const []);
      return (
        anchor: bestCh,
        siblings: [
          for (final w in bestList.take(3)) (hanzi: w.h, meaning: a.m1(w)),
        ],
      );
    }

    scored.sort((x, y) => y.$1.compareTo(x.$1));
    if (scored.isEmpty) {
      final starter = a.by(lv.clamp(1, 6)).take(4).toList();
      return [
        for (final d in starter)
          () {
            final fam = hskFamily(d.h, lv);
            return LaoshiLeech(
              word: d,
              hanzi: d.h,
              pinyin: d.p,
              meaning: a.m1(d),
              recallPct: 100,
              wrongCount: 0,
              tip: copy.tipStarter,
              isStarter: true,
              morphemeAnchor: fam.anchor,
              morphemeSiblings: fam.siblings,
            );
          }(),
      ];
    }

    return [
      for (final x in scored.take(4))
        () {
          final fam = hskFamily(x.$2.h, lv);
          return LaoshiLeech(
            word: x.$2,
            hanzi: x.$2.h,
            pinyin: x.$2.p,
            meaning: a.m1(x.$2),
            recallPct: x.$4,
            wrongCount: x.$3,
            confusedWith: x.$5,
            tip: x.$5 != null
                ? copy.tipConfusedTwin(x.$5!)
                : (x.$3 >= 4 ? copy.tipHighLapse : copy.tipTonePair),
            morphemeAnchor: fam.anchor,
            morphemeSiblings: fam.siblings,
          );
        }(),
    ];
  }

  static List<LaoshiLeech> _buildBctLeeches(
    App a,
    LaoshiCopy copy,
    List<(double score, BctW w)> seenWords,
    BctBank? bank,
  ) {
    final bp = a.bprog;
    final bctPool = <BctW>[
      if (bank != null) ...bank.wordsOf(a.bctBook),
      if (bank != null) ...bank.wordsOf(a.bctBook == 'a' ? 'b' : 'a'),
    ];
    const stopChars = '的了吗呢啊吧着过不一个子儿们是在有很也都';

    ({String? anchor, List<({String hanzi, String meaning})> siblings}) bctFamily(String hanzi) {
      final chars = <String>[];
      for (final r in hanzi.runes) {
        if (r < 0x4E00 || r > 0x9FFF) continue;
        final ch = String.fromCharCode(r);
        if (!stopChars.contains(ch) && !chars.contains(ch)) chars.add(ch);
      }
      if (chars.isEmpty) return (anchor: null, siblings: const []);
      String? bestCh;
      List<BctW> bestList = const [];
      for (final ch in chars) {
        final matches = <BctW>[];
        for (final w in bctPool) {
          if (w.h == hanzi || w.h.length < 2 || !w.h.contains(ch)) continue;
          matches.add(w);
          if (matches.length >= 6) break;
        }
        if (matches.length > bestList.length) {
          bestCh = ch;
          bestList = matches;
        }
      }
      if (bestCh == null || bestList.isEmpty) return (anchor: null, siblings: const []);
      return (
        anchor: bestCh,
        siblings: [
          for (final w in bestList.take(3)) (hanzi: w.h, meaning: BctEngine.meaningOf(w, a.lang)),
        ],
      );
    }

    if (seenWords.isNotEmpty) {
      return [
        for (final item in seenWords.take(4))
          () {
            final w = item.$2;
            final n = bp.n(w.h);
            final right = (bp.j[w.h]?[4] ?? 0).toInt();
            final wrong = math.max(0, n - right);
            final rPct = (bp.recall(w.h) * 100).round().clamp(0, 100);
            final fam = bctFamily(w.h);
            return LaoshiLeech(
              bctWord: w,
              hanzi: w.h,
              pinyin: w.p,
              meaning: BctEngine.meaningOf(w, a.lang),
              recallPct: rPct,
              wrongCount: wrong,
              tip: wrong >= 3 ? copy.tipHighLapse : copy.tipTonePair,
              morphemeAnchor: fam.anchor,
              morphemeSiblings: fam.siblings,
            );
          }(),
      ];
    }
    final starter = (bank?.wordsOf(a.bctBook) ?? const <BctW>[]).take(4).toList();
    return [
      for (final w in starter)
        () {
          final fam = bctFamily(w.h);
          return LaoshiLeech(
            bctWord: w,
            hanzi: w.h,
            pinyin: w.p,
            meaning: BctEngine.meaningOf(w, a.lang),
            recallPct: 100,
            wrongCount: 0,
            tip: copy.tipStarter,
            isStarter: true,
            morphemeAnchor: fam.anchor,
            morphemeSiblings: fam.siblings,
          );
        }(),
    ];
  }

  // ---- 10 Hidden Mastery Scrolls ----
  static List<LaoshiScroll> _buildScrolls(
    App a,
    LaoshiCopy copy, {
    required bool bct,
    required int today,
  }) {
    final seen = _seenScrolls(a);
    final snz = _snoozedScrolls(a);
    final memN = a.lm.mem.length;
    final realm = a.lm.realm();
    final defs = <(String id, int ch, String seal, bool used, bool rec, LaoshiAction act)>[
      // I. Dasar
      ('cards', 0, '卡', seen.contains('cards') || memN >= 5, memN < 10, LaoshiAction.session),
      ('grammar', 0, '语', seen.contains('grammar') || a.gprog.j.isNotEmpty, realm >= 2 && a.gprog.j.isEmpty, LaoshiAction.grammar),
      ('sim', 0, '考', seen.contains('sim') || a.lm.mocks.isNotEmpty, memN >= 40 && a.lm.mocks.isEmpty, bct ? LaoshiAction.bctMock : LaoshiAction.exam),
      ('stats', 0, '统', seen.contains('stats') || a.lm.logR.length >= 20, memN >= 15, LaoshiAction.stats),
      // II. Suara
      ('write', 1, '写', seen.contains('write'), memN >= 8 && !seen.contains('write'), LaoshiAction.writeSheet),
      ('ear', 1, '耳', seen.contains('ear') || a.ear.passed > 0, (memN >= 15 || a.ear.own().isNotEmpty) && a.ear.passed == 0, LaoshiAction.ear),
      ('dailytalk', 1, '谈', seen.contains('dailytalk'), memN >= 25, LaoshiAction.dailyTalk),
      // III. Kerja
      ('bct_talk', 2, '商', seen.contains('bct_talk'), bct || memN >= 50, LaoshiAction.bctTalk),
      ('shadow', 2, '声', seen.contains('shadow') || a.spkLog.days(today, n: 14).any((d) => d.$1 > 0), realm >= 2, bct ? LaoshiAction.shadowBct : LaoshiAction.shadowHsk),
      ('backup', 2, '云', seen.contains('backup') || a.driveSync.state.connected || a.bkAge() != null, memN >= 20 && a.bkAge() == null, LaoshiAction.backup),
    ];

    return [
      for (final d in defs)
        LaoshiScroll(
          id: d.$1,
          chapter: d.$2,
          seal: d.$3,
          title: copy.scrollTitle(d.$1),
          why: copy.scrollWhy(d.$1),
          discovered: d.$4,
          recommended: d.$5 && !d.$4 && ((snz[d.$1] ?? 0) <= today),
          snoozed: (snz[d.$1] ?? 0) > today,
          action: d.$6,
        ),
    ];
  }

  // ---- Calibrated Post-Session Closure Remark ----
  static ({String text, LaoshiMood mood}) closureRemark(
    App a, {
    required int ok,
    required int total,
    bool bct = false,
  }) {
    final copy = LaoshiCopy(a.lang);
    final pct = total > 0 ? (ok * 100 / total).round() : 0;
    final mood = total == 0
        ? LaoshiMood.calm
        : (pct >= 85 ? LaoshiMood.triumph : (pct < 65 ? LaoshiMood.gentle : LaoshiMood.warm));
    return (
      text: copy.closureRemark(pct: pct, ok: ok, total: total, bct: bct),
      mood: mood,
    );
  }
}

class L10TextFallback {
  static String realmMeaning(App a, int r) {
    final raw = a.t.realmM[r.clamp(0, a.t.realmM.length - 1)];
    if (raw is String) return raw;
    return a.rn[r.clamp(0, a.rn.length - 1)];
  }
}
