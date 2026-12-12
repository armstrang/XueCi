/// Progress backup & cross-device smart merge:
/// - Binary `.huhulingo` file & Google Drive format: `"HUHU2\n"` + deflate-raw(JSON v3 with full answer logs).
/// - Legacy text codes (backward compatible with v1.x/v2.0): `"XUECI1:"` + base64url(deflate-raw(JSON)) or `"XUECI0:"` +
///   base64url(JSON). Automatically accepted when importing `.txt` files too.
/// - Smart Merge (`RestoreMode.merge`) combines progress across two devices without losing recent reviews, streak days,
///   answer logs, grammar, BCT, HSKK, rewards, Sharp Ear, look backs, Syllabus Map marks, or earned realms.
/// - Local Pre-Restore Undo Snapshot lets the learner revert the last restore with one tap.
library;

import 'dart:convert';
import 'dart:io' show File, RawZLibFilter, ZLibCodec;
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import '../data/words.dart' show langs;
import '../engine/js.dart';
import '../engine/model.dart';
import '../i18n/l10.dart' show jsTruthy;
import 'app.dart';
import 'me.dart';
import 'grammar.dart' show gramBooks;
import 'hskk.dart';
import 'lesson/marks.dart' show LessonMarks;
import 'mastery.dart';
import 'native.dart';
import 'speaking_i18n.dart' show SpeakingCopy;
import 'speech.dart' show spkLevels;
import 'syllabus.dart' show SyllabusEngine;
import 'tone_pairs.dart' show cleanTonePairs, mergeTonePairs, setTonePairs;

String _b64(List<int> u) => base64Url.encode(u).replaceAll('=', '');
List<int> _unb64(String t) {
  var s = t;
  while (s.length % 4 != 0) {
    s += '=';
  }
  return base64Url.decode(s);
}

const int _maxDecompressedBytes = 16 * 1024 * 1024; // 16 MB safety cap against zip-bomb payloads
const List<int> _huhuMagic = [0x48, 0x55, 0x48, 0x55, 0x32, 0x0A]; // "HUHU2\n"
final _rawEnc = ZLibCodec(raw: true, level: 9);

/// Inflates a backup, refusing more than [_maxDecompressedBytes]. The bytes are gathered in a [BytesBuilder] (one
/// byte each; a growing `List<int>` took 8 bytes per byte, over 128 MB for a big backup).
Uint8List _decodeBounded(List<int> compressed) {
  final filter = RawZLibFilter.inflateFilter(raw: true);
  final out = BytesBuilder(copy: false);
  filter.process(compressed, 0, compressed.length);
  while (true) {
    final chunk = filter.processed(flush: true);
    if (chunk == null) break;
    out.add(chunk);
    if (out.length > _maxDecompressedBytes) {
      throw const FormatException('Backup payload exceeds size limit');
    }
  }
  return out.takeBytes();
}

/// The JSON inside a backup ([deflated]: raw deflate, else plain UTF-8), read on a background isolate (v2.0.8) so
/// a big backup neither stalls the screen nor holds its decompressed copy on the screen's thread.
Future<Object?> _readJson(List<int> data, {required bool deflated}) async {
  Object? work() => json.decode(utf8.decode(deflated ? _decodeBounded(data) : data));
  try {
    return await Isolate.run(work);
  } on IsolateSpawnException {
    return work(); // no isolate on this host: read it here, as before
  }
}

Map<String, Object?> _buildPayload(App a, {required bool includeLogs}) {
  final lm = a.lm;
  final mem = lm.exportMem();
  final days = lm.studyDays().toList()..sort();
  final dn = a.store.get('xc_dn', null);
  final amb = a.store.get('xc_amb', null);
  final game = a.store.get('xc_game', null);
  final logs = includeLogs ? lm.allLog() : const <LogE>[];
  return {
    'app': 'xueci',
    'v': includeLogs ? 3 : 2,
    'at': a.nowMs(),
    'stats': lm.stats,
    'mem': {for (final e in mem.entries) e.key: e.value.toJson()},
    if (includeLogs && logs.isNotEmpty) 'log': [for (final e in logs) e.toJson()],
    'goal': lm.goal,
    'w': lm.params,
    if (lm.wMeta != null) 'wm': lm.wMeta,
    'lvl': lm.lvInfo,
    'rest': lm.rest,
    'tests': lm.tests,
    'mock': lm.mocks,
    if (a.spkLog.j.isNotEmpty) 'spk': a.spkLog.j,
    if (a.gprog.j.isNotEmpty) 'gram': a.gprog.j,
    if (a.bprog.j.isNotEmpty) 'bct': a.bprog.j,
    if (dn is Map && dn.isNotEmpty) 'dn': dn,
    if (amb is List && amb.isNotEmpty) 'amb': amb,
    if (game is Map && game.isNotEmpty) 'game': game,
    'rw': ?a.rw.exportJ(),
    if (a.ear.j.isNotEmpty) 'ear': a.ear.j,
    'wrap': ?a.wraps.exportJ(),
    // the Syllabus Map's marks (app.note['sy']): Stage 0, missions, test-outs, notes opened; always written, even empty,
    // so a full replace (and the undo snapshot) sets them exactly
    'sy': cleanSyllabusMarks(a.note['sy']) ?? <String, dynamic>{},
    // the marks follow the rules of two dialogues per HSK 3–6 chapter (Dec 2026); a backup without it is converted.
    // 3 (v2.1): chapters finished before the patterns had to be used in their dialogues are already in `dn`
    'syv': 3,
    // the guided lessons (2.1, app/lesson/marks.dart): steps, scores, seals (`note['sl']`) and the days a chapter's
    // pattern was used right (`note['sp']`); always written like `sy`, so a full replace sets them exactly
    'sl': LessonMarks.clean(a.note['sl']) ?? <String, dynamic>{},
    'sp': LessonMarks.cleanPatterns(a.note['sp']) ?? <String, dynamic>{},
    // Tone Pairs' tally (app.note['tp']); always written, so a full replace sets it exactly
    'tp': cleanTonePairs(a.note['tp']) ?? <String, dynamic>{},
    // 你's profile (app/me.dart, note['me']); left out until it was made
    if (Me.clean(a.note[Me.key]) != null) 'me': Me.clean(a.note[Me.key]),
    'days': days.length > 730 ? days.sublist(days.length - 730) : days,
    'ui': {
      'level': a.level,
      'unitBy': {for (final e in a.unitBy.entries) '${e.key}': e.value},
      'qt': a.qType,
      if (a.mockShort) 'mks': 1,
      if (a.spk != 'n') 'spk': a.spk,
      if (a.hkLv != 1) 'hk': a.hkLv,
      if (a.gramBook != 'h3') 'gb': a.gramBook,
      if (a.study != 'hsk') 'sm': a.study,
      if (a.ttsRate != 0.9) 'tr': a.ttsRate,
      if (a.ttsVoice != null && a.ttsVoice!.isNotEmpty) 'tv': a.ttsVoice,
      'bx': ?a.bctExam,
    },
    'lang': a.langPref,
    'theme': a.theme,
  };
}

