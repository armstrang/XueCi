// The Play feature graphic's background is the app's own painting: the plain dusk sky (sore), cut wide from its top
// down past the hills, written to art/banner-sky.png (2048 × 1000) by
//   BANNER=1 flutter test --no-pub test/banner_sky_test.dart
// then python3 art/make_banner.py lays the text and two phones over it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/ui/sky.dart';
import 'package:xueci/ui/theme.dart';

void main() {
  testWidgets('banner sky', skip: Platform.environment['BANNER'] != '1', (t) async {
    await t.runAsync(() async {
      const w = 2048, h = 1000, top = 105.0;
      final p = Pal.byKey('sore');
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.scale(w / 412);
      c.translate(0, -top);
      c.drawRect(const Rect.fromLTWH(0, 0, 412, 640), Paint()..color = p.bg);
      SkyPainter(p, still: true, mode: 0, plain: true).paint(c, const Size(412, 640));
      final img = await rec.endRecording().toImage(w, h);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('../art/banner-sky.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
