import 'dart:math';

import 'dialog.dart';

enum PracticeLevel { a, b }

class PracticeGoal {
  final Line prompt, example;
  final String hint;
  final RegExp action, detail;
  PracticeGoal(
    this.prompt,
    this.example,
    this.hint,
    String action,
    String detail,
  ) : action = RegExp(action),
      detail = RegExp('(?<![0-9零一二两三四五六七八九十百千万])(?:$detail)');
}

typedef _L4 = ({String id, String en, String th, String vi});

String _tr(_L4 t, String lang) => switch (lang) {
  'en' => t.en,
  'th' => t.th,
  'vi' => t.vi,
  _ => t.id,
};

const _emptyL4 = (id: '', en: '', th: '', vi: '');

typedef _Detail = (String zh, _L4 meaning, String pattern);

typedef Recipe = (
  _L4 title,
  String promptZh,
  _L4 promptMeaning,
  String answerZh,
  _L4 hint,
  String action,
  List<_Detail> details,
);

const _mainHints = <String, _L4>{
  'late': (
    id: '送到 · sòngdào · tiba | 道歉 · dàoqiàn · minta maaf',
    en: '送到 · sòngdào · deliver | 道歉 · dàoqiàn · apologize',
    th: '送到 · sòngdào · ส่งถึง | 道歉 · dàoqiàn · ขอโทษ',
    vi: '送到 · sòngdào · giao tới | 道歉 · dàoqiàn · xin lỗi',
  ),
  'wrongBatch': (
    id: '换货 · huànhuò · tukar barang | 蓝色 · lánsè · biru',
    en: '换货 · huànhuò · replace goods | 蓝色 · lánsè · blue',
    th: '换货 · huànhuò · เปลี่ยนสินค้า | 蓝色 · lánsè · สีน้ำเงิน',
    vi: '换货 · huànhuò · đổi hàng | 蓝色 · lánsè · màu xanh dương',
  ),
  'invoice': (
    id: '退款 · tuìkuǎn · pengembalian | 发票 · fāpiào · faktur',
    en: '退款 · tuìkuǎn · refund | 发票 · fāpiào · invoice',
    th: '退款 · tuìkuǎn · คืนเงิน | 发票 · fāpiào · ใบแจ้งหนี้',
    vi: '退款 · tuìkuǎn · hoàn tiền | 发票 · fāpiào · hóa đơn',
  ),
};

