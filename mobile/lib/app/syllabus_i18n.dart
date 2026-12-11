/// Four-language copy (id/en/th/vi) for the XueCi Syllabus & Curriculum Roadmap.
/// Keeps all learner-facing language warm, clear, and free of academic jargon or forbidden labels.
library;

import 'syllabus_content.dart';

class SyllabusCopy {
  final String lang;
  const SyllabusCopy(this.lang);

  String _t(String id, String en, String th, String vi) => switch (lang) {
    'en' => en,
    'th' => th,
    'vi' => vi,
    _ => id,
  };

  // Navigation & headers
  String get titleHsk => _t('Peta Silabus', 'Syllabus Map', 'แผนที่หลักสูตร', 'Lộ trình học');
  String get titleBct => _t('Kurikulum Bisnis', 'Business Path', 'หลักสูตรธุรกิจ', 'Lộ trình thương mại');
  String get mapBtn => _t('Peta Bab', 'Chapter Map', 'แผนที่บท', 'Bản đồ bài');
  String get backHome => _t('Beranda', 'Home', 'หน้าหลัก', 'Trang chủ');
  String get stage0Tab => _t('Tahap 0', 'Stage 0', 'ขั้น 0', 'Giai đoạn 0');
  String get realmJumpBtn => _t('Pindah level', 'Change level', 'เปลี่ยนระดับ', 'Đổi cấp');
  String get freePracticeHead => _t('Latihan Bebas & Kamus', 'Free Practice & Dictionary', 'ฝึกอิสระและพจนานุกรม', 'Luyện tự do & Từ điển');
  String get freePracticeSub => _t('Di luar jalur utama', 'Outside main path', 'นอกเส้นทางหลัก', 'Ngoài lộ trình chính');

  // Phase names (初期 · 中期 · 后期 · 圆满)
  String phaseName(int i) => switch (i) {
    0 => _t('Fase Awal · Pondasi', 'Early Phase · Core', 'ช่วงต้น · พื้นฐาน', 'Giai đoạn đầu · Nền tảng'),
    1 => _t('Fase Tengah · Pola', 'Mid Phase · Patterns', 'ช่วงกลาง · โครงสร้าง', 'Giai đoạn giữa · Mẫu câu'),
    2 => _t('Fase Lanjut · Lancar', 'Late Phase · Fluency', 'ช่วงปลาย · คล่องแคล่ว', 'Giai đoạn sau · Lưu loát'),
    _ => _t('Fase Sempurna · Siap Ujian', 'Peak Phase · Exam Ready', 'ช่วงสมบูรณ์ · พร้อมสอบ', 'Viên mãn · Sẵn sàng thi'),
  };

  String bctPhaseName(int i) => switch (i) {
    0 => _t('Dasar Kantor', 'Office Foundations', 'พื้นฐานออฟฟิศ', 'Cơ bản công sở'),
    1 => _t('Operasional & Jadwal', 'Operations & Schedules', 'งานปฏิบัติการและตาราง', 'Vận hành & Lịch trình'),
    2 => _t('Rapat & Proyek', 'Meetings & Projects', 'การประชุมและโปรเจกต์', 'Họp & Dự án'),
    _ => _t('Negosiasi & Strategi', 'Negotiation & Strategy', 'การเจรจาและกลยุทธ์', 'Đàm phán & Chiến lược'),
  };

  // Home Unified Card
  String get startBadge => _t('MULAI', 'START', 'เริ่ม', 'BẮT ĐẦU');
  String get stage0HomeTitle => _t('Fondasi Pra-HSK · 4 Pelajaran', 'Pre-HSK Foundation · 4 Lessons', 'พื้นฐานก่อน HSK · 4 บทเรียน', 'Nền tảng tiền HSK · 4 bài');
  String stage0Meta(int done, int total) => _t(
    '$done/$total selesai · Nada, Pinyin & Goresan · ~4 mnt',
    '$done/$total done · Tones, Pinyin & Strokes · ~4 min',
    'สำเร็จ $done/$total · เสียง พินอิน และขีด · ~4 นาที',
    'Xong $done/$total · Thanh điệu, Pinyin & Nét · ~4 phút',
  );
  String chapterMeta(int done, int newW, int revW, int mins) => _t(
    '$done/3 tuntas · $newW kata bab · $revW ulas · ~$mins mnt',
    '$done/3 done · $newW chapter words · $revW review · ~$mins min',
    'ผ่าน $done/3 · คำใหม่ $newW · ทบทวน $revW · ~$mins นาที',
    'Xong $done/3 · $newW từ bài · $revW ôn · ~$mins phút',
  );
  String bctMeta(int done, int dueW, int mins) => _t(
    '$done/3 tuntas · $dueW kata bisnis · ~$mins mnt',
    '$done/3 done · $dueW work words · ~$mins min',
    'ผ่าน $done/3 · คำธุรกิจ $dueW · ~$mins นาที',
    'Xong $done/3 · $dueW từ công việc · ~$mins phút',
  );

