/// Kilas balik / the look back (Dec 2026, the plan "Kilas balik, hadiah, dan latihan pintar"): every Monday a look at
/// the week before (Monday to Sunday), on the 1st a look at the month before, in January's first week at the year.
/// Each week is summed once and kept, a few numbers a week, so the month and the year stay whole after the answer log
/// (30,000 answers at most) has let old answers go. Kept in `xc_wrap` (in backup codes as `wrap`):
///   w     {first day of the week: row}   row = {d days practised, m minutes, a answers, ok right, sk {m|f|s: [ok, n]},
///                                         nw new words met, so solid words gained, fd [ids fading at the time],
///                                         sim [[level, %], …], rw [reward ids earned]}
///   seen  the last look backs opened or put away (`w<day>`, `m<yyyy-mm>`, `y<yyyy>`), 12 at most
library;

import 'dart:math' as math;

import '../engine/learn.dart' show Json, LM;
import '../engine/model.dart' show LogE;
import 'app.dart';

/// one look back: a week, a month or a year
class Recap {
  final String key; // w<day> m<yyyy-mm> y<yyyy>
  final String kind; // week month year
  final int from, to; // days (inclusive)
  final Json now; // the summed numbers
  final Json? before; // the same span before (for "vs")
  final List<Json> parts; // the weeks (month) or the months (year), for the chart; empty for a week
  const Recap(this.key, this.kind, this.from, this.to, this.now, this.before, this.parts);
  bool get empty => (now['a'] as int? ?? 0) == 0 && (now['d'] as int? ?? 0) == 0;
}

