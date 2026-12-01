/// Speaking practice: the phone's own speech recognizer hears the learner (Native.listen) and every hanzi of the
/// target is marked right or wrong. A heard character counts when it is the same character, or one that sounds the
/// same: same syllable and tone (normal), same syllable in any tone (easy). Hard takes only the recognizer's first
/// guess, normal and easy the best of its guesses.
library;

import 'dart:math' as math;

import '../data/pinyin.dart';
import '../data/words.dart';
import 'talk/sound.g.dart';

/// the levels of strictness (Settings): easy, normal, hard
const spkLevels = ['e', 'n', 'h'];

class SpeakResult {
  /// per character of the target (punctuation and spaces count as right)
  final List<bool> ok;

  /// what the phone heard (the guess that matched best)
  final String heard;

  /// number of heard hanzi (used to apply a mild excess-insertion penalty)
  final int heardHan;

  const SpeakResult(this.ok, this.heard, {this.heardHan = 0});
  int get right => ok.where((x) => x).length;
  bool get all => ok.every((x) => x);

  /// the share of characters said right (punctuation left out), with a mild penalty for heavy excess rambling
  double share(String target) {
    var n = 0, r = 0;
    final ch = target.runes.map(String.fromCharCode).toList();
    for (var i = 0; i < ch.length; i++) {
      if (!isHan(ch[i])) continue;
      n++;
      if (i < ok.length && ok[i]) r++;
    }
    if (n == 0) return 1;
    final recall = r / n;
    final excess = heardHan - n;
    // Allow up to 2 extra filler/pause characters without penalty; heavily rambling answers are discounted.
    if (heardHan > 0 && excess > math.max(2, (n * 0.25).ceil())) {
      final denom = n + (excess - math.max(2, (n * 0.25).ceil())) * 0.6;
      return (r / denom).clamp(0.0, 1.0);
    }
    return recall;
  }
}

final _fullwidthDigitRe = RegExp(r'[０-９]');
final _commaNumRe = RegExp(r'(\d),(\d{3})(?!\d)');
final _pctRe = RegExp(r'(\d+(?:\.\d+)?)%');
final _timeRe = RegExp(r'(?<!\d)(\d{1,2}):(\d{2})(?!\d)');
final _decimalRe = RegExp(r'(?<!\d)(\d+)\.(\d+)(?!\d)');
final _digitRunRe = RegExp(r'[0-9]+');
final _phonePrefixRe = RegExp(r'(?:打|拨打?|电话|手机|尾号|号码|房号|路)$');
const _measureSuffixes = '块元角分万亿千百个件箱条张份名位次天年周月小时分钟秒岁米斤克公里公斤%';
const _emergencyNums = {'110', '119', '120', '122', '114', '12345'};

/// Converts Arabic digits and common numeric formats written by Android ASR ("第10页", "2026年", "3.14",
/// "50%", "10:30", "1,200", "120", "10000元") into spoken Mandarin hanzi.
String hanDigits(String s) {
  if (!RegExp(r'[0-9０-９]').hasMatch(s)) return s;
  var out = s.replaceAllMapped(_fullwidthDigitRe, (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xFF10 + 0x30));
  while (_commaNumRe.hasMatch(out)) {
    out = out.replaceAllMapped(_commaNumRe, (m) => '${m[1]}${m[2]}');
  }
  out = out.replaceAllMapped(_pctRe, (m) => '百分之${_numText(m[1]!)}');
  out = out.replaceAllMapped(_timeRe, (m) {
    final h = int.parse(m[1]!);
    final min = int.parse(m[2]!);
    final hTxt = h == 2 ? '两点' : '${_cardinal(h)}点';
    if (min == 0) return hTxt;
    if (min == 30) return '$hTxt半';
    final minTxt = min < 10 ? '零${_han[min]}分' : '${_cardinal(min)}分';
    return '$hTxt$minTxt';
  });
  out = out.replaceAllMapped(_decimalRe, (m) => '${_cardinal(int.parse(m[1]!))}点${_digitByDigit(m[2]!)}');
  return out.replaceAllMapped(_digitRunRe, (m) {
    final d = m[0]!;
    final prev = m.input.substring(0, m.start);
    final next = m.end < m.input.length ? m.input[m.end] : '';
    final isPhone = _phonePrefixRe.hasMatch(prev) || (_emergencyNums.contains(d) && prev.endsWith('打'));
    final isYear = d.length == 4 && next == '年';
    if (isPhone || isYear || (d.length > 1 && d.startsWith('0'))) {
      return _digitByDigit(d);
    }
    if (d.length > 4) {
      // Read 5-8 digit quantities with 万 when followed by currency/measure units; otherwise digit-by-digit (phones/IDs).
      if (d.length <= 8 && next.isNotEmpty && _measureSuffixes.contains(next)) {
        return _cardinal(int.parse(d));
      }
      return _digitByDigit(d);
    }
    return _cardinal(int.parse(d));
  });
}