  // 1-Click Direct CTAs
  String ctaStage0(int n) => _t(
    'Mulai Pelajaran 0.$n · Fondasi',
    'Start Lesson 0.$n · Foundation',
    'เริ่มบท 0.$n · พื้นฐาน',
    'Bắt đầu Bài 0.$n · Nền tảng',
  );
  String ctaWords(String chTag, int newW, int revW) => revW > 0
      ? _t('Mulai: $newW Kata $chTag + $revW Ulasan', 'Start: $newW $chTag Words + $revW Review', 'เริ่ม: $newW คำ $chTag + ทบทวน $revW', 'Học: $newW từ $chTag + $revW ôn')
      : _t('Mulai: Kata Inti $chTag', 'Start: $chTag Core Words', 'เริ่ม: คำหลัก $chTag', 'Học: Từ cốt lõi $chTag');
  String ctaGrammar(String chTag) => _t(
    'Lanjut: Pola Kalimat $chTag',
    'Next: $chTag Patterns',
    'ต่อ: โครงสร้างประโยค $chTag',
    'Tiếp: Mẫu câu $chTag',
  );
  String ctaMission(String chTag) => _t(
    'Lanjut: Misi Dialog $chTag',
    'Next: $chTag Dialogue Mission',
    'ต่อ: ภารกิจบทสนทนา $chTag',
    'Tiếp: Nhiệm vụ hội thoại $chTag',
  );
  String ctaNextChapter(String nextTag) => _t(
    'Bab Tuntas · Buka $nextTag',
    'Chapter Done · Open $nextTag',
    'จบบทแล้ว · เปิด $nextTag',
    'Xong bài · Mở $nextTag',
  );
  String get ctaRealmExam => _t(
    'Semua Bab Siap · Ujian Ranah',
    'All Chapters Ready · Realm Exam',
    'พร้อมทุกบท · สอบเลื่อนขั้น',
    'Đủ bài · Thi lên cấp',
  );
  String get newbiePlacementHint => _t('Sudah punya dasar Mandarin?', 'Already know some Mandarin?', 'มีพื้นฐานจีนอยู่แล้ว?', 'Đã có nền tảng tiếng Trung?');
  String get newbiePlacementAction => _t('Tes Penempatan', 'Placement Test', 'สอบวัดระดับ', 'Kiểm tra xếp lớp');

  // Stage 0 Lessons
  String get stage0Header => _t('Bangun Pondasi Sebelum Kata Pertama', 'Build Your Base Before Word One', 'สร้างพื้นฐานก่อนเริ่มคำแรก', 'Xây nền vững trước từ đầu tiên');
  String get stage0Skip => _t('Lewati ke HSK 1', 'Skip to HSK 1', 'ข้ามไป HSK 1', 'Bỏ qua sang HSK 1');
  String get stage0SkippedToast => _t('Tahap 0 dilewati — mulai di HSK 1 Bab 1', 'Stage 0 skipped — starting at HSK 1 Ch. 1', 'ข้ามขั้น 0 แล้ว — เริ่มที่ HSK 1 บท 1', 'Đã bỏ qua Giai đoạn 0 — vào HSK 1 Bài 1');
  String get stage0CompleteToast => _t('Tahap 0 tuntas! HSK 1 Bab 1 kini terbuka.', 'Stage 0 complete! HSK 1 Ch. 1 is now open.', 'ผ่านขั้น 0 แล้ว! เปิด HSK 1 บท 1 เรียบร้อย', 'Xong Giai đoạn 0! Đã mở HSK 1 Bài 1.');

