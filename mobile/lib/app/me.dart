/// 你, the learner as the main character of the chapter stories (2.1 "Bab Hidup", Josh Dec 2026: "nambah satu yaitu
/// you dengan custom gender"): gender (他/她, the picture), an optional Chinese name (shown as "你：Name" and in the
/// text-only parts; never spoken by the voice pack), the home country (in 你's own lines, 我是印尼人) and one of four ink
/// looks. Kept in `note['me']` {g, n, p, c, k}; in backups as `me`.
///
/// Content says who 你 is with tokens, filled when the dialogues and lesson blocks are loaded
/// ([fillTree]): `{ME}` the name, `{TA}` 他/她, `{GUO}` the country; in the Thai text `{PHOM}` ผม/ฉัน,
/// `{KRAP}` ครับ/ค่ะ, `{KRAPQ}` ครับ/คะ (a question) and `{NAI}` นาย/เธอ follow 你's gender. Lines with a token are 你's own lines or
/// text-only lines: the voice pack never has a clip for them.
library;

import 'app.dart';

/// a home country: its Chinese name, pinyin and its name in the four interface languages
class MeCountry {
  final String code, zh, py;
  final Map<String, String> tr;
  const MeCountry(this.code, this.zh, this.py, this.tr);
}

/// PENDING-JOSH: which countries to offer (every hanzi is in the font subset)
const meCountries = [
  MeCountry('id', '印尼', 'Yìnní', {'id': 'Indonesia', 'en': 'Indonesia', 'th': 'อินโดนีเซีย', 'vi': 'Indonesia'}),
  MeCountry('th', '泰国', 'Tàiguó', {'id': 'Thailand', 'en': 'Thailand', 'th': 'ไทย', 'vi': 'Thái Lan'}),
  MeCountry('vn', '越南', 'Yuènán', {'id': 'Vietnam', 'en': 'Vietnam', 'th': 'เวียดนาม', 'vi': 'Việt Nam'}),
  MeCountry('my', '马来西亚', 'Mǎláixīyà', {'id': 'Malaysia', 'en': 'Malaysia', 'th': 'มาเลเซีย', 'vi': 'Malaysia'}),
  MeCountry('sg', '新加坡', 'Xīnjiāpō', {'id': 'Singapura', 'en': 'Singapore', 'th': 'สิงคโปร์', 'vi': 'Singapore'}),
  MeCountry('ph', '菲律宾', 'Fēilǜbīn', {'id': 'Filipina', 'en': 'the Philippines', 'th': 'ฟิลิปปินส์', 'vi': 'Philippines'}),
  MeCountry('mm', '缅甸', 'Miǎndiàn', {'id': 'Myanmar', 'en': 'Myanmar', 'th': 'เมียนมา', 'vi': 'Myanmar'}),
  MeCountry('kh', '柬埔寨', 'Jiǎnpǔzhài', {'id': 'Kamboja', 'en': 'Cambodia', 'th': 'กัมพูชา', 'vi': 'Campuchia'}),
  MeCountry('la', '老挝', 'Lǎowō', {'id': 'Laos', 'en': 'Laos', 'th': 'ลาว', 'vi': 'Lào'}),
  MeCountry('in', '印度', 'Yìndù', {'id': 'India', 'en': 'India', 'th': 'อินเดีย', 'vi': 'Ấn Độ'}),
  MeCountry('jp', '日本', 'Rìběn', {'id': 'Jepang', 'en': 'Japan', 'th': 'ญี่ปุ่น', 'vi': 'Nhật Bản'}),
  MeCountry('kr', '韩国', 'Hánguó', {'id': 'Korea Selatan', 'en': 'South Korea', 'th': 'เกาหลีใต้', 'vi': 'Hàn Quốc'}),
  MeCountry('au', '澳大利亚', 'Àodàlìyà', {'id': 'Australia', 'en': 'Australia', 'th': 'ออสเตรเลีย', 'vi': 'Úc'}),
  MeCountry('us', '美国', 'Měiguó', {'id': 'Amerika Serikat', 'en': 'the United States', 'th': 'สหรัฐอเมริกา', 'vi': 'Mỹ'}),
  MeCountry('gb', '英国', 'Yīngguó', {'id': 'Inggris', 'en': 'the United Kingdom', 'th': 'สหราชอาณาจักร', 'vi': 'Anh'}),
  MeCountry('de', '德国', 'Déguó', {'id': 'Jerman', 'en': 'Germany', 'th': 'เยอรมนี', 'vi': 'Đức'}),
  MeCountry('fr', '法国', 'Fǎguó', {'id': 'Prancis', 'en': 'France', 'th': 'ฝรั่งเศส', 'vi': 'Pháp'}),
];

/// the ink looks per gender (the art: `ni-m0`…`ni-f3`, tool/artlib/cast.py)
const meLooks = 4;

/// the name 你's lines use when none was given. 小明 (male) and 小美 (female): Josh, 11 Dec 2026
const meDefaultName = {'m': ('小明', 'Xiǎo Míng'), 'f': ('小美', 'Xiǎo Měi')};

/// the country picked first, by the interface language. PENDING-JOSH
const meCountryByLang = {'id': 'id', 'th': 'th', 'vi': 'vn', 'en': 'us'};

/// he/she in the interface languages, for translations of lines with `{TA}`
const _taTr = {
  'm': {'id': 'dia', 'en': 'he', 'th': 'เขา', 'vi': 'anh ấy'},
  'f': {'id': 'dia', 'en': 'she', 'th': 'เธอ', 'vi': 'cô ấy'},
};