const _a = <Recipe>[
  (
    (id: 'Cek stok', en: 'Stock check', th: 'เช็กสต็อกสินค้า', vi: 'Kiểm tra tồn kho'),
    '我们想订{x}，请问现在有现货吗？',
    (
      id: 'Kami ingin memesan {x}. Apakah stoknya ada?',
      en: 'We would like to order {x}. Do you have it in stock now?',
      th: 'เราอยากสั่ง {x} ไม่ทราบว่าตอนนี้มีของพร้อมส่งไหมครับ',
      vi: 'Chúng tôi muốn đặt {x}. Xin hỏi hiện có hàng sẵn không?',
    ),
    '您好，{x}有现货。',
    (
      id: '现货 · xiànhuò · stok tersedia',
      en: '现货 · xiànhuò · in stock',
      th: '现货 · xiànhuò · มีสินค้าพร้อมส่ง',
      vi: '现货 · xiànhuò · hàng có sẵn',
    ),
    '有现货|库存充足|有货|可以供货',
    [
      (
        '二十箱',
        (id: '20 kotak', en: '20 boxes', th: '20 กล่อง', vi: '20 thùng'),
        '二十箱|20箱',
      ),
      (
        '三十箱',
        (id: '30 kotak', en: '30 boxes', th: '30 กล่อง', vi: '30 thùng'),
        '三十箱|30箱',
      ),
    ],
  ),
  (
    (
      id: 'Konfirmasi pesanan',
      en: 'Order confirmation',
      th: 'ยืนยันคำสั่งซื้อ',
      vi: 'Xác nhận đơn hàng',
    ),
    '请确认一下，我们订的是{x}，对吗？',
    (
      id: 'Tolong konfirmasi pesanan {x}.',
      en: 'Please confirm that our order is for {x}.',
      th: 'ช่วยยืนยันหน่อยครับว่าเราสั่ง {x} ใช่ไหม',
      vi: 'Xin xác nhận lại, đơn hàng chúng tôi đặt là {x}, đúng không?',
    ),
    '请放心，我们确认订单是{x}。',
    (
      id: '确认订单 · quèrèn dìngdān · konfirmasi pesanan',
      en: '确认订单 · quèrèn dìngdān · confirm order',
      th: '确认订单 · quèrèn dìngdān · ยืนยันคำสั่งซื้อ',
      vi: '确认订单 · quèrèn dìngdān · xác nhận đơn hàng',
    ),
    '订单|订购|确认',
    [
      (
        '五十件',
        (id: '50 unit', en: '50 units', th: '50 ชิ้น', vi: '50 chiếc'),
        '五十件|50件',
      ),
      (
        '八十件',
        (id: '80 unit', en: '80 units', th: '80 ชิ้น', vi: '80 chiếc'),
        '八十件|80件',
      ),
    ],
  ),
  (
    (id: 'Harga grosir', en: 'Wholesale price', th: 'ราคาขายส่ง', vi: 'Giá bán buôn'),
    '采购预算是每件{x}，你们可以按这个批发价报价吗？',
    (
      id: 'Bisa beri harga grosir {x} per unit?',
      en: 'Can you quote a wholesale price of {x} per unit?',
      th: 'ขอใบเสนอราคาขายส่งชิ้นละ {x} ได้ไหมครับ',
      vi: 'Bên bạn có thể báo giá sỉ {x} mỗi chiếc không?',
    ),
    '可以，批发价是每件{x}。',
    (
      id: '批发价 · pīfājià · harga grosir',
      en: '批发价 · pīfājià · wholesale price',
      th: '批发价 · pīfājià · ราคาขายส่ง',
      vi: '批发价 · pīfājià · giá sỉ',
    ),
    '批发价|报价|每件|单价',
    [
      (
        '二十元',
        (id: '20 yuan', en: '20 yuan', th: '20 หยวน', vi: '20 tệ'),
        '二十元|20元',
      ),
      (
        '三十五元',
        (id: '35 yuan', en: '35 yuan', th: '35 หยวน', vi: '35 tệ'),
        '三十五元|35元',
      ),
    ],
  ),
  (
    (
      id: 'Jadwal pengambilan',
      en: 'Pickup schedule',
      th: 'กำหนดการรับสินค้า',
      vi: 'Lịch lấy hàng',
    ),
    '我们想改到{x}取货。能确认吗？',
    (
      id: 'Bisa kami ambil barang hari {x}?',
      en: 'Can we move pickup to {x}?',
      th: 'ขอเปลี่ยนมารับสินค้า{x}ได้ไหมครับ',
      vi: 'Chúng tôi đổi sang {x} lấy hàng, bạn xác nhận được không?',
    ),
    '可以改到{x}取货。',
    (
      id: '取货 · qǔhuò · ambil barang',
      en: '取货 · qǔhuò · pick up goods',
      th: '取货 · qǔhuò · รับสินค้า',
      vi: '取货 · qǔhuò · lấy hàng',
    ),
    '取货|提货|自提',
    [
      (
        '星期三',
        (id: 'Rabu', en: 'Wednesday', th: 'วันพุธ', vi: 'thứ Tư'),
        '星期三|周三',
      ),
      (
        '星期五',
        (id: 'Jumat', en: 'Friday', th: 'วันศุกร์', vi: 'thứ Sáu'),
        '星期五|周五',
      ),
    ],
  ),
  (
    (id: 'Contoh produk', en: 'Product sample', th: 'ตัวอย่างสินค้า', vi: 'Mẫu sản phẩm'),
    '下单以前，我们想看看{x}，你能寄给我们吗？',
    (
      id: 'Bisa kirim {x} sebelum kami memesan?',
      en: 'Could you send us the {x} before we place an order?',
      th: 'ก่อนสั่งซื้อ เราขอดู{x} ช่วยส่งมาให้เราได้ไหมครับ',
      vi: 'Trước khi đặt hàng, chúng tôi muốn xem {x}, bạn gửi cho chúng tôi được không?',
    ),
    '您好，我们可以寄{x}。',
    (
      id: '寄样品 · jì yàngpǐn · kirim sampel',
      en: '寄样品 · jì yàngpǐn · send sample',
      th: '寄样品 · jì yàngpǐn · ส่งตัวอย่างสินค้า',
      vi: '寄样品 · jì yàngpǐn · gửi mẫu thử',
    ),
    '寄|发|送',
    [
      (
        '蓝色样品',
        (id: 'sampel biru', en: 'blue sample', th: 'ตัวอย่างสีน้ำเงิน', vi: 'mẫu màu xanh dương'),
        '蓝色样品|蓝色的样品|蓝色款',
      ),
      (
        '白色样品',
        (id: 'sampel putih', en: 'white sample', th: 'ตัวอย่างสีขาว', vi: 'mẫu màu trắng'),
        '白色样品|白色的样品|白色款',
      ),
    ],
  ),
  (
    (
      id: 'Konfirmasi pembayaran',
      en: 'Payment confirmation',
      th: 'ยืนยันการชำระเงิน',
      vi: 'Xác nhận thanh toán',
    ),
    '我们刚转了{x}。请帮我确认你们收到了没有。',
    (
      id: 'Kami baru transfer {x}. Tolong konfirmasi penerimaannya.',
      en: 'We just transferred {x}. Please confirm whether you received it.',
      th: 'เราเพิ่งโอนเงิน {x} รบกวนช่วยยืนยันว่าได้รับหรือยังครับ',
      vi: 'Chúng tôi vừa chuyển {x}. Xin xác nhận giúp đã nhận được chưa.',
    ),
    '谢谢，已经收到{x}。',
    (
      id: '收到款项 · shōudào kuǎnxiàng · menerima pembayaran',
      en: '收到款项 · shōudào kuǎnxiàng · payment received',
      th: '收到款项 · shōudào kuǎnxiàng · ได้รับเงินแล้ว',
      vi: '收到款项 · shōudào kuǎnxiàng · đã nhận tiền',
    ),
    '收到|到账',
    [
      (
        '六百元',
        (id: '600 yuan', en: '600 yuan', th: '600 หยวน', vi: '600 tệ'),
        '六百元|600元',
      ),
      (
        '九百元',
        (id: '900 yuan', en: '900 yuan', th: '900 หยวน', vi: '900 tệ'),
        '九百元|900元',
      ),
    ],
  ),
  (
    (
      id: 'Janji temu bisnis',
      en: 'Business meeting',
      th: 'นัดหมายทางธุรกิจ',
      vi: 'Lịch hẹn công việc',
    ),
    '我想来拜访贵公司，{x}见面方便吗？',
    (
      id: 'Bisa bertemu {x}?',
      en: 'Would it be convenient to meet on {x}?',
      th: 'ผมอยากไปเยี่ยมชมบริษัทของคุณ สะดวกพบกัน{x}ไหมครับ',
      vi: 'Tôi muốn đến thăm quý công ty, gặp nhau vào {x} có tiện không?',
    ),
    '可以，我们{x}见面。',
    (
      id: '见面 · jiànmiàn · bertemu',
      en: '见面 · jiànmiàn · meet',
      th: '见面 · jiànmiàn · พบกัน',
      vi: '见面 · jiànmiàn · gặp mặt',
    ),
    '见面|会面|安排|方便',
    [
      (
        '星期二下午',
        (id: 'Selasa sore', en: 'Tuesday afternoon', th: 'บ่ายวันอังคาร', vi: 'chiều thứ Ba'),
        '(?:星期二|周二)下午',
      ),
      (
        '星期四上午',
        (id: 'Kamis pagi', en: 'Thursday morning', th: 'เช้าวันพฤหัสบดี', vi: 'sáng thứ Năm'),
        '(?:星期四|周四)上午',
      ),
    ],
  ),
];