  (String title, String sub, String body, String qPrompt, List<String> opts, int ans) stage0Lesson(int idx) => switch (idx) {
    0 => (
      _t('4 Nada, Nada Netral & Bunyi Kritis', '4 Tones, Neutral Tone & Key Sounds', '4 เสียงวรรณยุกต์ เสียงเบา และพินอินสำคัญ', '4 thanh điệu, thanh nhẹ & âm dễ nhầm'),
      _t('Bedakan mā · má · mǎ · mà serta j/q/x vs zh/ch/sh', 'Hear mā · má · mǎ · mà plus j/q/x vs zh/ch/sh', 'แยก mā · má · mǎ · mà และ j/q/x กับ zh/ch/sh', 'Phân biệt mā · má · mǎ · mà và j/q/x với zh/ch/sh'),
      _t('Di Mandarin, perubahan nada mengubah arti kata sepenuhnya: mā (ibu), má (rami), mǎ (kuda), mà (memarahi). Nada 1 datar tinggi, Nada 2 naik tegas, Nada 3 turun rendah, Nada 4 jatuh cepat.',
         'In Mandarin, tone changes meaning completely: mā (mom), má (hemp), mǎ (horse), mà (scold). Tone 1 stays high-flat, Tone 2 rises cleanly, Tone 3 dips low, Tone 4 drops sharply.',
         'ในภาษาจีน เสียงวรรณยุกต์เปลี่ยนความหมายทันที: mā (แม่), má (ป่าน), mǎ (ม้า), mà (ดุ) เสียง 1 สูงเรียบ เสียง 2 ขึ้นชัด เสียง 3 ต่ำลึก เสียง 4 ตกเร็ว',
         'Trong tiếng Trung, thanh điệu đổi hoàn toàn nghĩa: mā (mẹ), má (gai), mǎ (ngựa), mà (mắng). Thanh 1 ngang cao, thanh 2 lên dứt khoát, thanh 3 xuống thấp, thanh 4 rơi nhanh.'),
      _t('Manakah arti dari "mǎ" (nada 3 turun rendah)?', 'Which meaning matches "mǎ" (low dipping 3rd tone)?', 'คำว่า "mǎ" (เสียง 3 ต่ำ) แปลว่าอะไร?', 'Từ "mǎ" (thanh 3 xuống thấp) nghĩa là gì?'),
      [_t('Kuda (马)', 'Horse (马)', 'ม้า (马)', 'Con ngựa (马)'), _t('Ibu (妈)', 'Mother (妈)', 'แม่ (妈)', 'Mẹ (妈)'), _t('Memarahi (骂)', 'Scold (骂)', 'ดุ (骂)', 'Mắng (骂)')],
      0,
    ),
    1 => (
      _t('Perubahan Nada Wajib', 'Essential Tone Changes', 'การเปลี่ยนเสียงวรรณยุกต์ที่ต้องรู้', 'Biến điệu bắt buộc'),
      _t('Aturan 3+3 (nǐ hǎo → ní hǎo), 不 (bù/bú), dan 一 (yī/yí/yì)', '3+3 rule (nǐ hǎo → ní hǎo), 不 (bù/bú), and 一 (yī/yí/yì)', 'กฎเสียง 3+3 (nǐ hǎo → ní hǎo), 不 และ 一', 'Quy tắc 3+3 (nǐ hǎo → ní hǎo), 不 và 一'),
      _t('Saat dua nada 3 bertemu, yang pertama dibaca seperti nada 2: 你好 diucapkan "ní hǎo". Kata 不 berubah jadi "bú" sebelum nada 4 (不是 bú shì). Kata 一 berubah jadi "yí" sebelum nada 4 (一个 yí gè) dan "yì" sebelum nada 1–3.',
         'When two 3rd tones meet, the first shifts to 2nd tone: 你好 sounds like "ní hǎo". 不 becomes "bú" before a 4th tone (不是 bú shì). 一 becomes "yí" before a 4th tone (一个 yí gè) and "yì" before tones 1–3.',
         'เมื่อเสียง 3 สองตัวติดกัน ตัวแรกจะอ่านเป็นเสียง 2: 你好 อ่านว่า "ní hǎo" ส่วน 不 เปลี่ยนเป็น bú หน้าเสียง 4 (不是 bú shì) และ 一 เปลี่ยนเป็น yí หน้าเสียง 4 (一个 yí gè)',
         'Khi hai thanh 3 đi liền nhau, chữ đầu đọc như thanh 2: 你好 đọc là "ní hǎo". 不 đổi thành bú trước thanh 4 (不是 bú shì). 一 đổi thành yí trước thanh 4 (一个 yí gè).'),
      _t('Bagaimana pengucapan alami "不是" (bukan)?', 'How is "不是" (is not) naturally pronounced?', '"不是" (ไม่ใช่) ออกเสียงตามธรรมชาติอย่างไร?', 'Cách phát âm tự nhiên của "不是" (không phải)?'),
      ['bú shì', 'bù shì', 'bǔ shì'],
      0,
    ),
    2 => (
      _t('Urutan Goresan & Cara Kerja Aksara', 'Stroke Order & How Characters Work', 'ลำดับขีดและโครงสร้างอักษรจีน', 'Thứ tự nét & cấu tạo chữ Hán'),
      _t('Arah tulis: kiri→kanan, atas→bawah + radikal petunjuk arti 木 · 水 · 口 · 人', 'Stroke order: left→right, top→bottom + meaning roots 木 · 水 · 口 · 人', 'ลำดับขีด ซ้าย→ขวา บน→ล่าง + หมวดความหมาย 木 · 水 · 口 · 人', 'Thứ tự nét trái→phải, trên→dưới + bộ thủ gợi nghĩa 木 · 水 · 口 · 人'),
      _t('Tulis dari atas ke bawah dan dari kiri ke kanan; garis mendatar dulu, baru garis tegak (十: garis mendatar 一 dulu, lalu garis tegak). Aksara Mandarin bukan gambar acak — sebagian besar tersusun dari komponen makna (radikal) + petunjuk bunyi. Misalnya radikal air (水, ditulis tiga titik di sisi kiri) muncul di 河 (sungai), 洗 (cuci), 海 (laut); radikal 口 (mulut) di 吃 (makan), 喝 (minum).',
         'Write top to bottom and left to right; the flat stroke before the upright one (十: the flat 一 first, then the upright stroke). Chinese characters are not random drawings — most combine a meaning component (radical) + sound clue. For example water (水, written as three dots on the left) appears in 河 (river), 洗 (wash), 海 (sea); 口 (mouth) appears in 吃 (eat), 喝 (drink).',
         'เขียนจากบนลงล่างและจากซ้ายไปขวา ขีดแนวนอนก่อนขีดแนวตั้ง (十: ขีดนอน 一 ก่อน แล้วจึงขีดตั้ง) อักษรจีนไม่ใช่ภาพวาดสุ่ม ส่วนใหญ่ประกอบด้วยส่วนความหมาย + ส่วนบอกเสียง เช่น หมวดน้ำ (水 เขียนเป็นสามจุดทางซ้าย) อยู่ใน 河 (แม่น้ำ) 洗 (ล้าง) 海 (ทะเล) และ 口 (ปาก) อยู่ใน 吃 (กิน) 喝 (ดื่ม)',
         'Viết từ trên xuống dưới, từ trái sang phải; nét ngang trước nét sổ (十: nét ngang 一 trước, rồi nét sổ). Chữ Hán không phải nét vẽ ngẫu nhiên — đa số ghép từ bộ gợi nghĩa + phần gợi âm. Ví dụ bộ nước (水, viết thành ba chấm bên trái) có trong 河 (sông), 洗 (rửa), 海 (biển); 口 (miệng) trong 吃 (ăn), 喝 (uống).'),
      _t('Radikal 口 (mulut) biasanya memberi petunjuk arti pada kata apa?', 'The radical 口 (mouth) commonly appears in which pair?', 'หมวด 口 (ปาก) มักพบในคำคู่ใด?', 'Bộ 口 (miệng) thường xuất hiện trong cặp từ nào?'),
      [_t('吃 (makan) & 喝 (minum)', '吃 (eat) & 喝 (drink)', '吃 (กิน) และ 喝 (ดื่ม)', '吃 (ăn) & 喝 (uống)'), _t('海 (laut) & 洗 (cuci)', '海 (sea) & 洗 (wash)', '海 (ทะเล) และ 洗 (ล้าง)', '海 (biển) & 洗 (rửa)'), _t('木 (kayu) & 林 (hutan)', '木 (wood) & 林 (forest)', '木 (ไม้) และ 林 (ป่า)', '木 (gỗ) & 林 (rừng)')],
      0,
    ),
    _ => (
      _t('3 Pola Kalimat Pertama & Jebakan Bahasa Ibu', 'First 3 Sentence Patterns & L1 Pitfalls', '3 โครงสร้างประโยคแรกและข้อควรระวัง', '3 mẫu câu đầu tiên & bẫy tiếng mẹ đẻ'),
      _t('Urutan S+V+O, kalimat 是, kalimat sifat tanpa 是, dan tanya 吗', 'S+V+O order, 是 sentences, adjectives without 是, and 吗 questions', 'ลำดับ S+V+O, ประโยค 是, คุณศัพท์ไม่ใช้ 是 และคำถาม 吗', 'Trật tự S+V+O, câu 是, tính từ không dùng 是 và câu hỏi 吗'),
      _t('Aturan emas pemula: (1) Pakai 是 hanya untuk kata benda (我是学生). (2) Kata sifat TIDAK memakai 是 — pakai 很 sebagai jembatan (我很好, bukan 我是很好). (3) Tambahkan 吗 di akhir kalimat untuk membentuk pertanyaan ya/tidak.',
         'Three golden starter rules: (1) Use 是 only to link nouns (我是学生). (2) Do NOT put 是 before adjectives — use 很 (我很好, never 我是很好). (3) Add 吗 at the end to form a yes/no question.',
         'กฎทอง 3 ข้อ: (1) ใช้ 是 เชื่อมคำนามเท่านั้น (我是学生) (2) ห้ามใส่ 是 หน้าคำคุณศัพท์ ให้ใช้ 很 แทน (我很好) (3) เติม 吗 ท้ายประโยคเพื่อทำเป็นคำถามใช่/ไม่ใช่',
         '3 quy tắc vàng: (1) Chỉ dùng 是 để nối danh từ (我是学生). (2) KHÔNG đặt 是 trước tính từ — dùng 很 (我很好). (3) Thêm 吗 cuối câu để tạo câu hỏi có/không.'),
      _t('Manakah kalimat Mandarin yang benar untuk "Saya sangat senang"?', 'Which Mandarin sentence correctly means "I am very happy"?', 'ประโยคใดถูกต้องสำหรับ "ฉันดีใจมาก"?', 'Câu nào đúng cho "Tôi rất vui"?'),
      ['我很高兴 (Wǒ hěn gāoxìng)', '我是很高兴 (Wǒ shì hěn gāoxìng)', '我高兴很 (Wǒ gāoxìng hěn)'],
      0,
    ),
  };

