/// 4-language (id, en, th, vi) copy for offline Sentence Shadowing and HSK Daily Conversation.
library;

String spkText(String lang, String id, String en, String th, String vi) => switch (lang) {
  'en' => en,
  'th' => th,
  'vi' => vi,
  _ => id,
};

/// Localized strings for the Speaking Suite screens, resolved cleanly for `id`, `en`, `th`, `vi`.
class SpeakingCopy {
  final String lang;
  const SpeakingCopy(this.lang);

  String _t(String id, String en, String th, String vi) => spkText(lang, id, en, th, vi);

  String get freeSection => _t(
    'LATIHAN BEBAS OFFLINE',
    'OFFLINE FREE PRACTICE',
    'ฝึกพูดอิสระแบบออฟไลน์',
    'LUYỆN NÓI TỰ DO NGOẠI TUYẾN',
  );

  String get shadowTitle => _t('Shadowing Kalimat', 'Sentence Shadowing', 'ฝึกพูดตามประโยค', 'Đọc đuổi theo câu');
  String get shadowSub => _t(
    'Tirukan kalimat HSK 1–6 & BCT dengan skor per karakter',
    'Shadow HSK 1–6 & BCT sentences with per-character scoring',
    'ฝึกพูดประโยค HSK 1–6 และ BCT พร้อมคะแนนทีละตัวอักษร',
    'Đọc theo câu HSK 1–6 & BCT chấm điểm từng chữ Hán',
  );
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

  String get dailyTitle => _t('Percakapan Harian HSK', 'HSK Daily Conversation', 'สนทนาชีวิตประจำวัน HSK', 'Hội thoại hàng ngày HSK');
  String get dailySub => _t(
    '60 situasi nyata HSK 1–6 · Rekam, dengarkan, lalu kirim',
    '60 real-life HSK 1–6 scenes · Record, review, then send',
    '60 สถานการณ์จริง HSK 1–6 · อัดเสียง ฟังซ้ำ แล้วค่อยส่ง',
    '60 tình huống HSK 1–6 · Ghi âm, nghe lại rồi gửi',
  );
  String get dailyPick => _t('Pilih topik percakapan', 'Pick a conversation topic', 'เลือกหัวข้อสนทนา', 'Chọn chủ đề hội thoại');
  String dailyCount(int n) => _t('$n topik · 3 babak', '$n topics · 3 turns', '$n หัวข้อ · 3 รอบ', '$n chủ đề · 3 lượt');
  String get dailyNextTopic => _t('Topik Berikutnya', 'Next Topic', 'หัวข้อถัดไป', 'Chủ đề tiếp theo');
  String get dailyReplay => _t('Ulangi Topik Ini', 'Try This Topic Again', 'ฝึกหัวข้อนี้อีกครั้ง', 'Luyện lại chủ đề này');
  String get dailyResultTitle => _t('Ringkasan Percakapan', 'Conversation Summary', 'สรุปบทสนทนา', 'Tổng kết hội thoại');
  String get dailyModels => _t('KALIMAT CONTOH', 'MODEL REPLIES', 'ประโยคตัวอย่าง', 'CÂU TRẢ LỜI MẪU');
  String dailyTurnBadge(int cur, int total) => _t('Babak $cur/$total', 'Turn $cur/$total', 'รอบ $cur/$total', 'Lượt $cur/$total');
  String get dailyGood => _t('Lancar & Tepat', 'Natural & On-Point', 'คล่องแคล่วและตรงประเด็น', 'Tự nhiên & đúng ý');
  String get dailyFair => _t('Cukup Dipahami', 'Understood Well', 'สื่อสารเข้าใจได้', 'Hiểu được ý chính');
  String get dailyKeepGoing => _t('Perlu Latihan Lagi', 'Keep Practicing', 'ฝึกเพิ่มเติมอีกนิด', 'Cần luyện thêm');
  String get dailyFallback => _t(
    'Tidak apa-apa, kita lanjut ke pertanyaan berikutnya ya.',
    'No worries, let us move on to the next part.',
    'ไม่เป็นไรครับ ไปกันต่อที่คำถามถัดไปเลยนะ',
    'Không sao đâu, ta chuyển sang câu tiếp theo nhé.',
  );
  String get dailyLoadErr => _t('Gagal memuat daftar percakapan.', 'Could not load conversation topics.', 'โหลดหัวข้อสนทนาไม่สำเร็จ', 'Không tải được danh sách hội thoại.');
}