String _numText(String raw) {
  if (raw.contains('.')) {
    final p = raw.split('.');
    return '${_cardinal(int.parse(p[0]))}点${_digitByDigit(p[1])}';
  }
  return _cardinal(int.parse(raw));
}

String _digitByDigit(String d) => d.split('').map((c) => _han[int.parse(c)]).join();

const _han = '零一二三四五六七八九';

/// Converts a non-negative integer (0..99,999,999) into standard spoken Mandarin cardinal hanzi.
/// Fixes the unit-divisor bug where 120 became 一百零二十 and 1234 became 一千零二百零三十四.
String _cardinal(int n) {
  if (n < 10) return _han[n];
  if (n < 20) return '十${n % 10 == 0 ? '' : _han[n % 10]}';
  if (n < 100) return '${_han[n ~/ 10]}十${n % 10 == 0 ? '' : _han[n % 10]}';
  if (n < 1000) {
    final r = n % 100;
    if (r == 0) return '${_han[n ~/ 100]}百';
    if (r < 10) return '${_han[n ~/ 100]}百零${_han[r]}';
    if (r < 20) return '${_han[n ~/ 100]}百一${_cardinal(r)}';
    return '${_han[n ~/ 100]}百${_cardinal(r)}';
  }
  if (n < 10000) {
    final r = n % 1000;
    if (r == 0) return '${_han[n ~/ 1000]}千';
    if (r < 100) {
      final tail = r < 10 ? _han[r] : (r < 20 ? '一${_cardinal(r)}' : _cardinal(r));
      return '${_han[n ~/ 1000]}千零$tail';
    }
    return '${_han[n ~/ 1000]}千${_cardinal(r)}';
  }
  final w = n ~/ 10000;
  final r = n % 10000;
  if (r == 0) return '${_cardinal(w)}万';
  if (r < 1000) {
    final tail = r < 10 ? _han[r] : (r < 20 ? '一${_cardinal(r)}' : _cardinal(r));
    return '${_cardinal(w)}万零$tail';
  }
  return '${_cardinal(w)}万${_cardinal(r)}';
}

/// True for CJK Unified Ideographs + Extension A + Ideographic Number Zero 〇 (U+3007).
bool isHan(String c) {
  final r = c.runes.first;
  return (r >= 0x4e00 && r <= 0x9fff) || (r >= 0x3400 && r <= 0x4dbf) || r == 0x3007;
}

