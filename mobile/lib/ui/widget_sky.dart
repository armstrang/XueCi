/// v14 widgets: the realm widget's background is the app's own painting. RemoteViews cannot run the painter, so the
/// app paints the plain HSK sky (no city, nothing of the gate) once for each time of day (pagi, sore, malam) and saves
/// PNGs in its files folder (`widget_sky_pagi.png` …); the widget (XueciWidget.kt) picks one by the hour. The pictures
/// are painted again only when [skyArtVersion] changes (kept in `note['wsky']`), each under 1 MB.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/native.dart';
import 'sky.dart';
import 'theme.dart';

/// bump when the painting changes, so the widgets get the new one
const skyArtVersion = 1;

/// the widget's picture: 4×2 cells ≈ 2.2 : 1, at 2.5× (a phone's density) → 900 × 410 px
const _w = 900, _h = 410;

/// paints one sky into a PNG: the pages' low painting cut from the top down past the hills
Future<List<int>?> paintWidgetSky(String theme) async {
  final p = Pal.byKey(theme);
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, Rect.fromLTWH(0, 0, _w.toDouble(), _h.toDouble()));
  // the painting is 412 units wide; the pages' low painting (mode 1: the sun or moon as a disc) cut from its top
  // down past the hills
  const top = 0.0, band = 188.0;
  final k = _h / band;
  final wUnits = _w / k;
  c.scale(k);
  c.translate((wUnits - 412) / 2, -top);
  c.drawRect(const Rect.fromLTWH(-400, -400, 1400, 1400), Paint()..color = p.bg);
  SkyPainter(p, still: true, mode: 1, plain: true).paint(c, const Size(412, 640));
  final img = await rec.endRecording().toImage(_w, _h);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return data?.buffer.asUint8List();
}

/// writes the three skies when the painting is new to this phone (Android only)
Future<void> writeWidgetSkies() async {
  if (!Native.I.isAndroid || app.note['wsky'] == skyArtVersion) return;
  final dir = await Native.I.filesDir();
  if (dir == null) return;
  for (final (name, theme) in const [('pagi', 'light'), ('sore', 'sore'), ('malam', 'dark')]) {
    final png = await paintWidgetSky(theme);
    if (png == null) return;
    await File('$dir/widget_sky_$name.png').writeAsBytes(png, flush: true);
  }
  app.note['wsky'] = skyArtVersion;
  app.saveNote();
  Native.I.refreshWidgets();
}