/// Legacy single-line text code (kept for backward compatibility & tests).
String makeCode(App a) => 'XUECI1:${_b64(_rawEnc.encode(utf8.encode(jsJson(_buildPayload(a, includeLogs: false)))))}';

/// Compact compressed binary `.huhulingo` payload (includes full answer logs by default).
Uint8List makeBackupBytes(App a, {bool includeLogs = true}) =>
    _bytesOf(jsJson(_buildPayload(a, includeLogs: includeLogs)));

Uint8List _bytesOf(String payloadJson) {
  final compressed = _rawEnc.encode(utf8.encode(payloadJson));
  final out = Uint8List(_huhuMagic.length + compressed.length);
  out.setRange(0, _huhuMagic.length, _huhuMagic);
  out.setRange(_huhuMagic.length, out.length, compressed);
  return out;
}

/// Suggested default filename for a `.huhulingo` backup file.
String backupFilename(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return 'Huhu-Chinese-$y-$m-$day.huhulingo';
}

enum RestoreMode { merge, replace }

/// A checked backup snapshot, ready to apply via [RestoreMode.merge] or [RestoreMode.replace].
class Restore {
  final Map<String, List<num>> stats;
  final int at;
  final Object? ui, lang, theme, w, wm, lvl, rest, tests, mock, days, spk, gram, bct, dn, amb, game, rw, ear, wrap;

  /// the Syllabus Map's marks, checked; null = the backup was made before they were backed up (keep this phone's)
  final Map<String, dynamic>? sy;

  /// [sy] already follows the two-dialogue rules (`syv` 2); false = made before them, converted when applied
  final bool syNew;

  /// [sy] already keeps the chapters finished before v2.1 (`syv` 3); false = they are found when applied
  final bool syDone;
  /// the guided lessons' marks and pattern days; null = the backup was made before 2.1 (keep this phone's)
  final Object? sl, sp;
  /// Tone Pairs' tally (`note['tp']`); null = the backup was made before it was backed up (keep this phone's)
  final Object? tp;

  /// 你's profile (`note['me']`); null = none in the backup (keep this phone's)
  final Object? me;
  final Map<String, Mem>? mem;
  final List<LogE>? logs;
  final bool hasGoal;
  final Object? goal;
  Restore({
    required this.stats,
    required this.at,
    this.ui,
    this.lang,
    this.theme,
    this.mem,
    this.logs,
    required this.hasGoal,
    this.goal,
    this.w,
    this.wm,
    this.lvl,
    this.rest,
    this.tests,
    this.mock,
    this.days,
    this.spk,
    this.gram,
    this.bct,
    this.dn,
    this.amb,
    this.game,
    this.rw,
    this.ear,
    this.wrap,
    this.sy,
    this.syNew = false,
    this.syDone = false,
    this.sl,
    this.sp,
    this.tp,
    this.me,
  });
  bool get gate => lvl is Map && jsTruthy((lvl as Map)['gate']);
  int get logCount => logs?.length ?? 0;
  int get realm => (lvl is Map && (lvl as Map)['r'] is num) ? ((lvl as Map)['r'] as num).toInt() : 0;
}

bool _hasMagic(Uint8List b) {
  if (b.length <= _huhuMagic.length) return false;
  for (var i = 0; i < _huhuMagic.length; i++) {
    if (b[i] != _huhuMagic[i]) return false;
  }
  return true;
}