const _b = <Recipe>[
  (
    (
      id: 'Pengiriman bertahap',
      en: 'Split shipment',
      th: 'ทยอยจัดส่งสินค้า',
      vi: 'Giao hàng từng đợt',
    ),
    '请确认能先发{x}。',
    _emptyL4,
    '我们先发{x}，余货随后补发。',
    _emptyL4,
    '先发|分批|先寄',
    [('四十件', _emptyL4, '四十件|40件'), ('六十件', _emptyL4, '六十件|60件')],
  ),
  (
    (id: 'Retur sebagian', en: 'Partial return', th: 'คืนสินค้าบางส่วน', vi: 'Trả lại một phần'),
    '其他货没问题，只有{x}需要退回。请安排退货。',
    _emptyL4,
    '我们同意退回{x}。',
    _emptyL4,
    '退货|退回|安排退',
    [('八件', _emptyL4, '八件|8件'), ('十二件', _emptyL4, '十二件|12件')],
  ),
  (
    (
      id: 'Sengketa tagihan',
      en: 'Billing dispute',
      th: 'ข้อโต้แย้งค่าใช้จ่าย',
      vi: 'Tranh chấp hóa đơn',
    ),
    '这笔运费不在合同范围内。请确认会退回{x}。',
    _emptyL4,
    '核实后，我们会退回{x}。',
    _emptyL4,
    '退回|退款|退给|退还',
    [('三百元', _emptyL4, '三百元|300元'), ('五百元', _emptyL4, '五百元|500元')],
  ),
  (
    (
      id: 'Alternatif saat stok habis',
      en: 'Out-of-stock substitute',
      th: 'รุ่นทดแทนเมื่อสินค้าหมด',
      vi: 'Mẫu thay thế khi hết hàng',
    ),
    '原来的型号缺货。我能接受{x}，请确认替代型号。',
    _emptyL4,
    '我们可以换成{x}。',
    _emptyL4,
    '换|替代|改用',
    [('A型', _emptyL4, '[Aa]型|甲型'), ('C型', _emptyL4, '[Cc]型|丙型')],
  ),
  (
    (
      id: 'Perubahan pesanan',
      en: 'Order change',
      th: 'ปรับเปลี่ยนคำสั่งซื้อ',
      vi: 'Điều chỉnh đơn hàng',
    ),
    '订单还没发货。请把数量调整到{x}。',
    _emptyL4,
    '我们把数量改成{x}，价格保持原样。',
    _emptyL4,
    '改|调整|变更',
    [('七十件', _emptyL4, '七十件|70件'), ('九十件', _emptyL4, '九十件|90件')],
  ),
  (
    (id: 'Negosiasi harga', en: 'Price negotiation', th: 'ต่อรองราคา', vi: 'Thương lượng giá'),
    '采购量会增加。请明确答复是否同意打{x}。',
    _emptyL4,
    '同意，这批订单可以打{x}。',
    _emptyL4,
    '打|同意|给您',
    [('九折', _emptyL4, '九折|9折'), ('八五折', _emptyL4, '八五折|85折|8[.]5折')],
  ),
  (
    (
      id: 'Tenggat produksi',
      en: 'Production deadline',
      th: 'กำหนดเสร็จการผลิต',
      vi: 'Thời hạn sản xuất',
    ),
    '原来的交付安排已经来不及，最迟得{x}完工。能保证吗？',
    _emptyL4,
    '我们保证{x}完工。',
    _emptyL4,
    '完工|完成生产|生产完',
    [('星期三', _emptyL4, '星期三|周三'), ('星期五', _emptyL4, '星期五|周五')],
  ),
  (
    (
      id: 'Komplain kualitas',
      en: 'Quality complaint',
      th: 'ร้องเรียนคุณภาพสินค้า',
      vi: 'Khiếu nại chất lượng',
    ),
    '抽检结果不合格。请确认会复检{x}。',
    _emptyL4,
    '我们会安排复检{x}。',
    _emptyL4,
    '复检|重新检验|重新检查',
    [
      ('整批产品', _emptyL4, '整批|全批|全部产品'),
      ('第二批产品', _emptyL4, '第二批|第2批'),
    ],
  ),
  (
    (
      id: 'Termin pembayaran',
      en: 'Payment terms',
      th: 'เงื่อนไขการชำระเงิน',
      vi: 'Điều khoản thanh toán',
    ),
    '我们希望在收货后{x}内付款，请确认是否同意这个账期。',
    _emptyL4,
    '我们同意收货后{x}内付款。',
    _emptyL4,
    '付款|账期|结款',
    [('三十天', _emptyL4, '三十天|30天|一个月'), ('四十五天', _emptyL4, '四十五天|45天')],
  ),
  (
    (
      id: 'Koordinasi keluhan pemasok',
      en: 'Supplier complaint coordination',
      th: 'ประสานงานข้อร้องเรียนซัพพลายเออร์',
      vi: 'Phối hợp xử lý khiếu nại nhà cung cấp',
    ),
    '供应商和客户给出的说法不一致。请先联系{x}核实。',
    _emptyL4,
    '我们先联系{x}核实。',
    _emptyL4,
    '联系|核实|确认',
    [('供应商', _emptyL4, '供应商|供货商'), ('客户', _emptyL4, '客户|买方')],
  ),
];

