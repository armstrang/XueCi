/// 4-language (id, en, th, vi) copy for offline Sentence Shadowing (HSK & BCT),
/// HSK 1–6 Daily Conversation (with Local AI Coach), Soul Sea Statistics tabs, and Streak Widget.
library;

String spkText(String lang, String id, String en, String th, String vi) => switch (lang) {
  'en' => en,
  'th' => th,
  'vi' => vi,
  _ => id,
};

/// Localized strings for the Speaking Suite, Advanced Stats, and Streak Widget (`id`, `en`, `th`, `vi`).
class SpeakingCopy {
  final String lang;
  const SpeakingCopy(this.lang);

  String _t(String id, String en, String th, String vi) => spkText(lang, id, en, th, vi);

  // ---- Speaking Hub & Shadowing (HSK vs BCT separated) ----
  String get freeSection =>
      _t('Latihan bebas offline', 'Offline free practice', 'ฝึกพูดอิสระแบบออฟไลน์', 'Luyện nói tự do ngoại tuyến');

  String get shadowHskTitle => _t('Shadowing Kalimat HSK', 'HSK Sentence Shadowing', 'ฝึกพูดตามประโยค HSK', 'Đọc đuổi theo câu HSK');
  String get shadowHskSub => _t(
    '5.334 kalimat HSK 1–6 · HSK 4–6 tanpa pinyin',
    '5,334 HSK 1–6 sentences · No pinyin in HSK 4–6',
    '5,334 ประโยค HSK 1–6 · HSK 4–6 ไม่มีพินอิน',
    '5.334 câu HSK 1–6 · HSK 4–6 không phiên âm',
  );
  String get shadowBctTitle => _t('Shadowing Kalimat BCT', 'BCT Sentence Shadowing', 'ฝึกพูดตามประโยค BCT', 'Đọc đuổi theo câu BCT');
  String get shadowBctSub => _t(
    '1.100 kalimat bisnis BCT A & B · BCT B tanpa pinyin',
    '1,100 BCT A & B sentences · No pinyin in BCT B',
    '1,100 ประโยคธุรกิจ BCT A & B · BCT B ไม่มีพินอิน',
    '1.100 câu thương mại BCT A & B · BCT B không phiên âm',
  );
  String get shadowTitle => shadowHskTitle;
  String get shadowSub => shadowHskSub;

  String get shadowHint => _t(
    'Dengar lalu tirukan. Ketuk huruf merah untuk dengar pelafalannya.',
    'Listen and repeat. Tap any red character to hear it again.',
    'ฟังแล้วพูดตาม แตะตัวอักษรสีแดงเพื่อฟังเสียงอีกครั้ง',
    'Nghe rồi lặp lại. Chạm chữ màu đỏ để nghe lại phát âm.',
  );
  String get shadowDone => _t('Sesi Shadowing Selesai', 'Shadowing Round Complete', 'จบชุดฝึกพูดตามแล้ว', 'Hoàn thành lượt đọc đuổi');
  String get shadowAgain => _t('Latihan 10 Kalimat Lagi', 'Practice 10 More', 'ฝึกเพิ่มอีก 10 ประโยค', 'Luyện thêm 10 câu nữa');
  String get shadowAvg => _t('Rata-rata', 'Average', 'ค่าเฉลี่ย', 'Trung bình');
  String get shadowSkip => _t('Lewati', 'Skip', 'ข้าม', 'Bỏ qua');
  String get finish => _t('Selesai', 'Finish', 'เสร็จสิ้น', 'Hoàn thành');
  String get shadowEmpty => _t('Belum ada kalimat di sumber ini.', 'No sentences available here.', 'ยังไม่มีประโยคในชุดนี้', 'Chưa có câu nào ở mục này.');
  String get peekTr => _t('Intip arti', 'Peek meaning', 'แอบดูคำแปล', 'Xem nghĩa');
  String get hideTr => _t('Sembunyikan arti', 'Hide meaning', 'ซ่อนคำแปล', 'Ẩn nghĩa');
  String get noPinyinBadge => _t('Hanzi Murni · Tanpa Pinyin', 'Hanzi Only · No Pinyin', 'อักษรจีนล้วน · ไม่มีพินอิน', 'Thuần chữ Hán · Không phiên âm');
  String get guidedBadge => _t('Panduan Pinyin', 'Pinyin Guided', 'มีพินอินช่วยอ่าน', 'Có phiên âm hỗ trợ');
  String get midBadge => _t('Pinyin · Arti Ketuk', 'Pinyin · Tap to Peek', 'พินอิน · แตะดูคำแปล', 'Phiên âm · Chạm xem nghĩa');

