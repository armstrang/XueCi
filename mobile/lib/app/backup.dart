/// Progress backup codes (backup.js): one line of text, "XUECI1:" + base64url(deflate-raw(JSON)) or "XUECI0:" +
/// base64url(JSON). Backward compatible with v1.x codes; now also preserves donor seal (`xc_dn`), rewards (`xc_rw`),
/// Sharp Ear (`xc_ear`), the weekly look backs (`xc_wrap`), ambiguous cloze pairs
/// (`xc_amb`), daily challenges (`xc_game`), full UI preferences, and fitted parameter metadata (`wMeta`), clears
/// stale local keys on full restore, and caps raw DEFLATE output to prevent decompression bombs.
library;

import 'dart:convert';
import 'dart:io' show ZLibCodec, RawZLibFilter;

import '../engine/js.dart';
import '../data/words.dart' show langs;
import '../engine/model.dart';
import '../i18n/l10.dart' show jsTruthy;
import 'app.dart';
import 'grammar.dart' show gramBooks;
import 'hskk.dart';
import 'mastery.dart';
import 'speech.dart' show spkLevels;

String _b64(List<int> u) => base64Url.encode(u).replaceAll('=', '');
List<int> _unb64(String t) {
  var s = t;
  while (s.length % 4 != 0) {
    s += '=';
  }
  return base64Url.decode(s);
}

const int _maxDecompressedBytes = 16 * 1024 * 1024; // 16 MB safety cap against zip-bomb payloads
final _rawEnc = ZLibCodec(raw: true, level: 9);

List<int> _decodeBounded(List<int> compressed) {
  final filter = RawZLibFilter.inflateFilter(raw: true);
  final out = <int>[];
  filter.process(compressed, 0, compressed.length);
  while (true) {
    final chunk = filter.processed(flush: true);
    if (chunk == null) break;
    out.addAll(chunk);
    if (out.length > _maxDecompressedBytes) {
      throw const FormatException('Backup payload exceeds size limit');
    }
  }
  return out;
}

/// the code for this phone's progress
String makeCode(App a) {
  final lm = a.lm;
  final mem = lm.exportMem();
  final days = lm.studyDays().toList()..sort();
  final dn = a.store.get('xc_dn', null);
  final amb = a.store.get('xc_amb', null);
  final game = a.store.get('xc_game', null);
  final o = {
    'app': 'xueci',
    'v': 2,
    'at': a.nowMs(),
    'stats': lm.stats,
    'mem': {for (final e in mem.entries) e.key: e.value.toJson()},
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
  return 'XUECI1:${_b64(_rawEnc.encode(utf8.encode(jsJson(o))))}';
}

/// a checked code, ready to apply
class Restore {
  final Map<String, List<num>> stats;
  final int at;
  final Object? ui, lang, theme, w, wm, lvl, rest, tests, mock, days, spk, gram, bct, dn, amb, game, rw, ear, wrap;
  final Map<String, Mem>? mem;
  final bool hasGoal;
  final Object? goal;
  Restore({
    required this.stats,
    required this.at,
    this.ui,
    this.lang,
    this.theme,
    this.mem,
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
  });
  bool get gate => lvl is Map && jsTruthy((lvl as Map)['gate']);
}

/// finds a code inside any pasted text and checks every entry; null when there is none or it is broken
Future<Restore?> readCode(App a, String text) async {
  final m = RegExp(r'XUECI([01]):([A-Za-z0-9_-]+)').firstMatch(text.replaceAll(RegExp(r'\s+'), ''));
  if (m == null) return null;
  try {
    var u = _unb64(m.group(2)!);
    if (m.group(1) == '1') {
      u = _decodeBounded(u);
    } else if (u.length > _maxDecompressedBytes) {
      return null;
    }
    final o = json.decode(utf8.decode(u));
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
    return Restore(
      stats: st,
      at: o['at'] is num && (o['at'] as num) > 0 ? (o['at'] as num).toInt() : a.nowMs(),
      ui: o['ui'],
      lang: o['lang'],
      theme: o['theme'],
      mem: o['mem'] != null ? a.lm.importMem(o['mem'], extra) : null,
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
    );
  } catch (_) {
    return null;
  }
}

/// applies a checked code in place (no restart): replaces stale progress cleanly
Future<bool> applyCode(App a, Restore b) async {
  if (b.gate && !a.band) {
    try {
      await a.openBand();
    } catch (_) {
      a.toast(a.t.dataFail);
      return false;
    }
  }
  final lm = a.lm;
  // Clear prior answer logs so old device logs never mix with restored progress.
  lm.clearLogs();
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
  a.syncRest();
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
  a.setLevel(a.level);
  return true;
}