/// Compact Traditional → Simplified map for high-frequency characters that Android ASR occasionally emits.
const Map<String, String> _tradToSimp = {
  '為': '为', '說': '说', '這': '这', '來': '来', '會': '会', '點': '点', '錢': '钱', '兩': '两',
  '臺': '台', '裡': '里', '裏': '里', '謝': '谢', '對': '对', '們': '们', '時': '时', '間': '间',
  '個': '个', '國': '国', '學': '学', '習': '习', '語': '语', '話': '话', '請': '请', '問': '问',
  '題': '题', '經': '经', '過': '过', '還': '还', '沒': '没', '開': '开', '關': '关', '買': '买',
  '賣': '卖', '貴': '贵', '發': '发', '現': '现', '樣': '样', '東': '东', '車': '车', '機': '机',
  '飛': '飞', '電': '电', '腦': '脑', '視': '视', '聽': '听', '見': '见', '覺': '觉', '愛': '爱',
  '歡': '欢', '樂': '乐', '興': '兴', '長': '长', '張': '张', '進': '进', '運': '运', '動': '动',
  '給': '给', '讓': '让', '從': '从', '後': '后', '邊': '边', '鐘': '钟', '號': '号', '幾': '几',
  '歲': '岁', '寫': '写', '讀': '读', '書': '书', '畫': '画', '漢': '汉', '體': '体', '醫': '医',
  '藥': '药', '飯': '饭', '飲': '饮', '麵': '面', '魚': '鱼', '雞': '鸡', '鴨': '鸭', '熱': '热',
  '氣': '气', '風': '风', '雲': '云', '陰': '阴', '陽': '阳', '華': '华', '萬': '万', '億': '亿',
  '塊': '块', '幣': '币', '單': '单', '據': '据', '帳': '账', '賬': '账', '貨': '货', '質': '质',
  '價': '价', '優': '优', '賠': '赔', '償': '偿', '責': '责', '認': '认', '證': '证', '實': '实',
  '際': '际', '確': '确', '聯': '联', '繫': '系', '係': '系', '處': '处', '決': '决', '辦': '办',
  '幫': '帮', '應': '应', '該': '该', '當': '当', '總': '总', '業': '业', '務': '务', '廠': '厂',
  '倉': '仓', '庫': '库', '訂': '订', '簽': '签', '約': '约', '條': '条', '標': '标', '準': '准',
  '報': '报', '導': '导', '師': '师', '員': '员', '館': '馆', '場': '场', '鐵': '铁', '園': '园',
  '樓': '楼', '層': '层', '廳': '厅', '衛': '卫', '廚': '厨', '燈': '灯', '鏡': '镜', '鑰': '钥',
  '網': '网', '絡': '络', '軟': '软', '檔': '档', '郵': '邮', '訊': '讯', '錄': '录', '響': '响',
  '聲': '声', '練': '练', '試': '试', '績': '绩', '錯': '错', '誤': '误', '複': '复', '雜': '杂',
  '簡': '简', '難': '难', '輕': '轻', '鬆': '松', '緊': '紧', '擔': '担', '憂': '忧', '傷': '伤',
  '滿': '满', '願': '愿', '計': '计', '劃': '划', '備': '备', '選': '选', '擇': '择', '議': '议',
  '論': '论', '談': '谈', '講': '讲', '評': '评', '驗': '验', '檢': '检', '調': '调', '換': '换',
  '補': '补', '減': '减', '節': '节', '費': '费', '稅': '税', '匯': '汇', '轉': '转', '銀': '银',
  '險': '险', '護': '护', '權': '权', '損': '损', '壞': '坏', '遲': '迟', '趕': '赶', '盡': '尽',
  '儘': '尽', '馬': '马', '隨': '随', '無': '无', '與': '与', '於': '于', '麼': '么', '嗎': '吗',
  '誰': '谁', '兒': '儿', '雙': '双', '隻': '只', '頭': '头', '輛': '辆', '門': '门', '類': '类',
  '種': '种', '數': '数', '區': '区', '別': '别', '離': '离', '遠': '远', '舊': '旧', '乾': '干',
  '淨': '净', '髒': '脏', '亂': '乱', '齊': '齐', '窮': '穷', '聰': '聪', '懶': '懒', '禮': '礼',
  '誠': '诚', '懇': '恳', '參': '参', '觀': '观', '遊': '游', '歷': '历', '傳': '传', '統': '统',
  '藝': '艺', '術': '术', '劇': '剧', '預': '预', '環': '环', '汙': '污', '資': '资', '專': '专',
  '畢': '毕', '職': '职', '競': '竞', '爭': '争', '壓': '压', '適': '适', '獨': '独', '團': '团',
  '隊': '队', '溝': '沟', '協': '协', '領': '领', '負': '负', '積': '积', '極': '极', '態': '态',
  '慣': '惯', '鍛': '锻', '煉': '炼', '營': '营', '養': '养', '釋': '释', '繼': '继', '續': '续',
  '堅': '坚', '棄': '弃', '敗': '败', '訓': '训', '啟': '启', '創': '创', '變': '变', '結': '结',
  '雖': '虽', '卻': '却', '並': '并', '況': '况', '僅': '仅', '則': '则',
};

/// Normalizes Traditional Hanzi & 〇 → 零 for fair ASR comparison.
String normHan(String c) {
  if (c == '〇') return '零';
  return _tradToSimp[c] ?? c;
}

final _nonAlphaRe = RegExp('[^a-z]');