  // ---- HSK 1–6 Daily Conversation & Local AI Coach ----
  String get dailyTitle => _t('Percakapan Harian HSK', 'HSK Daily Conversation', 'สนทนาชีวิตประจำวัน HSK', 'Hội thoại hàng ngày HSK');
  String get dailySub => _t(
    '120 situasi nyata HSK 1–6 · Varian acak & pelatih AI lokal',
    '120 real-life HSK 1–6 scenes · Random variants & local AI coach',
    '120 สถานการณ์จริง HSK 1–6 · สุ่มรายละเอียดและโค้ช AI ในเครื่อง',
    '120 tình huống HSK 1–6 · Biến thể ngẫu nhiên & AI nội bộ',
  );
  String get dailyPick => _t('Pilih topik percakapan', 'Pick a conversation topic', 'เลือกหัวข้อสนทนา', 'Chọn chủ đề hội thoại');
  String dailyCount(int n) => _t('$n topik · 4 babak · varian acak', '$n topics · 4 turns · random variants', '$n หัวข้อ · 4 รอบ · สุ่มรายละเอียด', '$n chủ đề · 4 lượt · biến thể ngẫu nhiên');
  String get dailyNextTopic => _t('Topik Berikutnya', 'Next Topic', 'หัวข้อถัดไป', 'Chủ đề tiếp theo');
  String get dailyReplay => _t(
    'Ulangi (Varian Baru)',
    'Try Again (New Variant)',
    'ฝึกอีกครั้ง (สุ่มรายละเอียดใหม่)',
    'Luyện lại (Biến thể mới)',
  );
  String get dailyResultTitle =>
      _t('Ringkasan Pelatih AI Lokal', 'Local AI Coach Summary', 'สรุปจากโค้ช AI ออฟไลน์', 'Tổng kết từ AI nội bộ');
  String get dailyModels => _t(
    'Kalimat contoh natural',
    'Natural model replies',
    'ประโยคตัวอย่างที่เป็นธรรมชาติ',
    'Câu trả lời mẫu tự nhiên',
  );
  String dailyTurnBadge(int cur, int total) =>
      _t('Babak $cur/$total', 'Turn $cur/$total', 'รอบ $cur/$total', 'Lượt $cur/$total');
  String get dailyGood => _t('Lancar & Tepat', 'Natural & On-Point', 'คล่องแคล่วและตรงประเด็น', 'Tự nhiên & đúng ý');
  String get dailyFair => _t('Cukup Dipahami', 'Understood Well', 'สื่อสารเข้าใจได้', 'Hiểu được ý chính');
  String get dailyKeepGoing => _t('Perlu Latihan Lagi', 'Keep Practicing', 'ฝึกเพิ่มเติมอีกนิด', 'Cần luyện thêm');
  String get dailyLoadErr => _t('Gagal memuat daftar percakapan.', 'Could not load conversation topics.', 'โหลดหัวข้อสนทนาไม่สำเร็จ', 'Không tải được danh sách hội thoại.');
  String get aiBadge => _t('AI Lokal', 'Local AI', 'AI ในเครื่อง', 'AI nội bộ');
  String get aiTapPeek => _t('Ketuk balon untuk intip terjemahan', 'Tap bubble to peek translation', 'แตะข้อความเพื่อดูคำแปล', 'Chạm bong bóng để xem dịch');
  String get aiRel => _t('Relevansi', 'Relevance', 'ตรงประเด็น', 'Đúng trọng tâm');
  String get aiFlu => _t('Kelengkapan', 'Fluency', 'ความสมบูรณ์', 'Độ trôi chảy');
  String get aiPol => _t('Kesopanan', 'Politeness', 'ความสุภาพ', 'Độ lịch sự');
  String get aiTipGreat => _t('Jawaban sangat natural dan menyentuh poin penting!', 'Very natural reply hitting the key points!', 'ตอบได้เป็นธรรมชาติและตรงประเด็นมาก!', 'Câu trả lời rất tự nhiên và đúng ý chính!');
  String get aiTipExpand => _t('Makna sudah tepat — coba panjangkan kalimat sedikit agar lebih mengalir.', 'Meaning is right — try a slightly fuller sentence for this level.', 'ความหมายถูกต้องแล้ว ลองขยายประโยคให้ยาวขึ้นอีกนิดนะ', 'Ý đã đúng — thử diễn đạt câu đầy đủ hơn một chút nhé.');
  String get aiTipPolite => _t('Tepat sasaran! Tambah sapaan sopan (请/您/谢谢) agar terdengar lebih luwes.', 'On point! Adding a polite touch (请/您/谢谢) makes it sound smoother.', 'ตรงประเด็นแล้ว เติมคำสุภาพ (请/您/谢谢) จะฟังดูนุ่มนวลขึ้น', 'Đúng ý rồi! Thêm từ lịch sự (请/您/谢谢) sẽ tự nhiên hơn.');
  String get aiTipRetry => _t('Belum terlalu cocok — coba selipkan kata kunci di bawah dan ucapkan sekali lagi.', 'Not quite on target — try using one of the keywords below and say it again.', 'ยังไม่ตรงประเด็นนัก ลองใช้คำสำคัญด้านล่างแล้วพูดอีกครั้งนะ', 'Chưa sát ý lắm — thử dùng từ khóa bên dưới rồi nói lại nhé.');
  String get aiTipPartial => _t('Cukup dipahami, lanjutkan ke babak berikutnya sambil perhatikan kata kunci.', 'Understood well — keep going and try weaving in the target vocabulary.', 'พอเข้าใจได้ ไปต่อรอบถัดไปพร้อมลองใช้คำศัพท์เป้าหมายนะ', 'Khá dễ hiểu — tiếp tục lượt sau và chú ý thêm từ vựng mục tiêu nhé.');

