/// FSRS-6 memory model (21 parameters, backward-compatible with 19-parameter FSRS-5 saved weights).
/// A memory state is [difficulty 1–10, stability in days, last answer in minutes since 1 Jan 2026 UTC].
/// Recall after t days is R = (1 + factor(d)·t/S)^(-d), with factor(d) = 0.9^(-1/d) - 1 so R(S) = 0.90.
library;

import 'dart:math' as math;

import 'js.dart';

const int paramCount = 21;

/// Legacy 19-parameter FSRS-5 defaults (with w19=0.0, w20=0.5) kept solely for migrating saved 19-param vectors.
const List<double> w0Legacy = [
  0.40255, 1.18385, 3.173, 15.69105, 7.1949, 0.5345, 1.4604, 0.0046, 1.54575, 0.1192, 1.01925, 1.9395, 0.11, 0.29605, //
  2.2698, 0.2315, 2.9898, 0.51655, 0.6621, 0.0, 0.5,
];

/// Official FSRS-6 (v6) default 21 parameters, including w[19] (same-day stability damping = 0.0658) and
/// w[20] (trainable flat power-law forgetting decay exponent = 0.1542).
const List<double> w0 = [
  0.212, 1.2931, 2.3065, 8.2956, 6.4133, 0.8334, 3.0194, 0.001, 1.8722, 0.1666, 0.796, 1.4835, 0.0614, 0.2629, //
  1.6483, 0.6014, 1.8729, 0.5425, 0.0912, 0.0658, 0.1542,
];
const List<double> lb = [
  0.01, 0.01, 0.01, 0.01, 1, 0.001, 0.001, 0, 0, 0, 0.001, 0.001, 0.001, 0.001, 0, 0, 1, 0, 0, 0, 0.1,
];
const List<double> ub = [
  100, 100, 100, 100, 10, 4, 4, 0.75, 4.5, 0.8, 3.5, 5, 0.25, 0.9, 4, 1, 6, 2, 2, 0.8, 0.8,
];
const double decay = -0.5;
const double factor = 19 / 81;

/// minutes since 1 Jan 2026 00:00 UTC
final int epochMs = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;

/// Normalizes [w] to 21 FSRS-6 parameters clamped to [lb, ub]. Legacy 19-param FSRS-5 vectors keep [0.0, 0.5].
List<double> normalizeW(List<double> w) {
  if (w.length == 19) {
    final out = List<double>.of(w0Legacy);
    for (var i = 0; i < 19; i++) {
      out[i] = cl(w[i], lb[i], ub[i]);
    }
    return out;
  }
  final out = List<double>.of(w0);
  for (var i = 0; i < w.length && i < paramCount; i++) {
    out[i] = cl(w[i], lb[i], ub[i]);
  }
  return out;
}

double decayOf(List<double> w) => w.length > 20 ? cl(w[20], lb[20], ub[20]) : 0.5;
double factorOf(double d) => (d - 0.5).abs() < 1e-12 ? factor : math.pow(0.9, -1.0 / d).toDouble() - 1.0;

double rt(double days, double s, [double d = 0.5]) {
  final f = factorOf(d);
  return math.pow(1.0 + (f * math.max(0.0, days)) / s, -d).toDouble();
}

double ivl(double s, double r, [double d = 0.5]) {
  final f = factorOf(d);
  return (s / f) * (math.pow(r, -1.0 / d).toDouble() - 1.0);
}

double d0(List<double> w, int g) => cl(w[4] - math.exp(w[5] * (g - 1)) + 1, 1, 10);

/// Deterministic ±4% review-interval fuzz factor for mature words (S >= 2.5d) so batches introduced together
/// spread smoothly across neighbouring days without altering storage schema.
double fuzzFactor(String id, int seed, double s) {
  if (s < 2.5) return 1.0;
  var h = 2166136261 ^ seed;
  for (var i = 0; i < id.length; i++) {
    h ^= id.codeUnitAt(i);
    h = (h * 16777619) & 0x7fffffff;
  }
  final u = (h % 10001) / 10000.0; // [0, 1]
  return 0.96 + 0.08 * u;
}

