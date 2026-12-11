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
  ) : action = RegExp(widenAction(action)),
      detail = RegExp('(?<![0-9零一二两三四五六七八九十百千万])(?:$detail)');
}

/// v14 · cepat (Josh: a native speaker's creative but right answer scored low): each task's action words gain the
/// other ways a business reply says the same thing, so the reply is judged by what it does, not by one verb
const _sameAction = <String, String>{
  '发': '发货|发出|寄出|出货|出库|送出|运出|先送|先运|装运',
  '寄': '寄出|邮寄|快递|寄过去|发快递',
  '送': '送到|送去|送过去|配送|运到|交付',
  '退': '退还|返还|退给|退钱|退款|还给|退回|返回',
  '换': '更换|调换|替换|换成|换为|改换|换货',
  '替代': '替换|代替|顶替|换成',
  '改': '改成|改为|调到|调成|调整为|修改|更改|变更为|换到',
  '调整': '调到|调成|改成|改为|修改|更改',
  '变更': '更改|修改|改成|改为',
  '同意': '可以|没问题|答应|接受|认可|好的',
  '接受': '同意|可以|没问题|认可|答应',
  '确认': '核实|核对|确定|查实|落实|没问题',
  '核实': '核对|确认|查实|查一下',
  '联系': '联络|沟通|打电话|回电|回复|通知',
  '完工': '完成|做好|做完|生产好|完成生产',
  '完成': '做好|做完|完工|搞定',
  '付款': '支付|付清|结算|打款|汇款|付钱',
  '结款': '结算|付清|打款|付款',
  '补发': '再发|重新发|补寄|重新寄|再寄',
  '重发': '重新发|再发|补发',
  '赔偿': '补偿|赔付|承担损失|赔',
  '降到': '降价|降至|便宜到|优惠到|降低到|算您',
  '续签': '续约|续订|再签|延长合同',
  '延长': '延期|顺延|延到',
  '安排': '约|定在|预约|订在|排在',
  '会议': '开会|会面|见面|面谈',
  '提供': '给您|附上|送上|准备',
  '发给': '发送|传给|发到|寄给',
  '送到': '运到|配送到|寄到|发到',
  '改到': '改成|改为|调到|挪到|换到',
  '有货': '有现货|有库存|现货充足|库存充足|备有|能供货|可以供货|现货都在|都有现货|货都在',
  '报价': '价格|单价|每件|批发价',
  '订单': '订货|下单|订购',
  '收到': '到账|收妥|已收|收了',
  '见面': '会面|面谈|碰面|欢迎您来|欢迎来|欢迎您过来|恭候',
  '取货': '提货|自提|来拿|来取',
  '包括': '包含|含有|附带',
  '承担': '负责|我们出|由我们付|我方承担',
};