List<(Scenario, String)> practicePool(
  PracticeLevel level,
  Random random, {
  String lang = 'id',
}) => [
  if (level == PracticeLevel.a) ...[
    (lateDelivery, _tr(_mainHints['late']!, lang)),
    (wrongBatch, _tr(_mainHints['wrongBatch']!, lang)),
    (invoiceMismatch, _tr(_mainHints['invoice']!, lang)),
  ],
  for (final (index, (title, prompt, meaning, answer, hint, action, details))
      in (level == PracticeLevel.a ? _a : _b).indexed)
    () {
      final (word, translation, pattern) =
          details[random.nextInt(details.length)];
      final localizedHint = _tr(hint, lang);
      return (
        Scenario(
          id: '${level.name}-${index + 1}',
          title: _tr(title, lang),
          client: '',
          today: 0,
          deadline: 0,
          deadlineZh: '',
          deadlineId: '',
          minPct: 0,
          patience: 3,
          lines: const {},
          practice: PracticeGoal(
            Line(
              prompt.replaceAll('{x}', word),
              _tr(meaning, lang).replaceAll('{x}', _tr(translation, lang)),
            ),
            Line(answer.replaceAll('{x}', word), ''),
            localizedHint,
            action,
            pattern,
          ),
        ),
        localizedHint,
      );
    }(),
];

