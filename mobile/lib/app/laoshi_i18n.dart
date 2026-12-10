/// 4-language (id, en, th, vi) copy for Laoshi Huhu (老师), Huhu Chinese's offline cognitive & pedagogical guide.
/// Warm, plain, everyday teacher language grounded in educational psychology — never mentions AI.
library;

String lhText(String lang, String id, String en, String th, String vi) => switch (lang) {
  'en' => en,
  'th' => th,
  'vi' => vi,
  _ => id,
};

class LaoshiCopy {
  final String lang;
  const LaoshiCopy(this.lang);

  String _t(String id, String en, String th, String vi) => lhText(lang, id, en, th, vi);

  // ---- Brand & Navigation ----
  String get brand => _t('Laoshi Huhu', 'Huhu Laoshi', 'เหล่าซือหูหู่', 'Lão Sư Huhu');
  String get sealZh => '老师';
  String get homeHint => _t(
    'Ketuk Orb · Laoshi Huhu',
    'Tap Orb · Huhu Laoshi',
    'แตะวงกลม · เหล่าซือหูหู่',
    'Chạm Quả cầu · Lão Sư Huhu',
  );
  String get orbSemantics => _t(
    'Laoshi Huhu, pembimbing belajarmu',
    'Huhu Laoshi, your study guide',
    'เหล่าซือหูหู่ ผู้ช่วยวางแผนการเรียนของคุณ',
    'Lão Sư Huhu, người hướng dẫn học tập của bạn',
  );
  String get worldHsk => 'HSK';
  String get worldBct => 'BCT';
  String get bctSubTag => _t('Mandarin Kerja', 'Business Mandarin', 'ภาษาจีนธุรกิจ', 'Tiếng Trung công sở');

  // ---- Psychological Energy Check-In (清 · 平 · 倦) ----
  String get energyFresh => _t('Segar', 'Fresh', 'สดใส', 'Tươi tỉnh');
  String get energyNormal => _t('Biasa', 'Steady', 'ปกติ', 'Bình thường');
  String get energyTired => _t('Lelah', 'Tired', 'เหนื่อย', 'Mệt mỏi');
  String get energyLabel => _t('Energi hari ini', 'Energy today', 'พลังใจวันนี้', 'Năng lượng hôm nay');

  // ---- 4 Tactile Click-Click Seals (策 · 镜 · 字 · 秘) ----
  String get sealPlan => _t('Racikan', 'Plan', 'จัดชุด', 'Lộ trình');
  String get sealMirror => _t('Cermin', 'Mirror', 'กระจก', 'Gương soi');
  String get sealMemory => _t('Ingatan', 'Memory', 'ความจำ', 'Trí nhớ');
  String get sealScrolls => _t('Gulungan', 'Toolkit', 'คลังเครื่องมือ', 'Kho công cụ');

  // ---- Greetings ----
  String greetingForHour(int hour) {
    if (hour < 11) return _t('Selamat pagi', 'Good morning', 'สวัสดีตอนเช้า', 'Chào buổi sáng');
    if (hour < 15) return _t('Selamat siang', 'Good afternoon', 'สวัสดีตอนบ่าย', 'Chào buổi trưa');
    if (hour < 19) return _t('Selamat sore', 'Good evening', 'สวัสดีตอนเย็น', 'Chào buổi chiều');
    return _t('Selamat malam', 'Good night', 'ราตรีสวัสดิ์', 'Chào buổi tối');
  }

  // ---- Tab 0: Racikan (Plan & ROI) ----
  String minLabel(int m) => '$m′';
  String startCta(int m) => _t(
    'Mulai Racikan $m Menit',
    'Start $m-Min Plan',
    'เริ่มชุดฝึก $m นาที',
    'Bắt đầu lộ trình $m phút',
  );
  String startCalmCta(int m) => _t(
    'Pemanasan Tenang $m Menit',
    'Gentle $m-Min Warmup',
    'วอร์มเบาๆ $m นาที',
    'Khởi động nhẹ $m phút',
  );
  String get openStepCta => _t('Buka Langkah Ini', 'Open This Step', 'เปิดขั้นตอนนี้', 'Mở bước này');
  String get doneTag => _t('Selesai', 'Done', 'เสร็จแล้ว', 'Hoàn thành');
  String get newTag => _t('Baru', 'Try', 'ลอง', 'Mới');
  String milestoneArrow(String from, String to, int remain) => _t(
    '$from -> $to · $remain kata lagi',
    '$from -> $to · $remain words to go',
    '$from -> $to · อีก $remain คำ',
    '$from -> $to · còn $remain từ',
  );
  String bctMilestoneArrow(String rank, String nextRank, int need) => _t(
    '$rank -> $nextRank · $need kata kerja lagi',
    '$rank -> $nextRank · $need work words left',
    '$rank -> $nextRank · อีก $need คำธุรกิจ',
    '$rank -> $nextRank · còn $need từ công sở',
  );