/// The day of a time: [tz] is JS getTimezoneOffset() (minutes, positive west of UTC).
int dayOfTz(num t, int tz) => ((t - tz) / 1440).floor();
bool sameDayTz(num t, num t0, int tz) => t - t0 < 240 || dayOfTz(t, tz) == dayOfTz(t0, tz);

/// st = [d, s, t] or null for a first answer; prior = share of the word's characters already known (0–1);
/// dd = the word's own difficulty within its level (−0.6 easy … +0.6 hard)
List<double> step(List<double> w, List<double>? st, int g, num t, int tz, [double prior = 0, double dd = 0]) {
  if (st == null) {
    final k = prior, x = dd;
    return [
      cl(d0(w, g) - (g > 1 ? 1.2 * k : 0) + 1.5 * x, 1, 10),
      math.max(0.1, w[g - 1] * (g > 2 ? 1 + 0.6 * k : 1) * (1 - 0.35 * x)),
      t.toDouble(),
    ];
  }
  final d = st[0], s = st[1], el = (t - st[2]) / 1440;
  final d2 = cl(w[7] * d0(w, 4) + (1 - w[7]) * (d - (w[6] * (g - 3) * (10 - d)) / 9), 1, 10);
  double s2;
  if (sameDayTz(t, st[2], tz)) {
    final damp = w.length > 19 && w[19] != 0 ? math.pow(s, -w[19]).toDouble() : 1.0;
    final rawInc = math.exp(w[17] * (g - 3 + w[18])) * damp;
    if (g >= 2) {
      // Same-day recall (Hard/Good/Easy) never shrinks stability, and caps same-day cramming gain at +0.5d.
      final inc = math.max(1.0, rawInc);
      s2 = math.min(s * inc, s + 0.5);
    } else {
      s2 = math.min(s, s * rawInc);
    }
  } else {
    final r = rt(el, s, decayOf(w));
    s2 = g == 1
        ? math.min(
            w[11] * math.pow(d, -w[12]) * (math.pow(s + 1, w[13]) - 1) * math.exp(w[14] * (1 - r)),
            s / math.exp(w[17] * w[18]),
          )
        : s *
              (1 +
                  math.exp(w[8]) *
                      (11 - d) *
                      math.pow(s, -w[9]) *
                      (math.exp(w[10] * (1 - r)) - 1) *
                      (g == 2 ? w[15] : 1) *
                      (g == 4 ? w[16] : 1));
  }
  return [d2, cl(s2, 0.1, 36500), t.toDouble()];
}

/// Log loss of spaced reviews in [seqs] (per word: [[time, grade, (optional over)], ...]) under parameters [w].
/// Optional [priors] and [dds] eliminate train/serve skew when fitting personalised parameters.
({double ll, int n}) lossOf(
  List<double> w,
  List<List<List<int>>> seqs,
  int tz, {
  List<double>? priors,
  List<double>? dds,
  int? maxTime,
  int? minTime,
}) {
  final ww = w.length == paramCount ? w : normalizeW(w);
  final dec = decayOf(ww);
  var ll = 0.0;
  var n = 0;
  for (var si = 0; si < seqs.length; si++) {
    final q = seqs[si];
    final prior = priors != null && si < priors.length ? priors[si] : 0.0;
    final dd = dds != null && si < dds.length ? dds[si] : 0.0;
    List<double>? st;
    for (final a in q) {
      final t = a[0], g = a[1];
      final over = a.length > 2 && a[2] != 0;
      if (st != null && !sameDayTz(t, st[2], tz)) {
        final inWindow = (minTime == null || t >= minTime) && (maxTime == null || t <= maxTime);
        if (inWindow) {
          final p = cl(rt((t - st[2]) / 1440, st[1], dec), 1e-4, 1 - 1e-4);
          ll -= g > 1 ? math.log(p) : math.log(1 - p);
          n++;
        }
      }
      st = step(ww, st, g, t, tz, st == null ? prior : 0.0, st == null ? dd : 0.0);
      if (over) st[0] = math.min(10.0, st[0] + 1.0);
    }
  }
  return (ll: ll, n: n);
}

final double _ln09 = math.log(0.9);

