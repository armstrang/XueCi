/// Original pictures (Huhu's "ink and seal" art, docs/bab-hidup.md): words, chapter scenes and the fixed cast.
/// Stub: until the art pack is wired, a word shows its hanzi large and a scene or person shows nothing, so every
/// caller already works without pictures (offline, pack not downloaded).
library;

import 'package:flutter/material.dart';

import '../data/words.dart';

class ArtImg extends StatelessWidget {
  final Word? word;
  final String? scene;
  final String? person;
  final double? size;
  final double? width;
  final double? height;

  const ArtImg.word(Word w, {super.key, this.size = 96})
      : word = w,
        scene = null,
        person = null,
        width = null,
        height = null;

  const ArtImg.scene(String sceneId, {super.key, this.width, this.height})
      : scene = sceneId,
        word = null,
        person = null,
        size = null;

  const ArtImg.person(String castId, {super.key, this.size = 56})
      : person = castId,
        word = null,
        scene = null,
        width = null,
        height = null;

  /// whether a picture exists for this word (false while the pack is missing)
  static bool hasWord(Word w) => false;

  /// whether a picture exists for this scene
  static bool hasScene(String sceneId) => false;

  @override
  Widget build(BuildContext context) {
    final w = word;
    if (w != null) {
      final s = size ?? 96;
      return SizedBox(
        width: s,
        height: s,
        child: Center(child: Text(w.h, style: TextStyle(fontSize: s * .42, fontWeight: FontWeight.w600))),
      );
    }
    return SizedBox(width: width ?? size ?? 0, height: height ?? size ?? 0);
  }
}