  // ---- Soul Sea Segmented Tabs & Advanced Statistics ----
  String get segSoul => _t('Lautan Jiwa', 'Soul Sea', 'ทะเลจิต', 'Thức Hải');
  String get segStats => _t('Statistik', 'Statistics', 'สถิติ', 'Thống kê');
  String get advTitle => _t('Analitik Lanjutan', 'Advanced Analytics', 'วิเคราะห์เชิงลึก', 'Phân tích chuyên sâu');
  String get advHeatmap => _t('Peta Aktivitas 12 Minggu', '12-Week Activity Heatmap', 'แผนที่ความสม่ำเสมอ 12 สัปดาห์', 'Bản đồ hoạt động 12 tuần');
  String get advActiveDays => _t('Hari aktif', 'Active days', 'วันที่ฝึก', 'Ngày hoạt động');
  String get advCurStreak => _t('Streak aktif', 'Current streak', 'ต่อเนื่องตอนนี้', 'Chuỗi hiện tại');
  String get advBestStreak => _t('Rekor terbaik', 'Best streak', 'สถิติสูงสุด', 'Kỷ lục dài nhất');
  String get advPeakHour => _t('Jam fokus utama', 'Peak study hour', 'ช่วงเวลาที่ฝึกบ่อย', 'Khung giờ tập trung');
  String get advTrend14 => _t('Tren 14 Hari Terakhir', '14-Day Activity & Accuracy', 'แนวโน้ม 14 วันล่าสุด', 'Xu hướng 14 ngày qua');
  String get advAcc14 => _t('Akurasi 14h', '14d accuracy', 'ความแม่นยำ 14 วัน', 'Độ chính xác 14 ngày');
  String get advSpeed => _t('Kecepatan median', 'Median speed', 'ความเร็วเฉลี่ย', 'Tốc độ trung vị');
  String get advMemory => _t(
    'Daya Ingat FSRS & Proyeksi 7 Hari',
    'FSRS Memory & 7-Day Forecast',
    'ความจำ FSRS และคาดการณ์ 7 วัน',
    'Trí nhớ FSRS & Dự báo 7 ngày',
  );
  String get advStability => _t('Stabilitas memori', 'Memory stability', 'ความเสถียรของความจำ', 'Độ bền trí nhớ');
  String get advForecast => _t(
    'Beban ulang 7 hari ke depan',
    'Next 7 days review load',
    'ปริมาณทบทวน 7 วันข้างหน้า',
    'Lịch ôn tập 7 ngày tới',
  );
  String get advCrossMode =>
      _t('Peta Penguasaan Lintas Mode', 'Cross-Mode Mastery', 'ความก้าวหน้าทุกโหมด', 'Tổng quan tiến độ các chế độ');
  String get advGrammar => _t('Tata Bahasa', 'Grammar', 'ไวยากรณ์', 'Ngữ pháp');
  String get advBctWords => _t('Kosakata BCT', 'BCT Vocab', 'คำศัพท์ BCT', 'Từ vựng BCT');
  String get advHskk => _t('Latihan HSKK', 'HSKK Practice', 'ฝึกพูด HSKK', 'Luyện nói HSKK');
  String get advNoData => _t('Mulai berlatih untuk membuka grafik analitik lanjutan.', 'Practice a few items to unlock detailed analytics charts.', 'เริ่มฝึกเล็กน้อยเพื่อปลดล็อกกราฟวิเคราะห์เชิงลึก', 'Hãy luyện tập vài câu để mở biểu đồ phân tích chuyên sâu.');
  String advDaysVal(int n) => _t('$n hari', '${n}d', '$n วัน', '$n ngày');
  String get advToday => _t('Hari ini', 'Today', 'วันนี้', 'Hôm nay');
  String get advLess => _t('Sedikit', 'Less', 'น้อย', 'Ít');
  String get advMore => _t('Banyak', 'More', 'มาก', 'Nhiều');
  String get advTapHeat => _t('Ketuk kotak untuk detail', 'Tap a cell for detail', 'แตะช่องเพื่อดูรายละเอียด', 'Chạm ô để xem chi tiết');
  String get advTapBar => _t('Ketuk grafik untuk detail', 'Tap a bar for detail', 'แตะกราฟเพื่อดูรายละเอียด', 'Chạm cột để xem chi tiết');
  String advAnswers(int n) => _t('$n jawaban', '$n answers', '$n ข้อ', '$n câu');
  String get advAccShort => _t('Akurasi', 'Acc.', 'แม่นยำ', 'Chính xác');
  String advWordMap(int lv) => _t('Peta Kata HSK $lv', 'HSK $lv Word Map', 'แผนที่คำศัพท์ HSK $lv', 'Bản đồ từ vựng HSK $lv');
  List<String> get advMonths => switch (lang) {
    'en' => const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
    'th' => const ['ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.', 'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.'],
    'vi' => const ['Th1', 'Th2', 'Th3', 'Th4', 'Th5', 'Th6', 'Th7', 'Th8', 'Th9', 'Th10', 'Th11', 'Th12'],
    _ => const ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agt', 'Sep', 'Okt', 'Nov', 'Des'],
  };
  String advDate(int epochDay, int todayEpochDay) {
    if (epochDay == todayEpochDay) return advToday;
    final dt = DateTime.utc(1970, 1, 1).add(Duration(days: epochDay));
    return '${dt.day} ${advMonths[dt.month - 1]}';
  }