Future<Restore?> _parsePayloadMap(App a, Object? o) async {
  if (o is! Map || o['app'] != 'xueci' || o['stats'] is! Map) return null;
  var lvl = o['lvl'];
  if (lvl is Map && jsTruthy(lvl['gate'])) {
    final h = lvl['hist'] is List ? lvl['hist'] as List : const [];
    final bt = h.any((e) => e is List && e.length > 2 && e[0] is num && (e[0] as num) >= 7 && e[2] == 'bt');
    final mm = o['mem'] is Map ? o['mem'] as Map : const {};
    final six = a.by(6);
    final solid6 = six.where((d) {
      final e = mm[d.id];
      return e is Map && e['w'] is List && (e['w'] as List).length > 1 && e['w'][1] is num && (e['w'][1] as num) >= 10;
    }).length;
    if (!bt || solid6 < six.length * .5) {
      lvl = Map<String, dynamic>.from(lvl)
        ..remove('gate')
        ..remove('gs');
    }
  }
  final extra = lvl is Map && jsTruthy(lvl['gate']) && !a.band ? await a.bandIds() : null;
  bool known(String k) => a.vocab.idx.containsKey(k) || (extra != null && extra.contains(k));
  final st = <String, List<num>>{};
  (o['stats'] as Map).forEach((k, e) {
    if (!known('$k') || e is! List || e.length < 2 || !e.every((x) => x is num && x.isFinite && x >= 0)) return;
    final r = (e[0] as num).floor(), w = (e[1] as num).floor();
    st['$k'] = [r, w, ((e.length > 2 ? e[2] as num : r - w).floor()).clamp(0, maxL)];
  });

  List<LogE>? logs;
  if (o['log'] is List) {
    final rawLogs = o['log'] as List;
    final parsed = <LogE>[];
    for (final item in rawLogs) {
      final e = LogE.fromJson(item);
      if (e != null && known(e.id)) parsed.add(e);
      if (parsed.length >= 30000) break;
    }
    logs = parsed;
  }

  return Restore(
    stats: st,
    at: o['at'] is num && (o['at'] as num) > 0 ? (o['at'] as num).toInt() : a.nowMs(),
    ui: o['ui'],
    lang: o['lang'],
    theme: o['theme'],
    mem: o['mem'] != null ? a.lm.importMem(o['mem'], extra) : null,
    logs: logs,
    hasGoal: o.containsKey('goal'),
    goal: o['goal'],
    w: o['w'],
    wm: o['wm'],
    lvl: lvl,
    rest: o['rest'],
    tests: o['tests'],
    mock: o['mock'],
    days: o['days'],
    spk: o['spk'],
    gram: o['gram'],
    bct: o['bct'],
    dn: o['dn'],
    amb: o['amb'],
    game: o['game'],
    rw: o['rw'],
    ear: o['ear'],
    wrap: o['wrap'],
    sy: o.containsKey('sy') ? (cleanSyllabusMarks(o['sy']) ?? <String, dynamic>{}) : null,
    syNew: o['syv'] is num && (o['syv'] as num) >= 2,
    syDone: o['syv'] is num && (o['syv'] as num) >= 3,
    sl: o.containsKey('sl') ? (o['sl'] ?? const <String, dynamic>{}) : null,
    sp: o.containsKey('sp') ? (o['sp'] ?? const <String, dynamic>{}) : null,
    tp: o.containsKey('tp') ? (o['tp'] ?? const <String, dynamic>{}) : null,
    me: Me.clean(o['me']),
  );
}

// ---------------------------------------------------------------- Syllabus marks (app.note['sy'])

/// the mark lists of the Syllabus Map: finished Stage 0 lessons, grammar marks, missions (`t2:<chapter>` = its second
/// dialogue), writing bonuses, culture notes opened, test-outs, chapters kept sealed from before the second dialogues
/// (lib/app/syllabus.dart)
const syllabusMarkLists = ['s0', 'g', 'm', 'st', 'ch', 'to', 'dn'];
final _syId = RegExp(r'^[A-Za-z0-9:._-]{1,40}$');

/// Only the known marks, each list of short ids, sorted and without repeats; `s0s` (Stage 0 skipped) and `rj` (last
/// realm jump, minutes) as they are. Null when there is nothing to keep or [raw] is not a map.
Map<String, dynamic>? cleanSyllabusMarks(Object? raw) {
  if (raw is! Map) return null;
  final out = <String, dynamic>{};
  for (final k in syllabusMarkLists) {
    final v = raw[k];
    if (v is! List) continue;
    final ids = <String>{
      for (final x in v)
        if ((x is String || x is int) && _syId.hasMatch('$x')) '$x',
    }.toList()
      ..sort();
    if (ids.isNotEmpty) out[k] = ids.length > 600 ? ids.sublist(0, 600) : ids;
  }
  if (raw['s0s'] == true) out['s0s'] = true;
  final rj = raw['rj'];
  if (rj is num && rj.isFinite && rj > 0) out['rj'] = rj;
  return out.isEmpty ? null : out;
}

/// Two phones' marks together: every list joined, Stage 0 skipped on either, the later realm jump.
Map<String, dynamic>? mergeSyllabusMarks(Object? cur, Object? inc) {
  final a = cleanSyllabusMarks(cur), b = cleanSyllabusMarks(inc);
  if (a == null) return b;
  if (b == null) return a;
  final out = <String, dynamic>{};
  for (final k in syllabusMarkLists) {
    final ids = <String>{...?(a[k] as List?)?.cast<String>(), ...?(b[k] as List?)?.cast<String>()}.toList()..sort();
    if (ids.isNotEmpty) out[k] = ids;
  }
  if (a['s0s'] == true || b['s0s'] == true) out['s0s'] = true;
  final rj = math.max((a['rj'] as num?) ?? 0, (b['rj'] as num?) ?? 0);
  if (rj > 0) out['rj'] = rj;
  return cleanSyllabusMarks(out);
}