/// Exact loss and analytic gradient (reverse-mode autodiff / BPTT) for all 21 FSRS-6 parameters in a single pass.
({double ll, int n, List<double> grad}) lossAndGrad(
  List<double> w,
  List<List<List<int>>> seqs,
  int tz, {
  List<double>? priors,
  List<double>? dds,
  int? maxTime,
}) {
  final ww = w.length == paramCount ? w : normalizeW(w);
  final grad = List<double>.filled(paramCount, 0.0);
  final dec = cl(ww[20], lb[20], ub[20]);
  final fac = factorOf(dec);
  final dfacDdec = (fac + 1.0) * _ln09 / (dec * dec);

  final d04Raw = ww[4] - math.exp(ww[5] * 3) + 1;
  final d04 = cl(d04Raw, 1, 10);
  final d04Free = d04Raw > 1.0 && d04Raw < 10.0;

  var ll = 0.0;
  var n = 0;

  for (var si = 0; si < seqs.length; si++) {
    final q = seqs[si];
    final len = q.length;
    if (len == 0) continue;
    final prior = priors != null && si < priors.length ? priors[si] : 0.0;
    final dd = dds != null && si < dds.length ? dds[si] : 0.0;

    // Forward tape for this sequence.
    final dPre = List<double>.filled(len, 0);
    final sPre = List<double>.filled(len, 0);
    final dPost = List<double>.filled(len, 0);
    final sPost = List<double>.filled(len, 0);
    final dUnclamped = List<bool>.filled(len, false);
    final sUnclamped = List<bool>.filled(len, false);
    final isSame = List<bool>.filled(len, false);
    final elArr = List<double>.filled(len, 0);
    final rArr = List<double>.filled(len, 0);
    final dLossDR = List<double>.filled(len, 0);

    var dCur = 0.0, sCur = 0.0;
    var tPrev = 0;
    for (var k = 0; k < len; k++) {
      final a = q[k];
      final t = a[0], g = a[1];
      final over = a.length > 2 && a[2] != 0;
      if (k == 0) {
        final d0gRaw = ww[4] - math.exp(ww[5] * (g - 1)) + 1;
        final d0g = cl(d0gRaw, 1, 10);
        final dRaw0 = d0g - (g > 1 ? 1.2 * prior : 0) + 1.5 * dd;
        var dNext = cl(dRaw0, 1, 10);
        var dFree = dRaw0 > 1.0 && dRaw0 < 10.0;
        if (over) {
          final dOver = dNext + 1.0;
          dFree = dFree && dOver < 10.0;
          dNext = math.min(10.0, dOver);
        }
        final sRaw0 = ww[g - 1] * (g > 2 ? 1 + 0.6 * prior : 1) * (1 - 0.35 * dd);
        final sNext = math.max(0.1, sRaw0);
        dPost[0] = dNext;
        sPost[0] = sNext;
        dUnclamped[0] = dFree;
        sUnclamped[0] = sRaw0 > 0.1;
        dCur = dNext;
        sCur = sNext;
        tPrev = t;
        continue;
      }

      dPre[k] = dCur;
      sPre[k] = sCur;
      final same = sameDayTz(t, tPrev, tz);
      isSame[k] = same;
      final el = math.max(0.0, (t - tPrev) / 1440.0);
      elArr[k] = el;

      if (!same) {
        final u = 1.0 + (fac * el) / sCur;
        final r = math.pow(u, -dec).toDouble();
        rArr[k] = r;
        if (maxTime == null || t <= maxTime) {
          final p = cl(r, 1e-4, 1 - 1e-4);
          final y = g > 1 ? 1.0 : 0.0;
          ll -= g > 1 ? math.log(p) : math.log(1 - p);
          n++;
          if (r > 1e-4 && r < 1 - 1e-4) {
            dLossDR[k] = (p - y) / (p * (1.0 - p));
          }
        }
      }

      final dRaw = ww[7] * d04 + (1 - ww[7]) * (dCur - (ww[6] * (g - 3) * (10 - dCur)) / 9);
      var dNext = cl(dRaw, 1, 10);
      var dFree = dRaw > 1.0 && dRaw < 10.0;
      if (over) {
        final dOver = dNext + 1.0;
        dFree = dFree && dOver < 10.0;
        dNext = math.min(10.0, dOver);
      }

      double sRaw;
      if (same) {
        final damp = ww[19] != 0 ? math.pow(sCur, -ww[19]).toDouble() : 1.0;
        final rawInc = math.exp(ww[17] * (g - 3 + ww[18])) * damp;
        if (g >= 2) {
          final inc = math.max(1.0, rawInc);
          sRaw = math.min(sCur * inc, sCur + 0.5);
        } else {
          sRaw = math.min(sCur, sCur * rawInc);
        }
      } else {
        final r = rArr[k];
        if (g == 1) {
          final aVal = ww[11] * math.pow(dCur, -ww[12]) * (math.pow(sCur + 1, ww[13]) - 1) * math.exp(ww[14] * (1 - r));
          final bVal = sCur / math.exp(ww[17] * ww[18]);
          sRaw = math.min(aVal, bVal);
        } else {
          final mg = g == 2 ? ww[15] : (g == 4 ? ww[16] : 1.0);
          sRaw = sCur *
              (1 +
                  math.exp(ww[8]) *
                      (11 - dCur) *
                      math.pow(sCur, -ww[9]) *
                      (math.exp(ww[10] * (1 - r)) - 1) *
                      mg);
        }
      }
      final sNext = cl(sRaw, 0.1, 36500);
      dPost[k] = dNext;
      sPost[k] = sNext;
      dUnclamped[k] = dFree;
      sUnclamped[k] = sRaw > 0.1 && sRaw < 36500;
      dCur = dNext;
      sCur = sNext;
      tPrev = t;
    }

    // Reverse pass (BPTT).
    var adjD = 0.0, adjS = 0.0;
    for (var k = len - 1; k >= 0; k--) {
      final g = q[k][1];
      if (k == 0) {
        if (dUnclamped[0] && adjD != 0) {
          final d0gRaw = ww[4] - math.exp(ww[5] * (g - 1)) + 1;
          if (d0gRaw > 1.0 && d0gRaw < 10.0) {
            grad[4] += adjD;
            grad[5] -= adjD * math.exp(ww[5] * (g - 1)) * (g - 1);
          }
        }
        if (sUnclamped[0] && adjS != 0) {
          final mult = (g > 2 ? 1 + 0.6 * prior : 1) * (1 - 0.35 * dd);
          grad[g - 1] += adjS * mult;
        }
        break;
      }

      final d = dPre[k], s = sPre[k], el = elArr[k];
      final same = isSame[k];
      var nextAdjD = 0.0;
      var nextAdjS = 0.0;
      var adjR = dLossDR[k];

      // 1. Backprop through D update.
      if (dUnclamped[k] && adjD != 0) {
        final innerD = d - (ww[6] * (g - 3) * (10 - d)) / 9;
        grad[7] += adjD * (d04 - innerD);
        if (d04Free) {
          final gd04 = adjD * ww[7];
          grad[4] += gd04;
          grad[5] -= gd04 * math.exp(ww[5] * 3) * 3;
        }
        final omw7 = 1 - ww[7];
        grad[6] += adjD * omw7 * (-(g - 3) * (10 - d) / 9);
        nextAdjD += adjD * omw7 * (1 + ww[6] * (g - 3) / 9);
      }

      // 2. Backprop through S update.
      if (sUnclamped[k] && adjS != 0) {
        if (same) {
          final damp = ww[19] != 0 ? math.pow(s, -ww[19]).toDouble() : 1.0;
          final rawInc = math.exp(ww[17] * (g - 3 + ww[18])) * damp;
          if (g >= 2) {
            if (rawInc <= 1.0) {
              nextAdjS += adjS;
            } else if (s * rawInc >= s + 0.5) {
              nextAdjS += adjS;
            } else {
              final sInc = s * rawInc;
              nextAdjS += adjS * rawInc * (1 - ww[19]);
              grad[17] += adjS * sInc * (g - 3 + ww[18]);
              grad[18] += adjS * sInc * ww[17];
              grad[19] -= adjS * sInc * math.log(s);
            }
          } else {
            if (rawInc >= 1.0) {
              nextAdjS += adjS;
            } else {
              final sInc = s * rawInc;
              nextAdjS += adjS * rawInc * (1 - ww[19]);
              grad[17] += adjS * sInc * (g - 3 + ww[18]);
              grad[18] += adjS * sInc * ww[17];
              grad[19] -= adjS * sInc * math.log(s);
            }
          }
        } else {
          final r = rArr[k];
          if (g == 1) {
            final powD = math.pow(d, -ww[12]).toDouble();
            final sp1 = math.pow(s + 1, ww[13]).toDouble();
            final sp1m1 = sp1 - 1.0;
            final expR = math.exp(ww[14] * (1 - r));
            final aVal = ww[11] * powD * sp1m1 * expR;
            final bVal = s / math.exp(ww[17] * ww[18]);
            if (aVal <= bVal) {
              grad[11] += adjS * powD * sp1m1 * expR;
              grad[12] -= adjS * aVal * math.log(d);
              grad[13] += adjS * ww[11] * powD * sp1 * math.log(s + 1) * expR;
              grad[14] += adjS * aVal * (1 - r);
              nextAdjD -= adjS * aVal * ww[12] / d;
              nextAdjS += adjS * ww[11] * powD * ww[13] * math.pow(s + 1, ww[13] - 1) * expR;
              adjR -= adjS * aVal * ww[14];
            } else {
              nextAdjS += adjS * bVal / s;
              grad[17] -= adjS * bVal * ww[18];
              grad[18] -= adjS * bVal * ww[17];
            }
          } else {
            final exp8 = math.exp(ww[8]);
            final powS = math.pow(s, -ww[9]).toDouble();
            final exp10 = math.exp(ww[10] * (1 - r));
            final exp10m1 = exp10 - 1.0;
            final mg = g == 2 ? ww[15] : (g == 4 ? ww[16] : 1.0);
            final kTerm = exp8 * (11 - d) * powS * exp10m1 * mg;
            final sK = s * kTerm;
            nextAdjS += adjS * (1 + kTerm * (1 - ww[9]));
            nextAdjD -= adjS * s * exp8 * powS * exp10m1 * mg;
            grad[8] += adjS * sK;
            grad[9] -= adjS * sK * math.log(s);
            grad[10] += adjS * s * exp8 * (11 - d) * powS * exp10 * (1 - r) * mg;
            if (g == 2) grad[15] += adjS * s * exp8 * (11 - d) * powS * exp10m1;
            if (g == 4) grad[16] += adjS * s * exp8 * (11 - d) * powS * exp10m1;
            adjR -= adjS * s * exp8 * (11 - d) * powS * exp10 * ww[10] * mg;
          }
        }
      }

      // 3. Backprop through R(el, s, dec) = (1 + fac * el / s)^(-dec).
      if (!same && adjR != 0) {
        final r = rArr[k];
        final u = 1.0 + (fac * el) / s;
        nextAdjS += adjR * (dec * r * fac * el) / (u * s * s);
        grad[20] += adjR * r * (-math.log(u) - dec * (dfacDdec * el / s) / u);
      }

      adjD = nextAdjD;
      adjS = nextAdjS;
    }
  }

  return (ll: ll, n: n, grad: grad);
}

