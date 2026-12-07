/// The rewards (Dec 2026, Josh: rewards for motivation; the plan "Kilas balik, hadiah, dan latihan pintar"): medals,
/// titles, the streak's treasures and the unit seals, all earned by real work with a plain rule (no draws, nothing
/// bought), and the streak charm 护身符. Apart from them, the 护法 badge and titles thank a donor (rwPatron: any
/// donation gives all five; they unlock nothing in learning and are not counted with the rest). Kept in `xc_rw` (in backup codes as `rw`):
///   g  {id: minute earned}                 medals, titles, treasures
///   u  {"L-u": minute}                      unit seals (every word of the unit solid)
///   t  the title worn (an id of a title earned) or null
///   p  [ids]                                earned, not shown yet (the reward sheet shows them, then clears them)
///   c  {h: charms held, g: given in this run, r: the run's first day, k: [days a charm kept]}
///   f  [[realm, minute]]                    breakthroughs failed (for 金石为开)
///   v  1 once the first check ran (what a learner already had is given quietly, in one welcome)
library;

import 'dart:math' as math;

import '../data/reward_data.dart';
import '../engine/learn.dart' show Json;
import 'app.dart';
import 'hskk.dart' show hkLevels;

class RewardBook {
  final App a;
  Map<String, dynamic> j;
  RewardBook(this.a, Object? raw) : j = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{} {
    a.lm.keep = charm.k.toSet();
  }

  Map<String, num> get got => {
    for (final e in ((j['g'] as Map?) ?? const {}).entries)
      if (e.value is num) '${e.key}': e.value as num,
  };
  Map<String, num> get seals => {
    for (final e in ((j['u'] as Map?) ?? const {}).entries)
      if (e.value is num) '${e.key}': e.value as num,
  };
  List<String> get pending => [for (final x in (j['p'] as List?) ?? const []) '$x'];
  String? get title {
    final t = j['t'];
    return t is String && got.containsKey(t) && (rwById[t]?.wearable ?? false) ? t : null;
  }

  bool has(String id) => got.containsKey(id);

  /// the rewards earned by practice (the donors' ones apart)
  int get count => rwDefs.where((d) => got.containsKey(d.id)).length;

  /// the last check was the first ever (what the learner already had came in quietly)
  bool welcome = false;

  void save() => a.store.set('xc_rw', j);

  void wear(String? id) {
    if (id == null) {
      j.remove('t');
    } else if (got.containsKey(id)) {
      j['t'] = id;
    }
    save();
    a.notifyListeners();
  }

  void seen() {
    if (pending.isEmpty) return;
    j['p'] = <String>[];
    save();
  }

  // ---------------------------------------------------------------- the charm
  ({int h, int g, int r, List<int> k}) get charm {
    final c = j['c'] is Map ? j['c'] as Map : const {};
    int n(String k) => c[k] is num ? (c[k] as num).toInt() : 0;
    return (
      h: n('h'),
      g: n('g'),
      r: n('r'),
      k: [
        for (final x in (c['k'] as List?) ?? const [])
          if (x is num) x.toInt(),
      ],
    );
  }

  void _setCharm(int h, int g, int r, List<int> k) {
    j['c'] = {'h': h, 'g': g, 'r': r, 'k': k.length > 60 ? k.sublist(k.length - 60) : k};
  }

  /// once a day and at start: a missed day that would break the run takes a charm (if one is held and the run is
  /// worth keeping); every 30 days of a run give one (two held at most). Returns the day a charm kept, if any.
  int? charmTick() {
    final lm = a.lm;
    var (:h, :g, :r, :k) = charm;
    int? used;
    final today = lm.today();
    for (var guard = 0; guard < 2 && h > 0; guard++) {
      final gap = lm.streakGap();
      // only a day just missed (yesterday or the day before), never an old break
      if (gap == null || gap < today - 2 || gap >= today) break;
      final before = lm.streak().days;
      lm.keep = {...lm.keep, gap};
      final after = lm.streak().days;
      if (after <= before + 1) {
        lm.keep = {...lm.keep}..remove(gap);
        break;
      }
      h--;
      k = [...k, gap];
      used = gap;
    }
    final s = lm.streak();
    final start = (s.today ? today : today - 1) - s.days + 1;
    if (s.days == 0) {
      g = 0;
    } else {
      if (start != r) {
        r = start;
        g = 0;
      }
      final due = s.days ~/ 30;
      if (due > g) {
        h = math.min(2, h + due - g);
        g = due;
      }
    }
    final c0 = charm;
    if (c0.h != h || c0.g != g || c0.r != r || c0.k.length != k.length) {
      _setCharm(h, g, r, k);
      save();
    }
    return used;
  }

