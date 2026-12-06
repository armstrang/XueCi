/// Pinyin and diacritics helpers. JavaScript used Unicode normalization (NFD) for these; Dart has none, so the
/// letters the word data and the four languages use are listed here.
library;

const _toneMarks = {1: 'āēīōūǖĀĒĪŌŪǕ', 2: 'áéíóúǘÁÉÍÓÚǗ', 3: 'ǎěǐǒǔǚǍĚǏǑǓǙ', 4: 'àèìòùǜÀÈÌÒÙǛ'};

final Map<int, int> _toneByRune = () {
  final out = <int, int>{};
  _toneMarks.forEach((t, chars) {
    for (final r in chars.runes) {
      out[r] = t;
    }
  });
  return out;
}();

/// the tone of a syllable: 1–4 from its mark, 5 = neutral (no mark). Same priority as JS (tone 1 marks first).
int tone(String s) {
  var best = 5;
  for (final r in s.runes) {
    final t = _toneByRune[r];
    if (t != null && t < best) {
      best = t;
      if (best == 1) return 1;
    }
  }
  return best;
}

/// toned vowel → [bare vowel, tone]; the bare vowels with ü keep the diaeresis (JS bareSyl removes only tone marks)
const Map<String, String> _bareTone = {
  'ā': 'a', 'á': 'a', 'ǎ': 'a', 'à': 'a',
  'ē': 'e', 'é': 'e', 'ě': 'e', 'è': 'e',
  'ī': 'i', 'í': 'i', 'ǐ': 'i', 'ì': 'i',
  'ō': 'o', 'ó': 'o', 'ǒ': 'o', 'ò': 'o',
  'ū': 'u', 'ú': 'u', 'ǔ': 'u', 'ù': 'u',
  'ǖ': 'ü', 'ǘ': 'ü', 'ǚ': 'ü', 'ǜ': 'ü',
  'Ā': 'A', 'Á': 'A', 'Ǎ': 'A', 'À': 'A',
  'Ē': 'E', 'É': 'E', 'Ě': 'E', 'È': 'E',
  'Ī': 'I', 'Í': 'I', 'Ǐ': 'I', 'Ì': 'I',
  'Ō': 'O', 'Ó': 'O', 'Ǒ': 'O', 'Ò': 'O',
  'Ū': 'U', 'Ú': 'U', 'Ǔ': 'U', 'Ù': 'U',
  'Ǖ': 'Ü', 'Ǘ': 'Ü', 'Ǚ': 'Ü', 'Ǜ': 'Ü',
  'ḿ': 'm', 'ń': 'n', 'ň': 'n', 'ǹ': 'n',
};

/// a syllable without its tone mark (ü stays ü): JS bareSyl
String bareSyl(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    b.write(_bareTone[c] ?? c);
  }
  return b.toString();
}

