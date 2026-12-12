/// The app's state and its services, in one place. Widgets listen to [app] and rebuild when it changes.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../data/bct.dart';
import '../data/pinyin.dart' show tone, ttsSegments;
import '../data/seal.dart';
import '../data/store.dart';
import '../data/strokes.dart';
import '../data/words.dart';
import '../engine/fsrs.dart' as fsrs;
import '../engine/js.dart';
import '../engine/learn.dart';
import '../engine/model.dart' show Item;
import '../i18n/l10.dart';
import 'bct_prog.dart';
import 'bct_rank.dart';
import 'daily_talk.dart';
import 'lesson/data.dart' show LessonBook;
import 'me.dart';
import 'voice_pack.dart';
import 'drive_sync.dart';
import 'ear.dart';
import 'grammar.dart';
import 'hskk.dart';
import 'mastery.dart';
import 'native.dart';
import 'rewards.dart';
import 'runner.dart';
import 'speaking_i18n.dart';
import 'speech.dart';
import 'stats_analytics.dart';
import 'wrap.dart';
import 'talk/model.dart';
import 'talk/nlu.dart';
import 'talk/sound.g.dart';

late App app;

/// screens: home, list, card, quiz, session, placement, bt, stats, soul, hskk (speaking), exam (every test), hkrun
/// (an HSKK practice or mock test: no tab bar)
const focusScreens = ['list', 'card', 'quiz', 'session', 'placement', 'bt'];
const themes = ['auto', 'light', 'sore', 'dark', 'giok', 'giokm', 'black'];
const fxModes = ['auto', 'low', 'full'];
// 'auto' (guided) was dropped (Josh, Oct 2026): a saved 'auto' falls back to Recognise
// a saved 'exam' (the quick exam, removed) and 'u' (speaking, moved to the HSKK tab in v1.4) fall back to 'm'
/// the practice question types of the Quiz. The HSK simulation is not one of them: it is started from the Tests tab
/// ([App.mockMode]), so a saved 'mock' from an earlier version falls back to the default
const qTypes = ['m', 'f', 's', 'l', 'c', 't'];
const ttsRates = [0.7, 0.9, 1.05];

class App extends ChangeNotifier {
  final Store store;
  final Vocab vocab;
  late LM lm;
  final Map<String, L10> texts;
  final AssetBundle bundle;
  String langPref;
  String lang;

  App._(this.store, this.vocab, this.texts, this.bundle, this.langPref, this.lang);

  L10 get t => texts[lang]!;

  // ---------------------------------------------------------------- start
  /// Opens the store (moving v1.x progress over on the first start), loads the words and the text, opens the
  /// sealed part when its time has come, and starts the engine.
  static Future<App> boot({
    KvBackend? backend,
    Map<String, String>? legacy,
    AssetBundle? assets,
    JsRandom? random,
    int Function()? clock,
    int? tzOffset,
    String? sysLang,
    bool lazyExtras = false,
  }) async {
    final bundle = assets ?? rootBundle;
    KvBackend be;
    if (backend != null) {
      be = backend;
    } else {
      final dir = await Native.I.filesDir();
      be = dir != null ? FileBackend(Directory('$dir/store')) : MemoryBackend();
    }
    final store = Store(be);
    // v2.0.8: when the progress folder cannot be read, the app still opens, in memory only (nothing is written, so
    // the progress on the phone is never replaced by an empty start), and says so once it is up
    Map<String, String> saved;
    var unreadable = false;
    try {
      saved = be.loadAll();
    } catch (_) {
      saved = {};
      unreadable = true;
    }
    var leg = legacy;
    // v1.x's progress moves once. When reading it failed (not "nothing there"), the next starts try again, and it
    // still wins as long as hardly anything was practised in between.
    final retry = saved['xc_legacy'] == '1';
    var adopt = false;
    if (!unreadable && leg == null && backend == null && (!saved.containsKey('xc_schema') || retry)) {
      leg = await Native.I.legacy();
      if (leg != null && leg.containsKey('!')) {
        leg = null;
        be.write({'xc_legacy': '1'});
      } else if (retry) {
        be.write({'xc_legacy': null});
        adopt = leg != null && _practised(saved['mm_stats']) < 30;
        if (!adopt) leg = null;
      }
    }
    store.open(legacy: leg, adopt: adopt, preloaded: saved);
    if (unreadable) store.mode = 'memory';
    // v2.0.7: the big progress values (answer log, word memories) are parsed in the background while the word list
    // loads, not on the screen's thread when the engine starts
    final preFut = store.predecode(const ['xc_logA', 'xc_log', 'xc_mem', 'mm_stats']);

    final pref0 = store.get('mm_lang', 'auto');
    final pref = pref0 is String && (pref0 == 'auto' || langs.contains(pref0)) ? pref0 : 'auto';
    final lang = pref == 'auto' ? (sysLang ?? _sysLang()) : pref;
    final uiRaw = store.get('hsk16_ui', {});
    final startInBct = uiRaw is Map && uiRaw['sm'] == 'bct';

    // Load i18n bundles, core vocab, active language meanings concurrently; parse heavy JSON off UI isolate.
    // the interface texts of all four languages (the language list shows each one's own name): parsed together on a
    // background isolate (v2.0.7)
    final i18nFut = Future.wait([for (final l in langs) bundle.loadString('assets/i18n/$l.json')]).then(
      (raw) => Isolate.run(() => [for (final s in raw) json.decode(s) as Map]),
    );
    final coreFut = bundle.loadString('assets/data/core.json').then((s) => Isolate.run(() => json.decode(s) as Map));
    final langFut = bundle.loadString('assets/data/$lang.json').then((s) => Isolate.run(() => json.decode(s) as Map));
    final bctFut = (!lazyExtras || startInBct)
        ? BctBank.load(bundle).then<BctBank?>((v) => v, onError: (_) => null)
        : Future<BctBank?>.value(null);
    final results = await Future.wait([
      i18nFut,
      coreFut,
      langFut,
      bctFut,
    ]);
    final i18nMaps = results[0] as List<Map>;
    final texts = <String, L10>{
      for (var i = 0; i < langs.length; i++) langs[i]: L10(langs[i], i18nMaps[i].cast<String, dynamic>()),
    };

    final core = results[1] as Map;
    final wc = WordCols((core['cols'] as List).cast<String>());
    final words = [for (final r in core['rows'] as List) Word.rowIndexed(wc, r as List)];
    _applyLangMap(words, lang, results[2] as Map);
    final vocab = Vocab(words, lang: lang);
    vocab.loaded.add(lang);
    vocab.buildKeys();

    final lv = store.get('xc_lvl', null);
    final gate = lv is Map && jsTruthy(lv['gate']);
    final a = App._(store, vocab, texts, bundle, pref, lang);
    VoicePack.gender = () => Me.filler(a).g; // the flatmate (室友) is heard with 你's gender
    if (gate) await a._openBand();
    await preFut;
    store.migrate({...vocab.data.map((d) => d.id), ...a._bandIdsCache});
    a.lm = LM(store, vocab, random: random, clock: clock, tzOffset: tzOffset);
    a.lm.bct = results[3] as BctBank?;
    await a._initGram(lazy: lazyExtras);
    await a._init();
    if (lazyExtras) {
      unawaited(a.ensureGram());
      if (a.lm.bct == null) unawaited(a.ensureBct());
    }
    return a;
  }

  static int _practised(String? statsJson) {
    try {
      final m = json.decode(statsJson ?? '{}') as Map;
      return m.values.where((e) => e is List && e.length > 1 && (e[0] as num) + (e[1] as num) > 0).length;
    } catch (_) {
      return 0;
    }
  }

  static String _sysLang([List<String>? list]) {
    for (final n in list ?? Native.I.sysLangs()) {
      final c = n.toLowerCase().length >= 2 ? n.toLowerCase().substring(0, 2) : n.toLowerCase();
      if (c == 'id' || c == 'in' || c == 'ms') return 'id';
      if (c == 'en' || c == 'th' || c == 'vi') return c;
    }
    return 'en';
  }

  String sysLang() => _sysLang();

  static void _applyLangMap(List<Word> words, String l, Map j) {
    final rows = j['rows'] as List;
    if (rows.length != words.length) throw StateError('$l does not match the word list');
    for (var i = 0; i < rows.length; i++) {
      words[i].m[l] = rows[i][0] as String;
      words[i].t[l] = rows[i][1] as String;
    }
  }

  static Future<void> _addLang(AssetBundle b, List<Word> words, String l, String part) async {
    Map j;
    if (part.isEmpty) {
      j = json.decode(await b.loadString('assets/data/$l.json')) as Map;
    } else {
      j = unseal((await b.load('assets/data/s-$l.bin')).buffer.asUint8List(), 's-$l.bin', _hsk6) as Map;
    }
    _applyLangMap(words, l, j);
  }

  static String _hsk6 = '';

