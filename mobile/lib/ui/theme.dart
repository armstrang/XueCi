/// Colours and type. v14 "Kabut Hidup": five painted themes (pagi = light, sore, malam = dark, giok, giok malam) and
/// true black (the night painting over a black page), level colours, tone colours, the five elements, the paper and
/// mist-glass materials.
library;

import 'package:flutter/material.dart';

import 'sky_pal.dart';

export 'sky_pal.dart';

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
  final SkyPal sky; // v14: the painted world of this theme
  final String key; // the theme's key (light = pagi, dark = malam, black, sore, giok, giokm)
  final Pal? paper; // set on the ink-on-the-painting variant ([skyInk]): the palette for paper inside it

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
    this.sky = SkyPal.pagi,
    this.key = 'light',
    this.paper,
  });

  static final _skyInk = Expando<Pal>('skyInk');

  /// the palette for text written straight on the painting (white on the jade sky, ink on the morning one); paper
  /// and frosted layers inside it go back to [paper]
  Pal skyInk() {
    if (paper != null) return this;
    return _skyInk[this] ??= Pal(
      brightness: brightness,
      black: black,
      bg: bg,
      surface: surface,
      sunk: sunk,
      line: line,
      fg: sky.skyInk,
      soft: sky.skyInk2,
      mute: sky.skyInk2,
      mark: mark,
      onAcc: onAcc,
      bgTop: bgTop,
      bgBot: bgBot,
      lv: lv,
      tone: tone,
      sRed: sRed,
      sYellow: sYellow,
      sGreen: sGreen,
      sNone: sNone,
      good: good,
      bad: bad,
      gold: gold,
      elWood: elWood,
      elFire: elFire,
      elEarth: elEarth,
      elMetal: elMetal,
      elWater: elWater,
      gEdge: gEdge,
      warm: warm,
      cardC: cardC,
      drop: drop,
      glassA: glassA,
      glassB: glassB,
      innerA: innerA,
      innerB: innerB,
      frostC: frostC,
      glowIn: glowIn,
      rimHi: rimHi,
      rimLo: rimLo,
      sheen: sheen,
      auroraTone: auroraTone,
      auroraWarm: auroraWarm,
      auroraCool: auroraCool,
      dropIn: dropIn,
      sky: sky,
      key: key,
      paper: this,
    );
  }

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

  static final _baseLight = Pal(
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
      _c(0xff236a3a), _c(0xff0c6b74), _c(0xff1a6699), _c(0xff3c4fb8), _c(0xff7a46b8), _c(0xffa3386f), //
      _c(0xff845a0b), _c(0xffb23a2a), _c(0xff3d4766),
    ],
    tone: [_c(0xffb53127), _c(0xff945206), _c(0xff1a7045), _c(0xff295fbb), _c(0xff5e6461)],
    sRed: _c(0xffe5484d),
    sYellow: _c(0xfff0bf26),
    sGreen: _c(0xff3fae4c),
    sNone: _c(0xffcfd3da),
    good: _c(0xff1d784c),
    bad: _c(0xffba3e2b),
    gold: _c(0xff845a0f),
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

  static final _baseDark = Pal(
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

  static final _baseBlack = Pal(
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
    lv: _baseDark.lv,
    tone: _baseDark.tone,
    sRed: _baseDark.sRed,
    sYellow: _baseDark.sYellow,
    sGreen: _baseDark.sGreen,
    sNone: _c(0xff2b2b2f),
    good: _baseDark.good,
    bad: _baseDark.bad,
    gold: _c(0xffebc277),
    elWood: _baseDark.elWood,
    elFire: _baseDark.elFire,
    elEarth: _baseDark.elEarth,
    elMetal: _baseDark.elMetal,
    elWater: _baseDark.elWater,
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

  /// a v14 theme: the page, paper and ink of [s] over the level, tone and element colours of [base]
  static Pal _v14(
    Pal base,
    SkyPal s, {
    required String key,
    required Color page,
    required Color card,
    required Color track,
    required Color line,
    required Color ink,
    required Color ink2,
    required Color mute,
    bool black = false,
  }) {
    final dark = base.dark;
    return Pal(
      brightness: base.brightness,
      black: black,
      bg: page,
      surface: card,
      sunk: track,
      line: line,
      fg: ink,
      soft: ink2,
      mute: mute,
      mark: base.mark,
      onAcc: base.onAcc,
      bgTop: page,
      bgBot: page,
      lv: base.lv,
      tone: base.tone,
      sRed: base.sRed,
      sYellow: base.sYellow,
      sGreen: base.sGreen,
      sNone: Color.lerp(track, ink, dark ? .12 : .08)!,
      good: base.good,
      bad: base.bad,
      gold: base.gold,
      elWood: base.elWood,
      elFire: base.elFire,
      elEarth: base.elEarth,
      elMetal: base.elMetal,
      elWater: base.elWater,
      gEdge: base.gEdge,
      warm: base.warm,
      cardC: card,
      // the paper card: a hairline, a long soft shadow in the theme's hue and a short one under it
      drop: black
          ? const []
          : [
              BoxShadow(
                color: s.shadow.withValues(alpha: s.shadow.a * .62),
                offset: const Offset(0, 24),
                blurRadius: 44,
                spreadRadius: -32,
              ),
              BoxShadow(
                color: s.shadow.withValues(alpha: s.shadow.a * .5),
                offset: const Offset(0, 2),
                blurRadius: 6,
                spreadRadius: -4,
              ),
            ],
      glassA: s.band,
      glassB: s.band,
      innerA: track,
      innerB: track,
      frostC: black ? const Color.fromRGBO(10, 9, 12, .78) : s.navBg,
      glowIn: base.glowIn,
      rimHi: base.rimHi,
      rimLo: base.rimLo,
      sheen: base.sheen,
      auroraTone: base.auroraTone,
      auroraWarm: base.auroraWarm,
      auroraCool: base.auroraCool,
      dropIn: const [],
      sky: s,
      key: key,
    );
  }

  /// 早安: a pale blue morning over rose mountains, cinnabar ink (the light theme)
  static final lightP = _v14(
    _baseLight,
    SkyPal.pagi,
    key: 'light',
    page: _c(0xFFF7F2EE),
    card: _c(0xFFFFFDFB),
    track: _c(0xFFEEE2DB),
    line: _c(0xFFEBDDD5),
    ink: _c(0xFF2A2220),
    ink2: _c(0xFF6A5953),
    mute: _c(0xFF6F625D),
  );

  /// 下午好: a low, large sun, violet mountains, blue ink
  static final soreP = _v14(
    _baseLight,
    SkyPal.sore,
    key: 'sore',
    page: _c(0xFFF4F4F7),
    card: _c(0xFFFFFFFF),
    track: _c(0xFFE1E7EF),
    line: _c(0xFFE2E7EE),
    ink: _c(0xFF1E2330),
    ink2: _c(0xFF545E6E),
    mute: _c(0xFF5E6574),
  );

  /// 晚安: the moon and stars over indigo mountains (the dark theme)
  static final darkP = _v14(
    _baseDark,
    SkyPal.malam,
    key: 'dark',
    page: _c(0xFF141119),
    card: _c(0xFF211C27),
    track: _c(0xFF3A3038),
    line: _c(0xFF2E2732),
    ink: _c(0xFFF4EAE6),
    ink2: _c(0xFFBCAAA8),
    mute: _c(0xFFA6999E),
  );

  /// 玉: a jade morning, white writing on the painting
  static final giokP = _v14(
    _baseLight,
    SkyPal.giok,
    key: 'giok',
    page: _c(0xFFEDF2F0),
    card: _c(0xFFFFFFFF),
    track: _c(0xFFE3ECEA),
    line: _c(0xFFDCE6E3),
    ink: _c(0xFF14302F),
    ink2: _c(0xFF4F625F),
    mute: _c(0xFF566C6A),
  );

  /// 玉夜: a deep jade night
  static final giokmP = _v14(
    _baseDark,
    SkyPal.giokm,
    key: 'giokm',
    page: _c(0xFF0D1615),
    card: _c(0xFF16211F),
    track: _c(0xFF24332F),
    line: _c(0xFF22302E),
    ink: _c(0xFFE5EFED),
    ink2: _c(0xFF9FB2AF),
    mute: _c(0xFF8C9C98),
  );

  /// true black: the night painting over a black page (OLED)
  static final blackP = _v14(
    _baseBlack,
    SkyPal.malam,
    key: 'black',
    page: _c(0xFF000000),
    card: _c(0xFF141217),
    track: _c(0xFF2A2530),
    line: _c(0xFF221E27),
    ink: _c(0xFFF4F0EE),
    ink2: _c(0xFFC2B8B8),
    mute: _c(0xFFA8A0A4),
    black: true,
  );

  /// every theme by its key
  static Pal byKey(String k) => switch (k) {
    'light' => lightP,
    'sore' => soreP,
    'dark' => darkP,
    'giok' => giokP,
    'giokm' => giokmP,
    'black' => blackP,
    _ => lightP,
  };
}

/// Fonts bundled in assets/fonts (tool/make_fonts.py, tool/make_v14_fonts.py): Hanken Grotesk for the interface (v14;
/// Thai and Chinese fall back to Noto Sans Thai / Noto Sans SC), Noto Serif SC for big hanzi.
class F {
  static const ui = 'Hanken';
  // News (Newsreader) last: it has the few signs the interface font lacks (the prime of 2′)
  static const fallback = ['NotoSansThai', 'NotoSansSC', 'News'];
  static const zh = 'NotoSansSC';
  static const hz = 'NotoSerifSC';

  /// v14: the brush (realm names and seals only) and the serif for greetings and card titles
  static const brush = 'Brush';
  static const news = 'News';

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
    fontFamilyFallback: switch (family) {
      ui => fallback,
      news => const ['Hanken', 'NotoSansThai', 'NotoSansSC'],
      brush => const ['NotoSerifSC', 'NotoSansSC', 'Hanken'],
      _ => const ['NotoSansSC', 'NotoSansThai', 'Hanken'],
    },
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