/// Sets the marks a restore brings ([sy]: the backup's, or both phones' joined; this phone's own were turned to the
/// two-dialogue rules in [applyRestore]). A backup made before those rules has its missions and old seals converted.
void _applySyllabusMarks(App a, Restore b, Map<String, dynamic>? sy) {
  _setSyllabusMarks(a, sy);
  if (!b.syNew && b.sy != null) SyllabusEngine.adoptOldMarks(a, b.sy!);
  if (!b.syDone && b.sy != null) SyllabusEngine.adoptOldDone(a);
}

void _setSyllabusMarks(App a, Map<String, dynamic>? sy) {
  if (sy == null || sy.isEmpty) {
    if (!a.note.containsKey('sy')) return;
    a.note.remove('sy');
  } else {
    a.note['sy'] = sy;
  }
  a.saveNote();
}

/// Reads either a binary `.huhulingo` (`HUHU2\n`) file or a text file containing a legacy `XUECI1:`/`XUECI0:` code.
Future<Restore?> readBackupBytes(App a, Uint8List bytes) async {
  if (bytes.isEmpty || bytes.length > _maxDecompressedBytes) return null;
  if (_hasMagic(bytes)) {
    try {
      final o = await _readJson(Uint8List.sublistView(bytes, _huhuMagic.length), deflated: true);
      return await _parsePayloadMap(a, o);
    } catch (_) {
      return null;
    }
  }
  try {
    final txt = utf8.decode(bytes, allowMalformed: true);
    return await readCode(a, txt);
  } catch (_) {
    return null;
  }
}

/// Finds a legacy code inside any text and checks every entry; null when there is none or it is broken.
Future<Restore?> readCode(App a, String text) async {
  final m = RegExp(r'XUECI([01]):([A-Za-z0-9_-]+)').firstMatch(text.replaceAll(RegExp(r'\s+'), ''));
  if (m == null) return null;
  try {
    final u = _unb64(m.group(2)!);
    final deflated = m.group(1) == '1';
    if (!deflated && u.length > _maxDecompressedBytes) return null;
    final o = await _readJson(u, deflated: deflated);
    return await _parsePayloadMap(a, o);
  } catch (_) {
    return null;
  }
}

// ---------------------------------------------------------------- Pre-Restore Undo Snapshot
Uint8List? _memUndoBytes;
int? _memUndoAt;
const _undoFileName = 'pre-restore.huhulingo';

Future<File?> _undoFile() async {
  final dir = await Native.I.filesDir();
  if (dir == null || dir.isEmpty) return null;
  return File('$dir/$_undoFileName');
}

/// Captures a local safety snapshot before applying any restore so the user can revert with one tap. False when it
/// could not be saved to the phone (it is still kept in memory, so Undo works until the app is closed).
Future<bool> saveUndoSnapshot(App a, {Uint8List? bytes}) async {
  final snap = bytes ?? makeBackupBytes(a, includeLogs: true);
  final at = a.nowMs();
  _memUndoBytes = snap;
  _memUndoAt = at;
  try {
    final f = await _undoFile();
    if (f == null) return false;
    await f.writeAsBytes(snap, flush: true);
    return true;
  } catch (_) {
    return false;
  }
}

/// v2.0.8: whether the last [applyRestore] could not save its Undo copy to the phone (the backup sheet says so)
bool undoNotSaved = false;

/// Returns the timestamp (ms) of the available pre-restore undo snapshot, or null if none exists.
Future<int?> undoSnapshotAt() async {
  if (_memUndoBytes != null && _memUndoAt != null) return _memUndoAt;
  try {
    final f = await _undoFile();
    if (f != null && await f.exists()) {
      final stat = await f.stat();
      return stat.modified.millisecondsSinceEpoch;
    }
  } catch (_) {}
  return null;
}

Future<bool> hasUndoSnapshot() async => (await undoSnapshotAt()) != null;

Future<void> clearUndoSnapshot() async {
  _memUndoBytes = null;
  _memUndoAt = null;
  try {
    final f = await _undoFile();
    if (f != null && await f.exists()) await f.delete();
  } catch (_) {}
}

/// Reverts the last restore using the saved pre-restore snapshot and clears it.
Future<bool> restoreUndoSnapshot(App a) async {
  Uint8List? bytes = _memUndoBytes;
  if (bytes == null) {
    try {
      final f = await _undoFile();
      if (f != null && await f.exists()) bytes = await f.readAsBytes();
    } catch (_) {}
  }
  if (bytes == null || bytes.isEmpty) return false;
  final snap = await readBackupBytes(a, bytes);
  if (snap == null) return false;
  final ok = await applyRestore(a, snap, mode: RestoreMode.replace, saveUndo: false);
  if (ok) await clearUndoSnapshot();
  return ok;
}

// ---------------------------------------------------------------- Apply (Replace & Smart Merge)