class WrapBook {
  final App a;
  Map<String, dynamic> j;
  WrapBook(this.a, Object? raw) : j = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};

  LM get lm => a.lm;
  Map<String, dynamic> get _w => (j['w'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
  void save() => a.store.set('xc_wrap', j);

  /// Monday of the week [day] is in
  int weekOf(int day) => day - (lm.weekday(day) + 6) % 7;

  /// sums the weeks finished since the last one kept (up to a year back, while the log has them)
  void keep() {
    final w = _w;
    final cur = weekOf(lm.today());
    final had = w.keys.map(int.tryParse).whereType<int>().toList();
    var from = had.isEmpty ? cur - 52 * 7 : had.reduce(math.max) + 7;
    // nothing before the first day of practice
    final days = lm.studyDays();
    if (days.isEmpty) return;
    from = math.max(from, weekOf(days.reduce(math.min)));
    var changed = false;
    // the answer log read once, by week (a first start sums up to a year of weeks)
    final byWeek = <int, List<LogE>>{};
    if (from < cur) {
      for (final list in [lm.logR, lm.logA]) {
        for (final e in list) {
          final ws = weekOf(lm.dayOf(e.t));
          if (ws >= from && ws < cur) (byWeek[ws] ??= []).add(e);
        }
      }
    }
    for (var ws = from; ws < cur; ws += 7) {
      w['$ws'] = row(ws, ws + 6, fading: ws == cur - 7, log: byWeek[ws] ?? const []);
      changed = true;
    }
    if (!changed) return;
    // a year and a little more is enough for the year's look back
    final keys = w.keys.map(int.tryParse).whereType<int>().toList()..sort();
    while (keys.length > 60) {
      w.remove('${keys.removeAt(0)}');
    }
    j['w'] = w;
    save();
  }

  /// the numbers of the days [from]..[to] ([log]: the answers of those days, when the caller has sorted them already)
  Json row(int from, int to, {bool fading = false, List<LogE>? log}) {
    var ans = 0, ok = 0, ms = 0;
    final sk = <String, List<int>>{
      'm': [0, 0],
      'f': [0, 0],
      's': [0, 0],
    };
    final days = <int>{};
    for (final list in log != null ? [log] : [lm.logR, lm.logA]) {
      for (final e in list) {
        final d = lm.dayOf(e.t);
        if (d < from || d > to) continue;
        if (e.f & 16 == 0) days.add(d);
        ms += math.min(e.ms, 120000);
        if (e.f & (8 | 16 | 32) != 0) continue;
        ans++;
        if (e.g > 1) ok++;
        for (final k in const ['m', 'f', 's']) {
          if (LM.skq[k]!.contains(e.q)) {
            sk[k]![1]++;
            if (e.g > 1) sk[k]![0]++;
          }
        }
      }
    }
    for (final d in lm.days0) {
      if (d >= from && d <= to) days.add(d);
    }
    var nw = 0, so = 0;
    final fd = <String>[];
    final t = lm.now();
    lm.mem.forEach((id, e) {
      if (lm.dayOf(e.i) >= from && lm.dayOf(e.i) <= to) nw++;
      final solid = lm.solid(e);
      if (solid && e.k != null && lm.dayOf(e.k!) >= from && lm.dayOf(e.k!) <= to) so++;
      if (fading && solid && fd.length < 40 && lm.rEff(id, e, t) < .7) fd.add(id);
    });
    final sims = [
      for (final m in lm.mocks)
        if (m.length > 3 && m[0] is num && m[2] is num && m[3] is num && (m[3] as num) > 0)
          if (lm.dayOf(m[0] as num) >= from && lm.dayOf(m[0] as num) <= to)
            [m[1], ((m[2] as num) / (m[3] as num) * 100).round()],
    ];
    final rw = [
      for (final e in a.rw.got.entries)
        if (lm.dayOf(e.value) >= from && lm.dayOf(e.value) <= to) e.key,
    ];
    return {
      'd': days.length,
      'm': (ms / 60000).round(),
      'a': ans,
      'ok': ok,
      'sk': sk,
      'nw': nw,
      'so': so,
      if (fd.isNotEmpty) 'fd': fd,
      if (sims.isNotEmpty) 'sim': sims,
      if (rw.isNotEmpty) 'rw': rw,
      'from': from,
      'to': to,
    };
  }

  /// the numbers of several kept weeks added up
  Json sum(Iterable<Json> rows, int from, int to) {
    var d = 0, m = 0, an = 0, ok = 0, nw = 0, so = 0;
    final sk = <String, List<int>>{
      'm': [0, 0],
      'f': [0, 0],
      's': [0, 0],
    };
    final sims = <List>[], rw = <String>[];
    for (final r in rows) {
      d += (r['d'] as num? ?? 0).toInt();
      m += (r['m'] as num? ?? 0).toInt();
      an += (r['a'] as num? ?? 0).toInt();
      ok += (r['ok'] as num? ?? 0).toInt();
      nw += (r['nw'] as num? ?? 0).toInt();
      so += (r['so'] as num? ?? 0).toInt();
      final s = r['sk'];
      if (s is Map) {
        for (final k in const ['m', 'f', 's']) {
          final v = s[k];
          if (v is List && v.length > 1) {
            sk[k]![0] += (v[0] as num).toInt();
            sk[k]![1] += (v[1] as num).toInt();
          }
        }
      }
      for (final x in (r['sim'] as List?) ?? const []) {
        if (x is List) sims.add(x);
      }
      for (final x in (r['rw'] as List?) ?? const []) {
        rw.add('$x');
      }
    }
    return {
      'd': d,
      'm': m,
      'a': an,
      'ok': ok,
      'sk': sk,
      'nw': nw,
      'so': so,
      'sim': sims,
      'rw': rw,
      'from': from,
      'to': to,
    };
  }

  List<Json> _rows(int from, int to) {
    final out = <Json>[];
    _w.forEach((k, v) {
      final ws = int.tryParse(k);
      if (ws != null && ws >= from && ws <= to && v is Map) out.add(v.cast<String, dynamic>());
    });
    out.sort((x, y) => (x['from'] as num).compareTo(y['from'] as num));
    return out;
  }

  Recap? week(int ws) {
    final r = _w['$ws'];
    if (r is! Map) return null;
    final b = _w['${ws - 7}'];
    return Recap(
      'w$ws',
      'week',
      ws,
      ws + 6,
      r.cast<String, dynamic>(),
      b is Map ? b.cast<String, dynamic>() : null,
      const [],
    );
  }

  Recap month(int y, int mo) {
    final from = lm.dayNumberOf(DateTime.utc(y, mo, 1)), to = lm.dayNumberOf(DateTime.utc(y, mo + 1, 1)) - 1;
    final pf = lm.dayNumberOf(DateTime.utc(y, mo - 1, 1));
    // a week belongs to the month its Thursday is in
    final rows = _rows(from - 3, to - 3);
    final prev = _rows(pf - 3, from - 4);
    return Recap(
      'm$y-${mo.toString().padLeft(2, '0')}',
      'month',
      from,
      to,
      sum(rows, from, to),
      prev.isEmpty ? null : sum(prev, pf, from - 1),
      rows,
    );
  }

  Recap year(int y) {
    final from = lm.dayNumberOf(DateTime.utc(y, 1, 1)), to = lm.dayNumberOf(DateTime.utc(y + 1, 1, 1)) - 1;
    final months = [for (var mo = 1; mo <= 12; mo++) month(y, mo).now];
    return Recap('y$y', 'year', from, to, sum(_rows(from - 3, to - 3), from, to), null, months);
  }

  /// the look back waiting on Home now (null when there is none, or it was opened or put away)
  Recap? due() {
    final today = lm.today();
    final date = lm.dayDate(today);
    Recap? w;
    if (date.month == 1 && date.day <= 7) {
      w = year(date.year - 1);
    } else if (date.day <= 7 && date.day >= 1) {
      final pm = DateTime.utc(date.year, date.month - 1, 1);
      w = month(pm.year, pm.month);
    }
    final seen = _seen;
    if (w == null || w.empty || seen.contains(w.key)) {
      w = week(weekOf(today) - 7);
    }
    if (w == null || w.empty || seen.contains(w.key)) return null;
    return w;
  }

  List<String> get _seen => [for (final x in (j['seen'] as List?) ?? const []) '$x'];

  void markSeen(Recap w) {
    final s = [..._seen.where((x) => x != w.key), w.key];
    j['seen'] = s.length > 12 ? s.sublist(s.length - 12) : s;
    save();
    a.changed();
  }

  /// every look back kept, newest first: the weeks, the months, the years
  List<Recap> archive() {
    final out = <Recap>[];
    final keys = _w.keys.map(int.tryParse).whereType<int>().toList()..sort();
    for (final ws in keys.reversed) {
      final w = week(ws);
      if (w != null && !w.empty) out.add(w);
    }
    final months = <String>{};
    for (final ws in keys) {
      final d = lm.dayDate(ws + 3);
      final now = lm.dayDate(lm.today());
      if (d.year == now.year && d.month == now.month) continue;
      months.add('${d.year}-${d.month}');
    }
    for (final m in months.toList().reversed) {
      final p = m.split('-').map(int.parse).toList();
      final w = month(p[0], p[1]);
      if (!w.empty) out.add(w);
    }
    out.sort((x, y) => y.to.compareTo(x.to));
    return out;
  }

  Json? exportJ() => _w.isEmpty ? null : {'w': _w};

  void restore(Object? raw) {
    if (raw is! Map || raw['w'] is! Map) return;
    j = {
      'w': {
        for (final e in (raw['w'] as Map).entries)
          if (int.tryParse('${e.key}') != null && e.value is Map) '${e.key}': e.value,
      },
    };
    save();
  }
}