  // ---- Verdicts (Psychologically Calibrated Plain Language) ----
  String verdictNewbieHsk() => _t(
    'Langkah pertama cukup ringan saja — tes singkat atau 5 kata awal sudah langsung menyalakan radar belajarmu.',
    'Start light — a quick placement check or 5 first words is plenty to wake up your memory map.',
    'เริ่มต้นเบาๆ ด้วยการวัดระดับสั้นๆ หรือ 5 คำแรก ก็เพียงพอแล้วสำหรับวันนี้',
    'Bắt đầu thật nhẹ nhàng — kiểm tra nhanh hoặc 5 từ đầu tiên là đủ cho hôm nay.',
  );
  String verdictNewbieBct() => _t(
    'Mari buka kosakata kerja BCT A paling sering dipakai di kantor — 3 menit pertama sudah terasa langsung di situasi nyata.',
    'Let us unlock core BCT A office words — your first 3 minutes map directly to real workplace talks.',
    'มาเริ่มจากคำศัพท์สำนักงาน BCT A ที่ใช้บ่อยที่สุด แค่ 3 นาทีแรกก็นำไปใช้จริงได้แล้ว',
    'Hãy bắt đầu với từ vựng công sở BCT A cốt lõi — chỉ 3 phút đầu là dùng được ngay.',
  );
  String verdictTired() => _t(
    'Saat sedang lelah, cukup jaga ritme tanpa memaksa. 3 menit kartu akrab tanpa kata baru sudah merawat ingatanmu.',
    'When energy is low, keep it effortless. 3 minutes of familiar words with zero new load protects what you built.',
    'วันที่เหนื่อย แค่รักษาจังหวะเบาๆ ก็พอ 3 นาทีกับคำที่คุ้นเคยโดยไม่เพิ่มคำใหม่ช่วยดูแลความจำได้แล้ว',
    'Hôm nay hơi mệt thì cứ giữ nhịp nhẹ nhàng. 3 phút ôn từ quen, không thêm từ mới là đủ giữ vững trí nhớ.',
  );
  String verdictComeback(int gapDays, int heldCount) => _t(
    'Selamat datang kembali — jeda $gapDays hari tidak menghapus $heldCount kata yang sudah kamu tanam. Sentuh 5 kartu akrab biar hangat lagi.',
    'Welcome back — a $gapDays-day pause did not erase the $heldCount words you built. Touch 5 familiar words to warm up gently.',
    'ยินดีต้อนรับกลับมา การพักไป $gapDays วันไม่ได้ลบ $heldCount คำที่คุณสร้างไว้ เริ่มอุ่นเครื่องเบาๆ สัก 5 คำนะ',
    'Chào mừng trở lại — nghỉ $gapDays ngày không làm mất $heldCount từ bạn đã tích lũy. Khởi động lại thật nhẹ nhàng nhé.',
  );
  String verdictFrustrated(int pct) => _t(
    'Skor $pct% bukan gagal — otakmu baru saja memilah kata mirip yang menipu. Pegang kartu akrab dulu supaya ritmemu pulih tenang.',
    '$pct% is not failure — your brain was sorting out tricky look-alikes. Let us start with easy familiar wins to restore flow.',
    'คะแนน $pct% ไม่ใช่ความล้มเหลว สมองกำลังแยกคำคล้ายที่ชวนสับสน มาเก็บชัยชนะเล็กๆ ให้มั่นใจก่อนนะ',
    'Điểm $pct% không phải thất bại — não bạn vừa phân tách những từ dễ nhầm. Ôn vài từ quen trước để lấy lại tự tin nhé.',
  );
  String verdictCliff(int tomorrowDue, int chunk) => _t(
    'Besok ada lonjakan $tomorrowDue kartu yang siap diulang. Cicil $chunk kartu ringan hari ini supaya besok belajarnya tetap santai.',
    'Tomorrow brings a wave of $tomorrowDue due reviews. Pre-clearing $chunk light ones today keeps tomorrow calm and easy.',
    'พรุ่งนี้จะมีรอบทบทวน $tomorrowDue คำ ลองแบ่งทบทวนเบาๆ วันนี้สัก $chunk คำเพื่อให้พรุ่งนี้สบายขึ้น',
    'Ngày mai có đợt ôn $tomorrowDue từ. Chia trước $chunk từ nhẹ hôm nay để ngày mai thật thong thả.',
  );
  String verdictExam(int daysLeft, int lv) => _t(
    '$daysLeft hari menuju target HSK $lv. Fokus ke kata yang hampir matang agar akurasimu stabil di atas 90%.',
    '$daysLeft days to your HSK $lv target. Locking in nearly solid words now keeps test recall steady above 90%.',
    'อีก $daysLeft วันจะถึงเป้าหมาย HSK $lv เน้นย้ำคำที่ใกล้แม่นเพื่อรักษาระดับความจำให้เกิน 90%',
    'Còn $daysLeft ngày tới mục tiêu HSK $lv. Khóa chặt nhóm từ sắp vững để giữ độ chính xác trên 90%.',
  );
  String verdictBreakthrough(int lv) => _t(
    'Fondasi HSK $lv sudah cukup matang untuk ujian naik tahap! Segarkan sedikit kata ragu sebelum membuka gerbang berikutnya.',
    'Your HSK $lv foundation is ready for the breakthrough trial! Brush up shaky words first, then step through cleanly.',
    'พื้นฐาน HSK $lv ของคุณพร้อมสำหรับด่านทดสอบแล้ว ทบทวนคำที่ยังลังเลอีกนิดก่อนข้ามขั้นได้เลย',
    'Nền tảng HSK $lv của bạn đã sẵn sàng vượt ải! Ôn nhanh vài từ còn lưỡng lự rồi bứt phá nhé.',
  );
  String verdictSoulBridge(String title, int score) => _t(
    'Fokus pilihanmu: $title ($score%). Ini racikan praktis paling pas agar progresmu seimbang.',
    'Your chosen focus: $title ($score%). Here is the sharpest practical mix to strengthen it today.',
    'จุดเน้นที่คุณเลือก: $title ($score%) นี่คือชุดฝึกที่ตรงจุดที่สุดสำหรับวันนี้',
    'Trọng tâm bạn chọn: $title ($score%). Đây là lộ trình thực tế nhất để củng cố ngay hôm nay.',
  );
  String verdictSteadyHsk(int streak, String weakAxis, int weakPct) => _t(
    streak >= 3
        ? 'Ritme $streak hari sudah mantap. Hari ini paling efektif menyentuh $weakAxis ($weakPct%) agar kemampuanmu naik merata.'
        : 'Ritmemu mulai rapi. Sentuhan singkat di $weakAxis ($weakPct%) hari ini memberi lompatan ingat paling besar.',
    streak >= 3
        ? 'Your $streak-day rhythm is steady. Lifting $weakAxis ($weakPct%) today gives the highest memory return per minute.'
        : 'Your pace is taking shape. Focusing briefly on $weakAxis ($weakPct%) today brings your skills into balance.',
    streak >= 3
        ? 'ความต่อเนื่อง $streak วันกำลังดี วันนี้เน้นเสริมด้าน $weakAxis ($weakPct%) จะได้ผลคุ้มค่าที่สุด'
        : 'จังหวะการเรียนเริ่มลงตัวแล้ว เสริมด้าน $weakAxis ($weakPct%) เล็กน้อยวันนี้ช่วยให้สมดุลขึ้นมาก',
    streak >= 3
        ? 'Nhịp $streak ngày đang rất đều. Hôm nay chạm nhẹ vào $weakAxis ($weakPct%) sẽ tăng hiệu quả cao nhất.'
        : 'Nhịp học đang vào guồng. Dành ít phút cho $weakAxis ($weakPct%) hôm nay giúp các kỹ năng cân bằng hơn.',
  );
  String verdictBctWaitExam(String book) => _t(
    'Kosakata BCT $book sudah cukup matang untuk naik pangkat! Coba simulasi BCT $book satu putaran agar resmi terbuka.',
    'Your BCT $book vocabulary is ready for promotion! Sit a BCT $book mock round to unlock the next rank.',
    'คำศัพท์ BCT $book พร้อมเลื่อนขั้นแล้ว ลองทำข้อสอบจำลอง BCT $book หนึ่งรอบเพื่อปลดล็อกระดับถัดไป',
    'Từ vựng BCT $book đã đủ độ chín để thăng cấp! Thử một lượt mô phỏng BCT $book để mở bậc mới nhé.',
  );
  String verdictBctSteady(String strongTitle, int strongPct, String weakTitle, int weakPct) => _t(
    '$strongTitle sudah $strongPct% kokoh. Selipkan $weakTitle ($weakPct%) hari ini agar kesiapan kerjamu makin utuh.',
    '$strongTitle is solid at $strongPct%. Mix in $weakTitle ($weakPct%) today to round out your workplace Mandarin.',
    'หมวด $strongTitle แม่นยำถึง $strongPct% แล้ว เติมหมวด $weakTitle ($weakPct%) วันนี้เพื่อให้พร้อมทำงานครบด้าน',
    'Mảng $strongTitle đã vững $strongPct%. Bổ sung thêm $weakTitle ($weakPct%) hôm nay để tiếng Trung công sở toàn diện hơn.',
  );