  // Path & Popover Copy
  String creditedBanner(int lv) => _t(
    'HSK $lv diakui lulus via penempatan — bebas dibuka kapan saja untuk ulasan.',
    'HSK $lv credited via placement — open any chapter anytime to review.',
    'ผ่าน HSK $lv จากการวัดระดับแล้ว — เปิดทบทวนบทใดก็ได้ทุกเมื่อ',
    'HSK $lv đã được công nhận qua xếp lớp — mở ôn bất kỳ bài nào lúc nào cũng được.',
  );
  String get reviewNodeTitle => _t('Ulangan hari ini', 'Today\'s review', 'ทบทวนวันนี้', 'Ôn tập hôm nay');
  String reviewNodeSub(int n) => _t('$n kata menunggu diulang hari ini. Ulang dulu supaya tidak lupa.', '$n words are waiting for review today. Review them first so they stay.', 'วันนี้มี $n คำรอทบทวน ทบทวนก่อนจะได้ไม่ลืม', 'Hôm nay có $n từ chờ ôn. Ôn trước để không quên.');
  String get reviewNodeCta => _t('Mulai Ulasan Singkat', 'Start Quick Review', 'เริ่มทบทวนสั้นๆ', 'Bắt đầu ôn nhanh');

  String get chestBadge => _t('Catatan budaya · Hadiah fase', 'Culture note · Phase gift', 'เกร็ดวัฒนธรรม · ของขวัญประจำช่วง', 'Ghi chú văn hóa · Quà giai đoạn');
  String get chestSaveCta => _t('Simpan Catatan Budaya', 'Keep Culture Note', 'เก็บเกร็ดวัฒนธรรม', 'Lưu ghi chú văn hóa');
  String get chestSavedToast => _t('Catatan budaya tersimpan!', 'Culture note saved!', 'บันทึกเกร็ดวัฒนธรรมแล้ว!', 'Đã lưu ghi chú văn hóa!');
  String get chestLockedToast => _t('Tuntaskan semua bab fase ini untuk membuka catatannya.', 'Finish this phase\'s chapters to open its note.', 'เรียนจบทุกบทในช่วงนี้เพื่อเปิดเกร็ดวัฒนธรรม', 'Hoàn thành các bài giai đoạn này để mở ghi chú.');

  String get crackLabel => _t('破 Uji Loncat', '破 Test-Out', '破 สอบข้ามบท', '破 Thi nhảy bài');
  String get crackUnlockedLabel => _t('Terbuka ✓', 'Unlocked ✓', 'ปลดล็อกแล้ว ✓', 'Đã mở ✓');
  String get lockedLabel => _t('Terkunci Ketat', 'Locked', 'ล็อกอยู่', 'Đang khóa');
  String lockedDesc(String prevTitle) => _t(
    'Tuntaskan 3 pilar di "$prevTitle" dulu. Kalau kamu sudah menguasai materinya, ambil uji loncat 破 di bab yang terbuka.',
    'Finish the 3 pillars in "$prevTitle" first. If you already know this, take the 破 test-out on the open chapter.',
    'ทำครบ 3 แกนหลักใน "$prevTitle" ก่อน ถ้ารู้เนื้อหานี้แล้ว ให้สอบข้ามบท 破 ที่บทที่เปิดอยู่',
    'Hoàn thành 3 trụ cột ở "$prevTitle" trước — hoặc thi nhảy bài nếu bạn đã vững phần này.',
  );