  // ---- Duolingo-style Android Streak Widget Copy ----
  String get wStreakUnit => _t('HARI BERTURUT', 'DAY STREAK', 'วันต่อเนื่อง', 'NGÀY LIÊN TIẾP');
  String get wStreakLit => _t('Api menyala hari ini!', 'Streak kept alive!', 'ไฟติดแล้ววันนี้!', 'Đã giữ lửa hôm nay!');
  String get wStreakRisk => _t('Nyalakan apimu hari ini!', 'Keep your streak alive!', 'อย่าปล่อยให้ไฟดับวันนี้!', 'Đừng để tắt chuỗi hôm nay!');
  String get wStreakZero => _t('Mulai hari ke-1 sekarang!', 'Start day 1 today!', 'เริ่มวันที่ 1 วันนี้เลย!', 'Bắt đầu ngày đầu tiên!');
  String wStreakBest(int n) => _t('Rekor $n hari', 'Best ${n}d', 'สูงสุด $n วัน', 'Kỷ lục $n ngày');
  List<String> get wWeekDays => switch (lang) {
    'en' => const ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
    'th' => const ['จ', 'อ', 'พ', 'พฤ', 'ศ', 'ส', 'อา'],
    'vi' => const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'],
    _ => const ['S', 'S', 'R', 'K', 'J', 'S', 'M'],
  };
}