  // ---- Step Titles & Details ----
  String stepDueTitle(int n) =>
      _t('Ulangi $n Kata Prioritas FSRS', 'Review $n FSRS Priority Words', 'ทบทวนคำเร่งด่วน FSRS $n คำ', 'Ôn $n từ ưu tiên FSRS');
  String get stepDueSub => _t(
    'Dipilih sebelum kurva ingat turun di bawah 90%',
    'Scheduled right before recall drops below 90%',
    'คัดคำที่กำลังจะลืมก่อนความจำลดต่ำกว่า 90%',
    'Chọn lọc đúng lúc trí nhớ chuẩn bị giảm dưới 90%',
  );
  String stepPreemptTitle(int n) =>
      _t('Cicil $n Kartu Besok', 'Pre-Clear $n Tomorrow Cards', 'ทยอยเก็บคำพรุ่งนี้ล่วงหน้า $n คำ', 'Ôn trước $n từ ngày mai');
  String stepPreemptSub(int tomorrowDue) => _t(
    'Meratakan lonjakan $tomorrowDue ulasan besok agar tetap ringan',
    'Smooths tomorrow’s $tomorrowDue-card spike into calm bites',
    'ลดความหนาแน่นของรอบพรุ่งนี้ ($tomorrowDue คำ) ให้เบาลง',
    'San phẳng đỉnh ôn $tomorrowDue từ ngày mai cho nhẹ đầu',
  );
  String stepCalmTitle(int n) =>
      _t('Sapa $n Kartu Paling Akrab', 'Warm Up with $n Familiar Words', 'ทักทายคำคุ้นเคย $n คำ', 'Ôn nhẹ $n từ quen thuộc');
  String get stepCalmSub => _t(
    'Tanpa kata baru · menjaga ritme tanpa beban',
    'Zero new words · easy wins to keep momentum',
    'ไม่เพิ่มคำใหม่ · เก็บความมั่นใจแบบสบายๆ',
    'Không thêm từ mới · giữ nhịp nhẹ nhàng không áp lực',
  );
  String stepLeechTitle(int n) =>
      _t('Bedah $n Tantangan Ingatan', 'Unlock $n Tricky Words', 'เจาะลึกคำจำยาก $n คำ', 'Gỡ nút thắt $n từ khó nhớ');
  String get stepLeechSub => _t(
    'Kata mirip yang paling sering bikin ragu belakangan',
    'Your trickiest recent words in a focused mini drill',
    'รวมคำคล้ายที่สับสนบ่อยมาฝึกแยกให้ชัดเจน',
    'Luyện riêng những cặp từ dễ nhầm nhất gần đây',
  );
  String get stepEarTitle => _t('Telinga Tajam: Bunyi Mirip', 'Sharp Ear: Similar Sounds', 'หูไว: แยกเสียงคล้าย', 'Tai thính: Âm gần giống');
  String stepEarSub(int pairs) => _t(
    '$pairs pasang bunyi & nada siap dilatih sadar',
    '$pairs sound & tone pairs ready for crisp practice',
    '$pairs คู่เสียงและวรรณยุกต์ที่รอฝึกแยกแยะ',
    '$pairs cặp thanh điệu & phụ âm sẵn sàng luyện nghe',
  );
  String stepGrammarTitle(int lv) =>
      _t('Pola Kalimat HSK $lv', 'HSK $lv Grammar Patterns', 'ไวยากรณ์ HSK $lv', 'Ngữ pháp HSK $lv');
  String get stepGrammarSub =>
      _t('Susun contoh praktis agar hafalan aktif dipakai', 'Turn passive words into real sentence structure', 'นำคำศัพท์มาประกอบเป็นประโยคใช้งานจริง', 'Biến từ vựng thành câu hoàn chỉnh');
  String get stepDailyTalkTitle =>
      _t('Percakapan Harian Offline', 'Offline Daily Conversation', 'บทสนทนาประจำวันออฟไลน์', 'Hội thoại hằng ngày ngoại tuyến');
  String get stepDailyTalkSub => _t(
    '1 situasi nyata 4 babak tanpa koneksi',
    '4 natural turns in a real-life Mandarin scene',
    'สถานการณ์จริง 4 รอบแบบไม่ต้องต่อเน็ต',
    'Tình huống thực tế 4 lượt hoàn toàn ngoại tuyến',
  );
  String get stepShadowHskTitle => _t('Shadowing Kalimat HSK', 'HSK Sentence Shadowing', 'ฝึกพูดตามประโยค HSK', 'Đọc đuổi theo câu HSK');
  String get stepShadowHskSub => _t(
    'Tirukan intonasi alami penutur asli',
    'Match natural Mandarin rhythm & tone flow',
    'เลียนเสียงและจังหวะการพูดอย่างเป็นธรรมชาติ',
    'Bắt nhịp ngữ điệu tiếng Trung tự nhiên',
  );
  String get stepBtTitle => _t('Ujian Naik Tahap (突破)', 'Breakthrough Trial (突破)', 'บททดสอบเลื่อนขั้น (突破)', 'Thử thách thăng bậc (突破)');
  String get stepBtSub => _t(
    'Semua syarat dasar sudah siap — ayo buka gerbang baru',
    'Your level foundation is solid — test and advance',
    'พื้นฐานครบแล้ว มาทดสอบเพื่อเปิดบทถัดไป',
    'Nền tảng đã vững — kiểm tra để mở chặng mới',
  );
  String get stepPlacementTitle => _t('Tes Penempatan Cepat', 'Quick Placement Check', 'วัดระดับเริ่มต้น', 'Kiểm tra xếp lớp nhanh');
  String get stepPlacementSub => _t(
    '2 menit memetakan titik start HSK paling pas',
    '2 minutes to calibrate your true starting HSK level',
    'ใช้เวลา 2 นาทีเพื่อวางจุดเริ่มต้นที่พอดีกับคุณ',
    '2 phút xác định đúng trình độ HSK khởi điểm',
  );
  String get stepFirstCardsTitle => _t('5 Kartu Pertama HSK 1', 'First 5 HSK 1 Words', '5 คำแรกของ HSK 1', '5 từ đầu tiên HSK 1');
  String get stepFirstCardsSub =>
      _t('Kenali bunyi, nada, dan bentuk dasarnya', 'Hear each tone and see the stroke shape clearly', 'ฟังเสียง วรรณยุกต์ และจำรูปอักษรจีนพื้นฐาน', 'Nghe thanh điệu và làm quen mặt chữ cơ bản');