class Me {
  /// 'm' or 'f'
  final String g;

  /// the Chinese name and its pinyin ('' = none)
  final String name, py;

  /// a [meCountries] code
  final String country;

  /// the look, 0 … [meLooks]-1
  final int look;

  const Me({required this.g, this.name = '', this.py = '', required this.country, this.look = 0});

  static const key = 'me';

  /// the learner's profile, or null before it was made
  static Me? of(App a) => fromJson(a.note[key]);

  static Me? fromJson(Object? o) {
    if (o is! Map) return null;
    final g = o['g'];
    if (g != 'm' && g != 'f') return null;
    final c = '${o['c'] ?? ''}';
    final k = o['k'] is num ? (o['k'] as num).toInt() : 0;
    var n = o['n'] is String ? (o['n'] as String).trim() : '';
    if (n.length > nameMost) n = n.substring(0, nameMost);
    return Me(
      g: g as String,
      name: n,
      py: n.isEmpty || o['p'] is! String ? '' : o['p'] as String,
      country: meCountries.any((x) => x.code == c) ? c : meCountries.first.code,
      look: k.clamp(0, meLooks - 1),
    );
  }

  Map<String, dynamic> toJson() => {'g': g, if (name.isNotEmpty) 'n': name, if (py.isNotEmpty) 'p': py, 'c': country, 'k': look};

  /// a backup's `me` cleaned (null = none or broken)
  static Map<String, dynamic>? clean(Object? o) => fromJson(o)?.toJson();

  /// the longest name kept
  static const nameMost = 6;

  /// stores the profile and drops what was filled with the old one
  static void save(App a, Me m) {
    a.note[key] = m.toJson();
    a.saveNote();
    a.refillMe();
  }

  /// a first profile for this language (shown in the setup before the learner picks)
  static Me first(String lang) => Me(g: 'm', country: meCountryByLang[lang] ?? meCountries.first.code);

  bool get female => g == 'f';
  MeCountry get home => meCountries.firstWhere((x) => x.code == country, orElse: () => meCountries.first);

  /// the name 你's lines say
  String get callName => name.isNotEmpty ? name : meDefaultName[g]!.$1;
  String get callPy => name.isNotEmpty ? (py.isNotEmpty ? py : name) : meDefaultName[g]!.$2;

  /// the label over 你's lines: 你, or 你：Name
  String get label => name.isEmpty ? '你' : '你：$name';

  /// the art id of 你's picture
  String get art => 'ni-$g$look';

  Me copyWith({String? g, String? name, String? py, String? country, int? look}) => Me(
    g: g ?? this.g,
    name: name ?? this.name,
    py: py ?? this.py,
    country: country ?? this.country,
    look: look ?? this.look,
  );

  static final _tok = RegExp(r'\{(ME|TA|GUO|PHOM|KRAP|KRAPQ|NAI)\}');

  /// Thai words that follow 你's gender: 你's own "I" and polite particles (statement, question) in 你's lines and
  /// the flatmate's, and the friends' "you" said to 你
  static const _thai = {
    'PHOM': ('ผม', 'ฉัน'),
    'KRAP': ('ครับ', 'ค่ะ'),
    'KRAPQ': ('ครับ', 'คะ'),
    'NAI': ('นาย', 'เธอ'),
  };

  /// [s] with its tokens filled; [mode] 'zh' (Chinese), 'py' (pinyin) or an interface language
  String fill(String s, [String mode = 'zh']) {
    if (!s.contains('{')) return s;
    return s.replaceAllMapped(_tok, (m) {
      switch (m[1]) {
        case 'ME':
          return mode == 'py' ? callPy : callName;
        case 'PHOM' || 'KRAP' || 'KRAPQ' || 'NAI':
          final w = _thai[m[1]]!;
          return female ? w.$2 : w.$1;
        case 'TA':
          return mode == 'zh' ? (female ? '她' : '他') : (mode == 'py' ? 'tā' : (_taTr[g]![mode] ?? _taTr[g]!['en']!));
        default:
          return mode == 'zh' ? home.zh : (mode == 'py' ? home.py : (home.tr[mode] ?? home.tr['en']!));
      }
    });
  }

  static const _langs = {'id', 'en', 'th', 'vi'};

  /// a decoded json tree with every string filled: values under `py`/`zp` as pinyin, under a language key in that
  /// language, everything else as Chinese
  Object? fillTree(Object? o, [String mode = 'zh']) {
    if (o is String) return fill(o, mode);
    if (o is List) return [for (final x in o) fillTree(x, mode)];
    if (o is Map) {
      return {
        for (final e in o.entries)
          e.key: fillTree(e.value, e.key == 'py' || e.key == 'zp' ? 'py' : (_langs.contains(e.key) ? '${e.key}' : mode)),
      };
    }
    return o;
  }

  /// the profile used to fill content: the learner's, or the first one when none was made yet
  static Me filler(App a) => of(a) ?? first(a.lang);

  /// [name]'s pinyin read from one-character words of the list ('' when a character is not one)
  static String pinyinOf(App a, String name) {
    final out = <String>[];
    for (final ch in name.split('')) {
      String? p;
      for (final w in a.vocab.data) {
        if (w.h == ch && w.l <= 6) {
          p = w.p.toLowerCase();
          break;
        }
      }
      if (p == null) return '';
      out.add(p);
    }
    if (out.isEmpty) return '';
    String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
    return out.length == 1 ? cap(out.first) : '${cap(out.first)} ${cap(out.sublist(1).join())}';
  }
}
