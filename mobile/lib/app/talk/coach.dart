/// After a talk: a score with its reasons, the slips a learner of Chinese often makes (with the better wording), and
/// model sentences for what was missing. Scores are a guide, not an examiner's mark.
library;

import 'dialog.dart';
import 'nlu.dart';

class Slip {
  /// what was said, the better wording, why (Indonesian)
  final String said, better, why;
  const Slip(this.said, this.better, this.why);
}

class _Rule {
  final RegExp re;
  final String Function(Match m) fix;
  final Map<String, String> why;
  _Rule(String re, this.fix, this.why) : re = RegExp(re);
  String whyFor(String lang) => why[lang] ?? why['id']!;
}

final _rules = <_Rule>[
  _Rule('道歉(您|你)', (m) => '向${m[1]}道歉', const {
    'id': 'Minta maaf kepada seseorang: 向您道歉, bukan 道歉您.',
    'en': 'Apologize to someone with 向您道歉, not 道歉您.',
    'th': 'การขอโทษผู้ฟังใช้ 向您道歉 ไม่ใช่ 道歉您',
    'vi': 'Xin lỗi ai đó dùng 向您道歉, không dùng 道歉您.',
  }),
  _Rule('(送到|发货|到货|发出|寄出)(今天|明天|后天|星期[一二三四五六日天]|周[一二三四五六日])', (m) => '${m[2]}${m[1]}', const {
    'id': 'Waktu diletakkan sebelum kata kerja: 明天送到, bukan 送到明天.',
    'en': 'Put the time before the verb: 明天送到, not 送到明天.',
    'th': 'วางคำบอกเวลาไว้หน้าคำกริยา: 明天送到 ไม่ใช่ 送到明天',
    'vi': 'Đặt thời gian trước động từ: 明天送到, không phải 送到明天.',
  }),
  _Rule('打折(扣)?([一二三四五六七八九\\d])(?!折)', (m) => '打${m[2]}折', const {
    'id': 'Diskon ditulis 打九折: angka di antara 打 dan 折.',
    'en': 'Put the number between 打 and 折: 打九折.',
    'th': 'ส่วนลดเขียนว่า 打九折 โดยวางตัวเลขไว้ระหว่าง 打 กับ 折',
    'vi': 'Giảm giá nói là 打九折: đặt số ở giữa 打 và 折.',
  }),
  _Rule('折扣([一二三四五六七八九])(?!折)', (m) => '打${m[1]}折', const {
    'id': 'Diskon ditulis 打九折, bukan 折扣九.',
    'en': 'Say 打九折 for a discount, not 折扣九.',
    'th': 'ส่วนลดใช้ว่า 打九折 ไม่ใช่ 折扣九',
    'vi': 'Giảm giá nói là 打九折, không nói 折扣九.',
  }),
  _Rule('百分([一二三四五六七八九十]+)', (m) => '百分之${m[1]}', const {
    'id': 'Persen ditulis 百分之十, dengan 之.',
    'en': 'Percentages need 之: 百分之十.',
    'th': 'เปอร์เซ็นต์ต้องมี 之: 百分之十',
    'vi': 'Phần trăm cần có 之: 百分之十.',
  }),
  _Rule('在(今天|明天|后天|星期[一二三四五六日天]|周[一二三四五六日])', (m) => m[1]!, const {
    'id': 'Hari tidak memakai 在: 明天送到, bukan 在明天送到.',
    'en': 'Days do not take 在: 明天送到, not 在明天送到.',
    'th': 'คำบอกวันไม่ต้องมี 在: 明天送到 ไม่ใช่ 在明天送到',
    'vi': 'Ngày không dùng 在: 明天送到, không phải 在明天送到.',
  }),
  _Rule('很抱歉的', (m) => '很抱歉', const {
    'id': 'Cukup 很抱歉, tanpa 的.',
    'en': 'Just 很抱歉, without 的.',
    'th': 'ใช้แค่ 很抱歉 ไม่ต้องมี 的',
    'vi': 'Chỉ cần 很抱歉, không cần 的.',
  }),
  _Rule('一个货', (m) => '一批货', const {
    'id': 'Barang dagangan dihitung 一批货.',
    'en': 'A shipment of goods uses 一批货.',
    'th': 'สินค้าทั้งล็อตใช้ลักษณนาม 批: 一批货',
    'vi': 'Một lô hàng dùng lượng từ 批: 一批货.',
  }),
  _Rule('(我们|我)是(道歉|抱歉)', (m) => '${m[1]}很抱歉', const {
    'id': 'Tanpa 是: 我们很抱歉.',
    'en': 'Drop 是: 我们很抱歉.',
    'th': 'ไม่ต้องใช้ 是: 我们很抱歉',
    'vi': 'Không dùng 是: 我们很抱歉.',
  }),
  _Rule('谢谢(你|您)的(理解|耐心)(你|您)', (m) => '谢谢${m[1]}的${m[2]}', const {
    'id': 'Cukup sekali: 谢谢您的理解.',
    'en': 'Say it once: 谢谢您的理解.',
    'th': 'ใส่สรรพนามครั้งเดียวพอ: 谢谢您的理解',
    'vi': 'Chỉ cần một lần đại từ: 谢谢您的理解.',
  }),
];