  // BCT steps
  String stepBctReviewTitle(int n, String book) =>
      _t('Ulangi $n Kosakata BCT $book', 'Review $n BCT $book Words', 'ทบทวนคำศัพท์ BCT $book ($n คำ)', 'Ôn $n từ vựng BCT $book');
  String get stepBctReviewSub =>
      _t('Istilah kerja yang jadwal FSRS-nya siap diulang', 'Workplace terms ready before recall fades', 'คำศัพท์ทำงานที่ถึงรอบทบทวนพอดี', 'Thuật ngữ công việc đúng hạn ôn FSRS');
  String stepBctTopicTitle(String topicName) =>
      _t('Fokus Kantor: $topicName', 'Office Topic: $topicName', 'หัวข้องาน: $topicName', 'Chủ đề công sở: $topicName');
  String get stepBctTopicSub => _t(
    'Perkuat topik kerja terlemah lewat kartu target',
    'Strengthen your lowest workplace pillar step by step',
    'เสริมหมวดงานที่ยังน้อยให้สมดุลขึ้นทีละขั้น',
    'Củng cố mảng từ công việc yếu nhất từng bước',
  );
  String get stepBctTalkTitle => _t('Simulasi Bicara BCT', 'BCT Client Roleplay', 'ฝึกคุยธุรกิจ BCT', 'Thực hành nói BCT');
  String get stepBctTalkSub => _t(
    'Latih respons cepat rapat, negosiasi & komplain',
    'Handle real meetings, quotes & client requests',
    'ซ้อมโต้ตอบการประชุม ต่อรอง และดูแลลูกค้า',
    'Luyện phản xạ họp, đàm phán & xử lý khách hàng',
  );
  String get stepShadowBctTitle => _t('Shadowing Kalimat BCT', 'BCT Sentence Shadowing', 'ฝึกพูดตามประโยค BCT', 'Đọc đuổi câu BCT');
  String get stepShadowBctSub => _t(
    '10 kalimat kantor siap ucap dengan lugas',
    'Speak 10 real workplace sentences cleanly',
    'ฝึกออกเสียงประโยคสำนักงานจริง 10 ประโยค',
    'Nói trôi chảy 10 câu giao tiếp văn phòng',
  );
  String stepBctMockTitle(String book) =>
      _t('Simulasi Ujian BCT $book', 'BCT $book Mock Test', 'ข้อสอบจำลอง BCT $book', 'Thi thử BCT $book');
  String get stepBctMockSub => _t(
    'Kunci pangkat berikutnya dengan 1 putaran latihan',
    'Complete 1 mock round to unlock your next rank',
    'ทำข้อสอบจำลอง 1 รอบเพื่อเปิดระดับถัดไป',
    'Hoàn thành 1 lượt thi thử để mở bậc mới',
  );

  // ---- Tab 1: Cermin (5-Axis Radar & 7-Day Weather) ----
  String get subRadar => _t('5 Pilar', '5 Pillars', '5 ด้าน', '5 Trụ cột');
  String get subWeather => _t('7 Hari', '7 Days', '7 วัน', '7 Ngày');
  String get axisRecall => _t('Ingat', 'Recall', 'ความจำ', 'Nhớ lâu');
  String get axisListen => _t('Dengar', 'Listen', 'การฟัง', 'Nghe');
  String get axisMeaning => _t('Arti', 'Meaning', 'ความหมาย', 'Nghĩa');
  String get axisGrammar => _t('Bahasa', 'Grammar', 'ไวยากรณ์', 'Ngữ pháp');
  String get axisActive => _t('Aktif', 'Active', 'สม่ำเสมอ', 'Tích cực');

