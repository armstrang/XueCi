/// Colours and type: the light, dark and true-black
/// themes, level colours, tone colours, the five elements, and the Liquid Glass materials.
library;

import 'package:flutter/material.dart';

Color _c(int v) => Color(v);
Color _w(double a) => Color.fromRGBO(255, 255, 255, a);

class Rad {
  static const sm = 14.0;
  static const md = 20.0;
  static const lg = 24.0;
  static const xl = 28.0;
  static const sheet = 32.0;
  static const pill = 999.0;
}

class Pal {
  static const sealRedA = Color(0xFFD9432F);
  static const sealRedB = Color(0xFFB3261E);
  static const sealGoldA = Color(0xFF9A6410);
  static const sealGoldB = Color(0xFF724608);
  static const sealInk = Color(0xFFFFF4EA);

  final Brightness brightness;
  final bool black;
  final Color bg, surface, sunk, line, fg, soft, mute, mark, onAcc;
  final Color bgTop, bgBot;
  final List<Color> lv; // HSK 1–9 (index 0 = HSK 1)
  final List<Color> tone; // tones 1–5
  final Color sRed, sYellow, sGreen, sNone, good, bad, gold;
  final Color elWood, elFire, elEarth, elMetal, elWater;
  final Color gEdge;
  final Color warm;
  final Color cardC; // the content cards' colour (One UI)
  final List<BoxShadow> drop;
  // the glass material (Galaxy-style milky glass + Liquid Glass rims): panels on the background, elements inside a
  // panel, floating frosted layers; each with a soft white glow inside its edge and a bright rim
  final Color glassA, glassB; // panel fill, top-left → bottom-right
  final Color innerA, innerB; // an element inside a panel
  final Color frostC; // floating layers (over a real blur)
  final double glowIn; // the white glow inside the edge
  final double rimHi, rimLo; // the rim's bright corners and its quiet middle
  final double sheen; // the light from the top left
  // the aurora behind everything: the realm/level tone, a warm and a cool light
  final double auroraTone;
  final Color auroraWarm, auroraCool;
  final List<BoxShadow> dropIn; // the small shadow of an element inside a panel

  const Pal({
    required this.brightness,
    this.black = false,
    required this.bg,
    required this.surface,
    required this.sunk,
    required this.line,
    required this.fg,
    required this.soft,
    required this.mute,
    required this.mark,
    required this.onAcc,
    required this.bgTop,
    required this.bgBot,
    required this.lv,
    required this.tone,
    required this.sRed,
    required this.sYellow,
    required this.sGreen,
    required this.sNone,
    required this.good,
    required this.bad,
    required this.gold,
    required this.elWood,
    required this.elFire,
    required this.elEarth,
    required this.elMetal,
    required this.elWater,
    required this.gEdge,
    required this.warm,
    required this.cardC,
    required this.drop,
    required this.glassA,
    required this.glassB,
    required this.innerA,
    required this.innerB,
    required this.frostC,
    required this.glowIn,
    required this.rimHi,
    required this.rimLo,
    required this.sheen,
    required this.auroraTone,
    required this.auroraWarm,
    required this.auroraCool,
    required this.dropIn,
  });

  bool get dark => brightness == Brightness.dark;
  Color get bctAccent => gold;

  /// the colour of an HSK level (1–9)
  Color l(int level) => lv[(level.clamp(1, 9)) - 1];

  /// the colour of a realm (0 凡人 = mute, past the last level = gold)
  Color realm(int r, {bool band = false}) => r < 1 ? mute : (r > 9 || (r > 6 && !band) ? gold : l(r));

  Color t(int n) => tone[(n.clamp(1, 5)) - 1];

  /// green / yellow / red / none: how well a word is known
  Color band(String b) => switch (b) {
    'green' => sGreen,
    'yellow' => sYellow,
    'red' => sRed,
    _ => sNone,
  };

  Color element(String e) => switch (e) {
    'wood' => elWood,
    'fire' => elFire,
    'earth' => elEarth,
    'metal' => elMetal,
    _ => elWater,
  };

  /// color-mix(in srgb, a p%, b)
  static Color mix(Color a, double p, Color b) => Color.lerp(b, a, p)!;
  Color fgA(double a) => fg.withValues(alpha: a);