/// common slips in what was said
List<Slip> slipsOf(String text, {String lang = 'id'}) {
  final out = <Slip>[];
  for (final r in _rules) {
    for (final m in r.re.allMatches(text)) {
      out.add(Slip(m[0]!, r.fix(m), r.whyFor(lang)));
    }
  }
  return out;
}

class Part {
  final String name;
  final int got, max;
  final String why;
  const Part(this.name, this.got, this.max, this.why);
}

class TermScore {
  final String term;
  final int score;
  const TermScore(this.term, this.score);
}

// Only score explicit practice terms and phrases with a defined usage cue.
const _termCues = <String, String>{
  '抱歉': 'apologize+', '不好意思': 'apologize+', '道歉': 'apologize+',
  '送到': 'promise_time+', '发货': 'resend+', '打折': 'discount+',
  '补偿': 'compensate+', '谢谢': 'thanks+',
};
final _discountCueRe = RegExp(r'打[零一二两三四五六七八九十点0-9.]{0,4}折');
final _politePractice = RegExp(r'您|请|谢谢');
final _politeAll = RegExp(r'您|请|麻烦|贵公司|不好意思|谢谢|感谢|期待|合作');
final _niRe = RegExp(r'你');

List<TermScore> reportTerms(TalkDialog dialog) {
  final scores = <String, int>{};
  final goal = dialog.sc.practice;
  final target = goal?.hint.split(' · ').first.trim() ?? '';
  for (final turn in dialog.turns) {
    final slips = slipsOf(turn.said);
    for (final cue in _termCues.entries) {
      final matched = cue.key == '打折'
          ? (turn.said.contains('打折') || _discountCueRe.hasMatch(turn.said))
          : turn.said.contains(cue.key);
      if (!matched) continue;
      final valid = turn.frames.any((frame) => frame.key == cue.value);
      final corrected = slips.any(
        (slip) => slip.said.contains(cue.key) || (cue.key == '打折' && slip.said.startsWith('打折')),
      );
      final score = valid && !corrected ? 10 : 5;
      scores.update(cue.key, (prev) => prev > score ? prev : score, ifAbsent: () => score);
    }
    if (target.isNotEmpty && turn.said.contains(target)) {
      final score = dialog.practiceAccepted(turn.said) ? 10 : 5;
      scores.update(target, (prev) => prev > score ? prev : score, ifAbsent: () => score);
    }
  }
  return [for (final e in scores.entries) TermScore(e.key, e.value)];
}

class Report {
  final int total;
  final List<Part> parts;
  final List<Slip> slips;

  /// for what was missing: model sentences (Chinese, translated)
  final List<Line> models;
  final String end;
  final List<TermScore> terms;
  const Report(this.total, this.parts, this.slips, this.models, this.end, {this.terms = const []});
}