/// Latin letters with any diacritic → the base letter (JS: NFD, then every combining mark removed). Generated from
/// Unicode's decompositions of Latin-1 Supplement, Latin Extended-A/B and Latin Extended Additional (Python unicodedata).
final Map<int, String> _strip = () {
  const from =
      'ÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝàáâãäåçèéêëìíîïñòóôõöùúûüýÿĀāĂăĄąĆćĈĉĊċČčĎďĒēĔĕĖėĘęĚěĜĝĞğĠġĢģĤĥĨĩĪīĬĭĮįİĴĵĶķĹĺĻļĽľŃńŅņŇňŌōŎŏŐőŔŕŖŗŘřŚśŜŝŞşŠšŢţŤťŨũŪūŬŭŮůŰűŲųŴŵŶŷŸŹźŻżŽžƠơƯưǍǎǏǐǑǒǓǔǕǖǗǘǙǚǛǜǞǟǠǡǢǣǦǧǨǩǪǫǬǭǮǯǰǴǵǸǹǺǻǼǽǾǿȀȁȂȃȄȅȆȇȈȉȊȋȌȍȎȏȐȑȒȓȔȕȖȗȘșȚțȞȟȦȧȨȩȪȫȬȭȮȯȰȱȲȳḀḁḂḃḄḅḆḇḈḉḊḋḌḍḎḏḐḑḒḓḔḕḖḗḘḙḚḛḜḝḞḟḠḡḢḣḤḥḦḧḨḩḪḫḬḭḮḯḰḱḲḳḴḵḶḷḸḹḺḻḼḽḾḿṀṁṂṃṄṅṆṇṈṉṊṋṌṍṎṏṐṑṒṓṔṕṖṗṘṙṚṛṜṝṞṟṠṡṢṣṤṥṦṧṨṩṪṫṬṭṮṯṰṱṲṳṴṵṶṷṸṹṺṻṼṽṾṿẀẁẂẃẄẅẆẇẈẉẊẋẌẍẎẏẐẑẒẓẔẕẖẗẘẙẛẠạẢảẤấẦầẨẩẪẫẬậẮắẰằẲẳẴẵẶặẸẹẺẻẼẽẾếỀềỂểỄễỆệỈỉỊịỌọỎỏỐốỒồỔổỖỗỘộỚớỜờỞởỠỡỢợỤụỦủỨứỪừỬửỮữỰựỲỳỴỵỶỷỸỹ';
  const to =
      'AAAAAACEEEEIIIINOOOOOUUUUYaaaaaaceeeeiiiinooooouuuuyyAaAaAaCcCcCcCcDdEeEeEeEeEeGgGgGgGgHhIiIiIiIiIJjKkLlLlLlNnNnNnOoOoOoRrRrRrSsSsSsSsTtTtUuUuUuUuUuUuWwYyYZzZzZzOoUuAaIiOoUuUuUuUuUuAaAaÆæGgKkOoOoƷʒjGgNnAaÆæØøAaAaEeEeIiIiOoOoRrRrUuUuSsTtHhAaEeOoOoOoOoYyAaBbBbBbCcDdDdDdDdDdEeEeEeEeEeFfGgHhHhHhHhHhIiIiKkKkKkLlLlLlLlMmMmMmNnNnNnNnOoOoOoOoPpPpRrRrRrRrSsSsSsSsSsTtTtTtTtUuUuUuUuUuVvVvWwWwWwWwWwXxXxYyZzZzZzhtwyſAaAaAaAaAaAaAaAaAaAaAaAaEeEeEeEeEeEeEeEeIiIiOoOoOoOoOoOoOoOoOoOoOoOoUuUuUuUuUuUuUuYyYyYyYy';
  final f = from.runes.toList(), t = to.runes.toList();
  return {for (var i = 0; i < f.length; i++) f[i]: String.fromCharCode(t[i])};
}();