/// Applies a checked backup in place (full replace — preserves legacy `applyCode` contract).
Future<bool> applyCode(App a, Restore b) => applyRestore(a, b, mode: RestoreMode.replace, saveUndo: false);

/// Applies a checked backup using [mode] (`merge` or `replace`), optionally saving an Undo snapshot first.
Future<bool> applyRestore(
  App a,
  Restore b, {
  RestoreMode mode = RestoreMode.replace,
  bool saveUndo = true,
}) async {
  if (b.gate && !a.band) {
    try {
      await a.openBand();
    } catch (_) {
      a.toast(a.t.dataFail);
      return false;
    }
  }
  // this phone's own Syllabus marks follow the two-dialogue rules before anything of the backup arrives
  if (b.sy != null) SyllabusEngine.beforeRestore(a);
  // v2.0.8: the restore writes part after part. When one part fails on odd data, everything goes back to this
  // copy of the progress from just before, so the phone never keeps half old, half new progress.
  final before = jsJson(_buildPayload(a, includeLogs: true));
  undoNotSaved = false;
  if (saveUndo) undoNotSaved = !await saveUndoSnapshot(a, bytes: _bytesOf(before));
  try {
    if (mode == RestoreMode.merge) {
      return await _applyMerge(a, b);
    }
    return await _applyReplace(a, b);
  } catch (_) {
    try {
      final back = await _parsePayloadMap(a, json.decode(before));
      if (back != null) await _applyReplace(a, back);
    } catch (_) {}
    a.toast(SpeakingCopy(a.lang).bkRolledBack, 5000);
    return false;
  }
}

Future<bool> _applyReplace(App a, Restore b) async {
  final lm = a.lm;
  // Clear prior answer logs, then restore logs if this backup carries them (HUHU2).
  lm.clearLogs();
  if (b.logs != null && b.logs!.isNotEmpty) {
    lm.restoreLogs(b.logs!);
  }
  lm.stats = b.stats;
  lm.saveStats();
  if (b.hasGoal) {
    lm.replace(b.mem ?? {}, goal_: b.goal, w: b.w, wm: b.wm);
  } else {
    lm.replace(b.mem ?? {}, w: b.w, wm: b.wm);
  }
  lm.restoreLevel(b.lvl);
  lm.restoreExtra({
    'tests': b.tests,
    'rest': b.rest,
    'days': b.days,
    'mock': b.mock,
    'amb': b.amb,
    'game': b.game,
  });
  final spk = SpkLog.clean(b.spk);
  a.setSpkLog(spk ?? <String, dynamic>{});
  a.gprog.restore(b.gram);
  a.bprog.restore(b.bct);
  if (b.dn is Map) {
    final dn = b.dn as Map;
    final n = dn['n'] is num && (dn['n'] as num) >= 0 ? (dn['n'] as num).toInt() : 0;
    final r = dn['r'] is List ? [for (final x in dn['r'] as List) if (x is num) x.toInt()] : <int>[];
    if (n > 0 || r.isNotEmpty) {
      a.store.set('xc_dn', {'n': n, 'r': r});
    }
  }
  a.rw.restore(b.rw);
  a.ear.restore(b.ear);
  a.wraps.restore(b.wrap);
  // a backup from before the syllabus marks were backed up says nothing about them: this phone's stay
  if (b.sy != null) _applySyllabusMarks(a, b, b.sy);
  LessonMarks.restore(a, b.sl, b.sp);
  if (b.tp != null) setTonePairs(a, cleanTonePairs(b.tp));
  if (b.me != null) a.note[Me.key] = b.me;
  a.syncRest();
  await _applyUiPrefs(a, b);
  a.setLevel(a.level);
  return true;
}

double _memLastT(Mem m) => m.w.length >= 3 ? m.w[2] : -1;

Mem _mergeMem(Mem a, Mem b) {
  final aNewer = _memLastT(a) >= _memLastT(b);
  final primary = aNewer ? a : b;
  final other = aNewer ? b : a;
  List<double>? pickSk(List<double>? sa, List<double>? sb) {
    if (sa == null) return sb == null ? null : List.of(sb);
    if (sb == null) return List.of(sa);
    final ta = sa.length >= 3 ? sa[2] : -1;
    final tb = sb.length >= 3 ? sb[2] : -1;
    return List.of(ta >= tb ? sa : sb);
  }

  final firstSeen = (a.i > 0 && b.i > 0) ? math.min(a.i, b.i) : math.max(a.i, b.i);
  final firstSolid = (a.k != null && b.k != null) ? math.min(a.k!, b.k!) : (a.k ?? b.k);
  final legacyL = (a.L != null && b.L != null) ? math.max(a.L!, b.L!) : (a.L ?? b.L);
  return Mem(
    w: List.of(primary.w.isNotEmpty ? primary.w : other.w),
    i: firstSeen,
    L: legacyL,
    p: primary.p ?? other.p,
    k: firstSolid,
    m: pickSk(a.m, b.m),
    f: pickSk(a.f, b.f),
    s: pickSk(a.s, b.s),
  );
}