/// The readings of each character, gathered from the vocabulary AND backed by GB2312 syllable clusters
/// (`sound.g.dart`, 6,365 chars) so out-of-vocabulary characters and HSKK proper nouns still match homophones.
class CharSounds {
  final Map<String, Set<String>> _toned = {};
  final Map<String, Set<String>> _bare = {};
  late final Map<String, String> _gbBare = () {
    final m = <String, String>{};
    final f = soundFrom.runes.toList(), t = soundTo.runes.toList();
    for (var i = 0; i < f.length && i < t.length; i++) {
      m[String.fromCharCode(f[i])] = String.fromCharCode(t[i]);
    }
    return m;
  }();

  CharSounds(Iterable<Word> words) {
    // Always register 〇 == 零
    _toned['〇'] = {'ling2'};
    _bare['〇'] = {'ling'};
    _toned['零'] = {'ling2'};
    _bare['零'] = {'ling'};
    for (final d in words) {
      final ch = d.h.runes.map(String.fromCharCode).toList();
      if (ch.length != d.s.length) continue;
      for (var i = 0; i < ch.length; i++) {
        final syl = plain(d.s[i]).replaceAll(_nonAlphaRe, '');
        if (syl.isEmpty) continue;
        final t = tone(d.s[i]);
        (_toned[ch[i]] ??= {}).add('$syl$t');
        (_bare[ch[i]] ??= {}).add(syl);
      }
    }
  }

  /// Checks whether target char [a] matches heard char [b] under strictness [level] ('e', 'n', 'h').
  /// When [expectedSyl] (e.g. 'xing2' or 'xing') is supplied from contextual sentence pinyin, polyphonic
  /// target characters are verified against that specific reading instead of any historical reading.
  bool same(String a0, String b0, String level, {String? expectedToned, String? expectedBare}) {
    final a = normHan(a0), b = normHan(b0);
    if (a == b) return true;
    // 2 is said èr or liǎng depending on context, and ASR frequently writes either.
    if (level != 'h' && ((a == '二' && b == '两') || (a == '两' && b == '二'))) return true;
    if (level == 'h' && ((a == '二' && b == '两') || (a == '两' && b == '二'))) return true;
    if (level == 'e') {
      final xb = expectedBare != null ? {expectedBare} : _bare[a];
      final yb = _bare[b];
      if (xb != null && yb != null) return xb.any(yb.contains);
      // Fallback to GB2312 syllable-cluster map for characters outside HSK vocab (e.g. HSKK proper nouns).
      final ga = _gbBare[a] ?? a, gb = _gbBare[b] ?? b;
      return ga == gb;
    }
    final xt = expectedToned != null ? {expectedToned} : _toned[a];
    final yt = _toned[b];
    if (xt != null && yt != null) return xt.any(yt.contains);
    return false;
  }
}

/// Marks each character of [target] against the guesses in [heard].
/// Optional [targetSyls] supplies per-hanzi contextual pinyin syllables (from Word.zp / SpkItem.py) to prevent
/// polyphonic false positives.
SpeakResult scoreSpeech(
  String target,
  List<String> heard,
  String level,
  CharSounds cs, {
  List<String>? targetSyls,
}) {
  final tc = target.runes.map(String.fromCharCode).toList();
  if (heard.isEmpty) return SpeakResult([for (final c in tc) !isHan(c)], '');
  final guesses = level == 'h' ? heard.take(1) : heard;
  SpeakResult? best;
  double bestScore = -1;
  for (final raw in guesses) {
    final g = hanDigits(raw);
    final hc = g.runes.map(String.fromCharCode).where(isHan).toList();
    final ok = _align(tc, hc, level, cs, targetSyls: targetSyls);
    final r = SpeakResult(ok, g, heardHan: hc.length);
    final sc = r.share(target);
    if (best == null || sc > bestScore || (sc == bestScore && r.right > best.right)) {
      best = r;
      bestScore = sc;
    }
  }
  return best!;
}