  String get bctAxisMeeting => _t('Rapat', 'Meetings', 'ประชุม', 'Họp hành');
  String get bctAxisEmail => _t('Surel', 'Writing', 'อีเมล/เอกสาร', 'Thư tín');
  String get bctAxisLogistics => _t('Logistik', 'Logistics', 'โลจิสติกส์', 'Logistics');
  String get bctAxisContract => _t('Kontrak', 'Finance', 'สัญญา/การเงิน', 'Hợp đồng');
  String get bctAxisSpeak => _t('Bicara', 'Speaking', 'พูดคุยงาน', 'Giao tiếp');

  String get openSoulStats => _t(
    'Buka Lautan Jiwa & Statistik',
    'Open Soul Sea & Statistics',
    'เปิดทะเลจิตและสถิติ',
    'Mở Thức Hải & Thống kê',
  );
  String get openBctStats => _t('Buka Lautan Niaga', 'Open Trade Sea', 'เปิดทะเลธุรกิจ', 'Mở Thương Hải');
  String get askLaoshiFromSoul => _t(
    'Minta Saran Laoshi Huhu',
    'Ask Huhu Laoshi Plan',
    'ขอแผนฝึกจากเหล่าซือหูหู่',
    'Nhờ Lão Sư Huhu gợi ý',
  );

  // ---- Root-Cause Forensics ----
  String get fxFreshHeadline => _t('Radar mulai mencatat pola belajarmu', 'Memory map warming up', 'กำลังเก็บข้อมูลจังหวะการเรียน', 'Bản đồ trí nhớ đang khởi động');
  String get fxFreshDetail => _t(
    'Setelah ~10 soal, Laoshi akan mendeteksi penyebab selip (nada, bunyi mirip, atau bentuk huruf).',
    'After ~10 answers, your error root cause (tones, initials, or look-alikes) appears automatically.',
    'หลังตอบครบราว 10 ข้อ ระบบจะวิเคราะห์สาเหตุจุดพลาดให้อัตโนมัติ',
    'Sau khoảng 10 câu, hệ thống sẽ chỉ rõ nguyên nhân dễ nhầm.',
  );
  String fxToneHeadline(String pair) =>
      _t('Akar selip: Nada mirip ($pair)', 'Root cause: Similar tones ($pair)', 'จุดพลาดหลัก: วรรณยุกต์คล้าย ($pair)', 'Nguyên nhân chính: Thanh điệu gần giống ($pair)');
  String get fxToneDetail => _t(
    'Huruf dan artinya sering dikenali, tapi nada suara masih tertukar saat mendengar cepat.',
    'You recognize the word meaning well — only rapid tone contours swap in fast audio.',
    'จำคำและความหมายได้แล้ว แต่มักสลับเสียงวรรณยุกต์เมื่อฟังเร็วๆ',
    'Nhận mặt chữ tốt nhưng dễ nhầm thanh điệu khi nghe nhanh.',
  );
  String fxInitialHeadline(String pair) => _t(
    'Akar selip: Konsonan depan ($pair)',
    'Root cause: Initial sound ($pair)',
    'จุดพลาดหลัก: พยัญชนะต้นคล้าย ($pair)',
    'Nguyên nhân chính: Âm đầu gần giống ($pair)',
  );
  String get fxInitialDetail => _t(
    'Bunyi desis lidah (zh/z, ch/c, sh/s, q/c) tertukar — 2 menit Telinga Tajam sangat membantu.',
    'Retroflex & flat initials (zh/z, sh/s, q/x) are swapping — a quick Sharp Ear drill fixes this fast.',
    'เสียงพยัญชนะต้นกลุ่มใกล้กันสลับกัน — ฝึกหูไว 2 นาทีจะเห็นผลชัด',
    'Phụ âm đầu nhóm gần giống đang lẫn — luyện Tai thính 2 phút sẽ rõ ngay.',
  );
  String fxFinalHeadline(String pair) => _t(
    'Akar selip: Akhiran -n / -ng ($pair)',
    'Root cause: Nasal ending ($pair)',
    'จุดพลาดหลัก: เสียงสะกด -n/-ng ($pair)',
    'Nguyên nhân chính: Vần mũi -n/-ng ($pair)',
  );
  String get fxFinalDetail => _t(
    'Rima akhir (-n vs -ng atau iu/ui) hampir mirip di telinga — fokus dengar akhir suku kata.',
    'Ending nasal resonance (-n vs -ng) is slightly blurring — pause a beat on the tail sound.',
    'เสียงสะกดท้ายคำคล้ายกันมาก ลองโฟกัสจังหวะลงท้ายของพยางค์',
    'Âm cuối -n/-ng nghe khá giống — chú ý điểm kết của âm tiết.',
  );
  String fxVisualHeadline(String pair) => _t(
    'Akar selip: Kembar huruf ($pair)',
    'Root cause: Look-alike Hanzi ($pair)',
    'จุดพลาดหลัก: ตัวอักษรคล้าย ($pair)',
    'Nguyên nhân chính: Mặt chữ na ná ($pair)',
  );
  String get fxVisualDetail => _t(
    'Dua kata berbagi komponen huruf sama sehingga tertukar sekilas — bedakan lewat 1× tulis 田字格.',
    'Two characters share visual radicals — tracing each once in 田字格 locks the difference cleanly.',
    'ตัวอักษรมีส่วนประกอบร่วมกันจนจำสลับ แนะนำเขียนเทียบในตาราง 田字格 สักครั้ง',
    'Hai chữ có bộ thủ giống nhau nên dễ nhìn nhầm — thử viết qua ô 田字格.',
  );
  String fxQuadSharp(double sec, int acc) => _t(
    'Aliran mantap · $sec dtk/soal · akurasi $acc%',
    'Sharp flow · ${sec}s/card · $acc% accurate',
    'ลื่นไหลมาก · $sec วิ/ข้อ · แม่นยำ $acc%',
    'Trôi chảy · $sec giây/câu · chính xác $acc%',
  );
  String get fxQuadSharpDetail => _t(
    'Refleks cepat dan teliti — aman naik ke kalimat tanpa pinyin atau topik baru.',
    'Fast and accurate recall — ready for hanzi-only challenges and fresh material.',
    'ตอบไวและแม่นยำ พร้อมสำหรับโจทย์อักษรจีนล้วนหรือบทถัดไป',
    'Phản xạ nhanh và chuẩn — sẵn sàng nâng cấp độ khó.',
  );
  String fxQuadCareful(double sec, int acc) => _t(
    'Hati-hati & kokoh · $sec dtk/soal · akurasi $acc%',
    'Careful & solid · ${sec}s/card · $acc% accurate',
    'รอบคอบและแม่นยำ · $sec วิ/ข้อ · $acc%',
    'Cẩn thận & chắc chắn · $sec giây/câu · $acc%',
  );
  String get fxQuadCarefulDetail => _t(
    'Pemahamanmu sangat baik; sedikit latihan dengar/shadowing akan mempercepat refleks alami.',
    'Accuracy is strong — short listening or shadowing bursts will make recall instant.',
    'เข้าใจดีมาก เติมการฟังหรือพูดตามสั้นๆ จะช่วยเร่งความคล่องตัว',
    'Độ chính xác rất tốt — thêm nghe hoặc đọc đuổi sẽ tăng phản xạ.',
  );
  String fxQuadFastSloppy(double sec, int acc) => _t(
    'Terburu-buru · $sec dtk/soal · akurasi $acc%',
    'A little rushed · ${sec}s/card · $acc% accurate',
    'รีบตอบเล็กน้อย · $sec วิ/ข้อ · แม่นยำ $acc%',
    'Hơi vội nhịp · $sec giây/câu · $acc%',
  );
  String get fxQuadFastSloppyDetail => _t(
    'Jeda 1 detik untuk membaca nada & konteks sebelum mengetuk biasanya langsung menaikkan skor >15%.',
    'Pausing 1 extra second to notice the tone or context usually lifts accuracy by 15%+.',
    'หยุดสังเกตวรรณยุกต์เพิ่มอีก 1 วินาทีก่อนแตะ ช่วยเพิ่มความแม่นยำได้ทันที',
    'Dừng thêm 1 giây nhìn thanh điệu trước khi chọn sẽ tăng điểm rõ rệt.',
  );
  String fxQuadRebuild(double sec, int acc) => _t(
    'Perlu jeda pelan · $sec dtk/soal · akurasi $acc%',
    'Ease the load · ${sec}s/card · $acc% accurate',
    'ค่อยเป็นค่อยไป · $sec วิ/ข้อ · แม่นยำ $acc%',
    'Giảm tải nhẹ nhàng · $sec giây/câu · $acc%',
  );
  String get fxQuadRebuildDetail => _t(
    'Kartu ini masih padat — pakai kartu akrab & tulis perlahan agar ingatan mengendap tanpa lelah.',
    'Material is dense right now — mix in familiar cards and slow tracing to let it settle.',
    'ช่วงนี้เนื้อหาค่อนข้างแน่น ใช้โหมดทบทวนช้าและเขียนอักษรจะช่วยให้จำสบายขึ้น',
    'Lượng từ đang hơi dày — ôn lại từ quen và viết chậm sẽ giúp nhớ bền hơn.',
  );