  // 3-Pillar Chapter Detail
  String pillarProgress(int done) => _t('Syarat buka bab berikutnya: $done/3 pilar wajib', 'Next chapter unlock: $done/3 core pillars', 'เงื่อนไขเปิดบทถัดไป: $done/3 แกนหลัก', 'Điều kiện mở bài sau: $done/3 trụ cột');
  String get pillar1Title => _t('1. Kosakata inti bab, 70% kuat', '1. Chapter core words, 70% strong', '1. คำศัพท์หลักของบท จำแม่น 70%', '1. Từ vựng cốt lõi, 70% đã vững');
  String get pillar2Title => _t('2. Pola Tata Bahasa Bab', '2. Chapter Grammar Patterns', '2. โครงสร้างไวยากรณ์ประจำบท', '2. Mẫu ngữ pháp trong bài');
  String get pillar3Title => _t('3. Misi Dialog Nyata', '3. Real Dialogue Mission', '3. ภารกิจบทสนทนาจริง', '3. Nhiệm vụ hội thoại thực tế');
  String get bonusStrokeTitle => _t('Bonus Penguat Tulis · Aksara Akar (Opsional)', 'Writing Boost · Root Characters (Optional)', 'เสริมการเขียน · อักษรรากสำคัญ (ไม่บังคับ)', 'Bổ trợ viết · Chữ gốc (Tùy chọn)');
  String bonusStrokeDesc(String chars) => _t(
    'Fokus latih goresan pada aksara paling produktif: $chars. Menguatkan skor Tulis di Lautan Jiwa tanpa mengganjal pembukaan bab.',
    'Focus stroke practice on high-yield root characters: $chars. Boosts your Writing score without blocking chapter unlock.',
    'เน้นฝึกเขียนเฉพาะอักษรรากที่ใช้บ่อย: $chars ช่วยเพิ่มคะแนนการเขียนโดยไม่ขวางการเปิดบทถัดไป',
    'Tập trung viết các chữ gốc năng suất cao: $chars. Tăng điểm Viết mà không chặn mở bài kế tiếp.',
  );
  String get tipL1Label => _t('Catatan Bahasa Ibu', 'Language Note', 'จุดระวังภาษาแม่', 'Lưu ý tiếng mẹ đẻ');
  String get rootFamilyLabel => _t('Keluarga Aksara', 'Character Family', 'ตระกูลอักษร', 'Họ chữ Hán');
  String get doneChip => _t('Tuntas ✓', 'Done ✓', 'ผ่านแล้ว ✓', 'Xong ✓');
  String get goAction => _t('Kerjakan', 'Practice', 'ฝึกเลย', 'Thực hành');
  String get markDoneAction => _t('Tandai Selesai', 'Mark Done', 'ทำเครื่องหมายผ่าน', 'Đánh dấu xong');
  String get openDetailAction => _t('Lihat 3 Pilar', 'View 3 Pillars', 'ดู 3 แกนหลัก', 'Xem 3 trụ cột');
  String get directStartAction => _t('Lanjut Langsung', 'Continue Now', 'เรียนต่อทันที', 'Học tiếp ngay');
  String get closeBtn => _t('Tutup', 'Close', 'ปิด', 'Đóng');

  // Test-Out & Realm Jump
  String testOutHeader(int step, int total) => _t('Uji Loncat Bab (破) · $step/$total', 'Chapter Test-Out (破) · $step/$total', 'สอบข้ามบท (破) · $step/$total', 'Thi nhảy bài (破) · $step/$total');
  String get testOutNeed => _t('Syarat lulus ≥ 80% untuk membuka bab ini.', 'Score ≥ 80% to unlock this chapter.', 'ต้องได้ ≥ 80% เพื่อปลดล็อกบทนี้', 'Đạt ≥ 80% để mở khóa bài này.');
  String testOutPass(int pct) => _t('Segel Terpecahkan! Lulus $pct%', 'Seal Broken! Passed $pct%', 'ทำลายผนึกสำเร็จ! ผ่าน $pct%', 'Phá ấn thành công! Đạt $pct%');
  String testOutFail(int pct) => _t('Belum Mencapai 80% ($pct%)', 'Under 80% ($pct%)', 'ยังไม่ถึง 80% ($pct%)', 'Chưa đạt 80% ($pct%)');
  String get testOutPassDesc => _t('Bab ini sekarang terbuka, dan kata intinya masuk ke ulangan harianmu.', 'This chapter is open now, and its core words join your daily review.', 'ปลดล็อกบทนี้แล้ว และคำหลักของบทจะอยู่ในการทบทวนประจำวัน', 'Bài này đã mở, và từ cốt lõi của bài sẽ vào phần ôn hằng ngày.');
  String get testOutFailDesc => _t('Bab tetap terkunci agar fondasimu kuat. Pelajari bab sebelumnya dulu ya.', 'Stays locked to keep your base solid. Finish the current chapter first.', 'ยังคงล็อกไว้เพื่อให้พื้นฐานแน่น เรียนบทก่อนหน้าให้มั่นคงก่อนนะ', 'Vẫn khóa để giữ nền vững. Hãy hoàn thành bài hiện tại trước.');
  String get testOutPromptMeaning => _t('Pilih arti yang tepat:', 'Pick the right meaning:', 'เลือกความหมายที่ถูกต้อง:', 'Chọn nghĩa đúng:');
  String get testOutPromptPinyin => _t('Pilih bacaan Pinyin yang tepat:', 'Pick the right Pinyin:', 'เลือกพินอินที่ถูกต้อง:', 'Chọn Pinyin đúng:');