  // ---------------------------------------------------------------- the sealed part (the levels past the gate)
  bool get band => vocab.band;
  List<Word> _bandWords = [];
  Set<String> _bandIdsCache = {};
  Map<String, dynamic> sealedX = {};

  Future<void> _openBand() async {
    if (vocab.band) return;
    _hsk6 = vocab.data.where((d) => d.l == 6).map((d) => d.h).join();
    final pk = unseal((await bundle.load('assets/data/s0.bin')).buffer.asUint8List(), 's0.bin', _hsk6) as Map;
    final c = pk['core'] as Map;
    final wc = WordCols((c['cols'] as List).cast<String>());
    _bandWords = [for (final r in c['rows'] as List) Word.rowIndexed(wc, r as List)];
    for (final l in vocab.loaded) {
      await _addLang(bundle, _bandWords, l, '-b');
    }
    sealedX = (pk['x'] as Map).cast<String, dynamic>();
    final i18n = (sealedX['i18n'] as Map).cast<String, dynamic>();
    for (final l in langs) {
      texts[l]!.addSealed((i18n[l] as Map?)?.cast<String, dynamic>());
    }
    rn.addAll((sealedX['rn'] as List).cast<String>());
    rpy.addAll((sealedX['rpy'] as List).cast<String>());
    rs.addAll((sealedX['rs'] as List).cast<String>());
    vocab.add(_bandWords);
    vocab.band = true;
    _bandIdsCache = _bandWords.map((d) => d.id).toSet();
  }

  // ---------------------------------------------------------------- Hanzi strokes (lazy)
  StrokeBank? _strokes;
  Future<StrokeBank>? _strokesFut;
  StrokeBank? get strokes => _strokes;

  Future<StrokeBank> loadStrokes() {
    if (_strokes != null) return Future.value(_strokes!);
    return _strokesFut ??= StrokeBank.load(
      bundle,
      includeSealed: vocab.band,
      hsk6: _hsk6,
    ).then((b) {
      _strokes = b;
      return b;
    });
  }

  /// the gate opened (a breakthrough to 飞升): the sealed words join every index
  Future<void> openBand() async {
    if (vocab.band) return;
    await _openBand();
    _sounds = null;
    lm.bandAdded();
    gram?.addBand(sealedX['gram'] as List?, vocab);
    if (_strokes != null && _hsk6.isNotEmpty) {
      await _strokes!.loadSealed(bundle, _hsk6);
    }
    notifyListeners();
  }

  /// the ids of the sealed words, without adding them (checking a backup code from a learner past the gate)
  Future<Set<String>> bandIds() async {
    if (_bandIdsCache.isNotEmpty) return _bandIdsCache;
    final h6 = vocab.data.where((d) => d.l == 6).map((d) => d.h).join();
    final pk = unseal((await bundle.load('assets/data/s0.bin')).buffer.asUint8List(), 's0.bin', h6) as Map;
    final c = pk['core'] as Map;
    final cols = (c['cols'] as List).cast<String>();
    final li = cols.indexOf('l'), hi = cols.indexOf('h');
    return {for (final r in c['rows'] as List) '${r[li]}:${r[hi]}'};
  }

  // ---------------------------------------------------------------- realms (境界)
  /// 0 凡人 not tested · 1–6 studying HSK 1–6 · 7 飞升. What lies beyond comes from the sealed part.
  final List<String> rn = ['凡人', '炼气', '筑基', '金丹', '元婴', '化神', '渡劫', '飞升'];
  final List<String> rpy = ['fánrén', 'liànqì', 'zhùjī', 'jīndān', 'yuányīng', 'huàshén', 'dùjié', 'fēishēng'];
  final List<String> rs = ['凡', '炼', '筑', '金', '元', '化', '渡', '飞'];
  static const sn = ['初期', '中期', '后期', '圆满'];
  static const spy = ['chūqī', 'zhōngqī', 'hòuqī', 'yuánmǎn'];
  int get topR => band ? 10 : 7;
  int realmLv(int r) => math.max(1, math.min(band ? 9 : 6, r));

  /// the stage of realm r (the base level for 凡人), shared by Home, the widget and the realm sheet
  Stage? realmStage(int r) => memo('stage@$r', () => lm.stage(r < 1 ? lm.baseLevel() : r));
  int realmPct(int r) {
    final st = realmStage(r);
    return st != null ? (math.min(1, st.share / 0.8) * 100).round() : 0;
  }

  String realmHSK(int r) => r < 1 ? '' : (lm.isFinal(r) ? 'HSK ${realmLv(r)} ✓' : 'HSK $r');

  /// weekdays Monday first (0 = Sunday, as JS getDay); names in the study language (4 Jan 2026 was a Sunday)
  static const wk = [1, 2, 3, 4, 5, 6, 0];
  String wkName(int w, {bool long = false}) {
    _ensureFmt();
    return (long ? _dfEEEE : _dfE).format(DateTime(2026, 1, 4 + w));
  }

  // ---------------------------------------------------------------- the screen state (state.js)
  int level = 1;
  Map<int, int> unitBy = {for (var l = 1; l <= 9; l++) l: 0}; // v14 · hidup: the list opens on every unit
  String q = '';
  int shown = 60;
  bool hide = false, weak = false;
  String screen = 'home';
  String prevScreen = 'home';
  String qType = 'm';

  /// v14 · hidup (Josh: "people want it instant and measured"): Quiz and Cards start at once on every unit of the
  /// level; the 'Atur' sheet can narrow them to one unit and change the round's size (hsk16_ui qsc / qn / cn)
  int qUnit = 0;
  int qN = 10, cN = 15;
  static const qSizes = [5, 10, 20], cSizes = [10, 15, 25];

  /// the words a Quiz or Cards round is drawn from
  List<Word> runPool() {
    if (qUnit != 0) {
      final u = by(level).where((d) => d.u == qUnit).toList();
      if (u.isNotEmpty) return u;
    }
    return by(level);
  }

  void setRun({int? unit, int? n, int? c, String? type}) {
    if (unit != null) qUnit = unit;
    if (n != null && qSizes.contains(n)) qN = n;
    if (c != null && cSizes.contains(c)) cN = c;
    if (type != null && qTypes.contains(type)) qType = type;
    saveUI();
    runner.reset();
    notifyListeners();
  }

  /// the Quiz screen shows the HSK simulation (started from the Tests tab); not saved, and off again on any other screen
  bool mockMode = false;
  bool mockShort = false; // the HSK simulation: the short paper
  String mockBook = ''; // '' = the HSK simulation, 'a' / 'b' = a BCT-style practice paper (not saved)
  String mockPick = ''; // the level / paper picker before a simulation: '' = none, 'hsk' or 'bct' (not saved)
  String? mockSec; // BCT practice: only this section (listen / read / write), null = the whole paper
  String spk = 'n'; // speaking practice: e easy, n normal, h hard
  int hkLv = 1; // HSKK: the level last chosen (1 Dasar, 2 Menengah, 3 Lanjutan)
  String study = 'hsk'; // the study path chosen on Home: 'hsk' or 'bct' (v1.12, Josh: one switch for the whole app)
  bool get bctMode => study == 'bct';
  /// the BCT rank and numbers (own statistics, apart from the HSK realm)
  BctRankInfo get bctInfo => memo('bctinfo', () => bctRankInfo(bprog, lm.bct, lm.mocks));
  String gramBook = 'h3'; // the grammar book shown: h3 HSK 3.0, h2 HSK 2.0, bct, yct (v1.8)
  double ttsRate = 0.9; // preferred Mandarin TTS speed (0.7 / 0.9 / 1.05)
  String? ttsVoice; // preferred Mandarin voice id (null = built-in neural default or system best)
  /// the man's voice in the simulations' recordings: 'auto' (a second offline voice as good as the main one, if the
  /// phone has one), 'same' (one voice for both) or a voice name; the woman speaks with the main voice. Pitch is
  /// never shifted: a shifted voice sounds robotic (Josh, alpha-69)
  String ttsVoiceM = 'auto';
  bool sfx = true; // crisp offline UI sound cues (jade/wood tones; toggleable in Settings)
  String theme = 'auto';
  String fxPref = 'full'; // Josh: glassy by default; auto and low stay in Settings
  String hx = 'full'; // v14 · sutra: haptics full / soft / off (hsk16_ui 'hx')
  bool fxDown = false; // the frame watcher stepped down once (xc_fxd)
  Map<String, dynamic> note = {};

  /// the real BCT exam (Dec 2026, Josh): {lv: 101 (A) | 102 (B), date: 'YYYY-MM-DD', res: 1 passed / 0 not yet / -1
  /// skipped}; kept in hsk16_ui 'bx' and the backup's ui. It only counts down (Ujian BCT) and asks the result after
  /// the date: the HSK plan stays the goal's.
  Map<String, dynamic>? bctExam;
  static Map<String, dynamic>? checkBctExam(Object? o) {
    if (o is! Map) return null;
    final lv = o['lv'], d = o['date'], r = o['res'];
    if (lv != 101 && lv != 102) return null;
    if (d is! String || !RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(d)) return null;
    return {'lv': lv, 'date': d, if (r == 1 || r == 0 || r == -1) 'res': r};
  }