  // ---- Weather (7 Days) ----
  String weatherCliffMsg(int n, String dayLabel) => _t(
    'Lonjakan $n kartu di $dayLabel',
    'Spike of $n cards on $dayLabel',
    'คำค้างสูง $n คำในวัน$dayLabel',
    'Tăng đột biến $n từ vào $dayLabel',
  );
  String get weatherBalanced => _t('Beban minggu ini merata & ringan', 'Weekly load looks balanced & calm', 'ภาระทบทวนสัปดาห์นี้สมดุลดี', 'Khối lượng ôn 7 ngày tới rất đều');
  String preemptBtn(int n) => _t('Cicil $n', 'Pre-clear $n', 'แบ่งทบทวน $n', 'Ôn trước $n');
  String peakHourLine(int? h, bool personalized, int revN) {
    final hr = h == null
        ? _t('Jam fokus belum tercatat', 'Peak focus hour building', 'กำลังบันทึกช่วงเวลาถนัด', 'Đang ghi nhận giờ vàng')
        : _t(
            'Jam fokus terbaik ${h.toString().padLeft(2, '0')}:00',
            'Peak focus ${h.toString().padLeft(2, '0')}:00',
            'เวลาที่โฟกัสดีที่สุด ${h.toString().padLeft(2, '0')}:00',
            'Giờ tập trung tốt nhất ${h.toString().padLeft(2, '0')}:00',
          );
    final fsrsStr = personalized
        ? _t('FSRS-6 terkalibrasi ($revN ulasan)', 'FSRS-6 personalized ($revN reviews)', 'FSRS-6 ปรับจูนเฉพาะคุณ ($revN รอบ)', 'FSRS-6 đã cá nhân hóa ($revN lượt)')
        : _t('FSRS-6 aktif ($revN ulasan)', 'FSRS-6 active ($revN reviews)', 'FSRS-6 ทำงานอยู่ ($revN รอบ)', 'FSRS-6 đang hoạt động ($revN lượt)');
    return '$hr · $fsrsStr';
  }

  List<String> dayShort(int todayWeekday, int count) {
    final w = switch (lang) {
      'en' => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
      'th' => const ['จ', 'อ', 'พ', 'พฤ', 'ศ', 'ส', 'อา'],
      'vi' => const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'],
      _ => const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'],
    };
    final tod = _t('Har', 'Tod', 'วัน', 'Nay');
    return [
      for (var i = 0; i < count; i++) i == 0 ? tod : w[(todayWeekday - 1 + i) % 7],
    ];
  }