  // ---------------------------------------------------------------- what the learner has done
  void noteTribFail(int realm) {
    final f = [
      for (final x in (j['f'] as List?) ?? const [])
        if (x is List) x,
    ];
    j['f'] = [
      ...f,
      [realm, a.lm.now()],
    ];
    if ((j['f'] as List).length > 30) j['f'] = (j['f'] as List).sublist((j['f'] as List).length - 30);
    save();
  }

  /// the counts the rules read (memoised by the caller)
  Json facts() {
    final lm = a.lm;
    var solid = 0, clean = 0;
    lm.mem.forEach((id, e) {
      if (!lm.solid(e)) return;
      solid++;
      final st = lm.stats[id];
      if (st != null && st.length > 1 && st[1] == 0) clean++;
    });
    final mocks = lm.mocks;
    var sims = 0, best = 0.0, pass1 = false, top = false, bct = false;
    var lRun = 0, wRun = 0, lBest = 0, wBest = 0;
    for (final m in mocks) {
      if (m.length < 4 || m[1] is! num || m[2] is! num || m[3] is! num || (m[3] as num) <= 0) continue;
      final L = (m[1] as num).toInt();
      final pct = (m[2] as num) / (m[3] as num);
      final short = m.length > 6 && m[6] == 1;
      sims++;
      best = math.max(best, pct);
      if (L >= 101) bct = true;
      if (L >= 1 && L <= 9 && !short && pct >= .6) {
        pass1 = true;
        if (L == 6) top = true;
      }
      final parts = m.length > 4 && m[4] is List ? m[4] as List : const [];
      final li = parts.isNotEmpty ? parts[0] : null, wr = parts.length > 2 ? parts[2] : null;
      if (li is num) {
        lRun = li >= 90 ? lRun + 1 : 0;
        lBest = math.max(lBest, lRun);
      }
      if (wr is num && L >= 3 && L <= 9) {
        wRun = wr >= 90 ? wRun + 1 : 0;
        wBest = math.max(wBest, wRun);
      }
    }
    var hk = 0;
    for (final m in a.spkLog.mocks) {
      if (m.length > 2 && m[2] is num) hk = math.max(hk, (m[2] as num).toInt());
    }
    var spoken = 0;
    for (final lv in hkLevels) {
      spoken += a.spkLog.countLevel(lv);
    }
    final gram = a.gprog.j.keys.where(a.gprog.held).length;
    final h = lm.lvInfo?['hist'];
    final bts = <List>[
      if (h is List)
        for (final e in h)
          if (e is List && e.length > 2 && e[2] == 'bt' && e[0] is num && e[1] is num) e,
    ];
    final fails = [
      for (final x in (j['f'] as List?) ?? const [])
        if (x is List && x.length > 1 && x[0] is num && x[1] is num) x,
    ];
    final jinshi = fails.any(
      (f) => bts.any((b) => (b[0] as num) == (f[0] as num) + 1 && (b[1] as num) > (f[1] as num)),
    );
    final bk = a.store.get('xc_bk', 0);
    return {
      'days': lm.studyDays().isNotEmpty,
      'solid': solid,
      'clean': clean,
      'sims': sims,
      'best': best,
      'pass1': pass1,
      'top': top,
      'bct': bct,
      'lRun': lBest,
      'wRun': wBest,
      'hk': hk,
      'spoken': spoken,
      'gram': gram,
      'bt': bts.isNotEmpty,
      'jinshi': jinshi,
      'backup': bk is num && bk > 0,
      'ear': a.ear.passed,
      'exam': a.examPassed,
      'streak': lm.streak().days,
    };
  }

  /// how far a counted reward is (null when it is not counted)
  (int, int)? progress(RwDef d, Json f) {
    if (d.need <= 0) return null;
    final cur = switch (d.id) {
      'w100' || 'w500' || 'w1000' || 'w2000' => f['solid'],
      'guomu' => f['clean'],
      'sim10' => f['sims'],
      'spk50' => f['spoken'],
      'gram20' => f['gram'],
      'ear20' => f['ear'],
      _ => f['streak'],
    };
    return (math.min((cur as num).toInt(), d.need), d.need);
  }