const _modelsZh = <String, String>{
  'apology': '真的很抱歉，给您添麻烦了。',
  'reason': '因为海关查验，货晚了三天。',
  'replacement': '我们给您换成蓝色款，后天送到。',
  'invoice': '我会按合同金额重开发票。',
  'refund': '多扣的两百元会原路退回。',
  'delivery': '我们今天就重新发货，星期四之前一定送到。',
  'compensation': '这次给您打九折，作为补偿。',
  'polite': '谢谢您的理解，期待我们继续合作。',
  'you': '请您放心，我们会负责到底。',
};

const _modelsTr = <String, Map<String, String>>{
  'id': {
    'apology': 'Saya sungguh minta maaf telah merepotkan Anda.',
    'reason': 'Karena pemeriksaan bea cukai, barang terlambat tiga hari.',
    'replacement': 'Kami ganti dengan yang biru dan kirim sampai lusa.',
    'invoice': 'Saya akan menerbitkan ulang faktur sesuai nilai kontrak.',
    'refund': 'Kelebihan bayar 200 yuan akan dikembalikan lewat metode pembayaran awal.',
    'delivery': 'Kami kirim ulang hari ini, pasti tiba sebelum Kamis.',
    'compensation': 'Kali ini kami beri diskon 10% sebagai kompensasi.',
    'polite': 'Terima kasih atas pengertian Anda, kami berharap kerja sama terus berlanjut.',
    'you': 'Bapak tidak perlu khawatir, kami akan bertanggung jawab sampai tuntas.',
  },
  'en': {
    'apology': 'I am truly sorry for the trouble caused.',
    'reason': 'The shipment was delayed three days due to customs inspection.',
    'replacement': 'We will replace it with the blue model and deliver the day after tomorrow.',
    'invoice': 'I will reissue the invoice for the contract amount.',
    'refund': 'The 200 yuan overcharge will be refunded to your original account.',
    'delivery': 'We will reship today and guarantee delivery before Thursday.',
    'compensation': 'We will offer a 10% discount this time as compensation.',
    'polite': 'Thank you for your understanding. We look forward to working together again.',
    'you': 'Please rest assured, we will take full responsibility.',
  },
  'th': {
    'apology': 'ขออภัยอย่างยิ่งที่ทำให้ท่านเดือดร้อนครับ',
    'reason': 'เนื่องจากติดตรวจศุลกากร สินค้าจึงล่าช้าไปสามวัน',
    'replacement': 'เราจะเปลี่ยนเป็นรุ่นสีน้ำเงินและส่งถึงภายในมะรืนนี้',
    'invoice': 'ผมจะออกใบแจ้งหนี้ใหม่ตามยอดในสัญญาให้ครับ',
    'refund': 'เงินที่หักเกิน 200 หยวนจะโอนคืนกลับบัญชีเดิมให้ครับ',
    'delivery': 'วันนี้เราจะจัดส่งใหม่ทันที รับรองถึงก่อนวันพฤหัสบดี',
    'compensation': 'ครั้งนี้ขอมอบส่วนลด 10% เพื่อเป็นการชดเชยครับ',
    'polite': 'ขอบคุณที่เข้าใจครับ หวังว่าจะได้ร่วมงานกันต่อไป',
    'you': 'ขอให้ท่านวางใจ เราจะรับผิดชอบจนเรียบร้อยครับ',
  },
  'vi': {
    'apology': 'Tôi thật sự xin lỗi vì đã gây phiền phức cho quý vị.',
    'reason': 'Do hải quan kiểm tra nên hàng bị trễ ba ngày.',
    'replacement': 'Chúng tôi sẽ đổi sang mẫu màu xanh và giao vào ngày kia.',
    'invoice': 'Tôi sẽ xuất lại hóa đơn đúng theo số tiền hợp đồng.',
    'refund': 'Khoản thu dư 200 tệ sẽ được hoàn về tài khoản ban đầu.',
    'delivery': 'Hôm nay chúng tôi gửi lại ngay, chắc chắn tới trước thứ Năm.',
    'compensation': 'Lần này chúng tôi giảm 10% để bù đắp cho quý vị.',
    'polite': 'Cảm ơn quý vị đã thông cảm, mong tiếp tục hợp tác lâu dài.',
    'you': 'Xin quý vị yên tâm, chúng tôi sẽ chịu trách nhiệm đến cùng.',
  },
};