  // ---- Tab 2: Ingatan (Leech / Memory Challenges) ----
  String recallBadge(int pct) => _t('Ingat $pct%', 'Recall $pct%', 'จำได้ $pct%', 'Nhớ $pct%');
  String confusedTwinBadge(String twin) => _t('Mirip: $twin', 'Often: $twin', 'มักสลับ: $twin', 'Dễ nhầm: $twin');
  String get starterBadge => _t('Kartu Akrab', 'Starter', 'คำเริ่มต้น', 'Từ mở đầu');
  String morphemeFamilyLabel(String ch) => _t(
    'Keluarga huruf $ch',
    'Word family of $ch',
    'กลุ่มคำจากตัว $ch',
    'Họ chữ $ch',
  );
  String get writeGridBtn => _t('Tulis 田字格', 'Write 田字格', 'เขียนอักษร 田字格', 'Viết chữ 田字格');
  String get slowDrillBtn => _t('Latih Pelan', 'Gentle Drill', 'ฝึกช้าๆ', 'Luyện chậm');
  String tipConfusedTwin(String twin) => _t(
    'Sering tertukar dengan $twin. Bandingkan radikal dan tulis 1× di kotak 田字格.',
    'Often swapped with $twin. Compare both shapes once in the 田字格 grid.',
    'มักจำสลับกับ $twin ลองเขียนเทียบโครงสร้างในตาราง 田字格 สักครั้ง',
    'Hay nhầm với $twin. Viết đối chiếu 1 lần trong ô 田字格 để nhớ chắc.',
  );
  String get tipTonePair => _t(
    'Nada suaranya menipu di telinga. Ketuk ikon speaker dan tirukan kontur nadanya perlahan.',
    'Its tone contour blurs at speed. Tap the speaker and echo the pitch slowly.',
    'เสียงวรรณยุกต์ใกล้กันมาก แตะลำโพงแล้วออกเสียงตามช้าๆ',
    'Thanh điệu dễ lẫn khi nghe nhanh. Chạm loa rồi đọc chậm theo thanh điệu.',
  );
  String get tipHighLapse => _t(
    'Kata ini termasuk licin di memori. Sekali berhasil hari ini jadwal FSRS-nya akan melompat lebih aman.',
    'A slippery word right now — one clean recall today locks in a much calmer interval.',
    'คำนี้หลุดความจำบ่อย ลองทบทวนเบาๆ วันนี้อีกครั้งแล้วรอบจะยืดออกนานขึ้น',
    'Từ này hay trượt khỏi trí nhớ — nhớ đúng hôm nay sẽ giãn lịch ổn định hơn.',
  );
  String get tipStarter => _t(
    'Kata inti yang paling cepat membangun rasa percaya diri di awal perjalananmu.',
    'An everyday cornerstone word — quick to recognize and immediately useful.',
    'คำพื้นฐานที่ใช้บ่อยและช่วยให้มั่นใจตั้งแต่เริ่มต้น',
    'Từ cốt lõi dễ nhớ, dùng ngay trong giao tiếp hằng ngày.',
  );

  // ---- Tab 3: Gulungan (10 Hidden Tools, 3 Chapters) ----
  List<String> get chapters => [
    _t('I. Dasar', 'I. Core', 'I. พื้นฐาน', 'I. Cốt lõi'),
    _t('II. Suara', 'II. Sound', 'II. เสียงพูด', 'II. Âm thanh'),
    _t('III. Kerja', 'III. Career', 'III. ธุรกิจ', 'III. Công sở'),
  ];
  String get openToolBtn => _t('Buka', 'Open', 'เปิด', 'Mở');
  String get snoozeBtn => _t('Nanti', 'Later', 'ไว้ก่อน', 'Để sau');
  String get discoveredTag => _t('Sudah dibuka', 'Opened', 'เปิดใช้แล้ว', 'Đã dùng');
  String get recommendedTag => _t('Cocok sekarang', 'Helpful now', 'แนะนำตอนนี้', 'Gợi ý lúc này');
  String get snoozedTag => _t('Ditunda 3h', 'Snoozed 3d', 'พักไว้ 3 วัน', 'Tạm ẩn 3n');

  String scrollTitle(String id) => switch (id) {
    'cards' => _t('Kartu & Kuis FSRS-6', 'FSRS-6 Cards & Quiz', 'การ์ดและควิซ FSRS-6', 'Thẻ & Trắc nghiệm FSRS-6'),
    'grammar' => _t('Buku Tata Bahasa', 'Grammar Book', 'หนังสือไวยากรณ์', 'Sách ngữ pháp'),
    'sim' => _t('Simulasi CBT HSK/BCT', 'CBT Mock Exam', 'ข้อสอบจำลอง HSK/BCT', 'Thi thử HSK/BCT'),
    'stats' => _t('Statistik Lanjutan', 'Advanced Analytics', 'สถิติเชิงลึก', 'Thống kê chuyên sâu'),
    'write' => _t('Tulis Hanzi 田字格', 'Hanzi Writing 田字格', 'ฝึกเขียนอักษร 田字格', 'Luyện viết chữ 田字格'),
    'ear' => _t('Telinga Tajam', 'Sharp Ear', 'หูไว', 'Tai thính'),
    'dailytalk' => _t('Percakapan Harian HSK', 'HSK Daily Talk', 'สนทนาประจำวัน HSK', 'Hội thoại HSK hằng ngày'),
    'bct_talk' => _t('Bicara BCT', 'BCT Business Talk', 'ฝึกพูดธุรกิจ BCT', 'Luyện nói BCT'),
    'shadow' => _t('Shadowing Kalimat', 'Sentence Shadowing', 'ฝึกพูดตามประโยค', 'Đọc đuổi theo câu'),
    _ => _t('Kilas Balik & Backup', 'Recap & Drive Sync', 'สรุปสัปดาห์และสำรองข้อมูล', 'Tổng kết & Sao lưu Drive'),
  };