  void setBctExam(Map<String, dynamic>? x) {
    bctExam = checkBctExam(x);
    saveUI();
    changed();
  }

  int get unit => unitBy[level] ?? 0;
  void saveUI() => store.set('hsk16_ui', {
    'level': level,
    'unitBy': {for (final e in unitBy.entries) '${e.key}': e.value},
    'qt': qType,
    if (qUnit != 0) 'qsc': qUnit,
    if (qN != 10) 'qn': qN,
    if (cN != 15) 'cn': cN,
    if (mockShort) 'mks': 1,
    if (spk != 'n') 'spk': spk,
    if (hkLv != 1) 'hk': hkLv,
    if (gramBook != 'h3') 'gb': gramBook,
    if (study != 'hsk') 'sm': study,
    if ((ttsRate - 0.9).abs() > 0.01) 'tr': ttsRate,
    if (ttsVoice != null && ttsVoice!.isNotEmpty) 'tv': ttsVoice,
    if (ttsVoiceM != 'auto') 'tm': ttsVoiceM,
    if (!sfx) 'sfx': 0,
    if (hx != 'full') 'hx': hx,
    'bx': ?bctExam,
  });
  void saveNote() => store.set('xc_note', note);

  int _lastMutedToast = 0;
  final Set<String> _fmtReady = {};

  Future<void> _ensureLocaleData(String l) async {
    final loc = _intlLoc(l);
    if (_fmtReady.contains(loc)) return;
    await initializeDateFormatting(loc);
    _fmtReady.add(loc);
  }

  Future<void> _init() async {
    store.onPersistError = () => toast(t.dataFail, 4000);
    if (store.mode == 'memory') toast(SpeakingCopy(lang).storeUnreadable, 8000);
    final ui = store.get('hsk16_ui', {});
    if (ui is Map) {
      final l = ui['level'];
      if (l is num && vocab.levels.contains(l.toInt())) level = l.toInt();
      final ub = ui['unitBy'];
      if (ub is Map) {
        ub.forEach((k, v) {
          final kk = int.tryParse('$k');
          if (kk != null && v is num) unitBy[kk] = v.toInt();
        });
      }
      if (qTypes.contains(ui['qt'])) qType = ui['qt'] as String;
      final qsc = ui['qsc'], qn = ui['qn'], cn = ui['cn'];
      if (qsc is num && qsc >= 0) qUnit = qsc.toInt();
      if (qn is num && qSizes.contains(qn.toInt())) qN = qn.toInt();
      if (cn is num && cSizes.contains(cn.toInt())) cN = cn.toInt();
      mockShort = ui['mks'] == 1;
      if (const ['full', 'soft', 'off'].contains(ui['hx'])) hx = ui['hx'] as String;
      if (spkLevels.contains(ui['spk'])) spk = ui['spk'] as String;
      final hk = ui['hk'];
      if (hk is num && hkLevels.contains(hk.toInt())) hkLv = hk.toInt();
      if (gramBooks.contains(ui['gb'])) gramBook = ui['gb'] as String; // a book without points: see _initGram
      if (ui['sm'] == 'bct') study = 'bct';
      final tr = ui['tr'];
      if (tr is num && tr.isFinite) ttsRate = tr.toDouble().clamp(0.65, 1.25);
      final tv = ui['tv'];
      if (tv is String && tv.isNotEmpty && tv != 'system' && !tv.startsWith('neural:')) {
        ttsVoice = tv;
      }
      final tm = ui['tm'];
      if (tm is String && tm.isNotEmpty) ttsVoiceM = tm;
      if (ui['sfx'] == 0) sfx = false;
      bctExam = checkBctExam(ui['bx']);
    }
    final th = store.get('hsk16_theme', null);
    theme = themes.contains(th) ? th as String : 'auto';
    final fx = store.get('xc_fx', 'full');
    fxPref = fxModes.contains(fx) ? fx as String : 'full';
    fxDown = jsTruthy(store.get('xc_fxd', 0));
    spkLog = SpkLog(store.get('xc_spk', null));
    ear = EarBook(this, store.get('xc_ear', null));
    rw = RewardBook(this, store.get('xc_rw', null));
    wraps = WrapBook(this, store.get('xc_wrap', null));
    final n = store.get('xc_note', {});
    note = n is Map ? Map<String, dynamic>.from(n) : {};
    await _ensureLocaleData(lang);
    lm.ttsReady = () => ttsOK;
    loadRem();
    canRemind = Native.I.isAndroid;
    Native.I.micGranted().then((v) => micOK = v);
    Native.I.canListen().then((v) {
      if (v != canListen) {
        canListen = v;
        notifyListeners();
      }
    });
    // speech: the engine starts with the activity; its state arrives now or a moment later (ttsReady)
    Native.I.ttsChanged = notifyListeners;
    Native.I.ttsEv = _onTtsEv;
    if (Native.I.isAndroid) {
      if (ttsVoice != null) await Native.I.ttsSetVoice(ttsVoice);
      await Native.I.ttsStatus();
      unawaited(loadTtsVoices());
    }
  }