  bool met(RwDef d, Json f) => switch (d.id) {
    'start' => f['days'] == true,
    'w100' || 'w500' || 'w1000' || 'w2000' => (f['solid'] as int) >= d.need,
    'sim1' => f['pass1'] == true,
    'sim10' => (f['sims'] as int) >= 10,
    'sim90' => (f['best'] as double) >= .9,
    'simTop' => f['top'] == true,
    'bt1' => f['bt'] == true,
    'hk80' => (f['hk'] as int) >= 80,
    'spk50' => (f['spoken'] as int) >= 50,
    'gram20' => (f['gram'] as int) >= 20,
    'ear20' => (f['ear'] as int) >= 20,
    'bct1' => f['bct'] == true,
    'backup1' => f['backup'] == true,
    'exam' => f['exam'] == true,
    'tingfeng' => (f['lRun'] as int) >= 3,
    'guomu' => (f['clean'] as int) >= 100,
    'jinshi' => f['jinshi'] == true,
    'bixia' => (f['wRun'] as int) >= 3,
    _ => d.kind == RwKind.relic && (f['streak'] as int) >= d.need,
  };

  /// the units whose every word is solid: "L-u"
  Set<String> solidUnits() {
    final lm = a.lm;
    final out = <String>{};
    for (final l in a.vocab.levels) {
      final by = <int, List<bool>>{};
      for (final d in a.by(l)) {
        (by[d.u] ??= []).add(lm.solid(lm.mem[d.id]));
      }
      by.forEach((u, s) {
        if (s.isNotEmpty && s.every((x) => x)) out.add('$l-$u');
      });
    }
    return out;
  }

  /// gives what was earned since the last check; returns the medals, titles and treasures new this time (the unit
  /// seals new this time come back as "u:L-u")
  List<String> check() {
    final f = facts();
    final now = a.lm.now();
    final g = got, u = seals;
    final fresh = <String>[];
    for (final d in rwDefs) {
      if (!g.containsKey(d.id) && met(d, f)) {
        g[d.id] = now;
        fresh.add(d.id);
      }
    }
    // 护法: a donation (xc_dn) gives the badge and the four titles at once
    if (a.patron) {
      for (final d in rwPatron) {
        if (!g.containsKey(d.id)) {
          g[d.id] = now;
          fresh.add(d.id);
        }
      }
    }
    for (final k in solidUnits()) {
      if (!u.containsKey(k)) {
        u[k] = now;
        fresh.add('u:$k');
      }
    }
    final first = j['v'] != 1;
    welcome = first;
    if (fresh.isEmpty && !first) return const [];
    j['g'] = g;
    j['u'] = u;
    j['v'] = 1;
    // a welcome: what a learner already had arrives in one sheet; the seals go in quietly
    final shown = fresh.where((x) => !x.startsWith('u:')).toList();
    if (shown.isNotEmpty) j['p'] = [...pending, ...shown];
    save();
    return fresh;
  }

  /// the backup code's copy
  Json? exportJ() => j.isEmpty ? null : (Map<String, dynamic>.from(j)..remove('p'));

  /// a restored copy, checked entry by entry
  void restore(Object? raw) {
    if (raw is! Map) return;
    final out = <String, dynamic>{};
    final g = raw['g'];
    if (g is Map) {
      out['g'] = {
        for (final e in g.entries)
          if (rwById.containsKey(e.key) && e.value is num) '${e.key}': e.value,
      };
    }
    final u = raw['u'];
    if (u is Map) {
      out['u'] = {
        for (final e in u.entries)
          if (RegExp(r'^\d{1,3}-\d{1,3}$').hasMatch('${e.key}') && e.value is num) '${e.key}': e.value,
      };
    }
    if (raw['t'] is String && rwById.containsKey(raw['t'])) out['t'] = raw['t'];
    final c = raw['c'];
    if (c is Map) {
      int n(String k) => c[k] is num ? (c[k] as num).toInt() : 0;
      out['c'] = {
        'h': n('h').clamp(0, 2),
        'g': math.max(0, n('g')),
        'r': n('r'),
        'k': [
          for (final x in (c['k'] as List?) ?? const [])
            if (x is num) x.toInt(),
        ],
      };
    }
    final fl = raw['f'];
    if (fl is List) {
      out['f'] = [
        for (final x in fl)
          if (x is List && x.length > 1 && x[0] is num && x[1] is num) [x[0], x[1]],
      ];
    }
    out['v'] = 1;
    j = out;
    a.lm.keep = charm.k.toSet();
    save();
  }
}
