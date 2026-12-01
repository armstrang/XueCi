/// Offline Hanzi stroke-order data (MakeMeAHanzi / Arphic Public License) and stroke matcher.
/// Loaded lazily on first use from `assets/data/strokes.bin` (HSK 1–6 + BCT) and, once the gate
/// opens, `assets/data/s-strokes.bin` (sealed characters).
library;

import 'dart:convert';
import 'dart:io' show ZLibDecoder;
import 'dart:math' as math;
import 'dart:ui' show Offset, Path;

import 'package:flutter/services.dart' show AssetBundle;

import 'seal.dart';

/// One Hanzi character's stroke silhouettes (SVG paths) and stroke-order medians in normalized [0..1] space.
class StrokeChar {
  final String char;
  final List<String> svgStrokes;
  final List<List<Offset>> medians;
  const StrokeChar(this.char, this.svgStrokes, this.medians);

  int get count => svgStrokes.length;

  /// Converts one MakeMeAHanzi SVG stroke path (`0..1024`, Y-up with baseline 900) into a Flutter [Path]
  /// scaled to a square canvas of [size] × [size].
  Path buildPath(int index, double size) => parseStrokeSvg(svgStrokes[index], size);
}

final _svgTokenRe = RegExp(r'[MLQCZ]|-?\d+(?:\.\d+)?');

/// Parses MakeMeAHanzi absolute SVG path (`M`, `L`, `Q`, `C`, `Z`) with Y-flip `y' = (900 - y) / 1024 * size`.
Path parseStrokeSvg(String d, double size) {
  final path = Path();
  final s = size / 1024.0;
  double fx(double x) => x * s;
  double fy(double y) => (900.0 - y) * s;

  final tokens = [for (final m in _svgTokenRe.allMatches(d)) m.group(0)!];
  var i = 0;
  var cmd = '';
  double nextNum() => double.parse(tokens[i++]);
  bool hasNum() => i < tokens.length && !const {'M', 'L', 'Q', 'C', 'Z'}.contains(tokens[i]);

  while (i < tokens.length) {
    final tk = tokens[i];
    if (const {'M', 'L', 'Q', 'C', 'Z'}.contains(tk)) {
      cmd = tk;
      i++;
      if (cmd == 'Z') {
        path.close();
        continue;
      }
    }
    switch (cmd) {
      case 'M':
        if (!hasNum()) break;
        path.moveTo(fx(nextNum()), fy(nextNum()));
        cmd = 'L'; // subsequent coordinate pairs after M are implicit L
      case 'L':
        if (!hasNum()) break;
        path.lineTo(fx(nextNum()), fy(nextNum()));
      case 'Q':
        if (i + 3 >= tokens.length) {
          i = tokens.length;
          break;
        }
        path.quadraticBezierTo(fx(nextNum()), fy(nextNum()), fx(nextNum()), fy(nextNum()));
      case 'C':
        if (i + 5 >= tokens.length) {
          i = tokens.length;
          break;
        }
        path.cubicTo(
          fx(nextNum()),
          fy(nextNum()),
          fx(nextNum()),
          fy(nextNum()),
          fx(nextNum()),
          fy(nextNum()),
        );
      default:
        i++;
    }
  }
  return path;
}

/// Evaluates whether a user's drawn polyline (normalized to [0..1] × [0..1]) matches the expected
/// stroke [median] in both shape and stroke direction.
bool matchStroke(List<Offset> drawn, List<Offset> median) {
  if (drawn.length < 2 || median.length < 2) return false;

  final medLen = _polyLen(median);
  final drLen = _polyLen(drawn);
  final startDist = (drawn.first - median.first).distance;
  final endDist = (drawn.last - median.last).distance;

  // Short strokes (dots 点 / tiny ticks): be forgiving on length & direction jitter, focus on locality.
  if (medLen < 0.11) {
    if (drLen < 0.015 || drLen > 0.34) return false;
    final medMid = _midpoint(median);
    final drMid = _midpoint(drawn);
    return (drMid - medMid).distance <= 0.18 && startDist <= 0.22 && endDist <= 0.24;
  }

  // Must draw a meaningful fraction of the stroke (avoid tiny accidental taps or wild scribbles).
  if (drLen < medLen * 0.42 || drLen > math.max(medLen * 2.2, medLen + 0.35)) return false;
  if (startDist > 0.23 || endDist > 0.26) return false;

  // Resample both curves uniformly to N points and check forward direction + average/peak deviation.
  const n = 16;
  final a = _resample(drawn, n);
  final b = _resample(median, n);

  var meanDist = 0.0;
  var maxDist = 0.0;
  var dotSum = 0.0;
  var segCount = 0;

  for (var i = 0; i < n; i++) {
    final dist = (a[i] - b[i]).distance;
    meanDist += dist;
    if (dist > maxDist) maxDist = dist;
    if (i > 0) {
      final da = a[i] - a[i - 1];
      final db = b[i] - b[i - 1];
      final la = da.distance;
      final lb = db.distance;
      if (la > 1e-4 && lb > 1e-4) {
        dotSum += (da.dx * db.dx + da.dy * db.dy) / (la * lb);
        segCount++;
      }
    }
  }
  meanDist /= n;
  final avgCos = segCount > 0 ? dotSum / segCount : 1.0;

  // Reject reversed strokes (avgCos < 0.35) or off-path strokes.
  if (avgCos < 0.35) return false;
  return meanDist <= 0.155 && maxDist <= 0.30;
}

