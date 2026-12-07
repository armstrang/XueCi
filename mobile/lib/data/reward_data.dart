/// The rewards (Josh, Dec 2026: "rewards for motivation", simple static badges like Duolingo's achievements, one
/// mascot in a different costume per badge like LingoDeer; every reward its own picture, never a variant of another):
/// medals 勋章 with Huhu in a costume, titles 称号 (words to wear), the five streak treasures 灵宝 and the unit seals 印;
/// apart from them, the donors' 护法 badge and titles (rwPatron).
/// Each carries a classical line (the audited list "Kutipan 36 pusaka", Dec 2026) in Chinese with its meaning.
/// Texts are in the four study languages: (id, en, th, vi). The pictures are `assets/badges/<id>.png` (art/badges.html).
library;

typedef Tr = (String, String, String, String);

String tr(Tr s, String lang) => switch (lang) {
  'en' => s.$2,
  'th' => s.$3,
  'vi' => s.$4,
  _ => s.$1,
};

class RwQuote {
  final String zh, py, src;
  final Tr mean;
  const RwQuote(this.zh, this.py, this.src, this.mean);
}

enum RwKind { medal, title, relic, patron }

class RwDef {
  final String id;
  final RwKind kind;
  final String zh, py;
  final Tr name, cond;
  final int quote;

  /// for a count: what it needs (the page shows how far you are)
  final int need;
  const RwDef(this.id, this.kind, this.zh, this.py, this.name, this.cond, this.quote, {this.need = 0});

  /// a title can be worn: the titles, and the donors' titles (not their badge)
  bool get wearable => kind == RwKind.title || (kind == RwKind.patron && id != rwPatronBadge);
}