  String scrollWhy(String id) => switch (id) {
    'cards' => _t('Jadwal ulang cerdas agar ingatan bertahan >90%.', 'Adaptive timing keeps long-term recall above 90%.', 'วางเวลาทบทวนอัตโนมัติให้จำได้เกิน 90%', 'Tự điều chỉnh lịch ôn để giữ trí nhớ >90%.'),
    'grammar' => _t('451 pola kalimat + susun kalimat aktif.', '451 grammar patterns with sentence gap drills.', '451 โครงสร้างประโยคพร้อมแบบฝึกประกอบคำ', '451 mẫu câu kèm bài tập ghép câu.'),
    'sim' => _t('Kertas ujian resmi berwaktu + pelacak titik lemah.', 'Timed test paper plus automatic weak-skill tracking.', 'ข้อสอบจับเวลาจริงพร้อมจับจุดอ่อนอัตโนมัติ', 'Đề thi bấm giờ và phát hiện điểm yếu tự động.'),
    'stats' => _t('Peta aktivitas 12 minggu & proyeksi antrean kartu.', '12-week activity heatmap & 7-day memory forecast.', 'แผนที่ความต่อเนื่อง 12 สัปดาห์และคาดการณ์รอบทบทวน', 'Bản đồ hoạt động 12 tuần & dự báo 7 ngày.'),
    'write' => _t('Panduan urutan goresan agar huruf mirip tak tertukar.', 'Guided stroke order locks tricky Hanzi differences.', 'ฝึกลำดับขีดเพื่อให้จำอักษรที่คล้ายกันแม่นขึ้น', 'Luyện đúng thứ tự nét để khỏi nhầm chữ na ná.'),
    'ear' => _t('Latih sadar pasangan bunyi mirip Nada 2↔3 & zh/z.', 'Trains tone contours and tricky initial pairs from logs.', 'ฝึกแยกคู่เสียงวรรณยุกต์และพยัญชนะที่มักสับสน', 'Luyện cặp thanh điệu & âm đầu bạn hay nhầm.'),
    'dailytalk' => _t('120 situasi sehari-hari offline dari HSK 1 hingga 6.', '120 offline everyday dialogues tailored to your level.', '120 สถานการณ์ชีวิตประจำวันแบบออฟไลน์ HSK 1–6', '120 tình huống giao tiếp đời thực HSK 1–6.'),
    'bct_talk' => _t('Simulasi rapat, negosiasi, dan klien secara lisan.', 'Spoken workplace negotiations, delays, and meetings.', 'จำลองสถานการณ์เจรจา ประชุม และแก้ปัญหาลูกค้า', 'Mô phỏng đàm phán, họp và xử lý tình huống.'),
    'shadow' => _t('Tiru penutur asli · HSK 4–6 & BCT B tampil tanpa pinyin.', 'Speak alongside audio with progressive pinyin fade.', 'พูดตามเสียงต้นฉบับ ปิดพินอินอัตโนมัติในระดับสูง', 'Nói theo giọng chuẩn, ẩn phiên âm ở cấp cao.'),
    _ => _t('Ringkasan mingguan Senin & cadangan Google Drive aman.', 'Monday weekly wraps plus encrypted Drive backups.', 'สรุปรายสัปดาห์ทุกวันจันทร์พร้อมสำรองข้อมูลบน Drive', 'Báo cáo thứ Hai hằng tuần & sao lưu Google Drive.'),
  };

  // ---- Post-Session Calibrated Closure (Selesai Sesi) ----
  String closureRemark({required int pct, required int ok, required int total, bool bct = false}) {
    if (total <= 0) {
      return _t(
        'Sesi ditutup tenang. Setiap langkah kecil tetap menghitung ritmemu.',
        'Session closed calmly. Every small visit keeps your habit warm.',
        'จบเซสชันอย่างสงบ ทุกก้าวเล็กๆ ล้วนช่วยรักษาจังหวะของคุณ',
        'Khép lại phiên học nhẹ nhàng. Mỗi lần ghé đều giữ nhịp thói quen.',
      );
    }
    if (pct >= 85) {
      return bct
          ? _t(
              'Tajam sekali ($ok/$total)! Istilah kerjamu sudah makin refleks — siap dipakai rapat.',
              'Sharp finish ($ok/$total)! Those workplace phrases are locking into real fluency.',
              'คมมาก ($ok/$total)! ศัพท์ทำงานเริ่มติดปากและพร้อมใช้งานจริงแล้ว',
              'Rất sắc bén ($ok/$total)! Từ vựng công sở đã thành phản xạ tự nhiên.',
            )
          : _t(
              'Mantap ($ok/$total)! Ingatanmu bersih dan akurat — istirahatkan mata sejenak biar mengendap.',
              'Clean finish ($ok/$total)! Your recall is sharp — let your mind rest so it consolidates.',
              'ยอดเยี่ยม ($ok/$total)! ความจำแม่นยำมาก พักสายตาสักครู่ให้ความจำตกผลึกนะ',
              'Rất vững ($ok/$total)! Ghi nhớ rất sạch — nghỉ mắt một chút để kiến thức lắng sâu nhé.',
            );
    }
    if (pct >= 65) {
      return _t(
        'Langkah bagus ($ok/$total). Yang sempat selip barusan justru menandai kata prioritas untuk besok.',
        'Steady progress ($ok/$total). The few slips just flagged the exact words worth seeing next.',
        'ก้าวหน้าได้ดี ($ok/$total) คำที่พลาดเล็กน้อยช่วยให้ระบบเลือกทบทวนได้แม่นขึ้น',
        'Tiến bộ đều ($ok/$total). Vài chỗ trượt vừa rồi giúp hệ thống chọn đúng từ cần ôn.',
      );
    }
    return _t(
      'Putaran ini cukup menantang ($ok/$total) — otak sedang menyusun ulang pola baru. Boleh rehat dulu sebelum lanjut.',
      'This set pushed hard ($ok/$total) — your brain is rewiring tough pairs. Take a breather whenever you like.',
      'รอบนี้ท้าทายหน่อย ($ok/$total) สมองกำลังจัดระเบียบคำยาก แวะพักก่อนได้เลยนะ',
      'Lượt này hơi thử thách ($ok/$total) — não đang sắp xếp lại các từ khó. Cứ nghỉ tay nếu cần nhé.',
    );
  }
}