/// Empirical prior scales matching each FSRS-6 parameter's sensitivity so L2 regularization towards defaults
/// behaves uniformly across initial stabilities, difficulty weights, and decay exponent.
const List<double> _priorSc = [
  0.35, 0.8, 1.5, 3.5, 1.2, 0.35, 0.5, 0.2, 0.5, 0.2, 0.5, 0.8, 0.08, 0.2, 0.8, 0.25, 1.0, 0.35, 0.4, 0.25, 0.12,
];

/// Fit the 21 FSRS-6 parameters to a learner's own spaced reviews using exact analytic BPTT + Adam with cosine LR
/// decay, best-iterate tracking, and prequential chronological holdout validation (when n >= 200).
/// Pure, so it can run in a background isolate.
({List<double> w, double ll, double ll0, int n}) fitParams(
  List<List<List<int>>> seqs,
  int tz, {
  List<double>? priors,
  List<double>? dds,
}) {
  final base = lossOf(w0, seqs, tz, priors: priors, dds: dds);
  final nn = base.n;
  if (nn == 0) return (w: List<double>.of(w0), ll: 0, ll0: 0, n: 0);

  // Prequential chronological split when there are enough spaced reviews: train on the first 80%, validate on last 20%.
  int? splitTime;
  if (nn >= 200) {
    final times = <int>[];
    for (final q in seqs) {
      int? lastT;
      for (final a in q) {
        final t = a[0];
        if (lastT != null && !sameDayTz(t, lastT, tz)) times.add(t);
        lastT = t;
      }
    }
    if (times.length >= 200) {
      times.sort();
      final idx = (times.length * 0.8).floor().clamp(1, times.length - 2);
      if (times[idx] < times.last) splitTime = times[idx];
    }
  }

  List<double> toW(List<double> z) => [for (var i = 0; i < paramCount; i++) cl(w0[i] + z[i] * _priorSc[i], lb[i], ub[i])];

  final trainBase = splitTime != null
      ? lossOf(w0, seqs, tz, priors: priors, dds: dds, maxTime: splitTime)
      : base;
  final trainN = math.max(1, trainBase.n);
  final reg = 24.0 / trainN;

  var z = List<double>.filled(paramCount, 0.0);
  final m = List<double>.filled(paramCount, 0.0);
  final v = List<double>.filled(paramCount, 0.0);

  var bestObj = trainBase.ll / trainN;
  var bestW = List<double>.of(w0);

  const iters = 75;
  const baseLr = 0.055;

  for (var it = 1; it <= iters; it++) {
    final ww = toW(z);
    final eval = lossAndGrad(ww, seqs, tz, priors: priors, dds: dds, maxTime: splitTime);
    final nEff = math.max(1, eval.n);
    var l2 = 0.0;
    for (var i = 0; i < paramCount; i++) {
      l2 += z[i] * z[i];
    }
    final obj = eval.ll / nEff + reg * l2;
    if (obj < bestObj) {
      bestObj = obj;
      bestW = ww;
    }

    final lr = baseLr * (0.1 + 0.9 * 0.5 * (1 + math.cos(math.pi * (it - 1) / iters)));
    final b1c = 1 - math.pow(0.9, it);
    final b2c = 1 - math.pow(0.999, it);
    for (var i = 0; i < paramCount; i++) {
      final gi = (eval.grad[i] / nEff) * _priorSc[i] + 2 * reg * z[i];
      m[i] = 0.9 * m[i] + 0.1 * gi;
      v[i] = 0.999 * v[i] + 0.001 * gi * gi;
      final mh = m[i] / b1c;
      final vh = v[i] / b2c;
      z[i] -= (lr * mh) / (math.sqrt(vh) + 1e-8);
      // Project back to parameter bounds.
      final wi = cl(w0[i] + z[i] * _priorSc[i], lb[i], ub[i]);
      z[i] = (wi - w0[i]) / _priorSc[i];
    }
  }

  final finalW = toW(z);
  final finalEval = lossOf(finalW, seqs, tz, priors: priors, dds: dds, maxTime: splitTime);
  var finalL2 = 0.0;
  for (var i = 0; i < paramCount; i++) {
    finalL2 += z[i] * z[i];
  }
  if (finalEval.ll / trainN + reg * finalL2 < bestObj) {
    bestW = finalW;
  }

  // Validate on holdout window when splitTime is active; reject overfitted weights cleanly.
  if (splitTime != null) {
    final val0 = lossOf(w0, seqs, tz, priors: priors, dds: dds, minTime: splitTime + 1);
    final val1 = lossOf(bestW, seqs, tz, priors: priors, dds: dds, minTime: splitTime + 1);
    if (val0.n >= 20 && val1.ll / val1.n >= val0.ll / val0.n - 0.001) {
      return (w: List<double>.of(w0), ll: base.ll / nn, ll0: base.ll / nn, n: nn);
    }
  }

  final full1 = lossOf(bestW, seqs, tz, priors: priors, dds: dds);
  return (w: bestW, ll: full1.ll / nn, ll0: base.ll / nn, n: nn);
}