/// the classical lines, by their number in the audited list (all checked again Dec 2026: text, source, pinyin with
/// 一/不 tone changes; 是知也 reads zhì, 知 = 智 as in school editions)
const rwQuotes = <int, RwQuote>{
  1: RwQuote('千里之行，始于足下', 'qiān lǐ zhī xíng, shǐ yú zú xià', '《道德经》', (
    'Perjalanan seribu li dimulai dari langkah di bawah kakimu.',
    'A journey of a thousand li begins beneath your feet.',
    'การเดินทางนับพันลี้ เริ่มต้นจากก้าวใต้ฝ่าเท้า',
    'Hành trình ngàn dặm bắt đầu từ bước chân đầu tiên.',
  )),
  2: RwQuote('锲而不舍，金石可镂', 'qiè ér bù shě, jīn shí kě lòu', '《荀子·劝学》', (
    'Kalau terus memahat tanpa berhenti, logam dan batu pun bisa terukir.',
    'Keep carving without stopping, and even metal and stone can be engraved.',
    'หากสลักไม่หยุดมือ แม้โลหะและหินก็สลักได้',
    'Kiên trì khắc mãi không thôi, kim loại và đá cũng khắc được.',
  )),
  3: RwQuote('业精于勤，荒于嬉', 'yè jīng yú qín, huāng yú xī', '韩愈《进学解》', (
    'Keahlian menjadi tajam karena tekun, dan terbengkalai karena main-main.',
    'Skill is sharpened by diligence and wasted by idle play.',
    'ความชำนาญเกิดจากความขยัน และเสื่อมถอยเพราะมัวแต่เล่น',
    'Nghề tinh nhờ chăm chỉ, hoang phế vì ham chơi.',
  )),
  6: RwQuote('骐骥一跃，不能十步；驽马十驾，功在不舍', 'qí jì yí yuè, bù néng shí bù; nú mǎ shí jià, gōng zài bù shě', '《荀子·劝学》', (
    'Kuda terbaik pun, sekali melompat, tak sampai sepuluh langkah. Kuda lamban yang menarik kereta sepuluh hari tetap sampai jauh, karena ia tidak berhenti.',
    'A fine steed cannot cover ten paces in one leap; a slow horse that pulls for ten days gets far, because it does not stop.',
    'ม้าดีกระโดดครั้งเดียวก็ไปไม่ถึงสิบก้าว ม้าเชื่องช้าลากเกวียนสิบวันก็ไปได้ไกล เพราะไม่ยอมหยุด',
    'Ngựa hay nhảy một lần không quá mười bước; ngựa hèn kéo xe mười ngày vẫn đi xa, nhờ không bỏ dở.',
  )),
  7: RwQuote('读书百遍而义自见', 'dú shū bǎi biàn ér yì zì xiàn', '《三国志》裴松之注引《魏略》', (
    'Baca seratus kali, maknanya akan tampak sendiri.',
    'Read it a hundred times and the meaning will show itself.',
    'อ่านร้อยครั้ง ความหมายจะปรากฏออกมาเอง',
    'Đọc sách trăm lần, nghĩa tự hiện ra.',
  )),
  8: RwQuote('十年磨一剑', 'shí nián mó yí jiàn', '贾岛《剑客》', (
    'Sepuluh tahun mengasah satu pedang.',
    'Ten years to grind a single sword.',
    'สิบปีลับดาบเล่มเดียว',
    'Mười năm mài một thanh kiếm.',
  )),
  9: RwQuote('路曼曼其修远兮，吾将上下而求索', 'lù màn màn qí xiū yuǎn xī, wú jiāng shàng xià ér qiú suǒ', '屈原《离骚》', (
    'Jalan ini panjang dan jauh; aku akan terus mencari, ke atas dan ke bawah.',
    'The road is long and far; I will search high and low.',
    'หนทางยาวไกลยิ่งนัก ข้าจะแสวงหาทั้งเบื้องบนและเบื้องล่าง',
    'Đường xa thăm thẳm dằng dặc, ta sẽ lên xuống mà kiếm tìm.',
  )),
  10: RwQuote('天行健，君子以自强不息', 'tiān xíng jiàn, jūn zǐ yǐ zì qiáng bù xī', '《周易·乾·象传》', (
    'Langit bergerak dengan kuat tanpa henti; begitu pula orang yang berbudi terus menguatkan dirinya tanpa berhenti.',
    'Heaven moves with strength; so the noble person keeps strengthening themself without rest.',
    'ฟ้าเคลื่อนไปอย่างแข็งแกร่ง วิญญูชนจึงพากเพียรเสริมสร้างตนไม่หยุดยั้ง',
    'Trời vận hành mạnh mẽ; người quân tử noi theo mà tự cường không ngừng.',
  )),
  12: RwQuote('温故而知新，可以为师矣', 'wēn gù ér zhī xīn, kě yǐ wéi shī yǐ', '《论语·为政》', (
    'Orang yang mengulang yang lama lalu menemukan hal baru di dalamnya, layak menjadi guru.',
    'Whoever reviews the old and finds the new in it is fit to be a teacher.',
    'ผู้ที่ทบทวนสิ่งเก่าจนเข้าใจสิ่งใหม่ ย่อมเป็นครูได้',
    'Ôn cũ mà biết mới, có thể làm thầy được.',
  )),
  13: RwQuote('不积跬步，无以至千里', 'bù jī kuǐ bù, wú yǐ zhì qiān lǐ', '《荀子·劝学》', (
    'Tanpa mengumpulkan langkah-langkah kecil, tak akan sampai seribu li.',
    'Without piling up half-steps, you never reach a thousand li.',
    'ไม่สะสมทีละก้าวเล็ก ๆ ย่อมไปไม่ถึงพันลี้',
    'Không tích từng bước nhỏ thì chẳng thể đi tới nghìn dặm.',
  )),
  14: RwQuote('九层之台，起于累土', 'jiǔ céng zhī tái, qǐ yú lěi tǔ', '《道德经》', (
    'Menara sembilan tingkat berdiri dari tanah yang ditumpuk sedikit demi sedikit.',
    'A nine-storey terrace rises from heaped-up earth.',
    'หอเก้าชั้น เริ่มจากดินที่ทับถมขึ้นทีละน้อย',
    'Đài chín tầng khởi từ đất đắp dần.',
  )),
  15: RwQuote('博观而约取，厚积而薄发', 'bó guān ér yuē qǔ, hòu jī ér bó fā', '苏轼《稼说送张琥》', (
    'Lihat seluas-luasnya, ambil intinya; kumpulkan sebanyak-banyaknya, keluarkan dengan hemat.',
    'Read widely and take the essence; build up deeply and let it out with restraint.',
    'ดูให้กว้างแล้วเลือกเก็บแต่แก่น สั่งสมให้หนาแล้วค่อย ๆ ปล่อยออกมา',
    'Xem rộng mà chọn lấy tinh túy; tích lũy dày mà phát ra từ tốn.',
  )),
  17: RwQuote('声成文，谓之音', 'shēng chéng wén, wèi zhī yīn', '《礼记·乐记》', (
    'Bunyi yang tersusun menjadi pola, itulah yang disebut nada.',
    'When sounds form a pattern, that is called tone.',
    'เสียงที่เรียงร้อยเป็นแบบแผน เรียกว่าทำนอง',
    'Tiếng thành văn vẻ, gọi là âm.',
  )),
  18: RwQuote('兼听则明，偏信则暗', 'jiān tīng zé míng, piān xìn zé àn', '《资治通鉴》', (
    'Mendengar banyak pihak membuat pikiran jernih; hanya percaya satu pihak membuatnya gelap.',
    'Listen to all sides and you see clearly; trust only one and you are in the dark.',
    'ฟังหลายฝ่ายย่อมกระจ่าง เชื่อฝ่ายเดียวย่อมมืดบอด',
    'Nghe nhiều phía thì sáng suốt, tin một phía thì mù quáng.',
  )),
  19: RwQuote('言之无文，行而不远', 'yán zhī wú wén, xíng ér bù yuǎn', '《左传》', (
    'Kata-kata yang tidak tertata indah tidak akan sampai jauh.',
    'Words without grace do not travel far.',
    'ถ้อยคำที่ไร้ความงาม ย่อมไปได้ไม่ไกล',
    'Lời nói không văn vẻ thì chẳng đi được xa.',
  )),
  20: RwQuote('临渊羡鱼，不如退而结网', 'lín yuān xiàn yú, bù rú tuì ér jié wǎng', '《汉书》', (
    'Daripada berdiri di tepi kolam dan iri melihat ikan, lebih baik pulang dan menganyam jala.',
    'Rather than stand by the pool envying the fish, go home and weave a net.',
    'แทนที่จะยืนริมบึงอิจฉาปลา สู้กลับไปถักแหดีกว่า',
    'Đứng bên vực mà thèm cá, chẳng bằng lui về đan lưới.',
  )),
  21: RwQuote('学而时习之，不亦说乎', 'xué ér shí xí zhī, bú yì yuè hū', '《论语·学而》', (
    'Belajar lalu mengulanginya pada waktunya, bukankah itu menyenangkan?',
    'To learn and practise it at the right time — is that not a joy?',
    'เรียนแล้วหมั่นทบทวนอยู่เสมอ มิใช่เรื่องน่ายินดีหรือ',
    'Học mà thường ôn tập, chẳng phải vui sao?',
  )),
  22: RwQuote('工欲善其事，必先利其器', 'gōng yù shàn qí shì, bì xiān lì qí qì', '《论语·卫灵公》', (
    'Tukang yang ingin bekerja dengan baik harus lebih dulu menajamkan alatnya.',
    'A craftsman who wants to do good work must first sharpen his tools.',
    'ช่างที่อยากทำงานให้ดี ต้องลับเครื่องมือให้คมเสียก่อน',
    'Thợ muốn làm tốt việc, trước hết phải mài sắc công cụ.',
  )),
  23: RwQuote('知彼知己，百战不殆', 'zhī bǐ zhī jǐ, bǎi zhàn bú dài', '《孙子兵法·谋攻》', (
    'Kenali lawanmu dan kenali dirimu, maka seratus pertempuran pun tak membahayakanmu.',
    'Know the other side and know yourself, and a hundred battles will not put you in danger.',
    'รู้เขารู้เรา รบร้อยครั้งก็ไม่มีภัย',
    'Biết người biết ta, trăm trận không nguy.',
  )),
  24: RwQuote('玉不琢，不成器；人不学，不知道', 'yù bù zhuó, bù chéng qì; rén bù xué, bù zhī dào', '《礼记·学记》', (
    'Giok yang tidak diukir tak akan menjadi benda berharga; orang yang tidak belajar tak akan mengenal Jalan.',
    'Uncarved jade never becomes a vessel; a person who does not learn never knows the Way.',
    'หยกไม่เจียระไนย่อมไม่เป็นเครื่องใช้อันมีค่า คนไม่เรียนย่อมไม่รู้ทาง',
    'Ngọc không mài không thành đồ quý; người không học không biết đạo.',
  )),
  25: RwQuote('墙角数枝梅，凌寒独自开', 'qiáng jiǎo shù zhī méi, líng hán dú zì kāi', '王安石《梅花》', (
    'Beberapa tangkai plum di sudut tembok mekar sendirian, menantang dingin.',
    'A few sprigs of plum in the corner of the wall bloom alone against the cold.',
    'กิ่งเหมยไม่กี่กิ่งที่มุมกำแพง ผลิบานลำพังท่ามกลางความหนาว',
    'Góc tường mấy nhánh mai, một mình nở giữa giá rét.',
  )),
  26: RwQuote('会当凌绝顶，一览众山小', 'huì dāng líng jué dǐng, yì lǎn zhòng shān xiǎo', '杜甫《望岳》', (
    'Suatu hari aku pasti berdiri di puncak tertinggi, dan semua gunung lain tampak kecil.',
    'One day I will stand on the highest peak and see every other mountain small below.',
    'สักวันข้าจะขึ้นไปยืนบนยอดสูงสุด มองเห็นภูเขาทั้งหลายเล็กลง',
    'Ắt có ngày lên tới đỉnh cao, nhìn xuống thấy muôn núi nhỏ bé.',
  )),
  28: RwQuote('知之为知之，不知为不知，是知也', 'zhī zhī wéi zhī zhī, bù zhī wéi bù zhī, shì zhì yě', '《论语·为政》', (
    'Kalau tahu, katakan tahu; kalau tidak tahu, katakan tidak tahu. Itulah tahu yang sebenarnya.',
    "Say you know when you know, and say you don't when you don't — that is knowing.",
    'รู้ก็ว่ารู้ ไม่รู้ก็ว่าไม่รู้ นี่แหละคือความรู้',
    'Biết thì nói là biết, không biết thì nói là không biết, thế mới là biết.',
  )),
  29: RwQuote('不鸣则已，一鸣惊人', 'bù míng zé yǐ, yì míng jīng rén', '《史记·滑稽列传》', (
    'Kalau tidak berkicau ya sudah, tapi sekali berkicau, semua orang terkejut.',
    'It may stay silent, but when it sings, it astonishes everyone.',
    'ถ้าไม่ร้องก็แล้วไป แต่เมื่อร้องขึ้นมา ย่อมทำให้ทุกคนตะลึง',
    'Không kêu thì thôi, đã kêu thì khiến người kinh ngạc.',
  )),
  30: RwQuote('失之东隅，收之桑榆', 'shī zhī dōng yú, shōu zhī sāng yú', '《后汉书·冯异传》', (
    'Yang hilang saat matahari terbit, didapat kembali saat matahari terbenam.',
    'What is lost at sunrise is regained at sunset.',
    'สิ่งที่เสียไปยามตะวันขึ้น ย่อมได้คืนมายามตะวันตก',
    'Mất lúc sớm mai, được lại lúc chiều tà.',
  )),
  34: RwQuote('有备无患', 'yǒu bèi wú huàn', '《左传》', (
    'Kalau sudah bersiap, tak ada yang perlu dikhawatirkan.',
    'Be prepared, and there is nothing to fear.',
    'เตรียมพร้อมไว้ ย่อมไม่มีภัย',
    'Có phòng bị thì không lo hoạn nạn.',
  )),
  35: RwQuote('长风破浪会有时，直挂云帆济沧海', 'cháng fēng pò làng huì yǒu shí, zhí guà yún fān jì cāng hǎi', '李白《行路难》', (
    'Akan tiba saatnya angin kencang membelah ombak; kembangkan layar setinggi awan dan seberangi lautan.',
    "The day will come to ride the long wind through the waves; I'll raise my sail to the clouds and cross the sea.",
    'สักวันจะถึงเวลาลมแรงฝ่าคลื่น จะชักใบเรือสูงเสียดเมฆข้ามทะเลกว้าง',
    'Rồi sẽ có lúc cưỡi gió phá sóng, giương thẳng buồm mây vượt biển khơi.',
  )),
  // the donors' lines (outside the audited 36; checked against the classics, Dec 2026)
  101: RwQuote('德不孤，必有邻', 'dé bù gū, bì yǒu lín', '《论语·里仁》', (
    'Kebaikan tidak pernah sendirian; ia pasti punya tetangga.',
    'Virtue is never alone; it is sure to have neighbours.',
    'คุณธรรมไม่เคยโดดเดี่ยว ย่อมมีเพื่อนบ้านเสมอ',
    'Người có đức không cô độc, ắt có láng giềng.',
  )),
  102: RwQuote('二人同心，其利断金', 'èr rén tóng xīn, qí lì duàn jīn', '《周易·系辞上》', (
    'Dua orang yang sehati, ketajamannya bisa memotong logam.',
    'When two are of one heart, their edge can cut through metal.',
    'สองคนใจเดียวกัน คมแรงพอจะตัดโลหะได้',
    'Hai người đồng lòng, sắc bén chặt đứt kim loại.',
  )),
  103: RwQuote('投我以桃，报之以李', 'tóu wǒ yǐ táo, bào zhī yǐ lǐ', '《诗经·大雅·抑》', (
    'Kamu memberiku buah persik, kubalas dengan buah plum.',
    'You give me a peach; I give back a plum.',
    'ท่านมอบลูกท้อให้ข้า ข้าตอบแทนด้วยลูกพลัม',
    'Người tặng ta quả đào, ta đáp lại quả mận.',
  )),
  104: RwQuote('己欲立而立人，己欲达而达人', 'jǐ yù lì ér lì rén, jǐ yù dá ér dá rén', '《论语·雍也》', (
    'Kalau ingin berdiri tegak, bantu orang lain berdiri; kalau ingin sampai, bantu orang lain sampai.',
    'Wishing to stand, help others stand; wishing to arrive, help others arrive.',
    'อยากยืนหยัดได้ ก็ช่วยให้ผู้อื่นยืนได้ อยากไปถึง ก็ช่วยให้ผู้อื่นไปถึง',
    'Mình muốn đứng vững thì giúp người đứng vững; mình muốn thành đạt thì giúp người thành đạt.',
  )),
  105: RwQuote('道不远人', 'dào bù yuǎn rén', '《中庸》', (
    'Jalan itu tidak jauh dari manusia.',
    'The Way is not far from people.',
    'มรรคาไม่ได้อยู่ห่างไกลจากผู้คน',
    'Đạo không xa người.',
  )),
};