  /// text on a coloured fill: near-black or white, whichever reads better
  static Color on(Color bg) {
    final l = bg.computeLuminance();
    return (l + .05) / .05 >= 1.05 / (l + .05) ? const Color(0xff0f1218) : Colors.white;
  }

  static final lightP = Pal(
    brightness: Brightness.light,
    bg: _c(0xffeceef1),
    surface: _c(0xfff6f7f9),
    sunk: _c(0xffe0e3e8),
    line: _c(0xffd6dae0),
    fg: _c(0xff161a22),
    soft: _c(0xff464e5d),
    mute: _c(0xff515866),
    mark: _c(0xffffe1a8),
    onAcc: _c(0xffffffff),
    bgTop: _c(0xfff6eee7),
    bgBot: _c(0xffe8e4f3),
    lv: [
      _c(0xff236a3a), _c(0xff0c6b74), _c(0xff1c6ea5), _c(0xff3c4fb8), _c(0xff7a46b8), _c(0xffa3386f), //
      _c(0xff8c600c), _c(0xffb23a2a), _c(0xff3d4766),
    ],
    tone: [_c(0xffb53127), _c(0xff945206), _c(0xff1a7045), _c(0xff295fbb), _c(0xff5e6461)],
    sRed: _c(0xffe5484d),
    sYellow: _c(0xfff0bf26),
    sGreen: _c(0xff3fae4c),
    sNone: _c(0xffcfd3da),
    good: _c(0xff1d784c),
    bad: _c(0xffba3e2b),
    gold: _c(0xff8c6110),
    elWood: _c(0xff1e6638),
    elFire: _c(0xffa42d22),
    elEarth: _c(0xff7e5c16),
    elMetal: _c(0xff4f5866),
    elWater: _c(0xff1f5c9c),
    gEdge: _w(.45),
    warm: const Color.fromRGBO(255, 190, 140, .26),
    cardC: const Color(0xffffffff),
    drop: const [
      BoxShadow(color: Color.fromRGBO(60, 40, 90, .20), offset: Offset(0, 18), blurRadius: 40, spreadRadius: -14),
      BoxShadow(color: Color.fromRGBO(60, 40, 90, .06), offset: Offset(0, 2), blurRadius: 6, spreadRadius: -2),
    ],
    glassA: _w(.28),
    glassB: _w(.14),
    innerA: _w(.38),
    innerB: _w(.18),
    frostC: _w(.10),
    glowIn: .6,
    rimHi: 1,
    rimLo: .45,
    sheen: .5,
    auroraTone: .62,
    auroraWarm: const Color.fromRGBO(255, 132, 84, .66),
    auroraCool: const Color.fromRGBO(120, 128, 255, .55),
    dropIn: const [
      BoxShadow(color: Color.fromRGBO(60, 40, 90, .10), offset: Offset(0, 6), blurRadius: 16, spreadRadius: -6),
    ],
  );

  static final darkP = Pal(
    brightness: Brightness.dark,
    bg: _c(0xff23262c),
    surface: _c(0xff2a2d34),
    sunk: _c(0xff353840),
    line: _c(0xff3a3e46),
    fg: _c(0xffeceef2),
    soft: _c(0xffcfd4dc),
    mute: _c(0xffaeb5c0),
    mark: _c(0xff5a4515),
    onAcc: _c(0xff0f1218),
    bgTop: _c(0xff0f1118),
    bgBot: _c(0xff0b0c11),
    lv: [
      _c(0xff85d7a0), _c(0xff74d0d6), _c(0xff83c5ed), _c(0xffa4b1f6), _c(0xffc9a9f2), _c(0xffef9ec7), //
      _c(0xffebc770), _c(0xffffa08c), _c(0xffb4bfe1),
    ],
    tone: [_c(0xffff7a66), _c(0xfff2a64a), _c(0xff5fd38f), _c(0xff9cbcff), _c(0xffb7bfba)],
    sRed: _c(0xffff6b6b),
    sYellow: _c(0xfff5d04a),
    sGreen: _c(0xff62d26f),
    sNone: _c(0xff454952),
    good: _c(0xff5fd38f),
    bad: _c(0xffff7a66),
    gold: _c(0xffebc277),
    elWood: _c(0xff62c983),
    elFire: _c(0xffff7a66),
    elEarth: _c(0xffe2b75a),
    elMetal: _c(0xffc3cad6),
    elWater: _c(0xff74b0f4),
    gEdge: _w(.07),
    warm: _c(0xffebc277).withValues(alpha: .12),
    cardC: const Color(0xff2a2d35),
    drop: const [
      BoxShadow(color: Color.fromRGBO(0, 0, 0, .55), offset: Offset(0, 20), blurRadius: 44, spreadRadius: -16),
    ],
    glassA: _w(.075),
    glassB: _w(.035),
    innerA: _w(.06),
    innerB: _w(.025),
    frostC: const Color.fromRGBO(14, 16, 22, .38),
    glowIn: .09,
    rimHi: .5,
    rimLo: 0,
    sheen: .06,
    auroraTone: .42,
    auroraWarm: const Color.fromRGBO(200, 90, 60, .30),
    auroraCool: const Color.fromRGBO(110, 80, 220, .42),
    dropIn: const [
      BoxShadow(color: Color.fromRGBO(0, 0, 0, .35), offset: Offset(0, 6), blurRadius: 16, spreadRadius: -8),
    ],
  );