/// every diacritic removed (JS: s.normalize('NFD').replace(/\p{M}/gu, ''))
String stripMarks(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final x = _strip[r];
    if (x != null) {
      b.write(x);
    } else if (!_isMark(r)) {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

bool _isMark(int r) =>
    (r >= 0x0300 && r <= 0x036F) ||
    (r >= 0x1AB0 && r <= 0x1AFF) ||
    (r >= 0x1DC0 && r <= 0x1DFF) ||
    (r >= 0x20D0 && r <= 0x20FF) ||
    (r >= 0xFE20 && r <= 0xFE2F) ||
    // Thai combining vowels and tone marks (\p{M} in JS)
    r == 0x0E31 ||
    (r >= 0x0E34 && r <= 0x0E3A) ||
    (r >= 0x0E47 && r <= 0x0E4E);

final _plainStrip = RegExp(r"['\s]");

/// the search key of pinyin: no tone marks, no spaces or apostrophes, lower case (JS plain(); ü loses its dots too)
String plain(String s) => stripMarks(s).replaceAll('ü', 'v').replaceAll(_plainStrip, '').toLowerCase();

/// Vietnamese without marks, for searching (JS unmark())
String unmark(String s) => stripMarks(s).replaceAll('đ', 'd').replaceAll('Đ', 'D');

const _marks = {'a': 'āáǎà', 'e': 'ēéěè', 'i': 'īíǐì', 'o': 'ōóǒò', 'u': 'ūúǔù', 'ü': 'ǖǘǚǜ'};

/// a bare syllable with tone t put on the right vowel (JS markTone)
String markTone(String p, int t) {
  if (t == 5) return p;
  final low = p.toLowerCase();
  var i = low.indexOf('a');
  if (i < 0) i = low.indexOf('e');
  if (i < 0 && low.contains('ou')) i = low.indexOf('o');
  if (i < 0) {
    for (var j = low.length - 1; j >= 0; j--) {
      if ('iouü'.contains(low[j])) {
        i = j;
        break;
      }
    }
  }
  if (i < 0) return p;
  final ch = low[i];
  final m = _marks[ch];
  if (m == null) return p;
  var r = m[t - 1];
  if (p[i] != ch) r = r.toUpperCase();
  return p.substring(0, i) + r + p.substring(i + 1);
}

// ---------------------------------------------------------------- TTS pronunciation helpers

/// Unambiguous monophonic Mandarin homophones for isolated single-character polyphonic words whose intended
/// reading differs from (or is ambiguous under) Android zh-CN TTS's default reading. Used strictly for the audio
/// synthesis string when a single character is spoken in isolation alongside its known pinyin.
const Map<String, String> _polyTts = {
  '只|zhi1': '知',
  '地|de5': '的',
  '得|de5': '的',
  '教|jiao1': '交',
  '为|wei4': '位',
  '干|gan4': '赣',
  '差|cha4': '岔',
  '行|hang2': '航',
  '长|zhang3': '掌',
  '重|chong2': '虫',
  '乐|yue4': '月',
  '还|huan2': '环',
  '待|dai1': '呆',
  '数|shu3': '鼠',
  '血|xie3': '写',
  '倒|dao3': '岛',
  '弹|dan4': '蛋',
  '背|bei1': '杯',
  '转|zhuan4': '赚',
  '假|jia4': '价',
  '空|kong4': '控',
  '量|liang2': '凉',
  '当|dang4': '档',
  '降|xiang2': '祥',
  '强|qiang3': '抢',
  '强|jiang4': '匠',
  '省|xing3': '醒',
  '薄|bao2': '雹',
  '调|diao4': '吊',
  '炸|zha2': '闸',
  '划|hua2': '滑',
  '传|zhuan4': '赚',
  '结|jie1': '阶',
  '切|qie4': '窃',
  '挑|tiao3': '窕',
  '系|ji4': '记',
  '藏|zang4': '葬',
  '称|chen4': '衬',
  '处|chu3': '楚',
  '朝|zhao1': '招',
  '便|pian2': '骈',
  '率|lv4': '绿',
  '曲|qu3': '取',
  '铺|pu4': '瀑',
  '漂|piao4': '票',
  '露|lou4': '漏',
  '埋|man2': '蛮',
  '散|san3': '伞',
  '塞|se4': '色',
  '塞|sai1': '腮',
  '吐|tu4': '兔',
  '晕|yun4': '运',
  '扎|zha2': '闸',
  '扎|za1': '匝',
  '钻|zuan4': '赚',
  '卷|juan4': '券',
  '尽|jin3': '紧',
  '都|du1': '督',
  '分|fen4': '份',
  '看|kan1': '刊',
  '发|fa4': '珐',
  '更|geng1': '耕',
  '种|zhong4': '众',
  '角|jue2': '决',
  '卡|qia3': '恰',
  '难|nan4': '衲',
  '间|jian4': '见',
  '累|lei3': '垒',
  '落|la4': '辣',
  '宿|xiu3': '朽',
  '咽|yan4': '燕',
  '觉|jiao4': '叫',
  '供|gong4': '共',
  '应|ying4': '硬',
  '相|xiang4': '象',
  '兴|xing4': '幸',
  '解|xie4': '谢',
  '禁|jin4': '进',
  '模|mu2': '姆',
  '载|zai3': '宰',
  '盛|cheng2': '成',
  '冲|chong4': '铳',
  '泊|po1': '坡',
  '给|ji3': '己',
  '没|mo4': '末',
  '会|kuai4': '快',
  '和|huo4': '货',
  '和|he4': '贺',
  '乘|sheng4': '圣',
  '冠|guan4': '惯',
  '参|cen1': '岑',
  '参|shen1': '深',
  '削|xue1': '靴',
  '剥|bo1': '波',
  '折|she2': '蛇',
  '折|zhe1': '遮',
  '屏|bing3': '饼',
  '抹|ma1': '妈',
  '抹|mo4': '末',
  '挨|ai2': '癌',
  '奔|ben4': '笨',
  '颤|zhan4': '站',
  '澄|deng4': '邓',
  '创|chuang1': '窗',
  '答|da1': '搭',
  '提|di1': '低',
  '宁|ning4': '泞',
  '悄|qiao3': '巧',
  '丧|sang1': '桑',
  '似|shi4': '是',
  '踏|ta1': '他',
  '鲜|xian3': '显',
  '压|ya4': '亚',
  '饮|yin4': '印',
  '与|yu4': '玉',
  '中|zhong4': '众',
};

const _hanDigitsMap = '零一二三四五六七八九';
final _serialCodeRe = RegExp(r'\b([A-Za-z]{1,4})-(\d{2,6})\b');
final _yearRe = RegExp(r'(?<!\d)(\d{4})年');
// flight and train numbers (CA4108, G105), phone numbers (7+ digits), room numbers (房间是805, 十二楼1205): said
// digit by digit, 1 as 幺, as a Chinese speaker reads them
final _flightRe = RegExp(r'(?<![A-Za-z0-9])([A-Z]{1,3})(\d{2,5})(?![\d])');
final _phoneRe = RegExp(r'(?<!\d)\d{7,}(?!\d)');
final _roomRe = RegExp(r'(?<=(?:房间|房号|房|楼|室)[是在：:]?)(\d{3,4})(?![\d年月日元块点分号个])');
String _codeDigits(String d) => d.split('').map((c) => c == '1' ? '幺' : _hanDigitsMap[int.parse(c)]).join();
final _straySpaceRe = RegExp(r'([\u4e00-\u9fff])\s+([A-Za-z0-9])');
final _straySpaceAfterRe = RegExp(r'([A-Za-z0-9])\s+([\u4e00-\u9fff])');
final _dialogueSplitRe = RegExp(r'["”]\s*["“]');
final _sentenceBreakRe = RegExp(r'(?<=[。！？!?])\s*');

/// Normalizes Mandarin text before handing it to Android TextToSpeech:
/// - Disambiguates isolated polyphonic single characters when [pinyin] is provided.
/// - Reads serial codes like XC-2048 digit-by-digit ("X C，二零四八") instead of "减两千零四十八".
/// - Reads 4-digit years like 2018年 digit-by-digit ("二零一八年").
/// - Reads flight/train codes (CA4108), phone numbers and room numbers (房间是805) digit by digit, 1 as 幺.
/// - Strips stray ASCII spaces around single letters/numbers next to Hanzi.
String ttsNormalize(String text, {String? pinyin}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return '';
  if (pinyin != null && trimmed.runes.length == 1) {
    final syl = plain(pinyin.split(RegExp(r'[\s/]+')).first);
    final t = tone(pinyin);
    final sub = _polyTts['$trimmed|$syl$t'];
    if (sub != null) return sub;
  }
  var out = trimmed;
  out = out.replaceAllMapped(_serialCodeRe, (m) {
    final letters = m.group(1)!.split('').join(' ');
    final digits = m.group(2)!.split('').map((c) => _hanDigitsMap[int.parse(c)]).join();
    return '$letters，$digits';
  });
  out = out.replaceAllMapped(_flightRe, (m) => '${m.group(1)!.split('').join(' ')}${_codeDigits(m.group(2)!)}');
  out = out.replaceAllMapped(_phoneRe, (m) => _codeDigits(m.group(0)!));
  out = out.replaceAllMapped(_roomRe, (m) => _codeDigits(m.group(1)!));
  out = out.replaceAllMapped(_yearRe, (m) {
    final digits = m.group(1)!.split('').map((c) => _hanDigitsMap[int.parse(c)]).join();
    return '$digits年';
  });
  // (replaceAll would write "$1$2" literally: Dart's replacement strings have no group references)
  out = out.replaceAllMapped(_straySpaceRe, (m) => '${m[1]}${m[2]}');
  out = out.replaceAllMapped(_straySpaceAfterRe, (m) => '${m[1]}${m[2]}');
  return out;
}

/// Splits multi-turn dialogues (`"谢谢你！""不客气。"`) or long passages (>=45 chars) into clean segments so
/// Android TTS inserts brief natural pauses between turns/sentences.
List<String> ttsSegments(String text, {String? pinyin}) {
  final norm = ttsNormalize(text, pinyin: pinyin);
  if (norm.isEmpty) return const [];
  if (_dialogueSplitRe.hasMatch(norm)) {
    final parts = norm
        .split(_dialogueSplitRe)
        .map((s) => s.replaceAll('"', '').replaceAll('“', '').replaceAll('”', '').trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.length > 1) return parts;
  }
  if (norm.length >= 45) {
    final parts = norm.split(_sentenceBreakRe).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (parts.length > 1) return parts;
  }
  return [norm.replaceAll('"', '')];
}
