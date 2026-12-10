/// The hand scroll's content (Peta Silabus as a painting, Dec 2026): the place each chapter stands at in the
/// painting, picked from its topic, and the culture note (题跋) written at the end of each phase, per level.
library;

/// a place in the painting; each is drawn in ink above its chapter's seal (`syllabus_scroll.dart`)
enum Scene { teahouse, market, bridge, boat, house, academy, pine, bank, moon, mill, stage, bamboo, hall }

/// the place's own name (shown beside the chapter tag) and its name in the four languages
const sceneZh = <Scene, String>{
  Scene.teahouse: '茶馆',
  Scene.market: '集市',
  Scene.bridge: '石桥',
  Scene.boat: '渡船',
  Scene.house: '小院',
  Scene.academy: '书院',
  Scene.pine: '松崖',
  Scene.bank: '钱庄',
  Scene.moon: '月门',
  Scene.mill: '水车',
  Scene.stage: '戏台',
  Scene.bamboo: '竹林',
  Scene.hall: '厅堂',
};

const _sceneName = <Scene, List<String>>{
  // id, en, th, vi
  Scene.teahouse: ['Kedai teh', 'Teahouse', 'ร้านน้ำชา', 'Quán trà'],
  Scene.market: ['Pasar', 'Market', 'ตลาด', 'Khu chợ'],
  Scene.bridge: ['Jembatan batu', 'Stone bridge', 'สะพานหิน', 'Cầu đá'],
  Scene.boat: ['Perahu tambang', 'Ferry boat', 'เรือข้ามฟาก', 'Con đò'],
  Scene.house: ['Rumah berhalaman', 'Courtyard home', 'บ้านมีลาน', 'Ngôi nhà có sân'],
  Scene.academy: ['Rumah belajar', 'Academy', 'สำนักศึกษา', 'Thư viện cổ'],
  Scene.pine: ['Pinus di tebing', 'Cliff pine', 'สนบนหน้าผา', 'Cây tùng trên vách'],
  Scene.bank: ['Rumah uang', 'Money house', 'โรงเงิน', 'Tiền trang'],
  Scene.moon: ['Gerbang bulan', 'Moon gate', 'ประตูพระจันทร์', 'Cổng trăng'],
  Scene.mill: ['Kincir air', 'Water mill', 'กังหันน้ำ', 'Cối xay nước'],
  Scene.stage: ['Panggung opera', 'Opera stage', 'เวทีงิ้ว', 'Sân khấu tuồng'],
  Scene.bamboo: ['Hutan bambu', 'Bamboo grove', 'ป่าไผ่', 'Rừng trúc'],
  Scene.hall: ['Balai', 'Meeting hall', 'หอประชุม', 'Sảnh đường'],
};

String sceneName(Scene s, String lang) {
  final n = _sceneName[s]!;
  return switch (lang) {
    'en' => n[1],
    'th' => n[2],
    'vi' => n[3],
    _ => n[0],
  };
}

/// the first rule whose words appear in a chapter's tag gives its place; the order matters (钱 before 买)
const _rules = <(Scene, List<String>)>[
  (Scene.bank, ['银行', '理财', '开户', '支付', '金融', '财务', '风险', '宏观', '市场']),
  (Scene.market, ['买', '价格', '衣服', '购物', '换码', '退换', '网购', '消费', '售后', '数码']),
  (Scene.teahouse, ['菜', '茶', '咖啡', '订座', '做客', '聚会', '生日', '外卖']),
  (Scene.boat, ['交通', '出行', '旅行', '订票', '机场', '航班', '改签', '快递', '物流', '文旅', '海外', '签证', '跨界']),
  (Scene.house, ['家人', '合租', '租房', '续租', '住房', '报修', '室友', '邻里', '作息', '入住', '租赁']),
  (Scene.academy, ['学习', '读书', '课程', '报班', '教育', '双语', '方法', '产学', '实习', '公文']),
  (Scene.pine, ['健康', '看病', '买药', '药房', '体检', '减压', '心理', '休养', '疗愈', '平衡', '心态', '伦理', '医疗']),
  (Scene.moon, ['你好', '时间', '日程', '天气', '改时间', '预约', '计划', '假期', '联系', '相约', '日常']),
  (Scene.mill, ['维修', '电子', '科技', '远程', '智慧', '变革', '产业', '运营', '创业', '路演', '项目', '节点']),
  (Scene.stage, ['电影', '文艺', '影评', '舆论', '专访', '公关', '论坛', '活动', '社区', '辩论', '文化', '遗产', '青年', '文创', '兴趣']),
  (Scene.bamboo, ['生态', '低碳', '环保', '减塑', '志愿', '绿经', '治理', '深度', '议事', '战略', '长期']),
  (Scene.hall, ['面试', '求职', '职场', '请假', '交接', '绩效', '同事', '互助', '组织', '协议', '法务', '合同', '入职', '分工', '跨部', '调解', '会议', '协作']),
];