double _polyLen(List<Offset> pts) {
  var len = 0.0;
  for (var i = 1; i < pts.length; i++) {
    len += (pts[i] - pts[i - 1]).distance;
  }
  return len;
}

Offset _midpoint(List<Offset> pts) {
  var x = 0.0, y = 0.0;
  for (final p in pts) {
    x += p.dx;
    y += p.dy;
  }
  return Offset(x / pts.length, y / pts.length);
}

List<Offset> _resample(List<Offset> pts, int count) {
  final total = _polyLen(pts);
  if (total < 1e-6) return List.filled(count, pts.first);
  final out = <Offset>[pts.first];
  final step = total / (count - 1);
  var acc = 0.0;
  var j = 1;
  var prev = pts.first;
  while (out.length < count - 1 && j < pts.length) {
    final cur = pts[j];
    final seg = (cur - prev).distance;
    if (acc + seg >= step) {
      final t = seg > 1e-6 ? (step - acc) / seg : 0.0;
      final nx = Offset(prev.dx + (cur.dx - prev.dx) * t, prev.dy + (cur.dy - prev.dy) * t);
      out.add(nx);
      prev = nx;
      acc = 0.0;
    } else {
      acc += seg;
      prev = cur;
      j++;
    }
  }
  while (out.length < count) {
    out.add(pts.last);
  }
  return out;
}

/// Lazy in-memory bank of Hanzi stroke data.
class StrokeBank {
  final Map<String, StrokeChar> _chars = {};
  bool _sealedLoaded = false;

  bool get isEmpty => _chars.isEmpty;
  int get length => _chars.length;
  StrokeChar? operator [](String ch) => _chars[ch];

  static StrokeChar _parseEntry(String ch, List raw) {
    final strokes = (raw[0] as List).cast<String>();
    final medians = <List<Offset>>[
      for (final m in raw[1] as List)
        [
          for (final pt in m as List)
            Offset((pt[0] as num).toDouble() / 1024.0, (900.0 - (pt[1] as num).toDouble()) / 1024.0),
        ],
    ];
    return StrokeChar(ch, strokes, medians);
  }

  void _mergeMap(Map raw) {
    raw.forEach((k, v) {
      if (k is String && v is List && v.length >= 2) {
        _chars[k] = _parseEntry(k, v);
      }
    });
  }

  static Future<StrokeBank> load(AssetBundle bundle, {bool includeSealed = false, String hsk6 = ''}) async {
    final bank = StrokeBank();
    try {
      final bytes = (await bundle.load('assets/data/strokes.bin')).buffer.asUint8List();
      final decoded = json.decode(utf8.decode(ZLibDecoder().convert(bytes))) as Map;
      bank._mergeMap(decoded);
    } catch (_) {}
    if (includeSealed && hsk6.isNotEmpty) {
      await bank.loadSealed(bundle, hsk6);
    }
    return bank;
  }

  Future<void> loadSealed(AssetBundle bundle, String hsk6) async {
    if (_sealedLoaded || hsk6.isEmpty) return;
    try {
      final bytes = (await bundle.load('assets/data/s-strokes.bin')).buffer.asUint8List();
      final decoded = unseal(bytes, 's-strokes.bin', hsk6);
      if (decoded is Map) {
        _mergeMap(decoded);
        _sealedLoaded = true;
      }
    } catch (_) {}
  }
}