  String get realmJumpTitle => _t('Tes pindah level', 'Change-level test', 'สอบเปลี่ยนระดับ', 'Thi đổi cấp');
  String get realmJumpDesc => _t(
    'Khusus jika kemampuan Mandarin-mu meningkat pesat di luar aplikasi. Tes adaptif ini akan menempatkan silabusmu langsung di level yang sesuai (jeda 14 hari sekali).',
    'For learners whose Mandarin grew fast outside the app. This adaptive test places your syllabus at the right level (14-day cooldown).',
    'สำหรับผู้ที่พัฒนาเร็วจากนอกแอป แบบทดสอบนี้จะวางหลักสูตรให้ตรงระดับทันที (เว้นระยะ 14 วัน)',
    'Dành cho người tiến bộ nhanh ngoài ứng dụng. Bài kiểm tra thích ứng đặt lộ trình đúng cấp ngay (chờ 14 ngày).',
  );
  String realmJumpWait(int days) => _t('Tersedia $days hari lagi', 'Available in $days days', 'ใช้ได้อีกครั้งในอีก $days วัน', 'Mở lại sau $days ngày');
  String get realmJumpGo => _t('Mulai tes pindah level', 'Start the change-level test', 'เริ่มสอบเปลี่ยนระดับ', 'Bắt đầu thi đổi cấp');
  String get realmExamGateHsk => _t('Ujian Ranah · 圆满', 'Realm Exam · 圆满', 'สอบเลื่อนขั้น · 圆满', 'Thi lên cấp · 圆满');
  String get realmExamGateBct => _t('Ujian Pangkat BCT', 'BCT Rank Exam', 'สอบเลื่อนตำแหน่ง BCT', 'Thi thăng bậc BCT');
  String get realmExamWaitDesc => _t(
    'Terbuka sendiri saat kamu sampai di 圆满 dan kata-katamu sudah kuat.',
    'Opens by itself once you reach 圆满 and your words hold.',
    'เปิดเองเมื่อคุณถึงช่วง 圆满 และจำคำได้แม่นแล้ว',
    'Tự mở khi bạn đạt 圆满 và các từ đã nhớ chắc.',
  );
  String get realmExamReadyDesc => _t(
    'Fondasi ranahmu sudah matang! Ikuti Ujian Ranah untuk resmi membuka silabus tingkat berikutnya.',
    'Your realm foundation is ready! Take the Realm Exam to unlock the next level syllabus.',
    'พื้นฐานระดับนี้พร้อมแล้ว! เข้าสอบเลื่อนขั้นเพื่อเปิดหลักสูตรระดับถัดไป',
    'Nền tảng cấp này đã vững! Thi lên cấp để mở lộ trình bậc tiếp theo.',
  );
  String get realmExamGo => _t('Masuk Ujian Ranah', 'Enter Realm Exam', 'เข้าสอบเลื่อนขั้น', 'Vào thi lên cấp');

  // Huhu Mascot Dialogue on Path
  String huhuStudyQuote(String chTitle, int left) => _t(
    'Bab "$chTitle" tinggal $left pilar wajib lagi! Selesaikan pelan-pelan supaya ingatan tetap kokoh.',
    '"$chTitle" only has $left core pillar(s) left! Keep a calm pace so memories hold.',
    'บท "$chTitle" เหลืออีกแค่ $left แกนหลักเท่านั้น! ค่อยๆ ไปให้ความจำแน่นนะ',
    'Bài "$chTitle" chỉ còn $left trụ cột nữa! Học đều tay để nhớ thật chắc nhé.',
  );
  String get huhuGateQuote => _t(
    'Merasa bab di balik gerbang ini sudah kamu kuasai? Ketuk batu retak 破 untuk Uji Loncat Bab!',
    'Already confident with the chapter ahead? Tap the cracked stone 破 to Test-Out!',
    'มั่นใจเนื้อหาหลังประตูนี้แล้วใช่ไหม? แตะหินร้าว 破 เพื่อสอบข้ามบทได้เลย!',
    'Đã vững bài phía sau cổng này? Chạm viên đá nứt 破 để thi nhảy bài ngay!',
  );

  // Soul Sea / BCT 5-Skill Card
  String get soulCardTitle => _t('Peta Silabus & 5 Keterampilan', 'Syllabus & 5-Skill Balance', 'หลักสูตรและสมดุล 5 ทักษะ', 'Lộ trình & Cân bằng 5 kỹ năng');
  String soulChaptersStat(int done, int total, String lvTag) => _t(
    '$lvTag · $done/$total bab tuntas',
    '$lvTag · $done/$total chapters mastered',
    '$lvTag · ผ่านแล้ว $done/$total บท',
    '$lvTag · Đạt $done/$total bài',
  );
  String skillName(int i) => switch (i) {
    0 => _t('Dengar · 听', 'Listen · 听', 'ฟัง · 听', 'Nghe · 听'),
    1 => _t('Bicara · 说', 'Speak · 说', 'พูด · 说', 'Nói · 说'),
    2 => _t('Baca · 读', 'Read · 读', 'อ่าน · 读', 'Đọc · 读'),
    3 => _t('Tulis · 写', 'Write · 写', 'เขียน · 写', 'Viết · 写'),
    _ => _t('Tata Bahasa · 语', 'Grammar · 语', 'ไวยากรณ์ · 语', 'Ngữ pháp · 语'),
  };