/// the place of a chapter (HSK zhTag such as '衣服·尺码', or a BCT seal such as '物流'); a bridge when nothing matches
Scene sceneFor(String tag) {
  for (final (s, words) in _rules) {
    for (final w in words) {
      if (tag.contains(w)) return s;
    }
  }
  return Scene.bridge;
}

/// Stage 0's four lessons: tones sung on the opera stage, tone changes crossing the bridge, strokes in the bamboo
/// grove (brushes are bamboo), the first sentences at the academy
const stage0Scenes = [Scene.stage, Scene.bridge, Scene.bamboo, Scene.academy];

/// a culture note: title (with its Chinese name) and body, each in id/en/th/vi
typedef CultureNote = ({List<String> title, List<String> body});

/// HSK 2–6, one per phase (HSK 1 keeps the first four in `SyllabusCopy.cultureGift`); every hanzi here must be in
/// the font subset (syllabus_test checks it)
const hskCulture = <int, List<CultureNote>>{
  2: [
    (
      title: ['Etika Sumpit (筷子礼仪)', 'Chopstick Manners (筷子礼仪)', 'มารยาทการใช้ตะเกียบ (筷子礼仪)', 'Phép dùng đũa (筷子礼仪)'],
      body: [
        'Jangan menancapkan sumpit tegak di nasi: bentuknya mirip dupa untuk orang yang sudah meninggal. Letakkan di sandaran sumpit atau melintang di mangkuk.',
        'Never stand chopsticks upright in rice: it looks like incense for the dead. Rest them on the holder or across your bowl.',
        'อย่าปักตะเกียบตั้งในข้าว เพราะดูเหมือนธูปไหว้ผู้ล่วงลับ ให้วางบนที่วางตะเกียบหรือพาดบนชาม',
        'Đừng cắm đũa thẳng đứng vào bát cơm: trông như nén hương cúng người đã khuất. Hãy gác đũa lên giá hoặc ngang miệng bát.',
      ],
    ),
    (
      title: ['Menawar Harga (讨价还价)', 'Bargaining (讨价还价)', 'การต่อราคา (讨价还价)', 'Mặc cả (讨价还价)'],
      body: [
        'Di pasar dan kios kecil, menawar itu biasa. Mulailah dengan senyum: "能便宜点吗？" Di mal dan supermarket, harganya tetap.',
        'At markets and small stalls bargaining is normal. Start with a smile: "能便宜点吗？" In malls and supermarkets prices are fixed.',
        'ที่ตลาดและแผงเล็กๆ การต่อราคาเป็นเรื่องปกติ เริ่มด้วยรอยยิ้มว่า "能便宜点吗？" แต่ในห้างและซูเปอร์มาร์เก็ตราคาตายตัว',
        'Ở chợ và quầy nhỏ, mặc cả là chuyện bình thường. Hãy mỉm cười hỏi: "能便宜点吗？" Còn ở trung tâm thương mại và siêu thị thì giá cố định.',
      ],
    ),
    (
      title: ['Angpau Merah (红包)', 'Red Envelopes (红包)', 'อั่งเปา (红包)', 'Bao lì xì (红包)'],
      body: [
        'Uang diberikan dalam amplop merah saat Tahun Baru Imlek dan pernikahan. Hindari jumlah dengan angka 4, karena 四 (sì) mirip bunyi 死 (mati).',
        'Money is given in red envelopes at Spring Festival and weddings. Avoid amounts with 4: 四 (sì) sounds like 死 (death).',
        'ช่วงตรุษจีนและงานแต่งงานจะให้เงินใส่ซองแดง ควรเลี่ยงจำนวนที่มีเลข 4 เพราะ 四 (sì) ออกเสียงคล้าย 死 (ตาย)',
        'Tết Nguyên Đán và đám cưới, người ta tặng tiền trong phong bao đỏ. Tránh số tiền có số 4 vì 四 (sì) gần âm với 死 (chết).',
      ],
    ),
    (
      title: ['Berebut Membayar (抢着买单)', 'Fighting Over the Bill (抢着买单)', 'แย่งกันจ่ายเงิน (抢着买单)', 'Tranh nhau trả tiền (抢着买单)'],
      body: [
        'Teman Tionghoa sering berebut membayar makan bersama. Kalau kamu ditraktir, balas dengan hangat: "下次我请！" (lain kali aku yang traktir).',
        'Chinese friends often compete to pay for a shared meal. If you are treated, answer warmly: "下次我请！" (next time it is on me).',
        'เพื่อนชาวจีนมักแย่งกันจ่ายค่าอาหาร ถ้าได้รับการเลี้ยง ให้ตอบอย่างอบอุ่นว่า "下次我请！" (ครั้งหน้าฉันเลี้ยงเอง)',
        'Bạn bè người Trung thường tranh nhau trả tiền bữa ăn. Nếu được mời, hãy đáp ấm áp: "下次我请！" (lần sau để mình mời).',
      ],
    ),
  ],
  3: [
    (
      title: ['Hadiah yang Dihindari (送礼禁忌)', 'Gifts to Avoid (送礼禁忌)', 'ของขวัญที่ควรเลี่ยง (送礼禁忌)', 'Quà nên tránh (送礼禁忌)'],
      body: [
        'Jangan memberi jam dinding: 送钟 terdengar seperti 送终 (mengantar orang meninggal). Penerima juga biasa menolak sekali dua kali dulu sebelum menerima hadiah.',
        'Do not give a clock: 送钟 sounds like 送终 (seeing someone off at death). Hosts often decline a gift once or twice before accepting it.',
        'อย่าให้นาฬิกาเป็นของขวัญ เพราะ 送钟 ออกเสียงคล้าย 送终 (ส่งคนตาย) และผู้รับมักปฏิเสธหนึ่งถึงสองครั้งก่อนจะรับ',
        'Đừng tặng đồng hồ: 送钟 nghe giống 送终 (tiễn người qua đời). Người nhận cũng thường từ chối một hai lần rồi mới nhận quà.',
      ],
    ),
    (
      title: ['Malam Tahun Baru (年夜饭)', 'New Year\'s Eve Dinner (年夜饭)', 'อาหารคืนส่งท้ายปี (年夜饭)', 'Bữa cơm tất niên (年夜饭)'],
      body: [
        'Menjelang Imlek, jutaan orang pulang kampung untuk makan malam bersama keluarga dan menempel 春联, pasangan bait merah di pintu.',
        'Before Spring Festival millions travel home for the reunion dinner and paste 春联, red couplets, on their doors.',
        'ก่อนตรุษจีน ผู้คนนับล้านเดินทางกลับบ้านเพื่อกินข้าวพร้อมหน้าครอบครัว และติด 春联 กลอนคู่สีแดงที่ประตู',
        'Trước Tết, hàng triệu người về quê ăn bữa cơm đoàn viên và dán 春联, câu đối đỏ, lên cửa.',
      ],
    ),
    (
      title: ['Kue Bulan (中秋月饼)', 'Mooncakes (中秋月饼)', 'ขนมไหว้พระจันทร์ (中秋月饼)', 'Bánh trung thu (中秋月饼)'],
      body: [
        'Di Festival Pertengahan Musim Gugur, keluarga makan kue bulan sambil memandang bulan purnama. Bulan yang bulat melambangkan 团圆, berkumpul utuh.',
        'At the Mid-Autumn Festival families share mooncakes under the full moon. A round moon stands for 团圆: being together, whole.',
        'ในเทศกาลไหว้พระจันทร์ ครอบครัวจะกินขนมไหว้พระจันทร์และชมจันทร์เต็มดวง จันทร์กลมหมายถึง 团圆 การอยู่พร้อมหน้า',
        'Tết Trung thu, cả nhà ăn bánh trung thu dưới trăng rằm. Trăng tròn tượng trưng cho 团圆: sum họp trọn vẹn.',
      ],
    ),
    (
      title: ['Bayar dengan Pindai (扫码支付)', 'Scan to Pay (扫码支付)', 'สแกนจ่าย (扫码支付)', 'Quét mã thanh toán (扫码支付)'],
      body: [
        'Di Tiongkok hampir semua toko, bahkan penjual buah di pinggir jalan, menerima bayar dengan memindai kode QR. Kalimat yang sering terdengar: "扫我这个码".',
        'In China almost every shop, even a roadside fruit seller, takes payment by scanning a QR code. You will often hear "扫我这个码".',
        'ในจีนเกือบทุกร้าน แม้แต่แผงผลไม้ริมถนน รับเงินด้วยการสแกนคิวอาร์โค้ด ประโยคที่ได้ยินบ่อยคือ "扫我这个码"',
        'Ở Trung Quốc gần như cửa hàng nào, kể cả sạp hoa quả ven đường, cũng nhận thanh toán bằng quét mã QR. Câu hay nghe là "扫我这个码".',
      ],
    ),
  ],
  4: [
    (
      title: ['Menolak Secara Halus (委婉拒绝)', 'Saying No Softly (委婉拒绝)', 'การปฏิเสธอย่างนุ่มนวล (委婉拒绝)', 'Từ chối khéo (委婉拒绝)'],
      body: [
        'Orang jarang berkata "tidak" secara langsung. "不太方便" atau "我考虑一下" sering berarti tidak. Dengarkan nadanya, bukan hanya katanya.',
        'People rarely say a flat "no". "不太方便" or "我考虑一下" often means no. Listen to the tone, not only the words.',
        'คนจีนไม่ค่อยปฏิเสธตรงๆ คำว่า "不太方便" หรือ "我考虑一下" มักหมายถึงไม่ ให้ฟังน้ำเสียง ไม่ใช่แค่คำพูด',
        'Người ta hiếm khi nói "không" thẳng thừng. "不太方便" hay "我考虑一下" thường nghĩa là không. Hãy nghe giọng điệu, không chỉ lời nói.',
      ],
    ),
    (
      title: ['Jaringan Kepercayaan (关系)', 'Networks of Trust (关系)', 'เครือข่ายความไว้ใจ (关系)', 'Mạng lưới quan hệ (关系)'],
      body: [
        '关系 adalah hubungan pribadi yang dibangun pelan-pelan, sering lewat makan bersama. Urusan kerja lebih lancar jika sudah ada kepercayaan.',
        '关系 is a personal bond built slowly, often over shared meals. Work goes more smoothly once trust is there.',
        '关系 คือความสัมพันธ์ส่วนตัวที่ค่อยๆ สร้าง มักผ่านการกินข้าวด้วยกัน งานจะราบรื่นขึ้นเมื่อมีความไว้ใจ',
        '关系 là mối quan hệ cá nhân xây dựng dần dần, thường qua những bữa ăn chung. Công việc suôn sẻ hơn khi đã có lòng tin.',
      ],
    ),
    (
      title: ['Enam Jenis Teh (六大茶类)', 'Six Kinds of Tea (六大茶类)', 'ชาหกประเภท (六大茶类)', 'Sáu loại trà (六大茶类)'],
      body: [
        'Teh dibagi enam: hijau, putih, kuning, oolong, 红茶, dan hitam (黑茶). Yang di Indonesia disebut teh hitam, di Tiongkok namanya 红茶, teh merah.',
        'Tea comes in six kinds: green, white, yellow, oolong, 红茶 and dark (黑茶). What English calls black tea is 红茶, "red tea", in Chinese.',
        'ชาแบ่งเป็นหกประเภท: เขียว ขาว เหลือง อูหลง 红茶 และชาดำ (黑茶) ชาที่คนไทยเรียกว่าชาดำ ภาษาจีนเรียกว่า 红茶 ชาแดง',
        'Trà chia sáu loại: xanh, trắng, vàng, ô long, 红茶 và hắc trà (黑茶). Thứ mà tiếng Việt thường gọi là trà đen, tiếng Trung gọi là 红茶, "hồng trà".',
      ],
    ),
    (
      title: ['Peribahasa Empat Aksara (成语)', 'Four-Character Idioms (成语)', 'สำนวนสี่คำ (成语)', 'Thành ngữ bốn chữ (成语)'],
      body: [
        '成语 memadatkan cerita lama dalam empat aksara. 一举两得 berarti sekali bertindak dapat dua hasil, mirip "sekali dayung dua pulau terlampaui".',
        '成语 pack an old story into four characters. 一举两得 means one act, two gains: killing two birds with one stone.',
        '成语 คือสำนวนที่บรรจุเรื่องเก่าไว้ในสี่คำ 一举两得 หมายถึงทำครั้งเดียวได้สองอย่าง เหมือนยิงปืนนัดเดียวได้นกสองตัว',
        '成语 gói một câu chuyện xưa trong bốn chữ. 一举两得 nghĩa là làm một việc được hai lợi, như "một công đôi việc".',
      ],
    ),
  ],
  5: [
    (
      title: ['Dua Puluh Empat Musim Kecil (二十四节气)', 'The 24 Solar Terms (二十四节气)', 'ยี่สิบสี่ฤดูย่อย (二十四节气)', 'Hai mươi bốn tiết khí (二十四节气)'],
      body: [
        'Petani dulu membagi tahun menjadi 24 masa, seperti 立春 (awal musim semi) dan 冬至 (titik balik musim dingin). Tahun 2016 UNESCO mencatatnya sebagai warisan budaya takbenda.',
        'Farmers divided the year into 24 terms, such as 立春 (start of spring) and 冬至 (winter solstice). UNESCO listed them as intangible heritage in 2016.',
        'ชาวนาแบ่งปีเป็น 24 ช่วง เช่น 立春 (เริ่มฤดูใบไม้ผลิ) และ 冬至 (เหมายัน) ยูเนสโกขึ้นทะเบียนเป็นมรดกทางวัฒนธรรมที่จับต้องไม่ได้ในปี 2016',
        'Nhà nông chia năm thành 24 tiết như 立春 (lập xuân) và 冬至 (đông chí). Năm 2016 UNESCO ghi danh đây là di sản văn hóa phi vật thể.',
      ],
    ),
    (
      title: ['Empat Harta Ruang Belajar (文房四宝)', 'Four Treasures of the Study (文房四宝)', 'สี่สมบัติแห่งห้องหนังสือ (文房四宝)', 'Văn phòng tứ bảo (文房四宝)'],
      body: [
        'Kuas (笔), tinta batang (墨), kertas (纸), dan batu tinta. Seorang terpelajar dulu menilai tulisan tangan sama pentingnya dengan isi tulisan.',
        'Brush (笔), ink stick (墨), paper (纸) and inkstone. A scholar\'s handwriting once mattered as much as what he wrote.',
        'พู่กัน (笔) แท่งหมึก (墨) กระดาษ (纸) และแท่นฝนหมึก ในอดีตลายมือของบัณฑิตสำคัญพอๆ กับเนื้อหาที่เขียน',
        'Bút lông (笔), thỏi mực (墨), giấy (纸) và nghiên mực. Xưa kia nét chữ của người học quan trọng chẳng kém nội dung.',
      ],
    ),
    (
      title: ['Guru di Antara Tiga Orang (三人行)', 'A Teacher Among Three (三人行)', 'ครูในหมู่สามคน (三人行)', 'Ba người cùng đi (三人行)'],
      body: [
        'Konfusius berkata: "三人行，必有我师" — di antara tiga orang yang berjalan bersama, pasti ada yang bisa menjadi guruku. Belajar dari siapa saja.',
        'Confucius said: "三人行，必有我师" — among any three people walking together, one can be my teacher. Learn from everyone.',
        'ขงจื๊อกล่าวว่า "三人行，必有我师" ในสามคนที่เดินด้วยกัน ต้องมีคนที่เป็นครูของเราได้ จงเรียนรู้จากทุกคน',
        'Khổng Tử nói: "三人行，必有我师" — ba người cùng đi, ắt có người là thầy ta. Hãy học từ bất kỳ ai.',
      ],
    ),
    (
      title: ['Topeng Wajah Opera (京剧脸谱)', 'Opera Face Paint (京剧脸谱)', 'หน้ากากงิ้วปักกิ่ง (京剧脸谱)', 'Mặt nạ Kinh kịch (京剧脸谱)'],
      body: [
        'Di Opera Beijing warna wajah bercerita: merah untuk setia dan berani (关羽), putih untuk licik dan penuh siasat, hitam untuk jujur dan tegas (包拯).',
        'In Peking opera the face colour tells the story: red for loyal and brave (关羽), white for cunning and scheming, black for upright and blunt (包拯).',
        'ในงิ้วปักกิ่ง สีหน้าบอกนิสัยตัวละคร: แดงคือซื่อสัตย์กล้าหาญ (关羽) ขาวคือเจ้าเล่ห์มีเล่ห์กล ดำคือเที่ยงตรง (包拯)',
        'Trong Kinh kịch, màu mặt kể chuyện: đỏ là trung dũng (关羽), trắng là gian xảo đa mưu, đen là ngay thẳng cương trực (包拯).',
      ],
    ),
  ],
  6: [
    (
      title: ['Ruang Kosong dalam Lukisan (留白)', 'The Empty Space (留白)', 'พื้นที่ว่างในภาพ (留白)', 'Khoảng trống trong tranh (留白)'],
      body: [
        'Lukisan gunung-air sengaja menyisakan kertas kosong untuk kabut, air, dan langit. 留白 mengajarkan bahwa yang tidak dikatakan pun punya arti, seperti gulungan ini.',
        'Mountain-and-water painting leaves paper bare for mist, water and sky. 留白 teaches that what is left unsaid also speaks, like this scroll.',
        'ภาพวาดภูเขาสายน้ำจงใจเว้นกระดาษว่างไว้เป็นหมอก น้ำ และฟ้า 留白 สอนว่าสิ่งที่ไม่ได้พูดก็มีความหมาย เหมือนม้วนภาพนี้',
        'Tranh sơn thủy cố ý chừa giấy trắng cho sương, nước và trời. 留白 dạy rằng điều không nói ra cũng có ý nghĩa, như cuộn tranh này.',
      ],
    ),
    (
      title: ['Selaras Tanpa Harus Sama (和而不同)', 'Harmony Without Sameness (和而不同)', 'กลมกลืนแต่ไม่เหมือนกัน (和而不同)', 'Hòa mà không đồng (和而不同)'],
      body: [
        'Dalam 论语: "君子和而不同". Orang bijak bisa rukun tanpa harus sependapat. Ini cara yang baik untuk berdiskusi di kantor maupun di kelas.',
        'From the Analects: "君子和而不同". The wise get along without having to agree. A good way to hold any discussion, at work or in class.',
        'จาก 论语: "君子和而不同" ผู้มีปัญญาอยู่ร่วมกันได้โดยไม่ต้องเห็นตรงกันทุกเรื่อง เป็นวิธีที่ดีในการถกเถียงทั้งที่ทำงานและในห้องเรียน',
        'Trong 论语: "君子和而不同". Người quân tử hòa hợp mà không cần đồng ý mọi điều. Đây là cách tốt để bàn bạc ở công sở lẫn lớp học.',
      ],
    ),
    (
      title: ['Jalur Sutra (丝绸之路)', 'The Silk Road (丝绸之路)', 'เส้นทางสายไหม (丝绸之路)', 'Con đường tơ lụa (丝绸之路)'],
      body: [
        'Pada zaman Dinasti Han, seorang utusan kaisar membuka jalan ke barat. Lewat Jalur Sutra bukan hanya sutra dan teh yang berpindah, tetapi juga bahasa, agama, dan gagasan.',
        'In the Han dynasty an imperial envoy opened the road west. Along the Silk Road travelled not only silk and tea but languages, faiths and ideas.',
        'ในสมัยราชวงศ์ฮั่น ราชทูตของจักรพรรดิเปิดเส้นทางสู่ตะวันตก บนเส้นทางสายไหมไม่ได้มีแค่ผ้าไหมและชา แต่ยังมีภาษา ศาสนา และความคิด',
        'Từ thời nhà Hán, một sứ thần của hoàng đế đã mở đường sang phía tây. Trên Con đường tơ lụa không chỉ có tơ lụa và trà mà cả ngôn ngữ, tôn giáo và tư tưởng.',
      ],
    ),
    (
      title: ['Belajar dan Mengulang (学而时习之)', 'Learn, Then Practise (学而时习之)', 'เรียนแล้วหมั่นทบทวน (学而时习之)', 'Học rồi thường ôn (学而时习之)'],
      body: [
        'Kalimat pertama 论语: "学而时习之，不亦说乎" — belajar lalu mengulangnya pada waktunya, bukankah itu menyenangkan? Itulah cara aplikasi ini bekerja.',
        'The Analects open with: "学而时习之，不亦说乎" — to learn and practise it in good time, is that not a joy? That is how this app works too.',
        'ประโยคแรกของ 论语: "学而时习之，不亦说乎" เรียนแล้วหมั่นทบทวนตามเวลา ไม่ใช่เรื่องน่ายินดีหรือ แอปนี้ก็ทำงานแบบนั้น',
        'Câu đầu tiên của 论语: "学而时习之，不亦说乎" — học rồi đúng lúc ôn lại, chẳng phải vui sao? Ứng dụng này cũng vận hành như thế.',
      ],
    ),
  ],
};