/// medals, titles and treasures, in the order the collection shows them
const rwDefs = <RwDef>[
  // ---- medals: Huhu in a costume, one for each
  RwDef(
    'start',
    RwKind.medal,
    '启程',
    'qǐchéng',
    ('Berangkat', 'Setting out', 'ออกเดินทาง', 'Lên đường'),
    ('Hari belajar pertamamu.', 'Your first day of practice.', 'วันแรกที่คุณฝึก', 'Ngày luyện tập đầu tiên của bạn.'),
    1,
  ),
  RwDef(
    'w100',
    RwKind.medal,
    '磨墨',
    'mómò',
    ('Menggosok tinta', 'Grinding ink', 'ฝนหมึก', 'Mài mực'),
    ('100 kata kokoh.', '100 solid words.', 'คำมั่นคง 100 คำ', '100 từ vững.'),
    13,
    need: 100,
  ),
  RwDef(
    'w500',
    RwKind.medal,
    '温故',
    'wēngù',
    ('Mengulang yang lama', 'Reviewing the old', 'ทบทวนของเก่า', 'Ôn cũ'),
    ('500 kata kokoh.', '500 solid words.', 'คำมั่นคง 500 คำ', '500 từ vững.'),
    12,
    need: 500,
  ),
  RwDef(
    'w1000',
    RwKind.medal,
    '九层台',
    'jiǔcéngtái',
    ('Menara sembilan tingkat', 'The nine-storey terrace', 'หอเก้าชั้น', 'Đài chín tầng'),
    ('1.000 kata kokoh.', '1,000 solid words.', 'คำมั่นคง 1,000 คำ', '1.000 từ vững.'),
    14,
    need: 1000,
  ),
  RwDef(
    'w2000',
    RwKind.medal,
    '博学',
    'bóxué',
    ('Berwawasan luas', 'Widely learned', 'รอบรู้', 'Học rộng'),
    ('2.000 kata kokoh.', '2,000 solid words.', 'คำมั่นคง 2,000 คำ', '2.000 từ vững.'),
    15,
    need: 2000,
  ),
  RwDef(
    'sim1',
    RwKind.medal,
    '寒梅',
    'hánméi',
    ('Plum musim dingin', 'Winter plum', 'เหมยหน้าหนาว', 'Mai trong giá rét'),
    (
      'Lulus simulasi HSK versi lengkap untuk pertama kali.',
      'Pass a full HSK simulation for the first time.',
      'ผ่านการจำลองสอบ HSK ฉบับเต็มครั้งแรก',
      'Lần đầu đỗ bài thi thử HSK bản đầy đủ.',
    ),
    25,
  ),
  RwDef(
    'sim10',
    RwKind.medal,
    '罗盘',
    'luópán',
    ('Kompas', 'The compass', 'เข็มทิศ', 'La bàn'),
    ('10 simulasi selesai.', '10 simulations finished.', 'ทำข้อสอบจำลองครบ 10 ครั้ง', 'Hoàn thành 10 bài thi thử.'),
    23,
    need: 10,
  ),
  RwDef(
    'sim90',
    RwKind.medal,
    '琢玉',
    'zhuóyù',
    ('Mengukir giok', 'Carving jade', 'เจียระไนหยก', 'Mài ngọc'),
    (
      'Nilai 90 % atau lebih di sebuah simulasi.',
      'Score 90 % or more in a simulation.',
      'ได้คะแนน 90 % ขึ้นไปในการสอบจำลอง',
      'Đạt 90 % trở lên trong một bài thi thử.',
    ),
    24,
  ),
  RwDef(
    'simTop',
    RwKind.medal,
    '登高',
    'dēnggāo',
    ('Mendaki tinggi', 'Climbing high', 'ขึ้นที่สูง', 'Lên cao'),
    (
      'Lulus simulasi HSK 6 versi lengkap.',
      'Pass a full HSK 6 simulation.',
      'ผ่านการจำลองสอบ HSK 6 ฉบับเต็ม',
      'Đỗ bài thi thử HSK 6 bản đầy đủ.',
    ),
    9,
  ),
  RwDef(
    'bt1',
    RwKind.medal,
    '一鸣',
    'yìmíng',
    ('Sekali berbunyi', 'One clear call', 'ร้องครั้งเดียว', 'Một tiếng vang'),
    ('Lulus 雷劫 pertamamu.', 'Pass your first 雷劫.', 'ผ่าน 雷劫 ครั้งแรก', 'Vượt 雷劫 lần đầu.'),
    29,
  ),
  RwDef(
    'hk80',
    RwKind.medal,
    '结网',
    'jiéwǎng',
    ('Menganyam jala', 'Weaving the net', 'ถักแห', 'Đan lưới'),
    (
      'Nilai 80 atau lebih di simulasi HSKK.',
      'Score 80 or more in an HSKK simulation.',
      'ได้ 80 คะแนนขึ้นไปในการจำลองสอบ HSKK',
      'Đạt 80 điểm trở lên trong bài thi thử HSKK.',
    ),
    20,
  ),
  RwDef(
    'spk50',
    RwKind.medal,
    '纸鹤',
    'zhǐhè',
    ('Bangau kertas', 'Paper crane', 'นกกระเรียนกระดาษ', 'Hạc giấy'),
    ('50 jawaban bicara.', '50 spoken answers.', 'ตอบด้วยการพูด 50 ครั้ง', '50 câu trả lời bằng lời nói.'),
    19,
    need: 50,
  ),
  RwDef(
    'gram20',
    RwKind.medal,
    '折扇',
    'zhéshàn',
    ('Kipas lipat', 'Folding fan', 'พัดพับ', 'Quạt xếp'),
    (
      '20 pola tata bahasa dikuasai.',
      '20 grammar patterns held.',
      'จำรูปแบบไวยากรณ์ได้มั่น 20 รูปแบบ',
      'Nắm vững 20 mẫu ngữ pháp.',
    ),
    21,
    need: 20,
  ),
  RwDef(
    'ear20',
    RwKind.medal,
    '古琴',
    'gǔqín',
    ('Kecapi kuno', 'The guqin', 'กู่ฉิน', 'Cổ cầm'),
    (
      '20 pasangan Telinga tajam lulus.',
      '20 Sharp Ear pairs passed.',
      'ผ่านคู่คำหูไว 20 คู่',
      'Vượt qua 20 cặp Tai thính.',
    ),
    17,
    need: 20,
  ),
  RwDef(
    'bct1',
    RwKind.medal,
    '云帆',
    'yúnfān',
    ('Layar ke awan', 'A sail to the clouds', 'ใบเรือเสียดเมฆ', 'Buồm mây'),
    (
      'Simulasi BCT pertamamu selesai.',
      'Finish your first BCT simulation.',
      'ทำข้อสอบจำลอง BCT ครั้งแรกเสร็จ',
      'Hoàn thành bài thi thử BCT đầu tiên.',
    ),
    35,
  ),
  RwDef(
    'backup1',
    RwKind.medal,
    '锦囊',
    'jǐnnáng',
    ('Kantong brokat', 'The brocade pouch', 'ถุงผ้าไหม', 'Túi gấm'),
    (
      'Membuat kode cadangan pertamamu.',
      'Make your first backup code.',
      'สร้างรหัสสำรองครั้งแรก',
      'Tạo mã sao lưu đầu tiên.',
    ),
    34,
  ),
  RwDef(
    'exam',
    RwKind.medal,
    '金榜',
    'jīnbǎng',
    ('Papan emas', 'The golden list', 'ป้ายทอง', 'Bảng vàng'),
    (
      'Lulus ujian HSK atau BCT sungguhan (hasil yang kamu catat).',
      'Pass a real HSK or BCT exam (the result you enter).',
      'สอบ HSK หรือ BCT จริงผ่าน (ผลที่คุณบันทึก)',
      'Đỗ kỳ thi HSK hoặc BCT thật (kết quả bạn nhập).',
    ),
    26,
  ),
  // ---- titles: words you can wear in the Soul Sea
  RwDef(
    'tingfeng',
    RwKind.title,
    '听风者',
    'tīngfēngzhě',
    ('Pendengar angin', 'Wind listener', 'ผู้ฟังสายลม', 'Người nghe gió'),
    (
      'Bagian dengar 90 atau lebih di 3 simulasi berturut-turut.',
      'Listening 90 or more in 3 simulations in a row.',
      'พาร์ตการฟัง 90 ขึ้นไปในการสอบจำลอง 3 ครั้งติดกัน',
      'Phần nghe đạt 90 trở lên trong 3 bài thi thử liên tiếp.',
    ),
    18,
  ),
  RwDef(
    'guomu',
    RwKind.title,
    '过目不忘',
    'guòmù bú wàng',
    ('Sekali lihat tak lupa', 'Never forgets a glance', 'เห็นครั้งเดียวไม่ลืม', 'Nhìn qua không quên'),
    (
      '100 kata kokoh yang tidak pernah salah sekali pun.',
      '100 solid words never once answered wrong.',
      'คำมั่นคง 100 คำที่ไม่เคยตอบผิดเลย',
      '100 từ vững chưa từng trả lời sai lần nào.',
    ),
    7,
    need: 100,
  ),
  RwDef(
    'jinshi',
    RwKind.title,
    '金石为开',
    'jīnshí wéi kāi',
    ('Batu pun terbuka', 'Even stone gives way', 'หินผายังเปิดทาง', 'Vàng đá cũng mở'),
    (
      'Lulus 雷劫 setelah pernah gagal di sana.',
      'Pass a 雷劫 you once failed.',
      'ผ่าน 雷劫 ที่เคยล้มเหลวมาก่อน',
      'Vượt qua 雷劫 từng thất bại trước đó.',
    ),
    30,
  ),
  RwDef(
    'bixia',
    RwKind.title,
    '笔下生花',
    'bǐxià shēng huā',
    ('Kuas yang berbunga', 'Flowers from the brush', 'พู่กันผลิดอก', 'Ngọn bút nở hoa'),
    (
      'Bagian menulis 90 atau lebih di 3 simulasi berturut-turut (HSK 3 ke atas).',
      'Writing 90 or more in 3 simulations in a row (HSK 3 and up).',
      'พาร์ตการเขียน 90 ขึ้นไปในการสอบจำลอง 3 ครั้งติดกัน (HSK 3 ขึ้นไป)',
      'Phần viết đạt 90 trở lên trong 3 bài thi thử liên tiếp (từ HSK 3).',
    ),
    22,
  ),
  // ---- the streak's treasures: only from a streak, nothing else gives them
  RwDef(
    'r7',
    RwKind.relic,
    '毛笔',
    'máobǐ',
    ('Kuas', 'The brush', 'พู่กัน', 'Bút lông'),
    (
      '7 hari kultivasi berturut-turut.',
      'A 7-day cultivation streak.',
      'บำเพ็ญต่อเนื่อง 7 วัน',
      'Tu luyện liên tục 7 ngày.',
    ),
    2,
    need: 7,
  ),
  RwDef(
    'r30',
    RwKind.relic,
    '宫灯',
    'gōngdēng',
    ('Lampion istana', 'The palace lantern', 'โคมวัง', 'Đèn cung đình'),
    (
      '30 hari kultivasi berturut-turut.',
      'A 30-day cultivation streak.',
      'บำเพ็ญต่อเนื่อง 30 วัน',
      'Tu luyện liên tục 30 ngày.',
    ),
    3,
    need: 30,
  ),
  RwDef(
    'r100',
    RwKind.relic,
    '七巧板',
    'qīqiǎobǎn',
    ('Tangram', 'The tangram', 'แทนแกรม', 'Trí uẩn'),
    (
      '100 hari kultivasi berturut-turut.',
      'A 100-day cultivation streak.',
      'บำเพ็ญต่อเนื่อง 100 วัน',
      'Tu luyện liên tục 100 ngày.',
    ),
    6,
    need: 100,
  ),
  RwDef(
    'r180',
    RwKind.relic,
    '青铜剑',
    'qīngtóngjiàn',
    ('Pedang perunggu', 'The bronze sword', 'ดาบสำริด', 'Kiếm đồng'),
    (
      '180 hari kultivasi berturut-turut.',
      'A 180-day cultivation streak.',
      'บำเพ็ญต่อเนื่อง 180 วัน',
      'Tu luyện liên tục 180 ngày.',
    ),
    8,
    need: 180,
  ),
  RwDef(
    'r365',
    RwKind.relic,
    '仙鹤',
    'xiānhè',
    ('Bangau abadi', 'The immortal crane', 'กระเรียนเซียน', 'Tiên hạc'),
    (
      '365 hari kultivasi berturut-turut.',
      'A 365-day cultivation streak.',
      'บำเพ็ญต่อเนื่อง 365 วัน',
      'Tu luyện liên tục 365 ngày.',
    ),
    10,
    need: 365,
  ),
];

