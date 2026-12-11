/// Original pictures (Huhu's "ink and seal" art, docs/bab-hidup.md, mobile/tool/make_art.py): word pictures, chapter
/// scenes and the fixed cast, as WebP.
///
/// Where they come from ([ArtStore]): the APK shared outside Play keeps them in its own assets (read through the
/// native channel), a Google Play install gets them as the on-demand asset pack `art_pack` (ArtPack.kt; asked for
/// quietly the first time a picture is wanted). Until they are on the phone, and for a word without a picture, a
/// word shows its hanzi large and a scene or person shows nothing, so every caller works without pictures.
///
/// Look: the pictures are drawn on cream paper; here they sit in a rounded paper card with a hairline of ink, which
/// reads the same on all seven themes (on the dark ones the card is dimmed a little so it does not glare).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/native.dart';
import '../data/words.dart';
import 'glass.dart';
import 'theme.dart';

/// the pictures on the phone: an index of what exists and a small cache of their bytes
class ArtStore {
  ArtStore._();
  static final ArtStore I = ArtStore._();

  /// in tests: answers instead of the phone (index = the files that exist, read = one file's bytes)
  static Set<String>? testIndex;
  static Future<Uint8List?> Function(String path)? testRead;

  /// bumps whenever pictures arrive (pictures listen to it and fade in)
  final ready = ValueNotifier<int>(0);

  Set<String> _index = const {};
  String? _dir; // Play's pack folder
  bool _assets = false; // inside the APK
  Future<void>? _init;
  bool _asked = false; // the Play pack was asked for in this run

  static const _cacheBytes = 20 << 20; // plan 9: the picture cache stays under 20 MB
  final _cache = <String, Uint8List>{}; // insertion-ordered: the oldest first
  int _cached = 0;
  final _loading = <String, Future<Uint8List?>>{};

  bool has(String path) {
    unawaited(ensure());
    return (testIndex ?? _index).contains(path);
  }

  /// finds the pictures once (cheap); a Play install without them asks Play for the pack, once per run
  Future<void> ensure() => _init ??= _locate();

  Future<void> _locate() async {
    if (testIndex != null) return;
    final at = await Native.I.artLocate();
    if (at == null) {
      if (!_asked && Native.I.isAndroid) {
        _asked = true;
        final r = await Native.I.artFetch();
        _init = null; // 'ready': look again now; 'wait' (Play waits for Wi-Fi): next time a picture is wanted
        if (r == 'ready') await ensure();
      }
      return;
    }
    final dir = at['dir'];
    _dir = dir is String ? dir : null;
    _assets = at['assets'] == true;
    final idx = await _read('index.txt');
    if (idx == null) return;
    _index = {
      for (final l in String.fromCharCodes(idx).split('\n'))
        if (l.trim().isNotEmpty) l.trim(),
    };
    ready.value++;
  }

  Future<Uint8List?> _read(String path) async {
    final t = testRead;
    if (t != null) return t(path);
    final d = _dir;
    if (d != null) {
      try {
        return await File('$d/$path').readAsBytes();
      } catch (_) {
        return null;
      }
    }
    if (_assets) return Native.I.artRead(path);
    return null;
  }

  /// the picture's bytes if they are in the cache (and it moves to the back of the queue)
  Uint8List? cached(String path) {
    final b = _cache.remove(path);
    if (b != null) _cache[path] = b;
    return b;
  }

  /// the picture's bytes, cached (the oldest leave first once the cache passes its size)
  Future<Uint8List?> bytes(String path) {
    final c = cached(path);
    if (c != null) return Future.value(c);
    return _loading[path] ??= _read(path).then((b) {
      _loading.remove(path);
      if (b != null && b.isNotEmpty) {
        _cache[path] = b;
        _cached += b.length;
        while (_cached > _cacheBytes && _cache.length > 1) {
          _cached -= _cache.remove(_cache.keys.first)!.length;
        }
      }
      return b;
    });
  }