  // The hand scroll (Dec 2026)
  String chapterN(int n) => _t('Bab $n', 'Chapter $n', 'บทที่ $n', 'Bài $n');
  String moduleN(int n) => _t('Modul $n', 'Module $n', 'โมดูล $n', 'Mô-đun $n');
  String lessonN(int n) => _t('Pelajaran 0.$n', 'Lesson 0.$n', 'บทเรียน 0.$n', 'Bài 0.$n');
  String scrollSub(String lvTag, int done, int total) => _t(
    '$lvTag · $done/$total bab selesai',
    '$lvTag · $done/$total done',
    '$lvTag · เสร็จ $done/$total บท',
    '$lvTag · Xong $done/$total bài',
  );
  String get scrollHint => _t('Geser gulungan', 'Swipe the scroll', 'เลื่อนม้วนภาพ', 'Vuốt cuộn tranh');
  String scrollLabel(String lvTag) => _t(
    'Gulungan $lvTag. Geser ke kiri atau kanan untuk melihat semua bab.',
    '$lvTag scroll. Swipe left or right to see every chapter.',
    'ม้วนภาพ $lvTag เลื่อนซ้ายหรือขวาเพื่อดูทุกบท',
    'Cuộn tranh $lvTag. Vuốt trái hoặc phải để xem mọi bài.',
  );
  String phaseJump(String name) => _t('Ke $name', 'Go to $name', 'ไปที่ $name', 'Đến $name');
  String stateSealed() => _t('selesai', 'done', 'เสร็จแล้ว', 'đã xong');
  String stateActive() => _t('sedang dipelajari', 'in progress', 'กำลังเรียน', 'đang học');
  String stateTestOut() => _t('bisa diuji loncat', 'can be tested out', 'สอบข้ามได้', 'có thể thi nhảy');
  String stateLocked() => _t('terkunci', 'locked', 'ล็อกอยู่', 'đang khóa');
  String pillWords(int a, int b) => _t('Kata $a/$b kuat', 'Words $a/$b strong', 'คำ $a/$b แม่น', 'Từ $a/$b vững');
  String pillGrammar(int n, bool done) => done
      ? _t('Pola ✓', 'Patterns ✓', 'ไวยากรณ์ ✓', 'Mẫu câu ✓')
      : n > 0
      ? _t('Pola · $n', 'Patterns · $n', 'ไวยากรณ์ · $n', 'Mẫu câu · $n')
      : _t('Pola kalimat', 'Sentence patterns', 'โครงสร้างประโยค', 'Mẫu câu');
  String pillMission(bool done) => done ? _t('Misi ✓', 'Mission ✓', 'ภารกิจ ✓', 'Nhiệm vụ ✓') : _t('Misi belum', 'Mission to do', 'ยังไม่ทำภารกิจ', 'Chưa làm nhiệm vụ');
  /// a chapter with two dialogues, not both played yet
  String pillTalks(int n, int total) => _t('Misi $n/$total', 'Mission $n/$total', 'ภารกิจ $n/$total', 'Nhiệm vụ $n/$total');
  String get nextWords => _t('Lanjut: kata bab ini', 'Next: this chapter\'s words', 'ต่อไป: คำศัพท์บทนี้', 'Tiếp: từ của bài này');
  String get nextGrammar => _t('Lanjut: pola kalimatnya', 'Next: its sentence patterns', 'ต่อไป: โครงสร้างประโยค', 'Tiếp: mẫu câu của bài');
  String get nextMission => _t('Lanjut: misi bicara', 'Next: the speaking mission', 'ต่อไป: ภารกิจพูด', 'Tiếp: nhiệm vụ nói');
  String get againWords => _t('Ulangi kata bab ini', 'Practise these words again', 'ฝึกคำบทนี้อีกครั้ง', 'Ôn lại từ bài này');
  String get openLesson => _t('Buka pelajaran', 'Open the lesson', 'เปิดบทเรียน', 'Mở bài học');
  String get testOutGo => _t('Mulai uji loncat', 'Start the test-out', 'เริ่มสอบข้ามบท', 'Bắt đầu thi nhảy');
  String testOutNext(int n) => _t('Sudah bisa? Uji loncat bab $n', 'Know it already? Test out of chapter $n', 'รู้แล้ว? สอบข้ามบทที่ $n', 'Đã biết? Thi nhảy bài $n');
  String reviewLine(int n) => _t('$n kata menunggu diulang hari ini', '$n words waiting for review today', 'วันนี้มี $n คำรอทบทวน', 'Hôm nay $n từ chờ ôn');
  String get noteLabel => _t('Catatan budaya', 'Culture note', 'เกร็ดวัฒนธรรม', 'Ghi chú văn hóa');
  String get noteLocked => _t('Terbuka setelah fase ini tuntas', 'Opens when this phase is done', 'เปิดเมื่อจบช่วงนี้', 'Mở khi xong giai đoạn này');
  String get noteNew => _t('Siap dibaca', 'Ready to read', 'พร้อมอ่าน', 'Sẵn sàng đọc');
  String get gateHsk1 => _t('Gerbang HSK 1', 'Gate to HSK 1', 'ประตูสู่ HSK 1', 'Cổng vào HSK 1');
  String get huhuAsk => _t('Tanya Laoshi Huhu', 'Ask Laoshi Huhu', 'ถาม Laoshi Huhu', 'Hỏi Laoshi Huhu');
  String placeAt(String place) => _t('di $place', 'at the $place', 'ที่$place', 'ở $place');