  static final blackP = Pal(
    brightness: Brightness.dark,
    black: true,
    bg: _c(0xff000000),
    surface: _c(0xff0b0b0c),
    sunk: _c(0xff1a1a1d),
    line: _c(0xff26262a),
    fg: _c(0xfff4f4f6),
    soft: _c(0xffc2c5ce),
    mute: _c(0xffa6abb5),
    mark: _c(0xff4a3a10),
    onAcc: _c(0xff000000),
    bgTop: _c(0xff050608),
    bgBot: _c(0xff030304),
    lv: darkP.lv,
    tone: darkP.tone,
    sRed: darkP.sRed,
    sYellow: darkP.sYellow,
    sGreen: darkP.sGreen,
    sNone: _c(0xff2b2b2f),
    good: darkP.good,
    bad: darkP.bad,
    gold: _c(0xffebc277),
    elWood: darkP.elWood,
    elFire: darkP.elFire,
    elEarth: darkP.elEarth,
    elMetal: darkP.elMetal,
    elWater: darkP.elWater,
    gEdge: _w(.06),
    warm: _c(0xffebc277).withValues(alpha: .10),
    cardC: const Color(0xff141417),
    drop: const [
      BoxShadow(color: Color.fromRGBO(0, 0, 0, .9), offset: Offset(0, 20), blurRadius: 40, spreadRadius: -18),
    ],
    glassA: _w(.085),
    glassB: _w(.035),
    innerA: _w(.06),
    innerB: _w(.02),
    frostC: const Color.fromRGBO(6, 7, 10, .42),
    glowIn: .09,
    rimHi: .45,
    rimLo: 0,
    sheen: .09,
    auroraTone: .4,
    auroraWarm: const Color.fromRGBO(200, 90, 60, .26),
    auroraCool: const Color.fromRGBO(110, 80, 220, .38),
    dropIn: const [],
  );
}

/// Fonts bundled in assets/fonts (tool/make_fonts.py): Plus Jakarta Sans for the interface (Thai and Chinese fall
/// back to Noto Sans Thai / Noto Sans SC), Noto Serif SC for big hanzi.
class F {
  static const ui = 'Jakarta';
  static const fallback = ['NotoSansThai', 'NotoSansSC'];
  static const zh = 'NotoSansSC';
  static const hz = 'NotoSerifSC';

  static TextStyle s(
    double size, {
    FontWeight w = FontWeight.w400,
    Color? c,
    double? h,
    double? ls,
    String family = ui,
    FontStyle? style,
    List<FontFeature>? feat,
  }) => TextStyle(
    fontFamily: family,
    fontFamilyFallback: family == ui ? fallback : const ['NotoSansSC', 'NotoSansThai', 'Jakarta'],
    fontSize: size,
    fontWeight: w,
    color: c,
    height: h,
    letterSpacing: ls,
    fontStyle: style,
    fontFeatures: feat,
  );

  static const tab = [FontFeature.tabularFigures()];
}