String widenAction(String action) {
  final parts = action.split('|');
  final out = <String>{...parts};
  for (final p in parts) {
    for (final e in _sameAction.entries) {
      if (p.contains(e.key)) out.addAll(e.value.split('|'));
    }
  }
  return out.join('|');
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
  (
    (
      id: 'Ubah jadwal rapat',
      en: 'Reschedule meeting',
      th: 'เลื่อนนัดประชุม',
      vi: 'Đổi lịch họp',
    ),
    '临时有事，明天的会议可以改到{x}吗？',
    (
      id: 'Ada urusan mendadak, bisakah rapat besok dipindah ke {x}?',
      en: 'Something urgent came up—could we move tomorrow\'s meeting to {x}?',
      th: 'มีธุระด่วนครับ ขอเลื่อนการประชุมพรุ่งนี้ไปเป็น{x}ได้ไหมครับ',
      vi: 'Có việc gấp, cuộc họp ngày mai có thể chuyển sang {x} không?',
    ),
    '没问题，我们可以改到{x}开会。',
    (
      id: '改期 · gǎiqī · ubah jadwal | 开会 · kāihuì · rapat',
      en: '改期 · gǎiqī · reschedule | 开会 · kāihuì · hold a meeting',
      th: '改期 · gǎiqī · เลื่อนนัด | 开会 · kāihuì · ประชุม',
      vi: '改期 · gǎiqī · đổi lịch | 开会 · kāihuì · họp',
    ),
    '改到|改期|开会|安排',
    [
      (
        '星期五上午',
        (id: 'Jumat pagi', en: 'Friday morning', th: 'เช้าวันศุกร์', vi: 'sáng thứ Sáu'),
        '(?:星期五|周五)上午',
      ),
      (
        '下星期一下午',
        (id: 'Senin sore depan', en: 'next Monday afternoon', th: 'บ่ายวันจันทร์หน้า', vi: 'chiều thứ Hai tuần sau'),
        '下(?:星期一|周一)下午',
      ),
    ],
  ),
  (
    (
      id: 'Cek pengiriman & resi',
      en: 'Shipment tracking',
      th: 'ตรวจสอบเลขพัสดุ',
      vi: 'Kiểm tra vận đơn',
    ),
    '货物已经发出了吗？请问什么时候能把{x}发给我？',
    (
      id: 'Apakah barang sudah dikirim? Kapan Anda bisa kirim {x} ke saya?',
      en: 'Has the shipment gone out? When can you send me the {x}?',
      th: 'ส่งสินค้าออกไปแล้วหรือยังครับ จะส่ง{x}ให้ผมได้เมื่อไหร่ครับ',
      vi: 'Hàng đã gửi đi chưa? Xin hỏi khi nào bạn gửi {x} cho tôi?',
    ),
    '您好，我们今天把{x}发给您。',
    (
      id: '单号 · dānhào · nomor resi | 发货 · fāhuò · kirim barang',
      en: '单号 · dānhào · tracking number | 发货 · fāhuò · ship goods',
      th: '单号 · dānhào · เลขพัสดุ | 发货 · fāhuò · จัดส่งสินค้า',
      vi: '单号 · dānhào · mã vận đơn | 发货 · fāhuò · gửi hàng',
    ),
    '发给|发送|提供|寄给',
    [
      (
        '物流单号',
        (id: 'nomor resi logistik', en: 'logistics tracking number', th: 'เลขติดตามพัสดุ', vi: 'mã vận đơn giao hàng'),
        '物流单号|运单号|单号',
      ),
      (
        '发货清单',
        (id: 'daftar pengiriman', en: 'packing list', th: 'รายการจัดส่งสินค้า', vi: 'danh sách giao hàng'),
        '发货清单|装箱单|清单',
      ),
    ],
  ),
  (
    (
      id: 'Konfirmasi alamat gudang',
      en: 'Warehouse address check',
      th: 'ยืนยันที่อยู่คลังสินค้า',
      vi: 'Xác nhận địa chỉ kho',
    ),
    '这批货请不要送到办公室，麻烦改送到{x}，可以吗？',
    (
      id: 'Jangan kirim ke kantor, tolong kirim ke {x}, bisa?',
      en: 'Please do not deliver this batch to the office—can you send it to {x} instead?',
      th: 'ล็อตนี้ไม่ต้องส่งไปออฟฟิศนะครับ รบกวนส่งไปที่{x}แทนได้ไหมครับ',
      vi: 'Lô hàng này đừng giao tới văn phòng, phiền giao sang {x} được không?',
    ),
    '好的，我们会把货送到{x}。',
    (
      id: '仓库 · cāngkù · gudang | 送到 · sòngdào · kirim ke',
      en: '仓库 · cāngkù · warehouse | 送到 · sòngdào · deliver to',
      th: '仓库 · cāngkù · คลังสินค้า | 送到 · sòngdào · ส่งไปที่',
      vi: '仓库 · cāngkù · nhà kho | 送到 · sòngdào · giao tới',
    ),
    '送到|寄到|改送|发到',
    [
      (
        '东区仓库',
        (id: 'gudang kawasan timur', en: 'East District warehouse', th: 'คลังสินค้าเขตตะวันออก', vi: 'kho khu Đông'),
        '东区仓库|东边仓库',
      ),
      (
        '南门仓库',
        (id: 'gudang gerbang selatan', en: 'South Gate warehouse', th: 'คลังสินค้าประตูใต้', vi: 'kho cổng Nam'),
        '南门仓库|南边仓库',
      ),
    ],
  ),
  (
    (
      id: 'Permintaan katalog produk',
      en: 'Product catalog request',
      th: 'ขอแคตตาล็อกสินค้า',
      vi: 'Yêu cầu danh mục sản phẩm',
    ),
    '我们对新品很感兴趣，能把{x}发到我们邮箱吗？',
    (
      id: 'Kami tertarik dengan produk baru. Bisa kirim {x} ke email kami?',
      en: 'We are interested in your new products—could you email us the {x}?',
      th: 'เราสนใจสินค้าใหม่มากครับ ช่วยส่ง{x}มาทางอีเมลให้เราได้ไหมครับ',
      vi: 'Chúng tôi rất quan tâm đến sản phẩm mới, bạn gửi {x} vào email giúp được không?',
    ),
    '好的，我马上把{x}发到您的邮箱。',
    (
      id: '产品目录 · chǎnpǐn mùlù · katalog produk | 报价单 · bàojiàdān · daftar harga',
      en: '产品目录 · chǎnpǐn mùlù · product catalog | 报价单 · bàojiàdān · price list',
      th: '产品目录 · chǎnpǐn mùlù · แคตตาล็อกสินค้า | 报价单 · bàojiàdān · ใบเสนอราคา',
      vi: '产品目录 · chǎnpǐn mùlù · danh mục sản phẩm | 报价单 · bàojiàdān · bảng báo giá',
    ),
    '发|寄|提供',
    [
      (
        '产品目录',
        (id: 'katalog produk', en: 'product catalog', th: 'แคตตาล็อกสินค้า', vi: 'danh mục sản phẩm'),
        '产品目录|目录',
      ),
      (
        '最新报价单',
        (id: 'daftar harga terbaru', en: 'latest price list', th: 'ใบเสนอราคาล่าสุด', vi: 'bảng báo giá mới nhất'),
        '最新报价单|报价单',
      ),
    ],
  ),
  (
    (
      id: 'Garansi & purna jual',
      en: 'Warranty & support',
      th: 'การรับประกันและบริการหลังการขาย',
      vi: 'Bảo hành & hậu mãi',
    ),
    '如果设备出现故障，请问你们提供{x}吗？',
    (
      id: 'Jika perangkat bermasalah, apakah kalian menyediakan {x}?',
      en: 'If the equipment malfunctions, do you provide {x}?',
      th: 'หากอุปกรณ์มีปัญหา ทางคุณมีบริการ{x}ให้ไหมครับ',
      vi: 'Nếu thiết bị gặp sự cố, bên bạn có cung cấp {x} không?',
    ),
    '请放心，我们提供{x}。',
    (
      id: '保修 · bǎoxiū · garansi | 维修 · wéixiū · perbaikan',
      en: '保修 · bǎoxiū · warranty | 维修 · wéixiū · repair',
      th: '保修 · bǎoxiū · รับประกัน | 维修 · wéixiū · ซ่อมแซม',
      vi: '保修 · bǎoxiū · bảo hành | 维修 · wéixiū · sửa chữa',
    ),
    '提供|包括|包含|支持',
    [
      (
        '一年免费保修',
        (id: 'garansi gratis 1 tahun', en: 'one-year free warranty', th: 'รับประกันฟรีหนึ่งปี', vi: 'bảo hành miễn phí một năm'),
        '(?:一年|1年)(?:免费)?保修',
      ),
      (
        '两年免费维修',
        (id: 'perbaikan gratis 2 tahun', en: 'two-year free repair', th: 'ซ่อมฟรีสองปี', vi: 'sửa chữa miễn phí hai năm'),
        '(?:两年|2年)(?:免费)?维修',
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
    (id: '余货|补发', en: '余货|补发', th: '余货|补发', vi: '余货|补发'),
    '先发|分批|先寄',
    [('四十件', _emptyL4, '四十件|40件'), ('六十件', _emptyL4, '六十件|60件')],
  ),
  (
    (id: 'Retur sebagian', en: 'Partial return', th: 'คืนสินค้าบางส่วน', vi: 'Trả lại một phần'),
    '其他货没问题，只有{x}需要退回。请安排退货。',
    _emptyL4,
    '我们同意退回{x}。',
    (id: '退货单|物流', en: '退货单|物流', th: '退货单|物流', vi: '退货单|物流'),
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
    (id: '核实|运费', en: '核实|运费', th: '核实|运费', vi: '核实|运费'),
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
    (id: '型号|规格', en: '型号|规格', th: '型号|规格', vi: '型号|规格'),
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
    (id: '数量|原价', en: '数量|原价', th: '数量|原价', vi: '数量|原价'),
    '改|调整|变更',
    [('七十件', _emptyL4, '七十件|70件'), ('九十件', _emptyL4, '九十件|90件')],
  ),
  (
    (id: 'Negosiasi harga', en: 'Price negotiation', th: 'ต่อรองราคา', vi: 'Thương lượng giá'),
    '采购量会增加。请明确答复是否同意打{x}。',
    _emptyL4,
    '同意，这批订单可以打{x}。',
    (id: '折扣|采购量', en: '折扣|采购量', th: '折扣|采购量', vi: '折扣|采购量'),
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
    (id: '工期|保证', en: '工期|保证', th: '工期|保证', vi: '工期|保证'),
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
    (id: '抽检|报告', en: '抽检|报告', th: '抽检|报告', vi: '抽检|报告'),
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
    (id: '账期|收货', en: '账期|收货', th: '账期|收货', vi: '账期|收货'),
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
    (id: '供应商|说法', en: '供应商|说法', th: '供应商|说法', vi: '供应商|说法'),
    '联系|核实|确认',
    [('供应商', _emptyL4, '供应商|供货商'), ('客户', _emptyL4, '客户|买方')],
  ),
  (
    (
      id: 'Barang rusak saat tiba',
      en: 'Damaged cargo claim',
      th: 'เคลมสินค้าเสียหายระหว่างขนส่ง',
      vi: 'Khiếu nại hàng hư hại khi nhận',
    ),
    '外包装破损，里头有{x}不能使用。请确认免费补发。',
    _emptyL4,
    '我们核实后免费补发{x}。',
    (id: '破损|免费', en: '破损|免费', th: '破损|免费', vi: '破损|免费'),
    '补发|重发|更换|赔偿',
    [('五箱', _emptyL4, '五箱|5箱'), ('八箱', _emptyL4, '八箱|8箱')],
  ),
  (
    (
      id: 'Negosiasi MOQ',
      en: 'MOQ negotiation',
      th: 'ต่อรองจำนวนสั่งซื้อขั้นต่ำ',
      vi: 'Đàm phán số lượng đặt tối thiểu',
    ),
    '试单阶段我们拿不了那么多。请问起订量能降到{x}吗？',
    _emptyL4,
    '首单我们可以把起订量降到{x}。',
    (id: '起订量|首单', en: '起订量|首单', th: '起订量|首单', vi: '起订量|首单'),
    '降到|接受|同意|调整',
    [('两百件', _emptyL4, '两百件|二百件|200件'), ('三百件', _emptyL4, '三百件|300件')],
  ),
  (
    (
      id: 'Perpanjangan kontrak',
      en: 'Contract renewal',
      th: 'ต่ออายุสัญญาความร่วมมือ',
      vi: 'Gia hạn hợp đồng hợp tác',
    ),
    '现有合作协议下个月到期。我们希望续签{x}，请问贵司同意吗？',
    _emptyL4,
    '我们同意按原条款续签{x}。',
    (id: '原条款|协议', en: '原条款|协议', th: '原条款|协议', vi: '原条款|协议'),
    '续签|延续|延长|同意',
    [('一年', _emptyL4, '一年|1年'), ('两年', _emptyL4, '两年|2年')],
  ),
  (
    (
      id: 'Denda keterlambatan',
      en: 'Late delivery penalty',
      th: 'ค่าปรับความล่าช้าในการส่งมอบ',
      vi: 'Phạt giao hàng chậm tiến độ',
    ),
    '根据协议，如果延期交货需要承担违约金。请确认最高不超过{x}。',
    _emptyL4,
    '我们确认违约金上限为{x}。',
    (id: '违约金|上限', en: '违约金|上限', th: '违约金|上限', vi: '违约金|上限'),
    '确认|同意|承担|上限',
    [('百分之五', _emptyL4, '百分之五|5%'), ('百分之三', _emptyL4, '百分之三|3%')],
  ),
  (
    (
      id: 'Tindak lanjut pameran',
      en: 'Trade fair follow-up',
      th: 'ติดตามผลหลังงานแสดงสินค้า',
      vi: 'Theo dõi sau hội chợ thương mại',
    ),
    '我们在展会上聊过新品合作。请确认能否安排{x}线上演示？',
    _emptyL4,
    '我们可以安排{x}进行线上演示。',
    (id: '线上|新品', en: '线上|新品', th: '线上|新品', vi: '线上|新品'),
    '安排|演示|会议|确认',
    [('下周二', _emptyL4, '下周二|下星期二'), ('下周四', _emptyL4, '下周四|下星期四')],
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