  // Cultural gift notes per phase (0..3)
  (String title, String body) cultureGift(int level, int phase, {bool bct = false}) {
    final p = phase.clamp(0, 3);
    final extra = bct ? (level >= 2 ? bctBCulture : null) : hskCulture[level];
    if (extra != null) return (pickLang(extra[p].title, lang), pickLang(extra[p].body, lang));
    if (bct) {
      return switch (phase) {
        0 => (
          _t('Etika Kartu Nama (名片礼仪)', 'Business Card Etiquette (名片礼仪)', 'มารยาทการยื่นนามบัตร (名片礼仪)', 'Nghi thức trao danh thiếp (名片礼仪)'),
          _t('Saat menerima atau memberi kartu nama di Tiongkok, gunakan kedua tangan dengan tulisan menghadap penerima, lalu baca sejenak sebelum menyimpannya.',
             'Give and receive business cards with both hands facing the recipient, and take a moment to read it before putting it away.',
             'ยื่นและรับนามบัตรด้วยสองมือ หันด้านข้อความหาอีกฝ่าย และอ่านสักครู่ก่อนเก็บอย่างสุภาพ',
             'Trao và nhận danh thiếp bằng hai tay, hướng chữ về phía đối tác và đọc qua trước khi cất.'),
        ),
        1 => (
          _t('Sapaan Jabatan (称呼礼节)', 'Title-First Addressing (称呼礼节)', 'การเรียกชื่อตามตำแหน่ง (称呼礼节)', 'Xưng hô theo chức danh (称呼礼节)'),
          _t('Di kantor Tiongkok, menyebut marga diikuti jabatan (mis. 王经理 / 李总) jauh lebih sopan daripada memanggil nama depan langsung.',
             'In Chinese workplaces, surname + title (e.g. 王经理, 李总) is far more respectful than using a first name.',
             'ในที่ทำงานจีน การเรียกนามสกุลตามด้วยตำแหน่ง (เช่น 王经理, 李总) สุภาพกว่าการเรียกชื่อต้น',
             'Nơi công sở Trung Quốc, gọi họ kèm chức danh (vd. 王经理, 李总) lịch sự hơn gọi tên riêng.'),
        ),
        2 => (
          _t('Menjaga Muka di Rapat (留面子)', 'Saving Face in Meetings (留面子)', 'การรักษาหน้าในที่ประชุม (留面子)', 'Giữ thể diện trong cuộc họp (留面子)'),
          _t('Saat tidak setuju dalam rapat, gunakan kalimat halus seperti "我们再研究一下" (mari kita kaji lagi) ketimbang menolak mentah-mentah di depan umum.',
             'When disagreeing in a meeting, soften it with "我们再研究一下" (let\'s study this further) rather than a blunt public refusal.',
             'เมื่อเห็นต่างในที่ประชุม ใช้คำนุ่มนวลอย่าง "我们再研究一下" แทนการปฏิเสธตรงๆ ต่อหน้าทุกคน',
             'Khi bất đồng trong cuộc họp, hãy nói mềm như "我们再研究一下" thay vì bác bỏ thẳng trước đám đông.'),
        ),
        _ => (
          _t('Etika Jamuan Kerja (商务宴请)', 'Business Banquet Etiquette (商务宴请)', 'มารยาทงานเลี้ยงธุรกิจ (商务宴请)', 'Nghi thức tiệc tiếp khách (商务宴请)'),
          _t('Saat bersulang dengan senior atau klien, posisikan bibir gelasmu sedikit lebih rendah dari gelas mereka sebagai tanda hormat.',
             'When clinking glasses with seniors or clients, hold your glass rim slightly lower than theirs to show respect.',
             'เมื่อชนแก้วกับผู้ใหญ่หรือลูกค้า ให้วางขอบแก้วของคุณต่ำกว่าเล็กน้อยเพื่อแสดงความเคารพ',
             'Khi cụng ly với cấp trên hay khách hàng, đặt miệng ly thấp hơn một chút để tỏ lòng tôn trọng.'),
        ),
      };
    }
    return switch (phase) {
      0 => (
        _t('Isyarat Terima Kasih Teh (手指敲桌)', 'Tea Thank-You Tap (手指敲桌)', 'เคาะโต๊ะขอบคุณเมื่อรินชา (手指敲桌)', 'Gõ bàn cảm ơn khi rót trà (手指敲桌)'),
        _t('Saat orang lain menuangkan teh untukmu, ketuk meja dua kali dengan jari telunjuk & tengah sebagai ungkapan terima kasih yang sopan.',
           'When someone pours tea for you, gently tap two fingers on the table twice as a traditional thank-you gesture.',
           'เมื่อมีคนรินชาให้ ให้ใช้นิ้วชี้กับนิ้วกลางเคาะโต๊ะเบาๆ สองครั้งแทนคำขอบคุณอย่างสุภาพ',
           'Khi được rót trà, gõ nhẹ hai ngón tay lên bàn hai lần là cử chỉ cảm ơn truyền thống lịch sự.'),
      ),
      1 => (
        _t('Angka Keberuntungan 6 & 8 (吉祥数字)', 'Lucky Numbers 6 & 8 (吉祥数字)', 'เลขมงคล 6 และ 8 (吉祥数字)', 'Con số may mắn 6 & 8 (吉祥数字)'),
        _t('Angka 8 (bā) mirip bunyi 发 (makmur), sedangkan 6 (liù) melambangkan kelancaran (六六大顺). Karena itu nomor & tanggal dengan 6 dan 8 sangat disukai.',
           '8 (bā) echoes 发 (prosper), and 6 (liù) symbolizes smooth sailing (六六大顺) — making both favorites for dates and numbers.',
           'เลข 8 (bā) พ้องเสียงกับ 发 (รุ่งเรือง) ส่วนเลข 6 (liù) หมายถึงราบรื่น จึงนิยมมากในวันสำคัญและเบอร์โทร',
           'Số 8 (bā) gần âm 发 (phát đạt), số 6 (liù) tượng trưng thuận lợi (六六大顺) nên rất được ưa chuộng.'),
      ),
      2 => (
        _t('Seni Merendah Saat Dipuji (谦虚表达)', 'Modesty Under Praise (谦虚表达)', 'ความถ่อมตนเมื่อได้รับคำชม (谦虚表达)', 'Khiêm tốn khi được khen (谦虚表达)'),
        _t('Saat Mandarin-mu dipuji ("你的中文真好!"), balasan klasik yang hangat adalah "哪里哪里" (masih biasa saja) atau "还在学习" (masih terus belajar).',
           'When praised ("你的中文真好!"), a warm natural reply is "哪里哪里" (not at all) or "还在学习" (still learning).',
           'เมื่อมีคนชมภาษาจีนของคุณ คำตอบที่อบอุ่นและเป็นธรรมชาติคือ "哪里哪里" หรือ "还在学习"',
           'Khi được khen tiếng Trung giỏi, cách đáp tự nhiên ấm áp là "哪里哪里" hoặc "还在学习".'),
      ),
      _ => (
        _t('Makna "圆满" — Utuh & Matang', 'Meaning of "圆满" — Whole & Mature', 'ความหมายของ "圆满" — สมบูรณ์พร้อม', 'Ý nghĩa "圆满" — Tròn đầy viên mãn'),
        _t('Dalam budaya belajar Tionghoa, 圆满 bukan sekadar hafal cepat, melainkan penguasaan yang utuh antara telinga, lisan, aksara, dan rasa bahasa.',
           'In Chinese learning culture, 圆满 means rounded mastery — ear, speech, character, and sentence feel working together.',
           'ในวัฒนธรรมการเรียนจีน 圆满 ไม่ใช่แค่จำไว แต่คือความชำนาญครบด้านทั้งฟัง พูด อ่าน และสำนวน',
           'Trong văn hóa học tiếng Trung, 圆满 là sự chín muồi toàn diện giữa nghe, nói, chữ viết và cảm thức ngôn ngữ.'),
      ),
    };
  }
}
