// Huhu's own pictures (art_img.dart, mobile/tool/make_art.py): without the picture pack a word shows its hanzi and a
// scene shows nothing; with it a word shows its picture. Screenshots of the card's back with a picture, light and
// dark, go to test/goldens/art-card-*.png (not committed).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/data/words.dart';
import 'package:xueci/ui/art_img.dart';
import 'package:xueci/ui/glass.dart';
import 'package:xueci/ui/shell.dart' show XueCiApp;

import 'screens_test.dart' show bootApp, loadFonts, sample;

/// the rendered pack when make_art.py --render ran here, otherwise the one picture in test/fixtures
const _pack = 'android/art_pack/src/main/assets/art';
final _fixture = File('test/fixtures/art/word.webp').readAsBytesSync();

Future<Uint8List?> _read(String path) async {
  final f = File('$_pack/$path');
  if (f.existsSync()) return f.readAsBytesSync();
  return path.startsWith('words/') ? _fixture : null;
}

Word _w(String h) => Word(l: 1, n: 1, u: 1, h: h, p: 'píngguǒ', s: const ['píng', 'guǒ'], z: '');

void main() {
  setUpAll(() async {
    noBlur = true;
    await loadFonts();
  });
  tearDown(() {
    ArtStore.testIndex = null;
    ArtStore.testRead = null;
    ArtStore.I.reset();
  });

  test('a word picture is named by its code points (as make_art.py names it)', () {
    expect(ArtImg.wordPath('苹果'), 'words/82f9_679c.webp');
    expect(ArtImg.scenePath('h1-02'), 'scenes/h1-02.webp');
  });

  testWidgets('without the pack: the hanzi large, no scene, nothing breaks', (t) async {
    ArtStore.testIndex = <String>{};
    final w = _w('苹果');
    await t.pumpWidget(
      MaterialApp(
        home: Column(children: [ArtImg.word(w), const ArtImg.scene('h1-02', width: 300), const ArtImg.person('aina')]),
      ),
    );
    expect(ArtImg.hasWord(w), isFalse);
    expect(find.text('苹果'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('with the pack: the picture, faded in, with the word as its label', (t) async {
    final w = _w('苹果');
    ArtStore.testIndex = {ArtImg.wordPath(w.h)};
    ArtStore.testRead = (p) async => p == ArtImg.wordPath(w.h) ? _fixture : null;
    expect(ArtImg.hasWord(w), isTrue);
    await t.pumpWidget(MaterialApp(home: Center(child: ArtImg.word(w, size: 120))));
    await t.runAsync(() => ArtStore.I.bytes(ArtImg.wordPath(w.h)));
    await t.pump(const Duration(milliseconds: 50));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('苹果'), findsNothing, reason: 'the picture stands in for the hanzi');
    expect(find.bySemanticsLabel(RegExp('苹果')), findsOneWidget);
  });

  for (final th in ['light', 'dark']) {
    testWidgets('the card back with its picture, $th', (t) async {
      await t.runAsync(() => bootApp({...sample(), 'hsk16_theme': '"$th"'}, lang: 'id'));
      final idx = File('$_pack/index.txt');
      ArtStore.testIndex = idx.existsSync()
          ? idx.readAsLinesSync().where((l) => l.isNotEmpty).toSet()
          : {for (final l in [1, 2]) for (final w in app.by(l)) ArtImg.wordPath(w.h)};
      ArtStore.testRead = _read;
      // shot() by hand: the picture is decoded (outside the fake clock) once the card shows its back
      t.view.physicalSize = const Size(412, 892) * 2.625;
      t.view.devicePixelRatio = 2.625;
      app.deviceCores = 8;
      app.go('card');
      await t.pumpWidget(const XueCiApp());
      await t.pump(const Duration(milliseconds: 600));
      final it = app.runner.run!.cur!;
      expect(ArtImg.hasWord(it.d), isTrue, reason: '${it.d.h} has no picture');
      app.runner.cardDont(it);
      await t.pump(const Duration(milliseconds: 100));
      final b = await t.runAsync(() => ArtStore.I.bytes(ArtImg.wordPath(it.d.h)));
      await t.pump(const Duration(milliseconds: 50));
      await t.pump(const Duration(milliseconds: 400));
      final ctx = t.element(find.byType(ArtImg).first);
      await t.runAsync(() => precacheImage(MemoryImage(b!), ctx));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 700)); // the fade: one frame starts it, the next ends it
      expect(find.byType(Image), findsWidgets);
      await expectLater(find.byType(XueCiApp), matchesGoldenFile('goldens/art-card-$th.png'));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    });
  }
}