  /// tests: forget everything
  @visibleForTesting
  void reset() {
    _index = const {};
    _dir = null;
    _assets = false;
    _init = null;
    _asked = false;
    _cache.clear();
    _cached = 0;
    _loading.clear();
    ready.value++;
  }
}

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

  /// the file of a word's picture: its hanzi's code points in hex (make_art.py word_file builds the same name)
  static String wordPath(String hanzi) => 'words/${hanzi.runes.map((r) => r.toRadixString(16)).join('_')}.webp';
  static String scenePath(String id) => 'scenes/$id.webp';
  static String personPath(String id) => 'cast/$id.webp';

  /// whether a picture exists for this word (false while the pack is missing)
  static bool hasWord(Word w) => ArtStore.I.has(wordPath(w.h));

  /// whether a picture exists for this scene
  static bool hasScene(String sceneId) => ArtStore.I.has(scenePath(sceneId));

  /// a scene's picture is 3 : 2 (720 × 480)
  static const sceneAspect = 1.5;

  /// the fallback hanzi: this share of the box, smaller for long words
  static const _hzShare = .42;
  static const _hzLong = 1.4;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: ArtStore.I.ready,
    builder: (c, _, _) => _build(c),
  );

  Widget _build(BuildContext context) {
    final w = word;
    if (w != null) {
      final s = size ?? 96;
      final path = wordPath(w.h);
      if (ArtStore.I.has(path)) return _Pic(path: path, width: s, height: s, label: _label(w));
      return SizedBox(
        width: s,
        height: s,
        child: Center(
          child: Text(
            w.h,
            locale: const Locale('zh', 'CN'),
            maxLines: 1,
            style: F.s(s * _hzShare / (w.h.length > 2 ? _hzLong : 1), family: F.hz, w: FontWeight.w500),
          ),
        ),
      );
    }
    final sc = scene;
    if (sc != null) {
      final wd = width, ht = height;
      final path = scenePath(sc);
      if (!ArtStore.I.has(path)) return SizedBox(width: wd ?? 0, height: ht ?? 0);
      final pw = wd ?? (ht != null ? ht * sceneAspect : null);
      final ph = ht ?? (wd != null ? wd / sceneAspect : null);
      if (pw == null || ph == null) {
        return AspectRatio(
          aspectRatio: sceneAspect,
          child: LayoutBuilder(builder: (c, bc) => _Pic(path: path, width: bc.maxWidth, height: bc.maxHeight)),
        );
      }
      return _Pic(path: path, width: pw, height: ph);
    }
    final s = size ?? 56;
    final pr = person;
    if (pr == null || !ArtStore.I.has(personPath(pr))) return SizedBox(width: s, height: s);
    return _Pic(path: personPath(pr), width: s, height: s, round: true);
  }

  /// what a screen reader says for a word picture: hanzi, pinyin, meaning (plan 8)
  static String _label(Word w) {
    var m = '';
    try {
      m = app.m(w);
    } catch (_) {}
    return [w.h, w.p, m].where((e) => e.isNotEmpty).join(', ');
  }
}

/// one picture in its paper card: loads, then fades in
class _Pic extends StatefulWidget {
  final String path;
  final double width, height;
  final String? label;
  final bool round;
  const _Pic({required this.path, required this.width, required this.height, this.label, this.round = false});
  @override
  State<_Pic> createState() => _PicState();
}

class _PicState extends State<_Pic> {
  Uint8List? _b;
  ImageProvider? _img;

  static const _fadeMs = 220;
  static const _dimDark = .9; // the paper card on a dark theme
  static const _corner = .16; // of the shorter side
  static const _paper = Color(0xFFFBF3E6); // the pictures' own paper
  static const _ink = Color(0x2E2A2220); // a hairline of their ink

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_Pic old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _load();
  }

  void _load() {
    final c = ArtStore.I.cached(widget.path);
    if (c != null) return _set(c);
    _b = null;
    _img = null;
    final path = widget.path;
    ArtStore.I.bytes(path).then((b) {
      if (mounted && b != null && path == widget.path) setState(() => _set(b));
    });
  }

  void _set(Uint8List b) {
    if (identical(b, _b)) return;
    _b = b;
    _img = MemoryImage(b);
  }

  @override
  Widget build(BuildContext context) {
    final th = InheritedModel.inheritFrom<Th>(context, aspect: ThAspect.theme);
    final dark = th?.p.dark ?? false;
    final w = widget.width, h = widget.height;
    final short = w < h ? w : h;
    final img = _img;
    Widget child = img == null
        ? const SizedBox.expand()
        : Image(
            image: img,
            width: w,
            height: h,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            frameBuilder: (c, child, frame, sync) => sync
                ? child
                : AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: motion(c, _fadeMs),
                    curve: Curves.easeOut,
                    child: child,
                  ),
            errorBuilder: (c, e, s) => const SizedBox.expand(),
          );
    if (dark) child = Opacity(opacity: _dimDark, child: child);
    final card = Container(
      width: w,
      height: h,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: dark ? _paper.withValues(alpha: _dimDark) : _paper,
        borderRadius: BorderRadius.circular(widget.round ? short / 2 : short * _corner),
        border: Border.all(color: _ink),
      ),
      child: child,
    );
    final label = widget.label;
    return label == null ? ExcludeSemantics(child: card) : Semantics(image: true, label: label, child: card);
  }
}