/// Edit-distance alignment of the target's hanzi with the heard hanzi.
List<bool> _align(
  List<String> tc,
  List<String> hc,
  String level,
  CharSounds cs, {
  List<String>? targetSyls,
}) {
  final idx = [for (var i = 0; i < tc.length; i++) if (isHan(tc[i])) i];
  final t = [for (final i in idx) tc[i]];
  final n = t.length, m = hc.length;
  final useCtx = targetSyls != null && targetSyls.length == n;
  final ctxBare = useCtx ? [for (final s in targetSyls) plain(s).replaceAll(_nonAlphaRe, '')] : null;
  final ctxToned = useCtx ? [for (var k = 0; k < n; k++) '${ctxBare![k]}${tone(targetSyls[k])}'] : null;

  bool matchAt(int ti, int hi) => cs.same(
    t[ti],
    hc[hi],
    level,
    expectedToned: ctxToned?[ti],
    expectedBare: ctxBare?[ti],
  );

  final d = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = 0; i <= n; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= m; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final sub = d[i - 1][j - 1] + (matchAt(i - 1, j - 1) ? 0 : 1);
      final del = d[i - 1][j] + 1, ins = d[i][j - 1] + 1;
      d[i][j] = sub < del ? (sub < ins ? sub : ins) : (del < ins ? del : ins);
    }
  }
  final hit = List<bool>.filled(n, false);
  var i = n, j = m;
  while (i > 0 && j > 0) {
    final match = matchAt(i - 1, j - 1);
    if (d[i][j] == d[i - 1][j - 1] + (match ? 0 : 1)) {
      hit[i - 1] = match;
      i--;
      j--;
    } else if (d[i][j] == d[i - 1][j] + 1) {
      i--;
    } else {
      j--;
    }
  }
  final out = [for (final c in tc) !isHan(c)];
  for (var k = 0; k < idx.length; k++) {
    out[idx[k]] = hit[k];
  }
  return out;
}

/// Monotonic prefix alignment for live reading-aloud highlighting (HSKK #T).
/// Aligns the heard hanzi only against the prefix of [target] actually reached so far (capped at `m + window`),
/// preventing common characters like 的/了/是 near the end of a 180-char passage from flashing unread text red.
({List<bool> ok, int frontier, double progress}) alignLivePrefix(
  String target,
  String heard,
  String level,
  CharSounds cs,
) {
  final tc = target.runes.map(String.fromCharCode).toList();
  final idx = [for (var i = 0; i < tc.length; i++) if (isHan(tc[i])) i];
  final n = idx.length;
  final out = [for (final c in tc) !isHan(c)];
  if (n == 0 || heard.trim().isEmpty) return (ok: out, frontier: -1, progress: 0);

  final hc = hanDigits(heard).runes.map(String.fromCharCode).where(isHan).toList();
  final m = hc.length;
  if (m == 0) return (ok: out, frontier: -1, progress: 0);

  // Limit target horizon to what the learner could plausibly have reached (m + small lookahead window).
  final cap = math.min(n, m + 12);
  final d = List.generate(cap + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = 0; i <= cap; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= m; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= cap; i++) {
    final a = tc[idx[i - 1]];
    for (var j = 1; j <= m; j++) {
      final sub = d[i - 1][j - 1] + (cs.same(a, hc[j - 1], level) ? 0 : 1);
      final del = d[i - 1][j] + 1, ins = d[i][j - 1] + 1;
      d[i][j] = sub < del ? (sub < ins ? sub : ins) : (del < ins ? del : ins);
    }
  }
  // Pick the best target prefix length i* in [1..cap] minimizing edit distance to the full heard prefix m.
  var bestI = math.min(cap, m);
  var bestCost = d[bestI][m];
  for (var i = 1; i <= cap; i++) {
    if (d[i][m] < bestCost) {
      bestCost = d[i][m];
      bestI = i;
    }
  }
  final hit = List<bool>.filled(bestI, false);
  var i = bestI, j = m;
  while (i > 0 && j > 0) {
    final match = cs.same(tc[idx[i - 1]], hc[j - 1], level);
    if (d[i][j] == d[i - 1][j - 1] + (match ? 0 : 1)) {
      hit[i - 1] = match;
      i--;
      j--;
    } else if (d[i][j] == d[i - 1][j] + 1) {
      i--;
    } else {
      j--;
    }
  }
  var lastOkCharIdx = -1;
  var matched = 0;
  for (var k = 0; k < bestI; k++) {
    out[idx[k]] = hit[k];
    if (hit[k]) {
      matched++;
      lastOkCharIdx = idx[k];
    }
  }
  return (ok: out, frontier: lastOkCharIdx, progress: matched / n);
}