Map<String, List<num>> _mergeFiveTupleMap(Map<String, List<num>> cur, Object? raw) {
  final out = <String, List<num>>{
    for (final e in cur.entries) e.key: List<num>.of(e.value),
  };
  if (raw is! Map) return out;
  raw.forEach((k, v) {
    if (k is! String || v is! List || v.length != 5 || !v.every((x) => x is num && x.isFinite)) return;
    final d = (v[0] as num).toDouble();
    final s = (v[1] as num).toDouble();
    final t = jsRound(v[2] as num);
    final n = (v[3] as num).toInt();
    final r = (v[4] as num).toInt();
    if (d < 1 || d > 10 || s <= 0 || n < 0 || r < 0 || r > n) return;
    final prev = out[k];
    if (prev == null || t > prev[2] || (t == prev[2] && n > prev[3])) {
      out[k] = [d, s, t, n, r];
    }
  });
  return out;
}

Map<String, dynamic> _mergeSpk(Map<String, dynamic> cur, Object? raw) {
  final inc = SpkLog.clean(raw);
  if (inc == null) return Map<String, dynamic>.from(cur);
  final out = Map<String, dynamic>.from(cur);

  // Merge mock exams deduplicated by (timestamp, level)
  final mockMap = <String, List>{};
  for (final src in [cur['m'], inc['m']]) {
    if (src is List) {
      for (final x in src) {
        if (x is List && x.length >= 4) mockMap['${x[0]}:${x[1]}'] = x;
      }
    }
  }
  if (mockMap.isNotEmpty) {
    final list = mockMap.values.toList()..sort((a, b) => (a[0] as num).compareTo(b[0] as num));
    out['m'] = list.length > 50 ? list.sublist(list.length - 50) : list;
  }

  // Merge counters (take max per key)
  for (final key in const ['n', 'c']) {
    final m = <String, int>{};
    for (final src in [cur[key], inc[key]]) {
      if (src is Map) {
        src.forEach((k, v) {
          if (v is num) {
            final iv = v.toInt();
            m['$k'] = math.max(m['$k'] ?? 0, iv);
          }
        });
      }
    }
    if (m.isNotEmpty) out[key] = m;
  }

  // Merge daily speaking stats (keep higher count for same day)
  final days = <String, List<int>>{};
  for (final src in [cur['d'], inc['d']]) {
    if (src is Map) {
      src.forEach((k, v) {
        if (v is List && v.length == 2 && v.every((x) => x is num)) {
          final c = (v[0] as num).toInt(), sum = (v[1] as num).toInt();
          final prev = days['$k'];
          if (prev == null || c > prev[0]) days['$k'] = [c, sum];
        }
      });
    }
  }
  if (days.isNotEmpty) {
    final keep = days.keys.map(int.tryParse).whereType<int>().toList()..sort();
    for (final k in keep.take(math.max(0, keep.length - 30))) {
      days.remove('$k');
    }
    out['d'] = days;
  }
  return out;
}

Map<String, dynamic>? _mergeLvl(Map<String, dynamic>? cur, Object? raw) {
  if (raw is! Map) return cur;
  if (cur == null) return Map<String, dynamic>.from(raw);
  final out = Map<String, dynamic>.from(cur);
  final curR = cur['r'] is num ? (cur['r'] as num).toInt() : 0;
  final incR = raw['r'] is num ? (raw['r'] as num).toInt() : 0;
  if (incR > curR) {
    out['r'] = incR;
    if (raw['lv'] is num) out['lv'] = raw['lv'];
    if (raw['at'] is num) out['at'] = raw['at'];
    if (raw['src'] is String) out['src'] = raw['src'];
  }
  if (jsTruthy(raw['gate']) && !jsTruthy(out['gate'])) out['gate'] = raw['gate'];
  if (jsTruthy(raw['gs']) && !jsTruthy(out['gs'])) out['gs'] = raw['gs'];
  final curPt = cur['pt'] is num ? (cur['pt'] as num).toInt() : 0;
  final incPt = raw['pt'] is num ? (raw['pt'] as num).toInt() : 0;
  if (incPt > curPt) {
    out['pt'] = raw['pt'];
    if (raw['th'] != null) out['th'] = raw['th'];
    if (raw['per'] != null) out['per'] = raw['per'];
  }
  // Merge history entries deduplicated by (level, timestamp, source)
  final histMap = <String, List>{};
  for (final src in [cur['hist'], raw['hist']]) {
    if (src is List) {
      for (final e in src) {
        if (e is List && e.length >= 3) histMap['${e[0]}:${e[1]}:${e[2]}'] = e;
      }
    }
  }
  if (histMap.isNotEmpty) {
    final hist = histMap.values.toList()..sort((a, b) => (a[1] as num).compareTo(b[1] as num));
    out['hist'] = hist;
  }
  return out;
}

Map<String, dynamic>? _mergeRewards(Map<String, dynamic>? cur, Object? raw) {
  if (raw is! Map) return cur;
  final out = cur == null ? <String, dynamic>{} : Map<String, dynamic>.from(cur);
  for (final key in const ['g', 'u']) {
    final m = <String, dynamic>{};
    for (final src in [out[key], raw[key]]) {
      if (src is Map) {
        src.forEach((k, v) {
          if (v is num) {
            final prev = m['$k'];
            // Preserve earliest earned timestamp
            m['$k'] = (prev is num && prev < v) ? prev : v;
          }
        });
      }
    }
    if (m.isNotEmpty) out[key] = m;
  }
  if (out['t'] == null && raw['t'] is String) out['t'] = raw['t'];
  if (raw['c'] is Map) {
    final curC = out['c'] is Map ? Map<String, dynamic>.from(out['c'] as Map) : <String, dynamic>{};
    final incC = raw['c'] as Map;
    final curN = curC['n'] is num ? (curC['n'] as num).toInt() : 0;
    final incN = incC['n'] is num ? (incC['n'] as num).toInt() : 0;
    if (incN > curN) curC['n'] = incN;
    final used = <int>{};
    for (final src in [curC['u'], incC['u']]) {
      if (src is List) {
        for (final x in src) {
          if (x is num) used.add(x.toInt());
        }
      }
    }
    if (used.isNotEmpty) curC['u'] = used.toList()..sort();
    if (curC.isNotEmpty) out['c'] = curC;
  }
  return out.isEmpty ? null : out;
}