/// the unit seals share one line
const rwSealQuote = 28;

/// 护法 (Josh, Dec 2026): a donor's badge and four titles, shown in their own part of the collection (not counted in
/// the rewards above). Before a donation they show as silhouettes with their names; any donation opens all five.
/// A thank-you (penghargaan): nothing in learning is locked behind them.
const rwPatronBadge = 'hufa';
const _dnCond = (
  'Didapat dengan donasi apa pun.',
  'Earned with any donation.',
  'ได้รับเมื่อบริจาคครั้งใดก็ได้',
  'Nhận được với bất kỳ khoản ủng hộ nào.',
);
const rwPatron = <RwDef>[
  RwDef(rwPatronBadge, RwKind.patron, '护法', 'hùfǎ', ('Pelindung', 'Guardian', 'ผู้พิทักษ์', 'Hộ pháp'), _dnCond, 101),
  RwDef(
    'pHufa',
    RwKind.patron,
    '护法',
    'hùfǎ',
    ('Pelindung Ajaran', 'Guardian of the Teaching', 'ผู้พิทักษ์คำสอน', 'Người hộ pháp'),
    _dnCond,
    102,
  ),
  RwDef(
    'pZongmen',
    RwKind.patron,
    '宗门恩人',
    'zōngmén ēnrén',
    ('Penyelamat Sekte', 'Saviour of the Sect', 'ผู้มีพระคุณของสำนัก', 'Ân nhân tông môn'),
    _dnCond,
    103,
  ),
  RwDef(
    'pJishi',
    RwKind.patron,
    '济世',
    'jìshì',
    ('Penyelamat Manusia', 'Saviour of Mankind', 'ผู้ช่วยเหลือมวลมนุษย์', 'Cứu thế'),
    _dnCond,
    104,
  ),
  RwDef(
    'pHudao',
    RwKind.patron,
    '护道者',
    'hùdàozhě',
    ('Penjaga Jalan', 'Keeper of the Way', 'ผู้พิทักษ์มรรคา', 'Người hộ đạo'),
    _dnCond,
    105,
  ),
];

final rwById = {for (final d in [...rwDefs, ...rwPatron]) d.id: d};