Line _modelLine(String key, String lang) {
  final map = _modelsTr[lang] ?? _modelsTr['id']!;
  return Line(_modelsZh[key]!, map[key]!);
}

String _cText(String lang, String id, String en, String th, String vi) => switch (lang) {
  'en' => en,
  'th' => th,
  'vi' => vi,
  _ => id,
};

Report coach(TalkDialog d, {String lang = 'id'}) {
  final st = d.st;
  final goal = d.sc.practice;
  if (goal != null) {
    final last = d.turns.lastOrNull;
    final complete = st.end == 'good';
    final polite = last != null && _politePractice.hasMatch(last.said);
    final parts = [
      Part(
        _cText(lang, 'Tujuan latihan', 'Practice goal', 'เป้าหมายการฝึก', 'Mục tiêu luyện tập'),
        complete ? 75 : 0,
        75,
        complete
            ? _cText(lang, 'Kebutuhan klien terpenuhi.', 'The client\'s request was met.', 'ตอบโจทย์ความต้องการลูกค้าแล้ว', 'Đã đáp ứng đúng yêu cầu của khách hàng.')
            : _cText(lang, 'Jawaban belum memenuhi rincian yang diminta.', 'Key details asked by the client are still missing.', 'คำตอบยังไม่ครบรายละเอียดที่ลูกค้าถาม', 'Câu trả lời vẫn thiếu chi tiết khách hàng yêu cầu.'),
      ),
      Part(
        _cText(lang, 'Sopan santun', 'Politeness', 'ความสุภาพ', 'Lịch sự'),
        polite ? 15 : 0,
        15,
        polite
            ? _cText(lang, 'Kamu memakai ungkapan sopan.', 'You used polite phrasing.', 'คุณใช้ถ้อยคำสุภาพ', 'Bạn đã dùng cách nói lịch sự.')
            : _cText(lang, 'Gunakan sapaan atau ungkapan sopan.', 'Add polite forms such as 您, 请, or 谢谢.', 'ลองเติมคำสุภาพ เช่น 您, 请 หรือ 谢谢', 'Hãy thêm cách nói lịch sự như 您, 请 hoặc 谢谢.'),
      ),
      Part(
        _cText(lang, 'Ringkas', 'Conciseness', 'ความกระชับ', 'Ngắn gọn'),
        complete ? (st.turns == 1 ? 10 : 5) : 0,
        10,
        _cText(lang, '${st.turns} giliran.', '${st.turns} turns.', '${st.turns} รอบ', '${st.turns} lượt.'),
      ),
    ];
    return Report(
      parts.fold(0, (sum, part) => sum + part.got),
      parts,
      slipsOf(d.turns.map((turn) => turn.said).join('。'), lang: lang),
      [goal.example],
      st.end ?? 'open',
      terms: reportTerms(d),
    );
  }
  final all = d.turns.map((t) => t.said).join('。');
  final understood = d.turns
      .where((t) => t.frames.isNotEmpty || d.understandsReply(t.said, t.frames))
      .map((t) => t.said)
      .join('。');
  final parts = <Part>[];
  final models = <Line>[];
  void need(String name, bool ok, int max, String yes, String no, String model) {
    parts.add(Part(name, ok ? max : 0, max, ok ? yes : no));
    if (!ok) models.add(_modelLine(model, lang));
  }

  need(
    _cText(lang, 'Minta maaf', 'Apology', 'คำขอโทษ', 'Xin lỗi'),
    st.apology,
    20,
    _cText(lang, 'Kamu minta maaf atau mengakui kesalahan.', 'You apologized or acknowledged the issue.', 'คุณกล่าวขอโทษหรือยอมรับปัญหาแล้ว', 'Bạn đã xin lỗi hoặc nhận trách nhiệm.'),
    _cText(lang, 'Klien tidak mendengar permintaan maaf.', 'The client did not hear an apology.', 'ลูกค้ายังไม่ได้ยินคำขอโทษ', 'Khách hàng chưa nghe lời xin lỗi.'),
    'apology',
  );
  final replacement = d.sc.requiresReplacement;
  if (d.sc.requiresBilling) {
    need(
      _cText(lang, 'Pengembalian uang', 'Refund', 'การคืนเงิน', 'Hoàn tiền'),
      st.refundCents == d.sc.overchargeCents,
      30,
      _cText(lang, 'Kamu mengonfirmasi pengembalian sesuai selisih tagihan.', 'You confirmed the exact overcharge refund.', 'คุณยืนยันคืนเงินส่วนที่หักเกินครบถ้วน', 'Bạn đã xác nhận hoàn đúng khoản thu dư.'),
      st.refundCents == null
          ? _cText(lang, 'Pastikan kamu menyebut pengembalian dan nominalnya.', 'State the refund and its exact amount.', 'ระบุการคืนเงินพร้อมจำนวนที่ชัดเจน', 'Hãy nêu rõ việc hoàn tiền và số tiền cụ thể.')
          : _cText(lang, 'Nominal pengembalian belum sama dengan kelebihan bayar.', 'The refund amount does not match the overcharge.', 'จำนวนเงินที่คืนยังไม่ตรงกับยอดที่หักเกิน', 'Số tiền hoàn chưa khớp với khoản thu dư.'),
      'refund',
    );
    need(
      _cText(lang, 'Faktur', 'Invoice', 'ใบแจ้งหนี้', 'Hóa đơn'),
      st.invoiceCorrected,
      25,
      _cText(lang, 'Kamu mengonfirmasi penerbitan faktur yang benar.', 'You confirmed issuing a corrected invoice.', 'คุณยืนยันจะออกใบแจ้งหนี้ใหม่ให้ถูกต้อง', 'Bạn đã xác nhận xuất lại hóa đơn chính xác.'),
      _cText(lang, 'Konfirmasi bahwa kamu akan memperbaiki faktur yang salah.', 'Confirm that you will correct or reissue the invoice.', 'ยืนยันว่าจะแก้ไขหรือออกใบแจ้งหนี้ใหม่', 'Hãy xác nhận sẽ sửa hoặc xuất lại hóa đơn.'),
      'invoice',
    );
  } else {
    if (replacement) {
      need(
        _cText(lang, 'Barang pengganti', 'Replacement', 'สินค้าทดแทน', 'Hàng thay thế'),
        st.replacement,
        30,
        _cText(lang, 'Barang biru dikonfirmasi.', 'Confirmed replacing with the blue item.', 'ยืนยันเปลี่ยนเป็นรุ่นสีน้ำเงินแล้ว', 'Đã xác nhận đổi sang mẫu màu xanh.'),
        _cText(lang, 'Pastikan penggantinya model biru yang dipesan klien.', 'Confirm the replacement is the blue model ordered.', 'ยืนยันว่าจะเปลี่ยนเป็นรุ่นสีน้ำเงินตามที่สั่ง', 'Hãy xác nhận đổi đúng mẫu màu xanh khách đã đặt.'),
        'replacement',
      );
    } else {
      need(
        _cText(lang, 'Penyebab', 'Reason', 'สาเหตุ', 'Nguyên nhân'),
        st.reason,
        15,
        _cText(lang, 'Kamu menjelaskan penyebabnya.', 'You explained why the order was delayed.', 'คุณอธิบายสาเหตุของความล่าช้าแล้ว', 'Bạn đã giải thích nguyên nhân chậm trễ.'),
        _cText(lang, 'Penyebab keterlambatan tidak disebut.', 'The cause of the delay was not explained.', 'ยังไม่ได้อธิบายสาเหตุที่ล่าช้า', 'Chưa nêu rõ nguyên nhân bị trễ.'),
        'reason',
      );
    }
    need(
      _cText(lang, 'Waktu tiba', 'Arrival time', 'กำหนดถึง', 'Thời gian giao'),
      st.delivery,
      25,
      _cText(lang, 'Kamu memberi hari yang sesuai tenggat klien.', 'You committed to a delivery day within the deadline.', 'คุณแจ้งวันส่งถึงที่ทันกำหนดลูกค้า', 'Bạn đã cam kết ngày giao đúng hạn.'),
      st.offeredDays != null
          ? _cText(lang, 'Hari yang kamu tawarkan melewati tenggat klien.', 'The delivery day offered misses the deadline.', 'วันที่เสนอช้ากว่ากำหนดที่ลูกค้าต้องการ', 'Ngày giao bạn đề xuất trễ hơn hạn khách cần.')
          : _cText(lang, 'Kamu belum menyebut hari tiba yang jelas.', 'You did not give a clear arrival day.', 'ยังไม่ได้ระบุวันที่ของจะส่งถึงอย่างชัดเจน', 'Bạn chưa nêu rõ ngày hàng sẽ tới.'),
      replacement ? 'replacement' : 'delivery',
    );
    if (!replacement) {
      need(
        _cText(lang, 'Kompensasi', 'Compensation', 'การชดเชย', 'Bồi thường'),
        st.compensation,
        15,
        _cText(lang, 'Kamu memberi kompensasi yang diterima klien.', 'You offered compensation the client accepted.', 'คุณเสนอการชดเชยที่ลูกค้ายอมรับได้', 'Bạn đã đưa ra mức bồi thường khách chấp nhận.'),
        st.offeredPct != null
            ? _cText(lang, 'Diskonnya terlalu kecil untuk klien.', 'The discount offered was below what the client needed.', 'ส่วนลดที่เสนอยังน้อยเกินไปสำหรับลูกค้า', 'Mức giảm giá còn thấp hơn mong đợi của khách.')
            : _cText(lang, 'Klien tidak mendapat kompensasi.', 'No compensation was offered.', 'ยังไม่ได้เสนอการชดเชยให้ลูกค้า', 'Chưa đưa ra phương án bồi thường.'),
        'compensation',
      );
    }
  }
  final polite = _politeAll.allMatches(understood).length;
  final ni = _niRe.allMatches(understood).length;
  final pol = (polite >= 4 ? 15 : polite * 15 ~/ 4) - (ni > 2 && ni > polite ? 5 : 0);
  parts.add(
    Part(
      _cText(lang, 'Sopan santun', 'Politeness', 'ความสุภาพ', 'Lịch sự'),
      pol.clamp(0, 15),
      15,
      ni > 2 && ni > polite
          ? _cText(lang, 'Kepada klien, pakai 您, bukan 你.', 'Use 您 instead of 你 with a business client.', 'คุยกับลูกค้าควรใช้ 您 แทน 你', 'Với khách hàng nên dùng 您 thay vì 你.')
          : (polite >= 4
              ? _cText(lang, 'Bahasamu sopan dan formal.', 'Your tone was polite and professional.', 'ภาษาของคุณสุภาพและเป็นทางการ', 'Cách nói của bạn lịch sự và chuyên nghiệp.')
              : _cText(lang, 'Tambah ungkapan sopan: 您, 请, 谢谢您.', 'Add polite expressions such as 您, 请, 谢谢您.', 'เติมคำสุภาพเพิ่ม เช่น 您, 请, 谢谢您', 'Thêm cách nói lịch sự như 您, 请, 谢谢您.')),
    ),
  );
  if (polite < 4) models.add(_modelLine('polite', lang));
  if (ni > 2 && ni > polite) models.add(_modelLine('you', lang));
  final hasProgress = st.reason || st.delivery || st.compensation || st.replacement || st.invoiceCorrected || st.refundCents != null;
  final turnsPts = !hasProgress ? 0 : (d.turns.length <= 5 ? 10 : (d.turns.length <= 8 ? 6 : 3));
  parts.add(
    Part(
      _cText(lang, 'Ringkas', 'Conciseness', 'ความกระชับ', 'Ngắn gọn'),
      turnsPts,
      10,
      _cText(lang, '${d.turns.length} giliran sampai selesai.', '${d.turns.length} turns to finish.', 'ใช้ทั้งหมด ${d.turns.length} รอบ', 'Hoàn thành trong ${d.turns.length} lượt.'),
    ),
  );
  final total = parts.fold<int>(0, (a, p) => a + p.got);
  return Report(total, parts, slipsOf(all, lang: lang), models, st.end ?? 'open', terms: reportTerms(d));
}

/// the frames a turn counts, for showing under a voice note
String framesLine(List<Frame> f) => f.map((x) => '${x.act}${x.pol}').join(' ');