Map<String, dynamic> _mergeEar(Map<String, dynamic> cur, Object? raw) {
  if (raw is! Map) return Map<String, dynamic>.from(cur);
  final pOut = <String, List<int>>{};
  for (final src in [cur['p'], raw['p']]) {
    if (src is Map) {
      src.forEach((k, v) {
        if (v is List) {
          final days = <int>{...(pOut['$k'] ?? const [])};
          for (final x in v) {
            if (x is num) days.add(x.toInt());
          }
          final sorted = days.toList()..sort();
          pOut['$k'] = sorted.length > 3 ? sorted.sublist(sorted.length - 3) : sorted;
        }
      });
    }
  }
  final wOut = <String, num>{};
  for (final src in [cur['w'], raw['w']]) {
    if (src is Map) {
      src.forEach((k, v) {
        if (v is num) wOut['$k'] = math.max(wOut['$k'] ?? 0, v);
      });
    }
  }
  return {'p': pOut, 'w': wOut};
}

Map<String, dynamic>? _mergeWraps(Map<String, dynamic>? cur, Object? raw) {
  if (raw is! Map || raw['w'] is! Map) return cur;
  final w = <String, dynamic>{};
  if (cur != null && cur['w'] is Map) {
    (cur['w'] as Map).forEach((k, v) => w['$k'] = v);
  }
  (raw['w'] as Map).forEach((k, v) {
    if (v is! Map) return;
    final prev = w['$k'];
    if (prev is! Map || ((v['a'] as num? ?? 0) > (prev['a'] as num? ?? 0))) {
      w['$k'] = v;
    }
  });
  return w.isEmpty ? null : {'w': w};
}