  void _onTtsEv(Map ev) {
    final kind = '${ev['t'] ?? ''}';
    final sid = ev['sid'] is String ? ev['sid'] as String : null;
    if (sid != null) _scripts[sid]?.call(kind, ev);
    if (kind == 'done' || kind == 'error' || (kind == 'stop' && ev['interrupted'] != true)) {
      // only the utterance that is playing ends its highlight: a late event of an earlier one must not
      if (activeTts.value != null && (sid == null || sid == activeTts.value)) activeTts.value = null;
    } else if (kind == 'muted') {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - _lastMutedToast > 10000) {
        _lastMutedToast = now;
        toast(t.ttsMuted, 3500);
      }
    }
  }

  // ---------------------------------------------------------------- mastery
  int lvl(Word d) {
    final e = lm.stats[d.id];
    return e != null && e[0] + e[1] > 0 ? e[2].toInt() : -1;
  }

  MSum summary(Iterable<Word> a) => summaryOf(a, lvl);
  List<Word> by(int l) => vocab.by[l] ?? const [];
  int masteredAll() => vocab.data.where((d) => lvl(d) >= maxL).length;

  List<Word> pool() => unit != 0 ? by(level).where((d) => d.u == unit).toList() : by(level);
  List<Word> unitItems(int u) => u != 0 ? by(level).where((d) => d.u == u).toList() : by(level);

  // ---------------------------------------------------------------- words in the study language
  String m(Word d) => vocab.mOf(d);
  String m1(Word d) => vocab.m1(d);
  String tr(Word d) => vocab.trOf(d);

  // ---------------------------------------------------------------- formatting (L10.loc)
  static String _intlLoc(String l) => switch (l) {
    'id' => 'id',
    'th' => 'th',
    'vi' => 'vi',
    _ => 'en',
  };
  String get intlLoc => _intlLoc(lang);
  String _fmtLoc = '';
  late NumberFormat _nf0, _nf1;
  late DateFormat _dfMMMd, _dfYMMMd, _dfE, _dfEEEE, _dfLong;

  void _ensureFmt() {
    final loc = intlLoc;
    if (_fmtLoc == loc) return;
    _fmtLoc = loc;
    _nf0 = NumberFormat.decimalPattern(loc);
    _nf1 = NumberFormat.decimalPattern(loc)..maximumFractionDigits = 1;
    _dfMMMd = DateFormat.MMMd(loc);
    _dfYMMMd = DateFormat.yMMMd(loc);
    _dfE = DateFormat.E(loc);
    _dfEEEE = DateFormat.EEEE(loc);
    _dfLong = DateFormat.MMMMEEEEd(loc);
  }

  /// today as Home's greeting writes it ("Kamis, 3 Desember")
  String todayLong() {
    _ensureFmt();
    return _dfLong.format(lm.dayDate(lm.today()));
  }

  /// the part of the day (v14 greetings): 0 morning 05–15, 1 afternoon 15–18, 2 evening
  /// 0 morning, 1 afternoon, 2 night: the painting's when a theme is chosen (the greeting matches what is seen),
  /// the clock's on auto
  int dayPart() {
    switch (theme) {
      case 'light' || 'giok':
        return 0;
      case 'sore':
        return 1;
      case 'dark' || 'black' || 'giokm':
        return 2;
    }
    final h = DateTime.fromMillisecondsSinceEpoch(nowMs()).hour;
    return h >= 5 && h < 15 ? 0 : (h >= 15 && h < 18 ? 1 : 2);
  }

  String fmt(num n) {
    _ensureFmt();
    return _nf0.format(n);
  }

  String fmt1(double x) {
    _ensureFmt();
    return _nf1.format(x);
  }

  String pctTxt(double p) {
    if (p > 0 && p < 10) {
      return '${fmt1(p)}%';
    }
    return '${fmt(p.floor())}%';
  }

  /// a date as on the screens: day and short month (with the year when it is not this year)
  String dateS(Object x) {
    _ensureFmt();
    DateTime d;
    if (x is String) {
      final p = x.split('-').map(int.parse).toList();
      d = DateTime(p[0], p[1], p[2]);
    } else {
      d = x as DateTime;
    }
    final now = lm.dayDate(lm.today());
    return (d.year == now.year ? _dfMMMd : _dfYMMMd).format(d);
  }

  /// minutes since 1 Jan 2026 UTC → the local calendar date
  DateTime tDate(num t) => lm.dayDate(lm.dayOf(t));

  // ---------------------------------------------------------------- level, unit, language, theme
  void setLevel(int l) {
    if (l != level) qUnit = 0; // a unit belongs to its level
    level = l;
    shown = 60;
    q = '';
    saveUI();
    runner.reset();
    notifyListeners();
  }

  void setUnit(int u) {
    unitBy[level] = u;
    shown = 60;
    saveUI();
    runner.reset();
    notifyListeners();
  }

  /// the study language: its word meanings load the first time it is chosen
  Future<bool> setLang(String pref, {bool silent = false}) async {
    final l = pref == 'auto' ? sysLang() : pref;
    await _ensureLocaleData(l);
    if (!vocab.loaded.contains(l)) {
      try {
        await _addLang(bundle, vocab.data.where((d) => d.l <= 6).toList(), l, '');
        if (band) await _addLang(bundle, _bandWords, l, '-b');
        vocab.loaded.add(l);
      } catch (_) {
        toast(t.dataFail);
        return false;
      }
    }
    langPref = pref;
    store.set('mm_lang', pref);
    final changed = l != lang;
    lang = l;
    if (changed) {
      vocab.setLang(l);
      langChanged?.call();
    }
    notifyListeners();
    if (!silent) toast(pref == 'auto' ? '${t.auto} · ${t.name}' : t.name);
    return true;
  }

  VoidCallback? langChanged;
  VoidCallback? resetRun;

  void setTheme(String th) {
    if (!themes.contains(th)) th = 'auto';
    theme = th;
    store.set('hsk16_theme', th);
    notifyListeners();
    toast('${t.theme}: ${L10.text(t.th[th])}');
  }

  /// visual effects: low = no blur, no glow; full = the drifting light behind everything
  String get fx => fxPref == 'auto' ? fxDetect() : fxPref;
  int deviceCores = Platform.numberOfProcessors;
  bool lowRam = false;
  String fxDetect() {
    if (fxDown) return 'low';
    if (lowRam || deviceCores <= 4) return 'low';
    return 'full';
  }

  void setFx(String m) {
    fxPref = m;
    store.set('xc_fx', m);
    if (m == 'full') {
      store.remove('xc_fxd');
      fxDown = false;
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------- speech
  bool get ttsOK => Native.I.ttsState == 'ready';
  bool canSpeak() => Native.I.isAndroid || Native.off && _ttsTest;
  bool _ttsTest = false;
  set ttsTest(bool v) => _ttsTest = v;

  /// Active utterance tag while TTS is speaking, so speaker buttons highlight and allow tap-to-stop.
  final ValueNotifier<String?> activeTts = ValueNotifier(null);
  List<TtsVoiceInfo> ttsVoices = const [];

  Future<List<TtsVoiceInfo>> loadTtsVoices() async {
    ttsVoices = await Native.I.ttsVoices();
    notifyListeners();
    return ttsVoices;
  }

  void setTtsRate(double rate, {bool silent = false}) {
    final clamped = rate.clamp(0.65, 1.25).toDouble();
    if ((ttsRate - clamped).abs() < 0.005) return;
    ttsRate = clamped;
    saveUI();
    notifyListeners();
    if (!silent) toast('${clamped.toStringAsFixed(clamped == 1.05 ? 2 : 1)}×');
  }

  String ttsVoiceLabel(String? id) {
    final v = (id != null && id.isNotEmpty) ? id : null;
    if (v == null || v == 'system' || v.startsWith('neural:')) return t.ttsVoiceDef;
    final m = RegExp(r'^(?:cmn|zh)[-_][a-zA-Z]{2,4}[-_]x[-_](.+)$').firstMatch(v);
    if (m != null) return m.group(1)!.replaceAll('-local', '').replaceAll('-network', '');
    return v;
  }

  Future<void> setTtsVoice(String? name, {bool silent = false}) async {
    final clean = (name != null && name.isNotEmpty && name != 'system' && !name.startsWith('neural:'))
        ? name
        : null;
    ttsVoice = clean;
    saveUI();
    if (Native.I.isAndroid) await Native.I.ttsSetVoice(clean);
    notifyListeners();
    if (!silent) {
      speakText('你好，欢迎练习中文。', id: '_voice_preview');
    }
  }

  /// Speaks Mandarin text with normalization, polyphonic disambiguation (when [pinyin] is provided),
  /// and multi-segment natural pauses for dialogues and long passages.
  /// [pitch]: 1 = the voice as it is (the HSK simulation's 男 lower, 女 higher)
  bool speakText(String text, {String? pinyin, double? rate, bool slow = false, String? id, double pitch = 1.0}) {
    final raw = text.trim();
    if (raw.isEmpty || !canSpeak()) return false;
    final segs = ttsSegments(raw, pinyin: pinyin);
    if (segs.isEmpty) return false;
    final r = (rate ?? (slow ? math.max(0.6, ttsRate * 0.72) : ttsRate)).clamp(0.55, 1.35);
    final key = id ?? raw;
    activeTts.value = key;
    if (segs.length > 1) {
      Native.I.speakSegments(segs, rate: r, pauseMs: slow ? 460 : 320, id: key, pitch: pitch);
    } else {
      Native.I.speak(segs.first, rate: r, id: key, pitch: pitch);
    }
    return true;
  }

  void stopSpeaking() {
    activeTts.value = null;
    for (final f in _scripts.values.toList()) {
      f('stop', const {});
    }
    Native.I.stopSpeaking();
  }

  /// the recordings playing now (by id): their event handlers
  final _scripts = <String, void Function(String kind, Map ev)>{};

  /// Plays a recording (the simulations' listening, HSKK prompts) as ONE native queue, so no line can cut off
  /// another and the engine keeps the time; completes once its last line has been said, or it was stopped or
  /// replaced. [onRow] hears the row of each line as it starts. Off Android it completes at once.
  Future<void> sayScript(List<TtsLine> lines, {required String id, void Function(int row)? onRow, double? rate}) {
    if (!canSpeak() || lines.isEmpty) return Future.value();
    final r = (rate ?? ttsRate).clamp(0.55, 1.35).toDouble();
    final out = <Map<String, Object?>>[];
    var chars = 0, gaps = 0;
    for (final l in lines) {
      final segs = ttsSegments(l.text);
      for (var j = 0; j < segs.length; j++) {
        final g = j == segs.length - 1 ? l.gapMs : 320;
        out.add({'t': segs[j], 'p': l.pitch, if (l.voice != null) 'v': l.voice, 'g': g, 'r': l.row});
        chars += segs[j].runes.length;
        gaps += g;
      }
    }
    if (out.isEmpty) return Future.value();
    _scripts.remove(id)?.call('stop', const {});
    final done = Completer<void>();
    Timer? guard;
    late final void Function(String, Map) handler;
    void end() {
      if (done.isCompleted) return;
      guard?.cancel();
      if (identical(_scripts[id], handler)) _scripts.remove(id);
      if (activeTts.value == id && !_scripts.containsKey(id)) activeTts.value = null;
      done.complete();
    }

    handler = (kind, ev) {
      if (kind == 'start') {
        final row = ev['row'];
        if (row is num) onRow?.call(row.toInt());
      } else if (kind == 'done' || kind == 'error' || kind == 'stop') {
        end();
      }
    };
    _scripts[id] = handler;
    activeTts.value = id;
    if (Native.off) {
      scheduleMicrotask(end);
      return done.future;
    }
    // only for an event that never came: about two characters a second at this speed, the silences, and some slack
    guard = Timer(Duration(milliseconds: (chars / (2.0 * r) * 1000).round() + gaps + 12000), end);
    unawaited(Native.I.speakScript(out, rate: r, id: id));
    return done.future;
  }

  /// the voice the man speaks with in a recording, or null = the main voice (one voice for both speakers): the
  /// learner's pick ([ttsVoiceM]) when the phone still has it offline, else on 'auto' a second offline Mandarin
  /// voice of the same accent that is at least as good as the main one (a male-sounding name first)
  String? get otherVoice {
    if (ttsVoiceM == 'same') return null;
    final now = ttsVoices.where((v) => v.active).firstOrNull;
    final offline = ttsVoices.where((v) => !v.builtin && v.offline);
    if (ttsVoiceM != 'auto') {
      return offline.any((v) => v.name == ttsVoiceM) && ttsVoiceM != now?.name ? ttsVoiceM : null;
    }
    if (now == null) return null;
    final male = RegExp(r'(?<!fe)male|smtm|[-_]m\d', caseSensitive: false);
    final c = offline.where((v) => !v.active && v.locale == now.locale && v.quality >= now.quality).toList()
      ..sort((a, b) {
        final ma = male.hasMatch(a.name) ? 1 : 0, mb = male.hasMatch(b.name) ? 1 : 0;
        return ma != mb ? mb - ma : b.quality.compareTo(a.quality);
      });
    return c.isEmpty ? null : c.first.name;
  }

  /// what Settings shows for the man's voice: the pick, or on 'auto' the voice found (or "one voice")
  String ttsManLabel() {
    if (ttsVoiceM == 'same') return t.ttsManSame;
    final v = otherVoice;
    final name = v == null ? t.ttsManOne : ttsVoiceLabel(v);
    return ttsVoiceM == 'auto' ? '${t.ttsManAuto} · $name' : name;
  }

  /// sets the man's voice for the simulations and plays a short dialogue with it
  void setTtsVoiceM(String v) {
    ttsVoiceM = v;
    saveUI();
    notifyListeners();
    final m = otherVoice;
    unawaited(
      sayScript([
        const TtsLine('您好，请问您贵姓？', gapMs: 600),
        TtsLine('我姓王，很高兴认识您。', voice: m),
      ], id: '_voice_pair'),
    );
  }

  /// Hints upcoming Mandarin card/quiz items to the native speech bridge (currently a no-op for system TTS).
  void prefetchSpeech(Iterable<({String text, String? pinyin})> items, {double? rate}) {
    if (!Native.I.isAndroid || !ttsOK) return;
    final out = <String>[];
    for (final it in items) {
      final raw = it.text.trim();
      if (raw.isEmpty) continue;
      final segs = ttsSegments(raw, pinyin: it.pinyin);
      for (final s in segs) {
        if (s.isNotEmpty && !out.contains(s)) out.add(s);
        if (out.length >= 4) break;
      }
      if (out.length >= 4) break;
    }
    if (out.isEmpty) return;
    final r = (rate ?? ttsRate).clamp(0.55, 1.35);
    unawaited(Native.I.ttsPrefetch(out, rate: r));
  }

  /// Plays a crisp offline synthesized UI sound cue (tick, ok, combo, done, flip) when UI sound effects are enabled.
  void playSfx(String kind) {
    if (!sfx || !Native.I.isAndroid) return;
    unawaited(Native.I.playSfx(kind));
  }

  void setSfx(bool on) {
    if (sfx == on) return;
    sfx = on;
    saveUI();
    notifyListeners();
    if (on) playSfx('ok');
  }

  // ---------------------------------------------------------------- speaking practice
  /// the phone has a speech recognizer (asked once at start)
  bool canListen = false;
  CharSounds? _sounds;
  CharSounds get sounds => _sounds ??= CharSounds(vocab.data);

  /// the microphone was allowed (asked once at start, then on each try)
  bool micOK = false;
  bool _micDenied = false;

  Future<String>? _speechPrep;

  /// readies the offline speech model when a speaking screen opens (v2.0.6): from Google Play it is downloaded the
  /// first time, with its progress on a notice; then it is loaded, never at app start. Calls during one prepare
  /// share it. 'ready', 'none' (the phone's own recognizer is used) or 'fail'.
  Future<String> prepareSpeech() {
    if (!Native.I.isAndroid) return Future.value('none');
    final running = _speechPrep;
    if (running != null) return running;
    final f = _speechPrep = _prepareSpeech();
    f.whenComplete(() {
      if (identical(_speechPrep, f)) _speechPrep = null;
    });
    return f;
  }

  Future<String> _prepareSpeech() async {
    int? shown; // the notice this prepare put up
    Timer? slow;
    void show(String msg, int ms) {
      toast(msg, ms);
      shown = _toastN;
    }

    Native.I.asrEv = (ev) {
      switch (ev['t']) {
        case 'dl':
          slow?.cancel();
          show(t.spkPrepDl((ev['v'] as num?)?.toInt() ?? 0), 60000);
        case 'wifi':
          slow?.cancel();
          show(t.spkPrepWifi, 8000);
        case 'load':
          // loading takes about a second: say so only when it takes longer
          slow ??= Timer(const Duration(milliseconds: 700), () => show(t.spkPrep, 15000));
      }
    };
    final r = await Native.I.asrPrepare();
    slow?.cancel();
    Native.I.asrEv = null;
    if (shown != null && toastV.value?.id == shown) toastV.value = null;
    if (r == 'fail' && shown != null) toast(t.spkPrepFail, 4000);
    if (r == 'ready' && !canListen) {
      canListen = true;
      notifyListeners();
    }
    return r;
  }

  /// listens once inside the app and marks [target]; [onEvent] gets the loudness and what was heard so far.
  /// Falls back to the phone's recognizer window when the phone can't listen inside apps. null when stopped/cancelled.
  Future<SpeakResult?> hear(String target, {void Function(Map ev)? onEvent, int limitMs = 15000, List<String> hotwords = const []}) async {
    final hw = hotwords.isNotEmpty ? hotwords : [target];
    final h = await listenRaw(onEvent: onEvent, limitMs: limitMs, hotwords: hw);
    if (h == null) return null;
    return scoreSpeech(target, h, spk, sounds);
  }

  /// listens once inside the app: the recognizer's guesses (best first), [] when nothing was heard, null when
  /// cancelled/paused or listening isn't possible (no permission, no recognizer: the learner was told)
  Future<List<String>?> listenRaw({
    void Function(Map ev)? onEvent,
    int limitMs = 15000,
    bool conversation = false,
    List<String> hotwords = const [],
  }) async {
    activeTts.value = null;
    // the model may still be downloading or loading: wait for it, unless the learner stops first
    if (Native.I.isAndroid) {
      final prep = await Native.I.untilListenStop(prepareSpeech());
      if (prep == null) return null;
    }
    Native.I.listenEv = onEvent;
    var h = await Native.I.listenIn(limitMs: limitMs, conversation: conversation, hotwords: hotwords);
    Native.I.listenEv = null;
    if (h != null && h.length == 1 && h.first == 'denied') {
      micOK = false;
      // asked and refused: the second time, the phone's settings are the only way back
      toast(t.spkDenied, 5000);
      if (_micDenied) Future.delayed(const Duration(milliseconds: 1400), Native.I.openAppSettings);
      _micDenied = true;
      notifyListeners();
      return null;
    }
    if (h != null && h.length == 1 && h.first == '!') h = await Native.I.listen(t.spkPrompt);
    // null means the session was explicitly cancelled or paused (e.g. app backgrounded): do not score as silence.
    if (h == null) return null;
    if (h.length == 1 && h.first == '!') {
      canListen = false;
      toast(t.spkNone, 5000);
      notifyListeners();
      return null;
    }
    if (!micOK) {
      micOK = true;
      notifyListeners();
    }
    return h;
  }

  // ---------------------------------------------------------------- Talk NLU (lazy-loaded once off UI thread)
  TalkNlu? _talkNlu;
  Future<TalkNlu>? _talkNluFuture;

  Future<TalkNlu> loadTalkNlu() {
    if (_talkNlu != null) return Future.value(_talkNlu!);
    return _talkNluFuture ??= () async {
      TalkModel? model;
      try {
        final raw = await bundle.loadString('assets/data/talk_model.json');
        model = await Isolate.run(() => TalkModel.fromJson(raw, soundFrom, soundTo));
      } catch (_) {
        model = null;
      }
      return _talkNlu = TalkNlu(model: model);
    }();
  }

  // ---------------------------------------------------------------- the grammar book (grammar.dart, v1.6)
  GBook? gram;
  Future<GBook?>? _gramFut;
  Future<BctBank?>? _bctFut;
  late GProg gprog;
  late BProg bprog;
  String bctBook = 'a'; // the BCT study screen's book (not saved)

  /// v14 商海: practise one building (topic) of the book; the BCT study screen takes it on its next build (not saved)
  String? bctPendingTopic;

  /// the trade abacus asked for a practice: 'new' (cards), 'review' (words waiting), 'quiz'
  String? bctPendingAct;

  /// the syllabus asked for cards on one module's words (hanzi); the BCT study screen takes it on its next build
  List<String>? bctPendingWords;
  late GPractice gpr;

  Future<void> _initGram({bool lazy = false}) async {
    gprog = GProg(store, lm);
    bprog = BProg(store, lm);
    if (!lazy) {
      await ensureGram();
      if (lm.bct == null) await ensureBct();
      if (study == 'bct' && lm.bct == null) study = 'hsk';
    }
  }

  bool _gramFailed = false;
  bool _bctFailed = false;
  bool get gramLoading => gram == null && !_gramFailed;
  bool get bctLoading => lm.bct == null && !_bctFailed;

  Future<GBook?> ensureGram() {
    if (gram != null) return Future.value(gram);
    return _gramFut ??= () async {
      try {
        final g = await GBook.load(bundle, vocab);
        if (vocab.band) g.addBand(sealedX['gram'] as List?, vocab);
        gram = g;
        _gramFailed = false;
        if (g.levelsOf(gramBook).isEmpty) gramBook = 'h3';
        gpr = GPractice(lm, g);
        lm.grammarFirst = (pool, l) => gramFirst(g, pool, l);
        notifyListeners();
        return g;
      } catch (_) {
        gram = null;
        _gramFailed = true;
        _gramFut = null;
        notifyListeners();
        return null;
      }
    }();
  }

  Future<BctBank?> ensureBct() {
    if (lm.bct != null) return Future.value(lm.bct);
    return _bctFut ??= () async {
      try {
        final b = await BctBank.load(bundle);
        lm.bct = b;
        _bctFailed = false;
        notifyListeners();
        return b;
      } catch (_) {
        _bctFailed = true;
        _bctFut = null;
        notifyListeners();
        return null;
      }
    }();
  }

  DailyBank? dailyTalk;
  Future<DailyBank?>? _dailyTalkFut;
  bool dailyTalkActive = false;

  Future<DailyBank?> ensureDailyTalk() {
    if (dailyTalk != null) return Future.value(dailyTalk);
    return _dailyTalkFut ??= () async {
      try {
        final b = await DailyBank.load(bundle, fill: Me.filler(this).fillTree);
        dailyTalk = b;
        notifyListeners();
        return b;
      } catch (_) {
        _dailyTalkFut = null;
        notifyListeners();
        return null;
      }
    }();
  }

  /// 你's profile changed: the dialogues and lesson blocks are read again with the new name, gender and country
  void refillMe() {
    dailyTalk = null;
    _dailyTalkFut = null;
    LessonBook.reset();
    notifyListeners();
  }

  /// the levels the grammar book shows (the advanced band as one level 7, after the gate)
  List<int> get gramLevels => gram?.levelsOf(gramBook) ?? const [];

  /// the point the grammar screen opens on (null: the level's list), and the level shown
  String? gramPoint;
  int? gramLevel; // a link to an HSK 3.0 level (read once by the screen)
  final Map<String, int> gramLvBy = {}; // the level last shown in each book

  // ---------------------------------------------------------------- HSKK (hskk.dart)
  SpkLog spkLog = SpkLog(null);
  void saveSpk() => store.set('xc_spk', spkLog.j);
  void setSpkLog(Map<String, dynamic> j) {
    spkLog = SpkLog(j);
    saveSpk();
  }

  SpkBank? spkBank;

  /// the HSK simulation from the written bank (ui/paper.dart): the level being sat
  int paperL = 3;
  void startPaper(int l) {
    paperL = l;
    go('paper');
    cameFrom['paper'] = 'exam';
  }
  Future<SpkBank> loadSpk() async => spkBank ??= await SpkBank.load(bundle, vocab);

  /// the HSKK levels open to this learner: Dasar at HSK 1–3, then one more with each HSK level
  int get hkOpenTo => hkOpen(lm.baseLevel());

  /// what an HSKK run should do when its screen opens: practice of one part, or a mock test
  ({int lv, String k, bool mock})? hkRun;
  String hkFrom = 'hskk'; // where an HSKK run goes back to
  void startHk(int lv, {String k = '', bool mock = false}) {
    hkRun = (lv: lv, k: k, mock: mock);
    if (screen != 'hkrun') hkFrom = screen == 'exam' ? 'exam' : 'hskk';
    go('hkrun');
  }

  // ---------------------------------------------------------------- navigation
  final List<VoidCallback> beforeShow = [];
  late final Runner runner = Runner(this);
  /// the HSK | BCT switch: Home, the list, cards, quiz and grammar follow it; Tests stays, HSKK goes
  void setStudy(String m) {
    if (m != 'bct') m = 'hsk';
    if (m == 'bct' && lm.bct == null) {
      if (!_bctFailed) {
        unawaited(
          ensureBct().then((b) {
            if (b != null) setStudy('bct');
          }),
        );
      }
      return;
    }
    if (study == m) return;
    study = m;
    if (m == 'bct') {
      gramBook = 'bct';
    } else if (gramBook == 'bct') {
      gramBook = 'h3';
    }
    saveUI();
    if (screen == 'hskk') {
      go('home');
    } else {
      notifyListeners();
    }
  }

  /// True while a Bicara BCT conversation is active (hides TabBar2); false on its level picker.
  bool talkActive = false;

  /// Active segmented tab inside SoulScreen: 0 = Lautan Jiwa (Soul Sea), 1 = Statistik.
  int soulTab = 0;

  /// One-shot navigation focus between Soul Sea and Laoshi Huhu (not persisted).
  String? soulPendingEl;
  String? laoshiFocusEl;
  int? laoshiInitTab;

  /// the Soul Sea's full statistics (from Perjalananmu)
  void openStatsFull() {
    soulTab = 1;
    changed();
  }

  static const _roots = {'home', 'hskk', 'talk', 'exam', 'stats', 'soul', 'bctstats'};

  /// the screen each open screen was reached from (cleared on a tab root)
  final cameFrom = <String, String>{};

  /// the Syllabus Map's change-level test was asked for: its 14-day wait starts only when the placement test really
  /// begins (Josh, Dec 2026: backing out of it no longer costs 14 days)
  bool realmJumpPending = false;

  /// v14 · cepat (Josh: "back from inside BCT A/B lands on Home"): back returns where the screen was opened from
  String backTarget() {
    if (screen == 'stats') return prevScreen;
    final f = cameFrom[screen];
    if (f != null && f != screen && f != 'stats') return f;
    return 'home';
  }

  /// [s] is on the way back from [from]: the screen it was opened from, or that screen's own opener, and so on
  bool _openedFrom(String from, String s) {
    var c = from;
    for (var i = 0; i < 16; i++) {
      final f = cameFrom[c];
      if (f == null || f == c) return false;
      if (f == s) return true;
      c = f;
    }
    return false;
  }

  void go(String s) {
    if (s == 'hskk' && bctMode) s = 'home';
    if (s == 'stats') {
      if (screen != 'stats') prevScreen = screen;
      soulTab = 1;
    } else if (s == 'soul') {
      soulTab = 0;
    }
    stopSpeaking();
    for (final f in beforeShow) {
      f();
    }
    if (s != 'quiz') {
      mockMode = false;
      mockBook = '';
      mockSec = null;
      mockPick = '';
    }
    if (s != 'talk') talkActive = false;
    if (s != 'dailytalk') dailyTalkActive = false;
    if (s != 'placement') realmJumpPending = false;
    runner.reset();
    menuOpen = false;
    // where back leads: a screen opened from another (not a tab root) returns to it. Going back to a screen this one
    // was opened from (by back or a button) keeps where that screen came from: overwriting it made the two screens
    // point at each other, and back then ran between them for ever (Josh, Dec 2026: Peta Bab ↔ placement test)
    if (s != screen) {
      if (_roots.contains(s)) {
        cameFrom.clear();
      } else if (!_openedFrom(screen, s)) {
        cameFrom[s] = screen;
      }
    }
    screen = s;
    scrollTop++;
    if (s == 'home' && !underTest) {
      // after the page has come home (the move draws from pictures; these sums read the whole memory)
      _homeChecks?.cancel();
      _homeChecks = Timer(const Duration(milliseconds: 520), () {
        if (screen != 'home') return;
        charmTick();
        rewardsCheck();
        wraps.keep();
        if (rw.pending.isNotEmpty) onRewards?.call();
      });
    }
    notifyListeners();
  }

  /// tapping the open tab again: back to the top
  int scrollTop = 0;

  // ---------------------------------------------------------------- toast
  final ValueNotifier<({String msg, int id, int ms})?> toastV = ValueNotifier(null);
  int _toastN = 0;
  Timer? _toastT;
  void toast(String msg, [int ms = 2000]) {
    _toastT?.cancel();
    toastV.value = (msg: msg, id: ++_toastN, ms: ms);
    _toastT = Timer(Duration(milliseconds: ms), () => toastV.value = null);
  }

  /// the engine fits its model to this learner now and then (in the background)
  void maybeOptimize() => lm.maybeOptimize(runner: (job) => Isolate.run(job));

  // ---------------------------------------------------------------- rewards, Sharp Ear, the weekly look back (Dec 2026)
  late EarBook ear;
  late RewardBook rw;
  late WrapBook wraps;

  Timer? _homeChecks;

  /// the look back the recap page shows (null: the list of all of them)
  Recap? recapOpen;

  /// the real exam of the goal was passed (the result the learner entered after its date)
  bool get examPassed {
    final g = lm.goal;
    return (g != null && g['res'] == 1) || bctExam?['res'] == 1;
  }

  /// widget tests drive Home themselves: the rewards' checks, sheets and the weekly sums stay out of them (they are
  /// tested on their own in rewards_test / rewards_screens_test)
  static final bool underTest = Platform.environment.containsKey('FLUTTER_TEST');

  /// the reward sheet (ui/rewards.dart): shown on Home while rewards wait in rw.pending
  void Function()? onRewards;

  /// gives what was earned; a new unit seal alone says so in a toast (medals, titles and treasures get the sheet)
  List<String> rewardsCheck() {
    final f = rw.check();
    if (f.isEmpty) return f;
    final seals = f.where((x) => x.startsWith('u:')).toList();
    if (seals.length == f.length && !rw.welcome) {
      final k = seals.last.substring(2).split('-');
      toast(t.rwSealToast('HSK ${k[0]}', k[1]), 3500);
    }
    return f;
  }

  /// once at start and on each visit to Home: the charm keeps a missed day, a new 30 days give one
  void charmTick() {
    final kept = rw.charmTick();
    if (kept != null) toast(t.rwCharmUsed, 5000);
  }

  // ---------------------------------------------------------------- 护法: donations (xc_dn: n = how many, r = realms asked)
  static const donIds = ['dukung_teh', 'dukung_makan', 'dukung_traktir'];
  Map<String, dynamic> get _dn {
    final v = store.get('xc_dn', null);
    return v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  }

  int get donN => (_dn['n'] as num?)?.toInt() ?? 0;
  bool get patron => donN > 0;
  void donAdd(int k) {
    if (k <= 0) return;
    final d = _dn;
    d['n'] = donN + k;
    store.set('xc_dn', d);
    notifyListeners();
  }

  /// v2.0.8: once per start of the app, a while after it opened: a donation whose payment went through after the
  /// app had answered "error" is consumed and counted now (Donate.kt), not only when the donation sheet opens again
  Future<void> donSweep() async {
    final n = await Native.I.donSweep();
    if (n > 0) {
      donAdd(n);
      rewardsCheck();
    }
  }

  final Set<int> _donShown = {};

  /// after a breakthrough (never after placement): one quiet invitation per realm
  bool donAskOnce(int realm) {
    if (_donShown.contains(realm)) return true;
    final d = _dn;
    final asked = [for (final e in (d['r'] as List?) ?? const []) (e as num).toInt()];
    if (asked.contains(realm)) return false;
    _donShown.add(realm);
    d['r'] = [...asked, realm];
    store.set('xc_dn', d);
    return true;
  }

  void Function(BuildContext)? openDonate;

  // ---------------------------------------------------------------- what the screens register (sheets live in the UI)
  void Function(BuildContext)? openStreak, openSettings, openRealm, openBackupSheet;
  void Function(BuildContext, String?)? openInfo;
  void Function(BuildContext, bool, [String?])? openGoal;
  void Function(BuildContext)? openShare;
  VoidCallback? onWordmark;

  /// the back button asks this first (a run or a test may want to warn); true = handled
  bool Function()? backHook;
  final List<void Function(BuildContext)> startHooks = [];
  bool menuOpen = false; // the quiz type menu is open: the tab bar steps aside
  bool inExam = false; // an HSK simulation is running: the tab bar steps aside
  bool sessionExtra = false;
  bool sessionQuick = false; // the two-minute version of today's practice

  /// a brand-new learner: no test, no practice yet (Home shows two ways in instead of numbers)
  bool isNewbie() {
    final pt = lm.lvInfo?['pt'];
    return lm.realm() == 0 && lm.stats.isEmpty && !(pt is List && pt.isNotEmpty);
  }

  /// any progress at all on this phone, not only words: grammar, BCT, HSKK, the Syllabus Map, rewards, Sharp Ear,
  /// answers. A learner who only did grammar or Stage 0 is not a [isNewbie] for Home, but has something to keep.
  bool hasAnyProgress() {
    bool some(Object? v) => v is Map ? v.values.any(some) : (v is List ? v.isNotEmpty : v != null);
    return !isNewbie() ||
        lm.mem.isNotEmpty ||
        lm.allLog().isNotEmpty ||
        gprog.j.isNotEmpty ||
        bprog.j.isNotEmpty ||
        some(spkLog.j) ||
        some(ear.j) ||
        some(rw.exportJ()) ||
        some(note['sy']);
  }

  /// the goal in a few words (plan card chip, Settings)
  /// v14 Home tiles: words waiting today, the quiz accuracy of the last 7 days (-1: too few answers), grammar points
  /// held at the level, the level's words
  ({int due, int acc, int gHeld, int gTotal, int words}) tileLive() {
    final P = memo('plan', () => lm.plan());
    final t = lm.now();
    var n = 0, ok = 0;
    for (final list in [lm.logR, lm.logA]) {
      for (var i = list.length - 1; i >= 0; i--) {
        final e = list[i];
        if (t - e.t > 7 * 1440) break;
        if (e.f & (8 | 16 | 32) != 0) continue;
        n++;
        if (e.g > 1) ok++;
      }
    }
    final g = gram;
    final pts = g == null ? const [] : g.level(level);
    var held = 0;
    for (final x in pts) {
      if (gprog.held(x.id)) held++;
    }
    return (
      due: P.revToday,
      acc: n >= 10 ? (ok * 100 / n).round() : -1,
      gHeld: held,
      gTotal: pts.length,
      words: by(level).length,
    );
  }

  String goalChip() {
    final g = lm.goal;
    if (g == null) return t.planSet;
    if (g['t'] == 'none') return t.gNone;
    return g['t'] == 'exam'
        ? t.gExamChip(g['lv'], dateS(g['date'] as String))
        : t.gLvChip(g['lv'], dateS(g['date'] as String));
  }

  String skName(String k) => switch (k) {
    'm' => t.skM,
    'f' => t.skF,
    _ => t.skS,
  };

  void startSession(bool extra, {bool quick = false}) {
    sessionExtra = extra;
    sessionQuick = quick && !extra;
    final r = runner.run;
    if (r != null && r.mode == 'session' && r.quick != sessionQuick) runner.reset();
    go('session');
  }

  /// Opens a targeted flashcard drill on specific words (e.g. Tantangan Ingatan leeches) without altering saved round size.
  void startTargetedCards(List<Word> words) {
    final clean = [for (final d in words) if (band || d.l <= 6) d];
    if (clean.isEmpty) {
      go('card');
      return;
    }
    runner.pending = Pending('card', [for (final d in lm.spread(clean)) Item.card(d)]);
    go('card');
  }

  /// Opens a targeted quiz drill on specific words (defaults to each word's weakest skill or gentle meaning check).
  void startTargetedQuiz(List<Word> words, {String? type}) {
    final clean = [for (final d in words) if (band || d.l <= 6) d];
    if (clean.isEmpty) {
      go('quiz');
      return;
    }
    runner.pending = Pending('quiz', [
      for (final d in lm.spread(clean)) Item.q(d, type ?? lm.pickType(d)),
    ]);
    go('quiz');
  }

  /// Pre-empts an upcoming Review Cliff by pulling the soonest due/tomorrow words into a calm micro-review quiz.
  void startPreemptReview({int count = 10}) {
    final t = lm.now();
    final cands = <(double, Word)>[];
    lm.mem.forEach((id, e) {
      final d = lm.idx[id];
      if (d == null || (!band && d.l > 6)) return;
      final due = lm.nextDue(id);
      if (due != null && due <= 4.0) {
        cands.add((due, d));
      } else if (lm.rEff(id, e, t) < lm.dr()) {
        cands.add((-1.0, d));
      }
    });
    cands.sort((a, b) => a.$1.compareTo(b.$1));
    final picked = [for (final x in cands.take(count)) x.$2];
    if (picked.isEmpty) {
      startSession(false, quick: true);
      return;
    }
    runner.pending = Pending('quiz', [
      for (final d in lm.spread(picked)) Item.q(d, lm.pickType(d)),
    ]);
    go('quiz');
  }

  // ---------------------------------------------------------------- backup timing & Google Drive sync
  final DriveSyncController driveSync = DriveSyncController();
  int _lastDirtySig = -1;

  /// What Google Drive sync compares: every write of a progress key (`store.progressVer`, so practising a grammar
  /// point or BCT word again counts too; keys that only hold looks or settings do not) and the Syllabus Map's marks,
  /// which live in `xc_note` beside settings.
  int driveSig() => Object.hash(store.progressVer, jsJson(note['sy'] ?? const <String, dynamic>{}));

  /// Marks Google Drive sync dirty when local progress changed (no-op when disconnected).
  void noteDriveDirty() {
    if (!driveSync.state.connected) return;
    final sig = driveSig();
    if (sig != _lastDirtySig) {
      _lastDirtySig = sig;
      driveSync.markDirty(this);
    }
  }

  /// the progress [sig] that just reached Google Drive (what the sync itself merged in is not new progress)
  void driveSynced(int sig) => _lastDirtySig = sig;

  int nowMs() => lm.now() * 60000 + fsrs.epochMs;
  int practisedN([Map<String, List<num>>? st]) =>
      (st ?? lm.stats).values.where((e) => e.length > 1 && e[0] + e[1] > 0).length;
  /// the last backup: a saved or shared file (`xc_bk`) or, while connected, the last Google Drive sync
  int bkLastAt() {
    final t = store.get('xc_bk', 0);
    final f = t is num && t.isFinite && t > 0 ? t.toInt() : 0;
    final ds = driveSync.state;
    return ds.connected && ds.lastSyncMs > f ? ds.lastSyncMs : f;
  }

  int? bkAge() {
    final t = bkLastAt();
    return t > 0 ? ((nowMs() - t) / 864e5).floor() : null;
  }

  /// worth a reminder: some real progress, and no backup yet or the last one is over a month old (a quiet dot)
  bool bkDue() {
    final a = bkAge();
    return practisedN() >= 30 && (a == null || a > 30);
  }

  void bkNoted() {
    store.set('xc_bk', nowMs());
    notifyListeners();
  }

  // ---------------------------------------------------------------- daily reminder (Android)
  bool canRemind = false;
  Map<String, dynamic> rem = {'on': false, 'h': 19, 'm': 0};
  void loadRem() {
    final r = store.get('xc_rem', {});
    if (r is Map) {
      rem = {
        'on': r['on'] == true,
        'h': r['h'] is num ? (r['h'] as num).toInt() : 19,
        'm': r['m'] is num ? (r['m'] as num).toInt() : 0,
      };
    }
  }

  String _remKey = '';
  String remBody() {
    final p = memo('plan', () => lm.plan()), g = lm.goal;
    final min = math.max(5, p.minutes);
    return g != null && g['t'] != 'none'
        ? t.remGoal(min, g['t'] == 'exam' ? t.gExamChip(g['lv'], dateS(g['date'] as String)) : 'HSK ${g['lv']}')
        : t.remFree(min);
  }

  void syncReminder() {
    if (!canRemind) return;
    final o = {
      'on': rem['on'] == true,
      'h': rem['h'],
      'm': rem['m'],
      'title': t.remTitle,
      'body': remBody(),
      'channel': t.remChannel,
    };
    final k = json.encode(o);
    if (k == _remKey) return;
    _remKey = k;
    Native.I.setReminder(o);
  }

  void syncRest() {
    if (Native.I.isAndroid) Native.I.setRestDays(lm.rest);
  }

  // ---------------------------------------------------------------- the home-screen widget (Android)
  String _widgetLast = '';
  static const cardC = [
    '#a3a9b3',
    '#6fd08f',
    '#5cc8cf',
    '#6dbbea',
    '#94a3f5',
    '#bf9af0',
    '#ec8dbd',
    '#e8bd57',
    '#ff8f78',
    '#a7b4dc',
  ];
  String cardColour(int r) => r < 1 ? cardC[0] : (r > 9 || (r > 6 && !band) ? '#e6c36a' : cardC[r]);

  /// ready-made text for the widget (it cannot run the app's code): sent only when something changed
  void syncWidget(String today) {
    if (!Native.I.isAndroid) return;
    final r = lm.realm();
    final p = realmPct(r);
    final st = realmStage(r);
    final k = memo('streak', lm.streak);
    final adv = memo('advStats', () => AdvStats.compute(lm));
    final spk = SpeakingCopy(lang);
    final wCycle = spk.wWeekDays;
    final o = {
      'r': rn[r],
      'py': rpy[r],
      'm': L10.text(t.realmM[r]) + (r > 0 ? ' · ${realmHSK(r)}' : ''),
      'p': r > 0 ? p.clamp(0, 100) : 0,
      's': r > 0 && st != null ? '${sn[st.i]} ${L10.text(t.stageM[st.i])} · $p%' : t.rLine0,
      'tl': t.planT,
      't': plainText(today).trim(),
      'd': t.strDays(fmt(k.days)),
      'lit': k.today,
      'c': cardColour(r),
      'go': t.todoGo, // v14: the widget's Start (opens today's practice)
      // Study streak widget payload
      'streak': adv.currentStreak,
      'best': adv.bestStreak,
      'litDay': adv.todayEpochDay,
      'week': [for (final d in adv.weekStrip) d.state],
      'weekLbl': [for (final d in adv.weekStrip) wCycle[(d.isoWeekday - 1).clamp(0, 6)]],
      'wCycle': wCycle,
      'stUnit': spk.wStreakUnit,
      'stLit': spk.wStreakLit,
      'stRisk': spk.wStreakRisk,
      'stZero': spk.wStreakZero,
      'stBest': spk.wStreakBest(adv.bestStreak),
    };
    final j = json.encode(o);
    if (j != _widgetLast) {
      _widgetLast = j;
      Native.I.setWidget(o);
    }
    syncWords();
  }

  /// v1.4 the word widget (XueciWordWidget.kt): every word of the realm's HSK level, in list order, with the study
  /// language's meaning and sentence translation. Sent only when the level, the language or the words change; the
  /// widget keeps its own place (unit, word) on the phone.
  String _wordsKey = '';
  int get widgetLevel {
    final r = lm.realm();
    return r < 1 ? 1 : realmLv(r);
  }

  Map<String, Object?> wordsPayload() {
    final r = lm.realm();
    final l = widgetLevel;
    final t = this.t;
    return {
      'l': l,
      'r': rs[r.clamp(0, rs.length - 1)],
      'u': t.unit,
      'us': t.uS,
      'lb': [t.wPrevU, t.wNextU, t.wPrevW, t.wNextW],
      'w': [
        for (final d in by(l)) [d.u, d.h, d.s.join(' '), [for (final x in d.s) tone(x)].join(), m(d), d.z, tr(d)],
      ],
    };
  }

  /// the word widget opened a word: its level and unit in the List, the word found by its hanzi
  void openWidgetWord(String id) {
    // v14: the realm widget's Start
    if (id == '!session') {
      if (bctMode) setStudy('hsk');
      go('home');
      startSession(false);
      return;
    }
    final d = vocab.idx[id];
    if (d == null || !vocab.levels.contains(d.l)) return;
    level = d.l;
    unitBy[d.l] = d.u;
    q = d.h;
    shown = 60;
    saveUI();
    go('list');
  }

  void syncWords() {
    if (!Native.I.isAndroid) return;
    final l = widgetLevel;
    final k = '$l|$lang|${by(l).length}|${lm.realm()}';
    if (k == _wordsKey) return;
    _wordsKey = k;
    // a thousand words or more: built after the screen has settled, not inside the Home frame
    Timer(const Duration(milliseconds: 1500), () => Native.I.setWords(json.encode(wordsPayload())));
  }

  void changed() {
    noteDriveDirty();
    notifyListeners();
  }

  /// The engine's views of the data (soul, streak, stability, advice…) cost real time on a phone, and several screens
  /// and rebuilds ask for the same ones. They are kept while progress data, minute, TTS state, and band are unchanged.
  final Map<String, Object?> _memo = {};
  int _memoVer = -1, _memoMin = -1;
  bool _memoTts = false, _memoBand = false;

  /// v14 Home: the words that are due now, most faded first (the chips under today's card)
  List<Word> dueWords(int n) => memo('dueW$n', () {
    final t = lm.now(), r = lm.dr();
    final l = <(double, Word)>[];
    lm.mem.forEach((id, e) {
      final d = lm.idx[id];
      if (d == null) return;
      final rr = lm.rEff(id, e, t);
      if (rr < r) l.add((rr, d));
    });
    l.sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final x in l.take(n)) x.$2];
  });

  T memo<T>(String key, T Function() f) {
    final v = store.progressVer, m = lm.now(), ts = ttsOK, bd = band;
    if (v != _memoVer || m != _memoMin || ts != _memoTts || bd != _memoBand) {
      _memo.clear();
      _memoVer = v;
      _memoMin = m;
      _memoTts = ts;
      _memoBand = bd;
    }
    if (_memo.containsKey(key)) return _memo[key] as T;
    final r = f();
    _memo[key] = r;
    return r;
  }

  /// Counts every app state change; screens listen directly without triggering Theme InheritedWidget broadcasts.
  int tick = 0;
  final ValueNotifier<int> uiVer = ValueNotifier(0);
  @override
  void notifyListeners() {
    tick++;
    uiVer.value = tick;
    super.notifyListeners();
  }
}

/// one line of a recording for [App.sayScript]: what is said, the speaker's pitch and voice (null = the voice in
/// use), the silence after it (ms) and the row (question) it belongs to
class TtsLine {
  final String text;
  final double pitch;
  final String? voice;
  final int gapMs, row;
  const TtsLine(this.text, {this.pitch = 1.0, this.voice, this.gapMs = 0, this.row = -1});
}