/// BCT B, one per phase (BCT A keeps the first four in `SyllabusCopy.cultureGift`)
const bctBCulture = <CultureNote>[
  (
    title: ['Penutup Surat Resmi (此致敬礼)', 'Closing a Formal Letter (此致敬礼)', 'การปิดจดหมายทางการ (此致敬礼)', 'Kết thư trang trọng (此致敬礼)'],
    body: [
      'Surat dan email resmi memakai 您, bukan 你, dan sering ditutup dengan "此致" di satu baris lalu "敬礼" di baris berikutnya.',
      'Formal letters and emails use 您, not 你, and often close with "此致" on one line and "敬礼" on the next.',
      'จดหมายและอีเมลทางการใช้ 您 ไม่ใช้ 你 และมักปิดท้ายด้วย "此致" หนึ่งบรรทัด แล้วตามด้วย "敬礼" ในบรรทัดถัดไป',
      'Thư và email trang trọng dùng 您 chứ không dùng 你, và thường kết bằng "此致" ở một dòng rồi "敬礼" ở dòng sau.',
    ],
  ),
  (
    title: ['Hadiah Bisnis (商务送礼)', 'Business Gifts (商务送礼)', 'ของขวัญทางธุรกิจ (商务送礼)', 'Quà tặng kinh doanh (商务送礼)'],
    body: [
      'Hadiah diberikan dan diterima dengan dua tangan, dan biasanya tidak langsung dibuka di depan pemberinya. Hadiah khas dari negaramu selalu disambut baik.',
      'Gifts are given and received with both hands and usually not opened in front of the giver. Something typical of your own country is always welcome.',
      'ของขวัญยื่นและรับด้วยสองมือ และมักไม่เปิดต่อหน้าผู้ให้ ของขึ้นชื่อจากประเทศของคุณเป็นที่ชื่นชอบเสมอ',
      'Quà được trao và nhận bằng hai tay, thường không mở ngay trước mặt người tặng. Đặc sản quê nhà bạn luôn được đón nhận.',
    ],
  ),
  (
    title: ['Tempat Duduk di Jamuan (座次)', 'Banquet Seating (座次)', 'ที่นั่งในงานเลี้ยง (座次)', 'Chỗ ngồi trong tiệc (座次)'],
    body: [
      'Di meja bundar, tuan rumah biasanya duduk menghadap pintu, dan tamu utama di sebelah kanannya. Tunggu dipersilakan duduk sebelum mengambil kursi.',
      'At a round table the host usually sits facing the door, with the guest of honour on the right. Wait to be shown your seat.',
      'ที่โต๊ะกลม เจ้าภาพมักนั่งหันหน้าเข้าประตู และแขกคนสำคัญนั่งทางขวามือ ควรรอให้เชิญนั่งก่อน',
      'Ở bàn tròn, chủ tiệc thường ngồi quay mặt ra cửa, khách chính ngồi bên phải. Hãy đợi được mời rồi mới ngồi.',
    ],
  ),
  (
    title: ['Pesta Akhir Tahun (年会)', 'The Year-End Party (年会)', 'งานเลี้ยงปลายปี (年会)', 'Tiệc tất niên công ty (年会)'],
    body: [
      'Menjelang Imlek banyak perusahaan mengadakan 年会: ada pertunjukan karyawan, undian hadiah, dan angpau dari atasan. Ini kesempatan baik untuk mengenal rekan kerja.',
      'Before Spring Festival many companies hold a 年会: staff performances, a prize draw and red envelopes from the boss. A good chance to meet colleagues.',
      'ก่อนตรุษจีน หลายบริษัทจัด 年会 มีการแสดงของพนักงาน จับรางวัล และอั่งเปาจากหัวหน้า เป็นโอกาสดีที่จะรู้จักเพื่อนร่วมงาน',
      'Trước Tết, nhiều công ty tổ chức 年会: nhân viên biểu diễn, bốc thăm trúng thưởng và lì xì từ sếp. Đây là dịp tốt để làm quen đồng nghiệp.',
    ],
  ),
];

String pickLang(List<String> v, String lang) => switch (lang) {
  'en' => v[1],
  'th' => v[2],
  'vi' => v[3],
  _ => v[0],
};