Future<bool> _applyMerge(App a, Restore b) async {
  final lm = a.lm;
  final wasNewbie = a.isNewbie();

  // 1. Merge FSRS word memory (per word, latest review wins + preserve earliest firstSeen/firstSolid)
  final mergedMem = <String, Mem>{
    for (final e in lm.mem.entries) e.key: e.value.clone(),
  };
  if (b.mem != null) {
    b.mem!.forEach((id, inc) {
      final prev = mergedMem[id];
      mergedMem[id] = prev == null ? inc.clone() : _mergeMem(prev, inc);
    });
  }

  // 2. Merge per-word stats (keep higher practice counts and max level)
  final mergedStats = <String, List<num>>{
    for (final e in lm.stats.entries) e.key: List<num>.of(e.value),
  };
  b.stats.forEach((id, inc) {
    final prev = mergedStats[id];
    if (prev == null) {
      mergedStats[id] = List<num>.of(inc);
    } else {
      final pr = prev[0].toInt(), pw = prev[1].toInt(), pl = prev[2].toInt();
      final ir = inc[0].toInt(), iw = inc[1].toInt(), il = inc[2].toInt();
      mergedStats[id] = [math.max(pr, ir), math.max(pw, iw), math.max(pl, il).clamp(0, maxL)];
    }
  });

  // 3. Merge answer logs deduplicated by (t, id, q, g, ms)
  if (b.logs != null && b.logs!.isNotEmpty) {
    final logMap = <String, LogE>{};
    for (final e in lm.allLog()) {
      logMap['${e.t}|${e.id}|${e.q}|${e.g}|${e.ms}'] = e;
    }
    for (final e in b.logs!) {
      logMap['${e.t}|${e.id}|${e.q}|${e.g}|${e.ms}'] = e;
    }
    lm.restoreLogs(logMap.values.toList());
  }

  // 4. Commit merged stats, memory, goal, and FSRS params
  lm.stats = mergedStats;
  lm.saveStats();
  final useGoal = lm.goal ?? (b.hasGoal ? b.goal : null);
  final useW = lm.wMeta != null ? lm.params : (b.w ?? lm.params);
  final useWm = lm.wMeta ?? b.wm;
  lm.replace(mergedMem, goal_: useGoal, w: useW, wm: useWm);

  // 5. Merge level/realm, study days, mocks, tests, rest, amb, game
  lm.restoreLevel(_mergeLvl(lm.lvInfo, b.lvl));

  final daySet = <int>{...lm.studyDays()};
  if (b.days is List) {
    for (final x in b.days as List) {
      if (x is num) daySet.add(x.toInt());
    }
  }
  final mergedDays = daySet.toList()..sort();

  final testSet = <int>{...lm.tests};
  if (b.tests is List) {
    for (final x in b.tests as List) {
      if (x is num) testSet.add(jsRound(x));
    }
  }
  final mergedTests = testSet.toList()..sort();

  final mockMap = <String, List<dynamic>>{};
  for (final x in lm.mocks) {
    if (x.length >= 5) mockMap['${x[0]}:${x[1]}'] = x;
  }
  if (b.mock is List) {
    for (final x in b.mock as List) {
      if (x is List && x.length >= 5) mockMap['${x[0]}:${x[1]}'] = x;
    }
  }
  final mergedMocks = mockMap.values.toList()..sort((x, y) => (x[0] as num).compareTo(y[0] as num));

  final mergedAmb = <String>{...lm.amb};
  if (b.amb is List) mergedAmb.addAll((b.amb as List).whereType<String>());

  final mergedGame = Map<String, dynamic>.from(lm.game);
  if (b.game is Map) {
    final incG = b.game as Map;
    final curDone = (mergedGame['done'] as num? ?? 0).toInt();
    final incDone = (incG['done'] as num? ?? 0).toInt();
    if (incDone > curDone) mergedGame['done'] = incDone;
    if (mergedGame['day'] == null && incG['day'] != null) mergedGame['day'] = incG['day'];
  }

  lm.restoreExtra({
    'tests': mergedTests,
    'rest': lm.rest.isNotEmpty ? lm.rest : b.rest,
    'days': mergedDays,
    'mock': mergedMocks,
    'amb': mergedAmb.toList(),
    'game': mergedGame,
  });

  // 6. Merge HSKK, Grammar, BCT, Donor seal, Rewards, Sharp Ear, Look Back
  a.setSpkLog(_mergeSpk(a.spkLog.j, b.spk));
  a.gprog.restore(_mergeFiveTupleMap(a.gprog.j, b.gram));
  a.bprog.restore(_mergeFiveTupleMap(a.bprog.j, b.bct));

  if (b.dn is Map) {
    final curDn = a.store.get('xc_dn', null);
    final curN = curDn is Map && curDn['n'] is num ? (curDn['n'] as num).toInt() : 0;
    final curR = curDn is Map && curDn['r'] is List ? {for (final x in curDn['r'] as List) if (x is num) x.toInt()} : <int>{};
    final dn = b.dn as Map;
    final incN = dn['n'] is num && (dn['n'] as num) >= 0 ? (dn['n'] as num).toInt() : 0;
    final incR = dn['r'] is List ? {for (final x in dn['r'] as List) if (x is num) x.toInt()} : <int>{};
    final maxN = math.max(curN, incN);
    final unionR = {...curR, ...incR}.toList()..sort();
    if (maxN > 0 || unionR.isNotEmpty) {
      a.store.set('xc_dn', {'n': maxN, 'r': unionR});
    }
  }

  final mergedRw = _mergeRewards(a.rw.exportJ(), b.rw);
  if (mergedRw != null) a.rw.restore(mergedRw);
  a.ear.restore(_mergeEar(a.ear.j, b.ear));
  final mergedWraps = _mergeWraps(a.wraps.exportJ(), b.wrap);
  if (mergedWraps != null) a.wraps.restore(mergedWraps);
  if (b.sy != null) _applySyllabusMarks(a, b, mergeSyllabusMarks(a.note['sy'], b.sy));
  LessonMarks.restore(a, b.sl, b.sp, merge: true);
  if (b.tp != null) setTonePairs(a, mergeTonePairs(a.note['tp'], b.tp));
  // merge: this phone's profile stays; a phone without one takes the backup's
  if (b.me != null && Me.of(a) == null) a.note[Me.key] = b.me;

  a.syncRest();
  // Only adopt incoming UI prefs if this phone was fresh/empty; otherwise keep local UI prefs!
  if (wasNewbie) {
    await _applyUiPrefs(a, b);
  }
  a.setLevel(a.level);
  return true;
}

Future<void> _applyUiPrefs(App a, Restore b) async {
  final ui = b.ui;
  if (ui is Map) {
    if (ui['level'] is num && a.vocab.levels.contains((ui['level'] as num).toInt())) {
      final ub = ui['unitBy'] is Map ? ui['unitBy'] as Map : const {};
      for (final l in a.vocab.levels) {
        final u = ub['$l'];
        a.unitBy[l] = u is int && u >= 0 && u <= (a.vocab.units[l] ?? 1) ? u : 1;
      }
      a.level = (ui['level'] as num).toInt();
    }
    if (qTypes.contains(ui['qt'])) a.qType = ui['qt'] as String;
    a.mockShort = ui['mks'] == 1;
    if (spkLevels.contains(ui['spk'])) a.spk = ui['spk'] as String;
    if (ui['hk'] is num && hkLevels.contains((ui['hk'] as num).toInt())) a.hkLv = (ui['hk'] as num).toInt();
    if (gramBooks.contains(ui['gb'])) a.gramBook = ui['gb'] as String;
    if (ui['sm'] == 'bct' || ui['sm'] == 'hsk') a.study = ui['sm'] as String;
    if (ui['tr'] is num) a.setTtsRate((ui['tr'] as num).toDouble(), silent: true);
    if (ui['tv'] is String && (ui['tv'] as String).isNotEmpty) a.setTtsVoice(ui['tv'] as String, silent: true);
    if (ui['bx'] != null) a.bctExam = App.checkBctExam(ui['bx']);
  }
  if ((b.lang == 'auto' || langs.contains(b.lang)) && b.lang != a.langPref) {
    await a.setLang(b.lang as String, silent: true);
  }
  if (themes.contains(b.theme) && b.theme != a.theme) a.setTheme(b.theme as String);
}
