/// Laoshi Huhu Counseling Engine (问 Konseling):
/// Evidence-based click-click counseling for progress, psychological rhythm,
/// Chinese language acquisition (tones, radicals, grammar, input-output bridge),
/// and cultural/workplace pragmatics — fully offline, 4-language (id/en/th/vi),
/// zero AI branding, zero academic jargon on screen, with 3-day adaptive pact memory
/// stored compactly under `app.note['lh']['cp']` (<100 bytes).
library;

import 'dart:math' as math;

import '../data/bct_topics.dart' show bctTopicName;
import '../data/words.dart' show Word;
import 'app.dart';
import 'laoshi.dart';
import 'stats_analytics.dart';

enum CounselTrack { progress, lesson }

enum CounselPactKind {
  recovery,
  toneEar,
  hanziWrite,
  grammar,
  speakCulture,
  examSprint,
  steadyAnchor,
}

class CounselPact {
  final CounselPactKind kind;
  final String topicId;
  final int startDay;
  final int expireDay;

  const CounselPact({
    required this.kind,
    required this.topicId,
    required this.startDay,
    required this.expireDay,
  });
}

class CounselTopic {
  final String id;
  final CounselTrack track;
  final String seal;
  final String title;
  final String subtitle;
  final bool suggested;

  const CounselTopic({
    required this.id,
    required this.track,
    required this.seal,
    required this.title,
    required this.subtitle,
    this.suggested = false,
  });
}

class CounselOption {
  final String id;
  final String label;

  const CounselOption({required this.id, required this.label});
}

class CounselClarify {
  final String topicId;
  final String title;
  final String dataMirror;
  final String question;
  final List<CounselOption> options;

  const CounselClarify({
    required this.topicId,
    required this.title,
    required this.dataMirror,
    required this.question,
    required this.options,
  });
}

class CounselPrescription {
  final String topicId;
  final String optionId;
  final String empathy;
  final String diagnosis;
  final String langCultureTip;
  final CounselPactKind pactKind;
  final String pactTitle;
  final String pactEffect;
  final String actionLabel;
  final LaoshiAction action;
  final String? payload;
  final List<Word> targetWords;

  const CounselPrescription({
    required this.topicId,
    required this.optionId,
    required this.empathy,
    required this.diagnosis,
    required this.langCultureTip,
    required this.pactKind,
    required this.pactTitle,
    required this.pactEffect,
    required this.actionLabel,
    required this.action,
    this.payload,
    this.targetWords = const [],
  });
}

class CounselCopy {
  final String lang;
  const CounselCopy(this.lang);

  String _t(String id, String en, String th, String vi) => switch (lang) {
        'en' => en,
        'th' => th,
        'vi' => vi,
        _ => id,
      };

  String get sealZh => '问';
  String get heroBtnTitle => _t(
        'Konseling Progres & Pelajaran',
        'Progress & Study Counseling',
        'ปรึกษาความก้าวหน้าและบทเรียน',
        'Tư vấn tiến độ & bài học',
      );
  String get heroBtnSub => _t(
        'Ceritakan kendalamu · bimbingan terarah 3 ketuk',
        'Share what feels stuck · 3-tap guided counseling',
        'เล่าปัญหาที่ติดขัด · คำแนะนำตรงจุดใน 3 แตะ',
        'Chia sẻ điều đang vướng · hướng dẫn 3 chạm',
      );
  String heroPactLine(int day, String pactName) => _t(
        'Bimbingan Hari $day/3 · $pactName',
        'Counseling Day $day/3 · $pactName',
        'คำปรึกษาวันที่ $day/3 · $pactName',
        'Đồng hành Ngày $day/3 · $pactName',
      );
  String get sheetTitle => _t(
        'Konseling Laoshi Huhu',
        'Laoshi Huhu Counseling',
        'ห้องปรึกษาเหล่าซือหูหู่',
        'Tư vấn cùng Laoshi Huhu',
      );
  String get trackProgress => _t('Progres & Ritme', 'Progress & Pace', 'ความก้าวหน้าและจังหวะ', 'Tiến độ & Nhịp học');
  String get trackLesson => _t('Pelajaran & Bahasa', 'Lessons & Language', 'บทเรียนและภาษา', 'Bài học & Ngôn ngữ');
  String get step1Tag => _t('1. Keluhan', '1. Concern', '1. หัวข้อ', '1. Vấn đề');
  String get step2Tag => _t('2. Dalami', '2. Clarify', '2. เจาะลึก', '2. Làm rõ');
  String get step3Tag => _t('3. Resep', '3. Guidance', '3. แนวทาง', '3. Hướng dẫn');
  String get suggestedBadge => _t('Paling relevan', 'Most relevant', 'ตรงจุดตอนนี้', 'Phù hợp nhất');
  String get backStep => _t('Kembali', 'Back', 'ย้อนกลับ', 'Quay lại');
  String get changeTopic => _t('Pilih topik lain', 'Another topic', 'เลือกหัวข้ออื่น', 'Chọn chủ đề khác');
  String get dataHeading => _t('Catatan belajarmu hari ini', 'What your study record shows', 'สิ่งที่บันทึกการเรียนบอก', 'Ghi nhận từ quá trình học');
  String get empathyHeading => _t('Dari sudut pandang Laoshi', 'From Laoshi’s perspective', 'มุมมองจากเหล่าซือ', 'Góc nhìn của Laoshi');
  String get langCultureHeading => _t('Kunci bahasa & budaya', 'Language & cultural key', 'เคล็ดลับภาษาและวัฒนธรรม', 'Chìa khóa ngôn ngữ & văn hóa');
  String get pactHeading => _t('Kesepakatan Ritme 3 Hari', '3-Day Study Agreement', 'ข้อตกลงจังหวะเรียน 3 วัน', 'Cam kết nhịp học 3 ngày');
  String get activePactBanner => _t('Kesepakatan aktif', 'Active agreement', 'ข้อตกลงที่ใช้อยู่', 'Cam kết đang áp dụng');
  String get clearPactBtn => _t('Akhiri', 'End', 'จบแผนนี้', 'Kết thúc');
  String get agreeAndStart => _t('Sepakati & Mulai Sekarang', 'Agree & Start Now', 'ตกลงและเริ่มเลย', 'Đồng ý & Bắt đầu ngay');
  String get savePactOnly => _t('Simpan Kesepakatan Saja', 'Save Agreement Only', 'บันทึกข้อตกลงไว้ก่อน', 'Chỉ lưu cam kết');
  String get pactSavedToast => _t(
        'Kesepakatan 3 hari tersimpan — Racikan sudah disesuaikan.',
        '3-day agreement saved — today’s plan is now tailored.',
        'บันทึกข้อตกลง 3 วันแล้ว — ปรับแผนวันนี้ให้เรียบร้อย',
        'Đã lưu cam kết 3 ngày — lộ trình hôm nay đã được điều chỉnh.',
      );

  String pactName(CounselPactKind kind) => switch (kind) {
        CounselPactKind.recovery => _t('Pemulihan Tenang', 'Calm Recovery', 'ฟื้นฟูจังหวะเบาๆ', 'Phục hồi nhẹ nhàng'),
        CounselPactKind.toneEar => _t('Tajamkan Nada & Telinga', 'Tone & Ear Focus', 'ฝึกโทนเสียงและการฟัง', 'Rèn thanh điệu & nghe'),
        CounselPactKind.hanziWrite => _t('Kunci Bentuk Hanzi', 'Hanzi Shape Lock', 'จำรูปอักษรจีน', 'Khắc sâu chữ Hán'),
        CounselPactKind.grammar => _t('Rangkai Pola Kalimat', 'Sentence Pattern Focus', 'เรียงโครงสร้างประโยค', 'Luyện mẫu câu'),
        CounselPactKind.speakCulture => _t('Berani Bicara & Nuansa', 'Speaking & Nuance', 'ฝึกพูดและมารยาทภาษา', 'Tự tin nói & ngữ cảnh'),
        CounselPactKind.examSprint => _t('Siaga Ujian Terarah', 'Focused Exam Prep', 'เตรียมสอบแบบมีทิศทาง', 'Ôn thi có trọng tâm'),
        CounselPactKind.steadyAnchor => _t('Jangkar Rutin Harian', 'Daily Rhythm Anchor', 'สร้างนิสัยเรียนสม่ำเสมอ', 'Neo thói quen mỗi ngày'),
      };

  String pactEffect(CounselPactKind kind) => switch (kind) {
        CounselPactKind.recovery => _t(
            'Menahan kata baru, memperkecil target ke 3–10 menit, dan mengutamakan kartu paling akrab.',
            'Pauses new words, trims options to 3–10 min, and starts with your most familiar cards.',
            'พักคำใหม่ ลดเวลาเป็น 3–10 นาที และเริ่มจากคำที่คุ้นเคยที่สุด',
            'Tạm dừng từ mới, rút gọn còn 3–10 phút và ưu tiên thẻ quen thuộc nhất.',
          ),
        CounselPactKind.toneEar => _t(
            'Menempatkan latihan telinga & kontras nada di urutan teratas Racikan selama 3 hari.',
            'Places ear training & tone contrast at the top of your daily plan for 3 days.',
            'จัดแบบฝึกฟังและแยกเสียงวรรณยุกต์ไว้ลำดับแรกของแผน 3 วัน',
            'Đưa bài luyện nghe & phân biệt thanh điệu lên đầu lộ trình trong 3 ngày.',
          ),
        CounselPactKind.hanziWrite => _t(
            'Memprioritaskan kata membandel & latihan goresan 田字格 sebelum materi baru.',
            'Prioritizes tricky characters & 田字格 stroke recall before new items.',
            'เน้นคำที่จำยากและฝึกเขียนช่อง 田字格 ก่อนรับคำใหม่',
            'Ưu tiên từ hay quên & viết nét 田字格 trước khi học từ mới.',
          ),
        CounselPactKind.grammar => _t(
            'Menempatkan latihan pola tata bahasa & susun kalimat di awal sesi harian.',
            'Places grammar pattern drills & sentence building at the start of each session.',
            'จัดฝึกโครงสร้างไวยากรณ์และเรียงประโยคไว้ช่วงต้นของวัน',
            'Đưa bài tập mẫu câu ngữ pháp lên đầu buổi học mỗi ngày.',
          ),
        CounselPactKind.speakCulture => _t(
            'Mengutamakan latihan bicara nyata, shadowing, dan ungkapan sopan santun harian/kerja.',
            'Prioritizes spoken practice, shadowing, and natural daily/workplace phrasing.',
            'เน้นฝึกพูดจริง พูดตาม และสำนวนสุภาพในชีวิตประจำวันหรือที่ทำงาน',
            'Ưu tiên luyện nói thực tế, shadowing và cách diễn đạt tinh tế.',
          ),
        CounselPactKind.examSprint => _t(
            'Mengutamakan simulasi berwaktu dan menambal pilar terlemah menjelang ujian.',
            'Prioritizes timed mock rounds and patching your weakest pillar before exam day.',
            'เน้นข้อสอบจำลองจับเวลาและอุดจุดอ่อนที่สุดก่อนวันสอบ',
            'Ưu tiên thi thử bấm giờ và bù đắp trụ cột yếu nhất trước ngày thi.',
          ),
        CounselPactKind.steadyAnchor => _t(
            'Menjaga porsi singkat yang mudah diulang di jam fokus terbaikmu tanpa menumpuk.',
            'Keeps sessions light and repeatable around your sharpest hour without pile-ups.',
            'คงปริมาณเรียนที่กระชับและทำซ้ำได้ง่ายในช่วงเวลาที่สมองปลอดโปร่งที่สุด',
            'Giữ lượng học gọn nhẹ, dễ lặp lại đúng khung giờ tập trung nhất.',
          ),
      };

  String followUpHero(int day, String pactTitle) => _t(
        'Hari ke-$day dari kesepakatan "$pactTitle". Ritme hari ini sudah saya sesuaikan — kalau ingin evaluasi atau ganti arah, ketuk Konseling.',
        'Day $day of our "$pactTitle" agreement. Today’s plan is already adjusted — tap Counseling anytime to check in or shift focus.',
        'วันที่ $day ของข้อตกลง "$pactTitle" แผนวันนี้ปรับตามที่คุยกันไว้แล้ว — แตะปรึกษาได้ทุกเมื่อหากอยากปรับทิศทาง',
        'Ngày thứ $day của cam kết "$pactTitle". Lộ trình hôm nay đã được điều chỉnh — chạm Tư vấn bất cứ lúc nào nếu muốn đổi hướng.',
      );

  String openingFollowUp(int day, String pactTitle) => _t(
        'Kita sedang di hari ke-$day dari kesepakatan "$pactTitle". Bagaimana rasanya ritme belajarmu hari ini? Kamu bisa lanjutkan arah ini atau pilih kendala baru di bawah.',
        'We are on day $day of our "$pactTitle" agreement. How does your learning pace feel today? Keep going or pick a new focus below.',
        'เราอยู่ในวันที่ $day ของแผน "$pactTitle" จังหวะเรียนวันนี้รู้สึกอย่างไรบ้าง? ทำต่อหรือเลือกหัวข้อใหม่ด้านล่างได้เลย',
        'Chúng ta đang ở ngày thứ $day của kế hoạch "$pactTitle". Nhịp học hôm nay thế nào? Bạn có thể tiếp tục hoặc chọn chủ đề mới bên dưới.',
      );

  String openingOverview({
    required bool newbie,
    required bool bct,
    required int totalWords,
    required int due,
    required int streak,
    required String weakLabel,
    required int weakScore,
    required int comebackGap,
  }) {
    if (newbie) {
      return _t(
        'Langkah awal memang sering terasa penuh tanda tanya, dan itu wajar sekali. Ceritakan apa yang paling ingin kamu tata dulu — kita mulai dari yang paling ringan untukmu.',
        'Starting out often feels full of question marks, and that is completely normal. Tell me what you want to settle first — we will start with what feels lightest.',
        'ช่วงเริ่มต้นมักมีคำถามเต็มไปหมด ซึ่งเป็นเรื่องปกติมาก เล่าให้ฟังได้เลยว่าอยากจัดเรื่องไหนก่อน เราจะเริ่มจากสิ่งที่เบาที่สุด',
        'Giai đoạn bắt đầu luôn có nhiều băn khoăn, điều đó hoàn toàn bình thường. Hãy chọn điều bạn muốn gỡ rối trước — ta bắt đầu thật nhẹ nhàng.',
      );
    }
    if (comebackGap >= 2) {
      return _t(
        'Setelah jeda $comebackGap hari, wajar kalau otak terasa perlu pemanasan ulang. $totalWords kata yang pernah kamu pelajari tidak hilang — pilih hal yang paling mengganjal hari ini.',
        'After a $comebackGap-day break, needing a gentle warm-up is completely normal. Your $totalWords studied words are still there — pick what feels heaviest today.',
        'หลังเว้นช่วงไป $comebackGap วัน การต้องอุ่นเครื่องใหม่เป็นเรื่องธรรมดามาก คำศัพท์ $totalWords คำที่เคยเรียนไม่ได้หายไปไหน เลือกเรื่องที่กังวลที่สุดได้เลย',
        'Sau $comebackGap ngày nghỉ, cần khởi động lại là chuyện rất tự nhiên. $totalWords từ bạn từng học vẫn ở đó — hãy chọn điều bạn băn khoăn nhất hôm nay.',
      );
    }
    final worldLabel = bct ? 'BCT' : 'HSK';
    return _t(
      'Saya melihat catatan $worldLabel-mu: $totalWords kata tercatat, $due menunggu ulasan, dan sisi $weakLabel ($weakScore%) paling butuh perhatian. Pilih kendala yang paling kamu rasakan sekarang.',
      'Looking at your $worldLabel record: $totalWords words tracked, $due due for review, and $weakLabel ($weakScore%) needs the most care. Pick what you feel most right now.',
      'จากบันทึก $worldLabel ของคุณ: สะสมแล้ว $totalWords คำ รอทบทวน $due คำ และด้าน $weakLabel ($weakScore%) น่าดูแลที่สุด เลือกเรื่องที่ติดใจตอนนี้ได้เลย',
      'Nhìn vào hồ sơ $worldLabel của bạn: $totalWords từ đã học, $due thẻ chờ ôn, và mảng $weakLabel ($weakScore%) cần chăm chút nhất. Chọn điều bạn đang vướng nhé.',
    );
  }
}

class LaoshiCounsel {
  LaoshiCounsel._();

  // ---- Compact 3-Day Pact Storage inside app.note['lh']['cp'] ----
  static Map<String, dynamic> _lhMap(App a) {
    final raw = a.note['lh'];
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  static void _saveLh(App a, Map<String, dynamic> m) {
    a.note['lh'] = m;
    a.saveNote();
    a.changed();
  }

  static CounselPact? activePact(App a) {
    final raw = _lhMap(a)['cp'];
    if (raw is! Map) return null;
    final kindStr = raw['k'] as String?;
    final topicId = raw['t'] as String? ?? '';
    final start = (raw['s'] as num?)?.toInt() ?? 0;
    final exp = (raw['e'] as num?)?.toInt() ?? 0;
    final today = a.lm.now() ~/ 1440;
    if (kindStr == null || exp < today) return null;
    for (final k in CounselPactKind.values) {
      if (k.name == kindStr) {
        return CounselPact(kind: k, topicId: topicId, startDay: start, expireDay: exp);
      }
    }
    return null;
  }

  static int pactDayNumber(App a, CounselPact pact) {
    final today = a.lm.now() ~/ 1440;
    return (today - pact.startDay + 1).clamp(1, 3);
  }

  static void setPact(App a, CounselPactKind kind, String topicId) {
    final m = _lhMap(a);
    final today = a.lm.now() ~/ 1440;
    m['cp'] = <String, dynamic>{
      'k': kind.name,
      't': topicId,
      's': today,
      'e': today + 2, // 3 inclusive days: day 1 (today), day 2, day 3
    };
    _saveLh(a, m);
  }

  static void clearPact(App a) {
    final m = _lhMap(a);
    if (!m.containsKey('cp')) return;
    m.remove('cp');
    _saveLh(a, m);
  }

  // ---- Step 0: Personalized Opening Note ----
  static String openingNote(App a, LaoshiSnapshot snap, {required bool bct}) {
    final cc = CounselCopy(a.lang);
    final pact = activePact(a);
    if (pact != null) {
      final day = pactDayNumber(a, pact);
      if (day >= 2) {
        return cc.openingFollowUp(day, cc.pactName(pact.kind));
      }
    }
    final sl = a.lm.sinceLast();
    final gap = (!a.isNewbie() && sl != null && sl.gap >= 2) ? sl.gap : 0;
    final totalWords = bct ? a.bprog.j.length : a.lm.mem.length;
    final due = bct ? a.bctInfo.due : (snap.forecast7.isNotEmpty ? snap.forecast7.first : 0);
    final weak = snap.pillars.isNotEmpty
        ? snap.pillars[snap.weakPillarIndex.clamp(0, snap.pillars.length - 1)]
        : const LaoshiPillar(key: 'recall', label: 'Ingat', score: 0);
    final adv = AdvStats.compute(a.lm);
    return cc.openingOverview(
      newbie: a.isNewbie() && totalWords == 0,
      bct: bct,
      totalWords: totalWords,
      due: due,
      streak: adv.currentStreak,
      weakLabel: weak.label,
      weakScore: weak.score,
      comebackGap: gap,
    );
  }

  // ---- Step 1: 10 Context-Aware Topics (5 Progress + 5 Lesson/Language/Culture) ----
  static List<CounselTopic> topics(App a, LaoshiSnapshot snap, {required bool bct}) {
    final l = a.lang;
    String t(String id, String en, String th, String vi) => switch (l) {
          'en' => en,
          'th' => th,
          'vi' => vi,
          _ => id,
        };

    final sl = a.lm.sinceLast();
    final gap = (!a.isNewbie() && sl != null && sl.gap >= 2) ? sl.gap : 0;
    final dueToday = snap.forecast7.isNotEmpty ? snap.forecast7.first : 0;
    final hasOverload = dueToday >= 22 || snap.cliffDay > 0;
    final hasExam = (a.lm.goal?['date'] as String?)?.isNotEmpty == true || a.lm.btOpen() || (bct && a.bctInfo.waitExam);
    final weakKey = snap.pillars.isNotEmpty ? snap.pillars[snap.weakPillarIndex].key : '';
    final fx = snap.forensic.kind;

    return [
      // Progress & Psychology Track
      CounselTopic(
        id: 'overwhelmed',
        track: CounselTrack.progress,
        seal: '缓',
        title: t('Kewalahan tumpukan kartu', 'Overwhelmed by review pile', 'รู้สึกการ์ดค้างเยอะเกินไป', 'Quá tải vì thẻ ôn dồn nhiều'),
        subtitle: t(
          'Beban terasa berat atau bingung harus mulai dari mana',
          'Reviews feel heavy or hard to start',
          'โหลดหนักเกินไปจนไม่อยากเปิดเริ่ม',
          'Cảm thấy nặng nề, khó bắt đầu',
        ),
        suggested: hasOverload,
      ),
      CounselTopic(
        id: 'burnout',
        track: CounselTrack.progress,
        seal: '息',
        title: t('Jenuh, lelah, atau susah konsisten', 'Tired, burned out, or inconsistent', 'เหนื่อย เบื่อ หรือทำต่อเนื่องไม่ได้', 'Mệt mỏi, chán nản hay khó đều đặn'),
        subtitle: t(
          'Ingin menjaga ritme tanpa terasa seperti paksaan',
          'Keep a steady rhythm without forcing willpower',
          'อยากรักษาวินัยแบบไม่ฝืนตัวเองเกินไป',
          'Giữ nhịp học tự nhiên mà không gượng ép',
        ),
        suggested: snap.energy == LaoshiEnergy.tired,
      ),
      CounselTopic(
        id: 'stagnant',
        track: CounselTrack.progress,
        seal: '破',
        title: t('Merasa jalan di tempat / skor turun', 'Feeling stuck or scores dropping', 'รู้สึกไม่ก้าวหน้าหรือคะแนนตก', 'Cảm giác dậm chân tại chỗ / điểm giảm'),
        subtitle: t(
          'Sudah latihan tapi terasa mudah lupa atau sering meleset',
          'Practicing yet still forgetting or missing answers',
          'ฝึกแล้วแต่ยังลืมง่ายหรือตอบผิดบ่อย',
          'Có học nhưng vẫn hay quên hoặc sai nhiều',
        ),
        suggested: fx == ForensicKind.quadFastSloppy || fx == ForensicKind.quadRebuild,
      ),
      CounselTopic(
        id: 'exam_anxiety',
        track: CounselTrack.progress,
        seal: '考',
        title: t(
          bct ? 'Cemas menghadapi ujian BCT' : 'Cemas menghadapi ujian HSK',
          bct ? 'Anxious about the BCT exam' : 'Anxious about the HSK exam',
          bct ? 'กังวลเรื่องสอบ BCT' : 'กังวลเรื่องสอบ HSK',
          bct ? 'Lo lắng trước kỳ thi BCT' : 'Lo lắng trước kỳ thi HSK',
        ),
        subtitle: t(
          'Takut kehabisan waktu atau bingung menyusun prioritas',
          'Worried about timing or where to focus first',
          'กลัวทำไม่ทันหรือจัดลำดับความสำคัญไม่ถูก',
          'Sợ thiếu giờ hoặc chưa biết ưu tiên phần nào',
        ),
        suggested: hasExam,
      ),
      CounselTopic(
        id: 'comeback',
        track: CounselTrack.progress,
        seal: '归',
        title: t('Baru kembali setelah jeda lama', 'Returning after a long break', 'กลับมาเรียนหลังหยุดไปนาน', 'Quay lại sau thời gian gián đoạn'),
        subtitle: t(
          'Takut banyak materi hilang dan butuh pemanasan tenang',
          'Worried about forgetting and needing a calm restart',
          'กังวลว่าลืมไปเยอะและอยากเริ่มอุ่นเครื่องใหม่',
          'Lo quên nhiều và cần cách khởi động lại êm ái',
        ),
        suggested: gap >= 2,
      ),

      // Lesson, Chinese SLA & Culture Track
      CounselTopic(
        id: 'tones_ear',
        track: CounselTrack.lesson,
        seal: '声',
        title: t('Bingung nada & bunyi Mandarin', 'Confused by Mandarin tones & sounds', 'สับสนวรรณยุกต์และเสียงภาษาจีน', 'Nhầm thanh điệu & âm tiếng Trung'),
        subtitle: t(
          'Nada 2/3, bunyi mirip, atau susah tangkap audio cepat',
          'Tone 2/3 mix-ups, close initials, or fast speech',
          'แยกเสียง 2/3 ไม่ออก พยัญชนะคล้าย หรือฟังเร็วไม่ทัน',
          'Hay nhầm thanh 2/3, âm gần giống hoặc nghe nhanh không kịp',
        ),
        suggested: fx == ForensicKind.tone || fx == ForensicKind.initial || fx == ForensicKind.finalSound || weakKey == 'listen',
      ),
      CounselTopic(
        id: 'hanzi_twins',
        track: CounselTrack.lesson,
        seal: '形',
        title: t('Hanzi mirip sering tertukar', 'Similar Hanzi keep getting mixed up', 'ตัวอักษรจีนคล้ายกันจำสับสน', 'Hay nhầm chữ Hán giống nhau'),
        subtitle: t(
          'Ingat bunyi tapi lupa bentuk huruf atau salah baca radikal',
          'Remember the sound but blur the character shape',
          'จำเสียงได้แต่สับสนรูปตัวอักษรหรือหมวดนำ',
          'Nhớ âm nhưng lẫn mặt chữ hoặc bộ thủ',
        ),
        suggested: fx == ForensicKind.visualTwin || snap.leeches.any((e) => !e.isStarter),
      ),
      CounselTopic(
        id: 'grammar_flow',
        track: CounselTrack.lesson,
        seal: '构',
        title: t('Susah menyusun kalimat & tata bahasa', 'Struggling with grammar & word order', 'สับสนไวยากรณ์และการเรียงประโยค', 'Khó ghép câu & dùng ngữ pháp'),
        subtitle: t(
          'Tahu arti tiap kata, tapi bingung urutan dan partikelnya',
          'Know individual words, yet stuck combining them naturally',
          'รู้ความหมายทีละคำแต่เรียงประโยคและใช้คำเสริมไม่ถูก',
          'Biết nghĩa từng từ nhưng lúng túng trật tự câu và trợ từ',
        ),
        suggested: weakKey == 'grammar',
      ),
      CounselTopic(
        id: 'speak_block',
        track: CounselTrack.lesson,
        seal: '口',
        title: t('Paham baca, tapi kaku saat bicara', 'Understand reading, freeze when speaking', 'อ่านเข้าใจแต่พูดไม่ออก', 'Đọc hiểu nhưng cứng miệng khi nói'),
        subtitle: t(
          'Lidah terasa kaku, terlalu bergantung pinyin, atau ragu bicara',
          'Hesitant pronunciation, relying on pinyin, or blanking aloud',
          'ไม่กล้าออกเสียง พึ่งพินอินมากไป หรือตอบโต้ไม่ทัน',
          'Ngại phát âm, phụ thuộc phiên âm hoặc phản xạ nói chậm',
        ),
        suggested: weakKey == 'active' || weakKey == 'speak',
      ),
      CounselTopic(
        id: 'culture_bct',
        track: CounselTrack.lesson,
        seal: '礼',
        title: t(
          bct ? 'Nuansa sopan santun & komunikasi kerja BCT' : 'Nuansa sopan santun & budaya komunikasi',
          bct ? 'Workplace politeness & BCT communication' : 'Politeness, tone & Chinese cultural nuance',
          bct ? 'มารยาทการสื่อสารและการทำงาน BCT' : 'มารยาทภาษาและบริบทวัฒนธรรมจีน',
          bct ? 'Sắc thái lịch sự & giao tiếp công sở BCT' : 'Sắc thái lịch sự & văn hóa giao tiếp',
        ),
        subtitle: t(
          'Cara menolak halus, bicara ke atasan/klien, dan beda formal-santai',
          'Soft refusals, speaking to seniors/clients, formal vs casual',
          'วิธีปฏิเสธอย่างนุ่มนวล คุยกับผู้ใหญ่/ลูกค้า และระดับภาษา',
          'Cách từ chối khéo, nói với cấp trên/khách hàng, trang trọng vs thân mật',
        ),
        suggested: bct,
      ),
    ];
  }

  // ---- Step 2: Empirical Data Mirror + 1 Smart Clarifying Question ----
  static CounselClarify clarify(App a, LaoshiSnapshot snap, String topicId) {
    final l = a.lang;
    String t(String id, String en, String th, String vi) => switch (l) {
          'en' => en,
          'th' => th,
          'vi' => vi,
          _ => id,
        };

    final dueToday = snap.forecast7.isNotEmpty ? snap.forecast7.first : 0;
    final peak = snap.peakHour != null ? '${snap.peakHour!.toString().padLeft(2, '0')}:00' : '20:00';
    final adv = AdvStats.compute(a.lm);
    final weak = snap.pillars.isNotEmpty
        ? snap.pillars[snap.weakPillarIndex.clamp(0, snap.pillars.length - 1)]
        : const LaoshiPillar(key: 'recall', label: 'Ingat', score: 0);
    final topLeech = snap.leeches.isNotEmpty ? snap.leeches.first : null;
    final sl = a.lm.sinceLast();
    final gap = sl?.gap ?? 0;
    final keepPct = sl?.recall != null ? (sl!.recall! * 100).round() : 85;
    final solidN = a.lm.mem.values.where((e) => e.w[1] >= 12.0).length;

    return switch (topicId) {
      'overwhelmed' => CounselClarify(
          topicId: topicId,
          title: t('Kewalahan tumpukan kartu', 'Overwhelmed by review pile', 'การ์ดค้างเยอะเกินไป', 'Quá tải thẻ ôn'),
          dataMirror: snap.cliffDay > 0 && snap.cliffDay < snap.dayLabels.length
              ? t(
                  'Hari ini ada $dueToday kartu menunggu, dan akan ada lonjakan ${snap.cliffCount} kartu pada ${snap.dayLabels[snap.cliffDay]}.',
                  'You have $dueToday cards waiting today, with a spike of ${snap.cliffCount} cards on ${snap.dayLabels[snap.cliffDay]}.',
                  'วันนี้มี $dueToday การ์ดรออยู่ และจะพุ่งเป็น ${snap.cliffCount} การ์ดในวัน${snap.dayLabels[snap.cliffDay]}',
                  'Hôm nay có $dueToday thẻ chờ ôn và sẽ tăng lên ${snap.cliffCount} thẻ vào ${snap.dayLabels[snap.cliffDay]}.',
                )
              : t(
                  'Hari ini ada $dueToday kartu menunggu — beban paling berat biasanya datang dari merasa harus menghabiskan semuanya sekaligus.',
                  'You have $dueToday cards waiting today — the heaviest pressure usually comes from trying to clear them all at once.',
                  'วันนี้มี $dueToday การ์ดรออยู่ ความกดดันมักเกิดจากการคิดว่าต้องทำให้หมดในครั้งเดียว',
                  'Hôm nay có $dueToday thẻ chờ — áp lực lớn nhất thường đến từ việc nghĩ phải học hết một lần.',
                ),
          question: t(
            'Bagian mana yang sekarang paling membuatmu berat?',
            'Which part feels heaviest right now?',
            'ส่วนไหนที่ทำให้รู้สึกหนักใจที่สุดตอนนี้?',
            'Điều nào khiến bạn thấy nặng nhất lúc này?',
          ),
          options: [
            CounselOption(id: 'pile', label: t('Jumlah kartunya terlalu banyak untuk sekali duduk', 'Too many cards to clear in one sitting', 'จำนวนการ์ดเยอะเกินกว่าจะทำรวดเดียว', 'Quá nhiều thẻ cho một lần ngồi học')),
            CounselOption(id: 'fear', label: t('Takut banyak yang salah kalau dibuka sekarang', 'Afraid I will miss too many if I start', 'กลัวเปิดมาแล้วตอบผิดเยอะ', 'Sợ mở ra sẽ quên và sai nhiều')),
            CounselOption(id: 'time', label: t('Waktuku hari ini cuma tersisa 3–5 menit', 'I only have 3–5 minutes free today', 'วันนี้มีเวลาว่างแค่ 3–5 นาที', 'Hôm nay mình chỉ rảnh 3–5 phút')),
          ],
        ),
      'burnout' => CounselClarify(
          topicId: topicId,
          title: t('Jenuh atau susah konsisten', 'Tired or inconsistent', 'เหนื่อยหรือทำต่อเนื่องยาก', 'Mệt mỏi hay khó đều đặn'),
          dataMirror: t(
            'Jam belajarmu yang paling tajam selama ini sekitar pukul $peak, dengan rantai aktif saat ini ${adv.currentStreak} hari.',
            'Your sharpest study window so far is around $peak, with a current streak of ${adv.currentStreak} days.',
            'ช่วงเวลาที่สมองคุณปลอดโปร่งที่สุดคือราว $peak น. และตอนนี้ต่อเนื่องอยู่ ${adv.currentStreak} วัน',
            'Khung giờ bạn tập trung tốt nhất là khoảng $peak, với chuỗi hiện tại ${adv.currentStreak} ngày.',
          ),
          question: t(
            'Apa yang paling sering memutus ritme belajarmu belakangan ini?',
            'What most often breaks your rhythm lately?',
            'อะไรมักทำให้จังหวะเรียนของคุณสะดุดช่วงนี้?',
            'Điều gì hay làm đứt nhịp học của bạn gần đây?',
          ),
          options: [
            CounselOption(id: 'energy', label: t('Sudah terlalu lelah setelah aktivitas utama', 'Already drained after work or classes', 'หมดแรงหลังงานหรือเรียนหลัก', 'Quá mệt sau giờ làm hoặc giờ học')),
            CounselOption(id: 'forget', label: t('Sering terlewat jadwal sampai lupa buka', 'Busy day makes me forget to open it', 'ยุ่งจนลืมเปิดเรียน', 'Bận rộn nên hay quên mở ứng dụng')),
            CounselOption(id: 'bored', label: t('Pola latihannya terasa monoton', 'The routine feels repetitive', 'รูปแบบฝึกเดิมๆ เริ่มน่าเบื่อ', 'Cách luyện lặp lại thấy hơi chán')),
          ],
        ),
      'stagnant' => CounselClarify(
          topicId: topicId,
          title: t('Merasa jalan di tempat', 'Feeling stuck or dipping', 'รู้สึกไม่ก้าวหน้า', 'Cảm giác dậm chân tại chỗ'),
          dataMirror: t(
            'Sebenarnya sudah ada $solidN kata yang kokoh di memorimu. Saat ini sisi ${weak.label} (${weak.score}%) yang paling menarik skor ke bawah.',
            'You already have $solidN solid words anchored in memory. Right now ${weak.label} (${weak.score}%) is the main bottleneck.',
            'ความจริงคุณมีคำที่จำแม่นแล้ว $solidN คำ ตอนนี้ด้าน${weak.label} (${weak.score}%) เป็นจุดที่ดึงภาพรวมลงมากที่สุด',
            'Thực ra bạn đã có $solidN từ vững trong trí nhớ. Hiện mảng ${weak.label} (${weak.score}%) là điểm nghẽn chính.',
          ),
          question: t(
            'Di momen apa kamu paling merasa buntu?',
            'Where do you feel the slowdown most clearly?',
            'ช่วงจังหวะไหนที่รู้สึกติดขัดที่สุด?',
            'Bạn thấy chững lại rõ nhất ở điểm nào?',
          ),
          options: [
            CounselOption(id: 'slips', label: t('Sering salah meski rasanya sudah pernah lihat', 'Keep missing words I feel I know', 'ตอบผิดซ้ำทั้งที่รู้สึกคุ้นตา', 'Hay sai dù thấy từ rất quen')),
            CounselOption(id: 'forget_fast', label: t('Kata baru terasa cepat menguap besoknya', 'New words seem to fade the next day', 'คำใหม่รู้สึกจางหายเร็วในวันถัดไป', 'Từ mới cảm giác nhanh bay sang hôm sau')),
            CounselOption(id: 'next_step', label: t('Bingung cara naik ke tingkat berikutnya', 'Unsure how to break into the next level', 'ไม่แน่ใจว่าจะก้าวไประดับถัดไปยังไง', 'Chưa rõ cách bứt lên cấp tiếp theo')),
          ],
        ),
      'exam_anxiety' => CounselClarify(
          topicId: topicId,
          title: t('Cemas menghadapi ujian', 'Exam anxiety & strategy', 'กังวลเรื่องสอบ', 'Lo lắng trước kỳ thi'),
          dataMirror: t(
            'Pilar terlemahmu sekarang ada di ${weak.label} (${weak.score}%). Memperbaiki 1 pilar terlemah biasanya menaikkan skor ujian jauh lebih cepat daripada mengulang bagian yang sudah kuat.',
            'Your weakest pillar right now is ${weak.label} (${weak.score}%). Lifting one weak pillar raises exam scores much faster than re-drilling strengths.',
            'จุดที่อ่อนที่สุดตอนนี้คือ${weak.label} (${weak.score}%) การเติมจุดอ่อนเพียงด้านเดียวมักช่วยดันคะแนนสอบได้เร็วกว่าทวนสิ่งที่เก่งแล้ว',
            'Trụ cột yếu nhất hiện là ${weak.label} (${weak.score}%). Nâng đúng 1 điểm yếu sẽ kéo điểm thi lên nhanh hơn nhiều so với ôn lại phần đã vững.',
          ),
          question: t(
            'Hal apa dari ujian yang paling membuatmu tegang?',
            'What part of the exam feels most stressful?',
            'ส่วนไหนของการสอบที่ทำให้กดดันที่สุด?',
            'Phần nào của kỳ thi làm bạn căng thẳng nhất?',
          ),
          options: [
            CounselOption(id: 'pacing', label: t('Takut panik & kehabisan waktu saat soal beruntun', 'Worried about panicking under the timer', 'กลัวตื่นเต้นและทำไม่ทันเวลา', 'Sợ cuống và thiếu thời gian')),
            CounselOption(id: 'weak_sec', label: t('Belum percaya diri di bagian yang paling lemah', 'Not confident in my weakest section', 'ยังไม่มั่นใจในพาร์ตที่อ่อนที่สุด', 'Chưa tự tin ở phần mình yếu nhất')),
            CounselOption(id: 'plan', label: t('Bingung membagi latihan harian menjelang ujian', 'Unsure how to split daily prep', 'ไม่รู้จะแบ่งเวลาซ้อมแต่ละวันยังไง', 'Chưa biết chia bài ôn mỗi ngày ra sao')),
          ],
        ),
      'comeback' => CounselClarify(
          topicId: topicId,
          title: t('Kembali setelah jeda', 'Returning after a break', 'กลับมาหลังเว้นช่วง', 'Quay lại sau thời gian nghỉ'),
          dataMirror: t(
            'Meski sempat jeda ${math.max(2, gap)} hari, memori jangka panjangmu masih menyimpan sekitar $keepPct% dari ${a.lm.mem.length} kata yang pernah kamu tanam.',
            'Even after a ${math.max(2, gap)}-day pause, your long-term memory still holds roughly $keepPct% of your ${a.lm.mem.length} studied words.',
            'แม้เว้นช่วงไป ${math.max(2, gap)} วัน ความจำระยะยาวของคุณยังเก็บรักษาไว้ราว $keepPct% จาก ${a.lm.mem.length} คำที่เคยเรียน',
            'Dù nghỉ ${math.max(2, gap)} ngày, trí nhớ dài hạn của bạn vẫn giữ khoảng $keepPct% trong số ${a.lm.mem.length} từ từng học.',
          ),
          question: t(
            'Tempo seperti apa yang paling nyaman untuk hari pertamamu kembali?',
            'What pace feels safest for your first day back?',
            'จังหวะแบบไหนที่สบายใจที่สุดสำหรับวันแรกที่กลับมา?',
            'Nhịp độ nào làm bạn thoải mái nhất trong ngày quay lại?',
          ),
          options: [
            CounselOption(id: 'gentle', label: t('Pelan-pelan dulu, hanya sapa kartu akrab', 'Very gentle — just greet familiar cards', 'ค่อยเป็นค่อยไป ทักทายคำที่คุ้นก่อน', 'Thật nhẹ nhàng — chỉ ôn vài thẻ quen')),
            CounselOption(id: 'check', label: t('Ingin tahu mana yang masih ingat & mana yang pudar', 'Check what stayed and what faded', 'อยากเช็กว่าคำไหนยังจำได้และคำไหนจางลง', 'Muốn xem từ nào còn nhớ, từ nào mờ')),
            CounselOption(id: 'habit', label: t('Ingin langsung bangun rutinitas baru yang realistis', 'Build a realistic new daily habit', 'อยากวางนิสัยใหม่ที่ทำได้จริงทุกวัน', 'Muốn tạo thói quen mới dễ duy trì')),
          ],
        ),
      'tones_ear' => CounselClarify(
          topicId: topicId,
          title: t('Nada & bunyi Mandarin', 'Mandarin tones & listening', 'วรรณยุกต์และการฟัง', 'Thanh điệu & luyện nghe'),
          dataMirror: t(
            'Catatanmu menunjukkan sisi ${snap.forensic.headline}. Telinga sebenarnya belajar nada lewat kontras pasangan bunyi, bukan menghafal angka nada satu per satu.',
            'Your log highlights: ${snap.forensic.headline}. Ears acquire tones through contrasting sound pairs rather than memorizing tone numbers alone.',
            'บันทึกของคุณชี้ว่า: ${snap.forensic.headline} หูของเราแยกวรรณยุกต์ได้แม่นขึ้นจากการเทียบคู่เสียง ไม่ใช่ท่องแค่เลขเสียง',
            'Hồ sơ ghi nhận: ${snap.forensic.headline}. Tai học thanh điệu tốt nhất qua cặp âm tương phản thay vì học thuộc số thanh rời rạc.',
          ),
          question: t(
            'Bagian bunyi mana yang paling sering mengecohmu?',
            'Which sound pattern trips you up most?',
            'รูปแบบเสียงแบบไหนที่ทำให้สับสนบ่อยที่สุด?',
            'Kiểu âm nào hay làm bạn nhầm nhất?',
          ),
          options: [
            CounselOption(id: 't23', label: t('Nada 2 (naik) dan Nada 3 (rendah/cekung) sering tertukar', 'Tone 2 (rising) vs Tone 3 (low dipping) blur together', 'เสียง 2 กับเสียง 3 ฟังคล้ายกันมาก', 'Thanh 2 và thanh 3 hay bị lẫn nhau')),
            CounselOption(id: 'initials', label: t('Konsonan mirip seperti z/c/s vs zh/ch/sh atau j/q/x', 'Similar initials like z/c/s vs zh/ch/sh or j/q/x', 'พยัญชนะคล้ายกัน เช่น z/c/s กับ zh/ch/sh หรือ j/q/x', 'Âm đầu gần giống như z/c/s với zh/ch/sh hay j/q/x')),
            CounselOption(id: 'speed', label: t('Saat jadi kalimat panjang, bunyinya terasa menyatu', 'In full sentences, the words blur together', 'พอเป็นประโยคยาว เสียงเชื่อมกันจนจับไม่ทัน', 'Vào câu dài âm dính liền khó bắt kịp')),
          ],
        ),
      'hanzi_twins' => CounselClarify(
          topicId: topicId,
          title: t('Hanzi mirip & bentuk huruf', 'Similar Hanzi & visual memory', 'ตัวอักษรจีนที่คล้ายกัน', 'Chữ Hán gần giống & mặt chữ'),
          dataMirror: topLeech != null
              ? t(
                  'Salah satu kata yang sedang butuh jangkar visual di catatanmu adalah ${topLeech.hanzi} (${topLeech.pinyin})${topLeech.confusedWith != null ? ' — sempat tertukar dengan ${topLeech.confusedWith}' : ''}.',
                  'One word needing a visual anchor in your log is ${topLeech.hanzi} (${topLeech.pinyin})${topLeech.confusedWith != null ? ' — mixed with ${topLeech.confusedWith}' : ''}.',
                  'หนึ่งในคำที่ควรย้ำภาพจำตอนนี้คือ ${topLeech.hanzi} (${topLeech.pinyin})${topLeech.confusedWith != null ? ' — เคยสับสนกับ ${topLeech.confusedWith}' : ''}',
                  'Một từ cần neo hình ảnh trong hồ sơ của bạn là ${topLeech.hanzi} (${topLeech.pinyin})${topLeech.confusedWith != null ? ' — từng nhầm với ${topLeech.confusedWith}' : ''}.',
                )
              : t(
                  'Otak mengingat Hanzi jauh lebih kuat saat bentuk radikal, makna, dan gerak tangan disambungkan bersama.',
                  'Memory locks Hanzi much better when radical meaning, sound, and hand-stroke motion work together.',
                  'สมองจำอักษรจีนได้แม่นกว่ามากเมื่อเชื่อมหมวดนำ ความหมาย และจังหวะการลากเส้นเข้าด้วยกัน',
                  'Não nhớ chữ Hán bền hơn nhiều khi nối ý nghĩa bộ thủ, âm đọc và động tác viết tay cùng lúc.',
                ),
          question: t(
            'Kesulitan bentuk Hanzi mana yang paling sering kamu alami?',
            'Which character snag happens to you most?',
            'ปัญหาจำรูปอักษรแบบไหนที่เจอบ่อยที่สุด?',
            'Kiểu vướng mặt chữ nào bạn hay gặp nhất?',
          ),
          options: [
            CounselOption(id: 'twins', label: t('Dua huruf bentuknya hampir sama sehingga salah pilih', 'Two characters look nearly identical', 'อักษรสองตัวหน้าตาคล้ายกันจนเลือกผิด', 'Hai chữ trông quá giống nên hay chọn nhầm')),
            CounselOption(id: 'stroke', label: t('Kenal sekilas, tapi lupa detail guratan intinya', 'Recognize vaguely, but forget inner details', 'คุ้นตาคร่าวๆ แต่ลืมรายละเอียดข้างใน', 'Nhìn quen thoáng qua nhưng quên chi tiết nét')),
            CounselOption(id: 'nopinyin', label: t('Begitu pinyin disembunyikan, langsung ragu membaca', 'Once pinyin disappears, reading feels shaky', 'พอปิดพินอินแล้วเริ่มไม่มั่นใจในการอ่าน', 'Ẩn phiên âm đi là lập tức thấy chới với')),
          ],
        ),
      'grammar_flow' => CounselClarify(
          topicId: topicId,
          title: t('Pola kalimat & tata bahasa', 'Grammar & sentence flow', 'ไวยากรณ์และโครงสร้างประโยค', 'Ngữ pháp & cách ghép câu'),
          dataMirror: t(
            'Pilar tata bahasamu saat ini di ${snap.pillars.length > 4 ? snap.pillars[4].score : weak.score}%. Struktur kalimat Mandarin punya logika urutan waktu-tempat-aksi yang sangat rapi begitu polanya terlihat.',
            'Your language structure pillar is currently at ${snap.pillars.length > 4 ? snap.pillars[4].score : weak.score}%. Chinese sentence order follows a crisp Time-Place-Action logic once the frame clicks.',
            'ด้านโครงสร้างภาษาตอนนี้อยู่ที่ ${snap.pillars.length > 4 ? snap.pillars[4].score : weak.score}% ประโยคจีนมีลำดับ เวลา-สถานที่-การกระทำ ที่เป็นระบบมากเมื่อจับโครงได้',
            'Trụ cột cấu trúc ngôn ngữ hiện ở mức ${snap.pillars.length > 4 ? snap.pillars[4].score : weak.score}%. Trật tự câu tiếng Trung theo mạch Thời gian–Địa điểm–Hành động rất rõ ràng khi nắm khung.',
          ),
          question: t(
            'Bagian merangkai kalimat mana yang paling sering bikin berhenti berpikir?',
            'Which sentence-building hurdle stops you most?',
            'จุดไหนของการแต่งประโยคที่ทำให้ชะงักบ่อยที่สุด?',
            'Khâu nào khi ghép câu hay khiến bạn khựng lại nhất?',
          ),
          options: [
            CounselOption(id: 'order', label: t('Urutan waktu, tempat, dan kata kerja sering terbalik', 'Time, place, and verb order get flipped', 'สลับลำดับเวลา สถานที่ และกริยาบ่อย', 'Hay đảo nhầm thứ tự thời gian, địa điểm và động từ')),
            CounselOption(id: 'particles', label: t('Bingung kapan pakai partikel seperti 了, 着, 过, atau 把', 'Unsure when to use particles like 了, 着, 过, or 把', 'ไม่แน่ใจว่าเมื่อไรควรใช้ 了, 着, 过 หรือ 把', 'Lúng túng khi nào dùng 了, 着, 过 hay 把')),
            CounselOption(id: 'combine', label: t('Tahu kosakatanya tapi bingung menyambung jadi kalimat utuh', 'Know the words but freeze when chaining a sentence', 'รู้คำศัพท์แต่ไม่รู้จะเชื่อมเป็นประโยคเต็มยังไง', 'Biết từ vựng nhưng khó nối thành câu hoàn chỉnh')),
          ],
        ),
      'speak_block' => CounselClarify(
          topicId: topicId,
          title: t('Paham baca, kaku saat bicara', 'Reading ok, speaking blocked', 'อ่านได้แต่พูดติดขัด', 'Hiểu khi đọc, ngại khi nói'),
          dataMirror: t(
            'Wajar sekali jika kemampuan mengenali (baca) lebih dulu matang daripada memproduksi (bicara) — keduanya memakai jalur refleks yang berbeda dan perlu jembatan bertahap.',
            'Recognizing words while reading naturally matures before speaking them — both use different reflexes and simply need a gentle bridge.',
            'การอ่านเข้าใจก่อนที่จะพูดได้คล่องเป็นเรื่องธรรมชาติมาก เพราะสมองใช้ทักษะรับสารและส่งสารคนละเส้นทาง แค่ต้องมีสะพานเชื่อมอย่างค่อยเป็นค่อยไป',
            'Đọc hiểu nhanh hơn nói là quy luật rất tự nhiên vì tiếp nhận và phản xạ nói dùng hai mạch khác nhau — chỉ cần một cây cầu luyện tập đúng nhịp.',
          ),
          question: t(
            'Apa yang paling sering menahanmu saat ingin mengucapkan kalimat Mandarin?',
            'What holds you back most when speaking aloud?',
            'อะไรมักทำให้คุณลังเลเวลาจะพูดภาษาจีนออกมา?',
            'Điều gì hay cản trở bạn nhất khi muốn nói tiếng Trung?',
          ),
          options: [
            CounselOption(id: 'afraid', label: t('Takut nadanya salah jadi malah ragu bersuara', 'Afraid of wrong tones so I hesitate to speak', 'กลัวออกเสียงวรรณยุกต์ผิดเลยไม่กล้าพูด', 'Sợ sai thanh điệu nên ngại mở miệng')),
            CounselOption(id: 'pinyin_crutch', label: t('Kalau tanpa pinyin di layar, susah mengingat cara bacanya', 'Hard to recall pronunciation without pinyin on screen', 'ถ้าไม่มีพินอินขึ้นหน้าจอจะนึกเสียงไม่ออก', 'Thiếu phiên âm trên màn hình là khó bật âm')),
            CounselOption(id: 'spontaneous', label: t('Bingung merespons spontan saat percakapan nyata', 'Freeze when answering spontaneously in conversation', 'นึกคำตอบไม่ทันเวลาต้องโต้ตอบจริง', 'Bí khi phải phản hồi tự nhiên trong hội thoại')),
          ],
        ),
      _ => CounselClarify(
          topicId: 'culture_bct',
          title: t(
            snap.bct ? 'Komunikasi kerja & budaya BCT' : 'Nuansa sopan santun & budaya',
            snap.bct ? 'Workplace BCT & cultural nuance' : 'Politeness & Chinese cultural nuance',
            snap.bct ? 'มารยาทการทำงานและ BCT' : 'มารยาทภาษาและวัฒนธรรมจีน',
            snap.bct ? 'Giao tiếp công sở BCT & văn hóa' : 'Sắc thái lịch sự & văn hóa',
          ),
          dataMirror: snap.bct
              ? t(
                  'Di dunia kerja Mandarin, pilar ${weak.label} (${weak.score}%) sedang paling tipis. Gaya komunikasi Tionghoa profesional sangat menghargai cara bicara yang halus dan menjaga muka kedua pihak.',
                  'In workplace Mandarin, your ${weak.label} pillar (${weak.score}%) is currently thinnest. Professional Chinese values indirect warmth and preserving mutual respect.',
                  'ในภาษาจีนธุรกิจ ด้าน${weak.label} (${weak.score}%) ยังบางที่สุด การสื่อสารแบบจีนมืออาชีพให้ความสำคัญกับความนุ่มนวลและการรักษาน้ำใจทั้งสองฝ่าย',
                  'Trong tiếng Trung công sở, mảng ${weak.label} (${weak.score}%) đang mỏng nhất. Giao tiếp công sở Trung Hoa rất coi trọng sự khéo léo và giữ thể diện cho đôi bên.',
                )
              : t(
                  'Dalam budaya Mandarin, kalimat yang benar secara tata bahasa bisa terdengar terlalu kaku jika terlalu langsung — sedikit pelunak membuatmu terdengar jauh lebih alami dan ramah.',
                  'In Chinese culture, a grammatically right sentence can sound blunt if too direct — small softeners make you sound warm and natural.',
                  'ในวัฒนธรรมจีน ประโยคที่ถูกไวยากรณ์อาจฟังดูห้วนไปหากพูดตรงเกินไป คำเชื่อมที่นุ่มนวลเพียงคำเดียวจะช่วยให้ฟังดูสุภาพและเป็นธรรมชาติขึ้นมาก',
                  'Trong văn hóa Trung Hoa, câu đúng ngữ pháp vẫn có thể nghe hơi cứng nếu nói quá thẳng — chỉ cần vài từ làm mềm là tự nhiên và thiện cảm hơn hẳn.',
                ),
          question: t(
            'Situasi komunikasi mana yang paling ingin kamu kuasai dulu?',
            'Which real-life communication setting matters most right now?',
            'สถานการณ์สื่อสารแบบไหนที่คุณอยากคล่องก่อน?',
            'Tình huống giao tiếp nào bạn muốn làm chủ trước?',
          ),
          options: [
            CounselOption(id: 'refuse', label: t('Menolak, mengoreksi, atau minta tolong dengan sopan', 'Declining, correcting, or asking politely', 'ปฏิเสธ ทักท้วง หรือขอความช่วยเหลืออย่างสุภาพ', 'Từ chối, góp ý hoặc nhờ vả khéo léo')),
            CounselOption(id: 'workplace', label: t('Situasi kantor: rapat, negosiasi, tenggat & klien', 'Office talk: meetings, clients, deadlines', 'สถานการณ์งาน: ประชุม ลูกค้า กำหนดส่งงาน', 'Công sở: họp hành, khách hàng, thương lượng')),
            CounselOption(id: 'register', label: t('Membedakan gaya bicara ke teman vs orang yang lebih tua/atasan', 'Casual with friends vs respectful with elders/seniors', 'แยกระดับภาษาคุยกับเพื่อน vs ผู้ใหญ่/หัวหน้า', 'Phân biệt cách nói thân mật với trang trọng')),
          ],
        ),
    };
  }

  // ---- Step 3: 3-Layer Evidence-Based Prescription + 3-Day Pact ----
  static CounselPrescription prescribe(App a, LaoshiSnapshot snap, String topicId, String optionId) {
    final l = a.lang;
    final cc = CounselCopy(l);
    String t(String id, String en, String th, String vi) => switch (l) {
          'en' => en,
          'th' => th,
          'vi' => vi,
          _ => id,
        };

    final peak = snap.peakHour != null ? '${snap.peakHour!.toString().padLeft(2, '0')}:00' : '20:00';
    final leechWords = [for (final item in snap.leeches) if (!item.isStarter && item.word != null) item.word!];
    final topLeech = snap.leeches.isNotEmpty ? snap.leeches.first : null;
    final weakTopic = snap.weakestBctTopic;
    final weakTopicLabel = weakTopic != null ? bctTopicName(weakTopic, l) : '';

    CounselPrescription build({
      required String empathy,
      required String diagnosis,
      required String tip,
      required CounselPactKind pactKind,
      required String actionLabel,
      required LaoshiAction action,
      String? payload,
      List<Word> words = const [],
    }) {
      return CounselPrescription(
        topicId: topicId,
        optionId: optionId,
        empathy: empathy,
        diagnosis: diagnosis,
        langCultureTip: tip,
        pactKind: pactKind,
        pactTitle: cc.pactName(pactKind),
        pactEffect: cc.pactEffect(pactKind),
        actionLabel: actionLabel,
        action: action,
        payload: payload,
        targetWords: words,
      );
    }

    switch (topicId) {
      case 'overwhelmed':
        final isFear = optionId == 'fear';
        return build(
          empathy: isFear
              ? t(
                  'Rasa takut melihat skor merah itu sangat manusiawi. Tapi kartu yang salah bukan tanda kamu gagal — justru itulah momen saat otakmu membuka ruang untuk menguatkan ingatan itu lagi.',
                  'Dreading red answers is deeply human. Missing a card is not failure — it is the exact moment your brain re-opens that memory and strengthens it.',
                  'ความกลัวที่จะตอบผิดเป็นเรื่องธรรมดามาก แต่การตอบพลาดไม่ใช่ความล้มเหลว มันคือจังหวะที่สมองเปิดทางให้จำคำนั้นได้แน่นขึ้นกว่าเดิม',
                  'Ngại thấy câu sai là tâm lý rất tự nhiên. Quên một thẻ không phải thất bại — đó chính là lúc não mở lại dấu vết trí nhớ để củng cố chắc hơn.',
                )
              : t(
                  'Saat tumpukan terasa terlalu tinggi, otak otomatis ingin menghindar — itu bukan malas, melainkan tanda beban hari ini perlu diperkecil dulu agar kamu pegang kendali lagi.',
                  'When a pile looks too steep, the mind naturally pulls away — that is not laziness, just a sign to shrink today’s load until you feel in control again.',
                  'เมื่อกองงานดูสูงเกินไป สมองจะอยากถอยโดยอัตโนมัติ นั่นไม่ใช่ความขี้เกียจ แต่เป็นสัญญาณว่าควรย่อภาระวันนี้ให้เล็กลงก่อน',
                  'Khi lượng thẻ quá cao, tâm trí tự nhiên muốn né — đó không phải lười, mà là tín hiệu cần thu nhỏ khối lượng hôm nay để lấy lại cảm giác làm chủ.',
                ),
          diagnosis: t(
            'Untuk 3 hari ke depan, kita hentikan kata baru dan cukup cicil porsi kecil 5–10 kartu per duduk. Mengulang sedikit dengan pikiran tenang jauh lebih efektif menstabilkan FSRS-6 daripada memaksa habis saat tegang.',
            'For the next 3 days, we pause new words and clear small 5–10 card bites. Calm micro-reviews stabilize FSRS-6 far better than forcing through while stressed.',
            'อีก 3 วันข้างหน้า เราจะพักคำใหม่และทยอยเก็บครั้งละ 5–10 การ์ด การทบทวนสั้นๆ แบบใจนิ่งช่วยให้ความจำ FSRS-6 มั่นคงกว่าการฝืนทำให้หมดตอนเครียด',
            'Trong 3 ngày tới, ta tạm dừng từ mới và chia nhỏ 5–10 thẻ mỗi lượt. Ôn ngắn trong tâm thế thoải mái giúp ổn định FSRS-6 tốt hơn nhiều so với ép học khi căng.',
          ),
          tip: t(
            'Prinsip belajar Mandarin yang awet di Tiongkok disebut 细水长流 (xì shuǐ cháng liú — air kecil yang mengalir panjang): 5 kartu setiap hari mengalahkan 80 kartu sekali lalu berhenti.',
            'A classic Chinese learning proverb says 细水长流 (xì shuǐ cháng liú — a thin stream flows far): 5 calm cards daily always beat 80 cards followed by burnout.',
            'สุภาษิตการเรียนของจีนกล่าวว่า 细水长流 (น้ำสายเล็กที่ไหลได้ยาวไกล) วันละ 5 การ์ดอย่างสบายใจ ชนะการอัด 80 การ์ดครั้งเดียวแล้วหยุดเสมอ',
            'Ngạn ngữ học tập Trung Hoa có câu 细水长流 (dòng nước nhỏ chảy dài lâu): 5 thẻ nhẹ nhàng mỗi ngày luôn thắng 80 thẻ dồn một lần rồi kiệt sức.',
          ),
          pactKind: CounselPactKind.recovery,
          actionLabel: snap.bct
              ? t('Cicil 6 Kartu BCT Santai', 'Clear 6 Calm BCT Cards', 'ทยอยเก็บ 6 คำ BCT เบาๆ', 'Ôn nhẹ 6 thẻ BCT')
              : t('Cicil 8 Kartu Paling Mendesak', 'Clear 8 Most Urgent Cards', 'ทยอยเก็บ 8 คำสำคัญก่อน', 'Ôn trước 8 thẻ cấp thiết'),
          action: snap.bct ? LaoshiAction.bctReview : LaoshiAction.preempt,
        );

      case 'burnout':
        final isBored = optionId == 'bored';
        return build(
          empathy: isBored
              ? t(
                  'Bosan bukan berarti minatmu hilang — otakmu cuma butuh ganti rasa dari kartu diam ke latihan yang lebih hidup seperti dengar atau bicara singkat.',
                  'Boredom does not mean you lost interest — your mind simply wants a change of texture from static cards to living sound or short speaking.',
                  'ความเบื่อไม่ได้แปลว่าหมดไฟ แค่สมองอยากเปลี่ยนบรรยากาศจากการ์ดนิ่งๆ ไปสู่เสียงและบทสนทนาที่มีชีวิตชีวาขึ้น',
                  'Chán không có nghĩa là hết hứng — não bạn chỉ đang cần đổi nhịp từ thẻ tĩnh sang luyện nghe hoặc nói ngắn sinh động hơn.',
                )
              : t(
                  'Di hari yang melelahkan, mengandalkan semangat saja memang cepat habis. Kamu tidak perlu sempurna setiap hari — cukup jaga percikan kecil agar benangnya tidak putus.',
                  'On draining days, relying on sheer willpower runs dry fast. You do not need perfection — just one tiny spark so the thread stays unbroken.',
                  'ในวันที่เหนื่อยล้า การพึ่งพาแรงใจอย่างเดียวมักหมดไว คุณไม่จำเป็นต้องสมบูรณ์แบบทุกวัน แค่รักษาประกายเล็กๆ ไว้ก็พอแล้ว',
                  'Những ngày mệt mỏi, chỉ dựa vào ý chí sẽ nhanh cạn. Bạn không cần hoàn hảo mỗi ngày — chỉ cần giữ một tia lửa nhỏ để mạch học không đứt.',
                ),
          diagnosis: t(
            'Kaitkan 3 menit belajar ke kebiasaan yang sudah ada di sekitar jam fokus terbaikmu ($peak) — misalnya "begitu selesai minum sore/malam, buka 1 sesi singkat". Kebiasaan yang punya jangkar jauh lebih ringan daripada menunggu sempat.',
            'Anchor 3 minutes to an existing cue near your sharpest hour ($peak) — e.g. "right after my evening tea, do one mini round." Anchored habits take far less effort than waiting to feel motivated.',
            'ผูกเวลาเรียน 3 นาทีไว้กับกิจวัตรเดิมช่วงเวลาที่สมองชัดที่สุด ($peak น.) เช่น "หลังดื่มน้ำหรือพักช่วงเย็น เปิดฝึกสั้นๆ 1 รอบ" นิสัยที่มีจุดยึดทำง่ายกว่าการรอให้มีอารมณ์อยากเรียนมาก',
            'Gắn 3 phút học vào một thói quen sẵn có quanh khung giờ tỉnh táo nhất của bạn ($peak) — ví dụ "vừa nghỉ tay là mở 1 lượt ngắn". Thói quen có điểm neo nhẹ hơn nhiều so với chờ có hứng.',
          ),
          tip: t(
            'Dalam tradisi belajar bahasa, variasi singkat (kartu -> dengar -> ucap 1 kalimat) menyegarkan kembali perhatian sekaligus memperkuat ingatan lewat indra berbeda.',
            'Brief mode shifts (card -> listen -> speak 1 line) refresh attention while weaving the same vocabulary through multiple senses.',
            'การสลับรูปแบบสั้นๆ (การ์ด -> ฟัง -> พูดตาม 1 ประโยค) ช่วยฟื้นสมาธิและเชื่อมคำศัพท์เดิมผ่านหลายประสาทสัมผัส',
            'Đổi nhịp ngắn (thẻ -> nghe -> nói 1 câu) vừa làm mới sự tập trung vừa khóa từ vựng qua nhiều giác quan cùng lúc.',
          ),
          pactKind: isBored ? CounselPactKind.speakCulture : CounselPactKind.steadyAnchor,
          actionLabel: isBored
              ? (snap.bct
                  ? t('Coba Bicara BCT Singkat', 'Try Short BCT Talk', 'ลองคุยธุรกิจ BCT สั้นๆ', 'Thử nói BCT ngắn')
                  : t('Ganti Suasana: Shadowing', 'Switch Pace: Shadowing', 'เปลี่ยนบรรยากาศ: ฝึกพูดตาม', 'Đổi gió: Luyện Shadowing'))
              : (snap.bct
                  ? t('Sesi Ringan BCT 3 Menit', '3-Min Light BCT Round', 'รอบเบาๆ BCT 3 นาที', 'Lượt BCT nhẹ 3 phút')
                  : t('Sesi Ringan 3 Menit', '3-Min Light Round', 'รอบเบาๆ 3 นาที', 'Lượt nhẹ 3 phút')),
          action: isBored
              ? (snap.bct ? LaoshiAction.bctTalk : LaoshiAction.shadowHsk)
              : (snap.bct ? LaoshiAction.bctReview : LaoshiAction.quick),
        );

      case 'stagnant':
        return build(
          empathy: t(
            'Merasa tidak maju saat skor sempat turun itu wajar — justru itu fase "konsolidasi", saat otakmu sedang memilah mana kata yang benar-benar menempel dan mana yang masih sekadar kenalan.',
            'Feeling stuck during a score dip is normal — it is actually a consolidation phase where your brain sorts true long-term memories from surface familiarity.',
            'การรู้สึกว่าไม่ก้าวหน้าตอนคะแนนแกว่งเป็นเรื่องปกติ จริงๆ นั่นคือช่วงจัดระเบียบความจำที่สมองกำลังคัดแยกว่าคำไหนจำได้จริงและคำไหนแค่คุ้นผ่านๆ',
            'Cảm giác chững lại khi điểm dao động là điều rất bình thường — thực chất đây là giai đoạn não đang lọc từ nhớ thật khỏi từ mới chỉ quen mặt.',
          ),
          diagnosis: t(
            'Alih-alih menambah banyak materi baru, cara paling cepat menembus stagnasi adalah memperlambat 1 detik sebelum menjawab dan membereskan 3–4 kata membandel yang terus menyedot akurasimu.',
            'Instead of piling on new material, the fastest breakthrough is pausing 1 extra second before tapping and clearing the 3–4 stubborn words pulling your accuracy down.',
            'แทนที่จะเร่งรับคำใหม่ วิธีทะลุทางตันที่เร็วที่สุดคือหยุดคิดเพิ่ม 1 วินาทีก่อนตอบ และเก็บกวาดคำที่ผิดซ้ำ 3–4 คำซึ่งดึงความแม่นยำลง',
            'Thay vì nạp thêm nhiều từ mới, cách bứt phá nhanh nhất là chậm lại 1 giây trước khi chọn và xử lý dứt điểm 3–4 từ hay sai nhất đang kéo tụt độ chính xác.',
          ),
          tip: t(
            'Usaha kecil mengingat kembali tepat sebelum lupa — meski terasa agak berat — justru melipatgandakan daya tahan memori FSRS-6 jauh lebih kuat daripada membaca ulang daftar dengan mudah.',
            'That slight effort to recall right before forgetting — even when it feels harder — multiplies long-term retention far more than effortless re-reading.',
            'ความพยายามนึกคำตอบในช่วงที่ใกล้จะลืม แม้จะรู้สึกหน่วงนิดหน่อย แต่ช่วยเพิ่มความทนทานของความจำได้มากกว่าการอ่านทวนง่ายๆ หลายเท่า',
            'Nỗ lực nho nhỏ để nhớ lại ngay sát lúc sắp quên — dù cảm giác hơi nặng — lại nhân độ bền trí nhớ gấp nhiều lần việc đọc lướt lại dễ dàng.',
          ),
          pactKind: CounselPactKind.hanziWrite,
          actionLabel: snap.bct
              ? t('Ulangi Kosakata Rawan BCT', 'Drill Shaky BCT Words', 'เจาะคำศัพท์ BCT ที่ยังไม่แม่น', 'Luyện từ BCT hay quên')
              : t('Bedah & Latih Kata Membandel', 'Drill Stubborn Words', 'เจาะฝึกคำที่ผิดซ้ำ', 'Luyện nhóm từ hay sai'),
          action: snap.bct ? LaoshiAction.bctReview : (leechWords.isNotEmpty ? LaoshiAction.leechDrill : LaoshiAction.quick),
          words: leechWords,
        );

      case 'exam_anxiety':
        return build(
          empathy: t(
            'Sedikit tegang sebelum ujian berarti kamu peduli — itu energi bagus selama tidak berubah jadi panik. Kita ubah rasa cemas menjadi peta langkah kecil yang jelas.',
            'Pre-exam nerves simply mean you care — useful focus as long as it stays calm. Let us turn that tension into a clear, small step-by-step map.',
            'ความตื่นเต้นก่อนสอบแปลว่าคุณใส่ใจ ซึ่งเปลี่ยนเป็นพลังโฟกัสที่ดีได้ เรามาแปลงความกังวลให้เป็นแผนสั้นๆ ที่มองเห็นชัดกัน',
            'Hơi hồi hộp trước kỳ thi nghĩa là bạn thật sự quan tâm — chỉ cần đừng để thành hoảng. Hãy đổi nỗi lo đó thành vài bước nhỏ rõ ràng.',
          ),
          diagnosis: t(
            'Strategi ujian paling efisien: 1 putaran simulasi singkat untuk melatih ketenangan napas terhadap waktu, lalu tambal 1 pilar terlemahmu — bukan mengulang semua bab secara acak.',
            'The highest-yield exam strategy: one timed mock round to train calm pacing under the clock, followed by patching your single weakest pillar rather than random cramming.',
            'กลยุทธ์สอบที่คุ้มค่าที่สุดคือ ซ้อมจับเวลา 1 รอบเพื่อให้ชินกับจังหวะเวลา แล้วค่อยเจาะอุดจุดอ่อนที่สุดเพียงด้านเดียว แทนการอ่านหว่านทั้งหมด',
            'Chiến lược thi hiệu quả nhất: 1 lượt thi thử bấm giờ để quen nhịp đồng hồ, sau đó vá đúng 1 trụ cột yếu nhất thay vì ôn dàn trải.',
          ),
          tip: t(
            'Saat menghadapi soal bacaan atau dengar HSK/BCT, baca pertanyaan atau kata kunci dulu sebelum teks/audio — dalam Mandarin, kata penghubung seperti 但是 (tetapi) dan 所以 (jadi) hampir selalu menandai letak jawaban.',
            'In HSK/BCT listening & reading, scan keywords first — connectors like 但是 (but) and 所以 (therefore) almost always signal where the real answer sits.',
            'ในข้อสอบฟัง/อ่าน HSK และ BCT ให้กวาดตาดูคำสำคัญก่อน คำเชื่อมอย่าง 但是 (แต่) และ 所以 (ดังนั้น) มักชี้ตำแหน่งคำตอบที่แท้จริงเสมอ',
            'Trong phần nghe/đọc HSK & BCT, hãy liếc từ khóa trước — các từ nối như 但是 (nhưng) và 所以 (vì vậy) gần như luôn đánh dấu chỗ chứa đáp án.',
          ),
          pactKind: CounselPactKind.examSprint,
          actionLabel: snap.bct
              ? t('Mulai Simulasi BCT Singkat', 'Start BCT Mock Round', 'เริ่มจำลองสอบ BCT', 'Mở đề thi thử BCT')
              : t('Mulai Simulasi CBT HSK', 'Start HSK CBT Mock', 'เริ่มข้อสอบจำลอง HSK', 'Mở đề thi thử HSK'),
          action: snap.bct ? LaoshiAction.bctMock : LaoshiAction.exam,
          payload: snap.bct ? a.bctBook : null,
        );

      case 'comeback':
        return build(
          empathy: t(
            'Selamat datang kembali. Tidak ada hukuman untuk jeda — pembelajar bahasa yang paling jauh justru adalah mereka yang berani kembali dengan tenang setiap kali sempat berhenti.',
            'Welcome back. There is zero penalty for taking a break — the learners who go farthest are simply those who return calmly whenever life pauses them.',
            'ยินดีต้อนรับกลับมา ไม่มีบทลงโทษสำหรับการพัก ผู้เรียนที่ไปได้ไกลที่สุดคือคนที่กล้ากลับมาเริ่มใหม่อย่างสบายใจทุกครั้งที่ชีวิตยุ่ง',
            'Chào mừng bạn quay lại. Nghỉ một quãng không hề có lỗi — người đi xa nhất chính là người bình tĩnh quay lại mỗi khi cuộc sống bận rộn.',
          ),
          diagnosis: t(
            'Jangan langsung mengejar semua antrean hari ini. Mulailah dengan 5 kartu akrab untuk menghangatkan jalur ingatanmu dulu — dalam 2–3 hari ritme alami FSRS-6 akan otomatis rapi kembali.',
            'Do not chase the whole backlog today. Start with 5 familiar cards to re-warm your memory pathways — within 2–3 days your FSRS-6 cadence will naturally rebalance.',
            'ไม่ต้องรีบเก็บค้างทั้งหมดในวันนี้ เริ่มจาก 5 คำที่คุ้นเคยเพื่ออุ่นเส้นทางความจำก่อน ภายใน 2–3 วันจังหวะ FSRS-6 จะกลับมาสมดุลเอง',
            'Đừng cố dọn sạch toàn bộ thẻ tồn hôm nay. Hãy bắt đầu với 5 thẻ quen để làm ấm mạch trí nhớ — chỉ sau 2–3 ngày nhịp FSRS-6 sẽ tự cân bằng lại.',
          ),
          tip: t(
            'Otak mengenali kembali jauh lebih cepat daripada belajar dari nol: satu sentuhan hangat hari ini langsung membangunkan banyak kosakata yang tadi terasa tertidur.',
            'Re-awakening a word takes a fraction of first-time effort: one warm touch today quickly revives dozens of sleeping words.',
            'การปลุกคำที่เคยเรียนใช้แรงน้อยกว่าการเรียนใหม่จากศูนย์มาก แค่ทักทายเบาๆ วันนี้ก็จะช่วยปลุกคำที่หลับอยู่ให้ตื่นขึ้นเร็วมาก',
            'Đánh thức lại từ cũ tốn rất ít công so với học từ đầu: chỉ một lượt ôn nhẹ hôm nay sẽ kéo rất nhiều từ tưởng quên sống dậy.',
          ),
          pactKind: CounselPactKind.recovery,
          actionLabel: snap.bct
              ? t('Pemanasan 5 Kartu BCT', 'Warm Up with 5 BCT Cards', 'อุ่นเครื่อง 5 คำ BCT', 'Khởi động 5 thẻ BCT')
              : t('Pemanasan 5 Kartu Akrab', 'Warm Up with 5 Familiar Cards', 'อุ่นเครื่อง 5 คำคุ้นเคย', 'Khởi động 5 thẻ quen'),
          action: snap.bct ? LaoshiAction.bctReview : LaoshiAction.quick,
        );

      case 'tones_ear':
        final isT23 = optionId == 't23';
        final isInit = optionId == 'initials';
        return build(
          empathy: t(
            'Telinga kita sejak kecil terbiasa menyaring bunyi bahasa ibu — jadi wajar sekali kalau nada dan gesekan konsonan Mandarin awalnya terasa saling menyerupai.',
            'Our ears grew up tuned to our native language — so it is completely normal for Mandarin tones and close consonants to sound alike at first.',
            'หูของเราคุ้นชินกับเสียงภาษาแม่มาตั้งแต่เด็ก จึงเป็นเรื่องธรรมดามากที่วรรณยุกต์และพยัญชนะบางคู่ของภาษาจีนจะฟังดูคล้ายกันในช่วงแรก',
            'Tai chúng ta vốn quen hệ âm tiếng mẹ đẻ — nên ban đầu thấy thanh điệu và một số phụ âm tiếng Trung giống nhau là điều hoàn toàn bình thường.',
          ),
          diagnosis: isT23
              ? t(
                  'Kunci membedakan Nada 2 vs Nada 3 bukan pada "naiknya", melainkan titik awalnya: Nada 3 jatuh sangat rendah di tenggorokan, sedangkan Nada 2 langsung meluncur naik ringan seperti bertanya "hah?".',
                  'The real cue separating Tone 2 from Tone 3 is not the rise, but the low floor: Tone 3 drops deep and creaky, while Tone 2 glides smoothly upward like asking "huh?".',
                  'เคล็ดลับแยกเสียง 2 กับเสียง 3 ไม่ใช่ตรงปลายที่ขึ้น แต่คือระดับต่ำสุด: เสียง 3 จะกดลงต่ำลึกในคอ ส่วนเสียง 2 จะไต่ขึ้นลื่นๆ เหมือนถามว่า "หือ?"',
                  'Điểm phân biệt thanh 2 và thanh 3 không nằm ở đoạn lên, mà ở đáy âm: thanh 3 hạ trầm sâu trong cổ, còn thanh 2 trượt nhẹ lên như câu hỏi ngắn.',
                )
              : isInit
                  ? t(
                      'Untuk membedakan z/c/s vs zh/ch/sh, perhatikan posisi ujung lidah: kelompok z/c/s lidah datar di belakang gigi depan, sedangkan zh/ch/sh lidah sedikit melengkung ke langit-langit.',
                      'For z/c/s vs zh/ch/sh, feel your tongue tip: z/c/s rests flat behind the front teeth, while zh/ch/sh curls slightly back toward the roof of the mouth.',
                      'การแยก z/c/s กับ zh/ch/sh ให้สังเกตปลายลิ้น: กลุ่ม z/c/s วางลิ้นราบหลังฟันหน้า ส่วน zh/ch/sh ม้วนปลายลิ้นแตะเพดานปากเล็กน้อย',
                      'Để phân biệt z/c/s và zh/ch/sh, hãy chú ý đầu lưỡi: nhóm z/c/s đặt phẳng sau răng cửa, còn nhóm zh/ch/sh hơi cong nhẹ lên vòm miệng.',
                    )
                  : t(
                      'Saat bunyi terasa menyatu di kalimat panjang, latih telinga menangkap "kelompok makna" (subjek · waktu · kata kerja) lewat latihan dengar singkat & menirukan irama kalimat.',
                      'When full sentences blur together, train your ear to catch meaning chunks (who · when · action) through focused listening and sentence shadowing.',
                      'เมื่อประโยคยาวฟังดูติดกัน ให้ฝึกหูจับเป็นช่วงความหมาย (ใคร · เมื่อไร · ทำอะไร) ผ่านการฟังสั้นๆ และการพูดตามจังหวะประโยค',
                      'Khi câu dài nghe dính liền, hãy luyện tai bắt theo cụm nghĩa (ai · lúc nào · làm gì) qua bài nghe ngắn kết hợp shadowing.',
                    ),
          tip: t(
            'Rahasia penutur asli: dalam percakapan sehari-hari, Nada 3 di depan nada lain hampir tidak pernah naik penuh — cukup dibaca rendah dan tenang (nada ketiga separuh). Itu sebabnya ucapan asli terdengar jauh lebih mengalir.',
            'Native speaker secret: in natural speech, Tone 3 before another tone rarely rises back up — it stays low and calm (half-third), which makes real Mandarin flow effortlessly.',
            'เคล็ดลับเจ้าของภาษา: ในการพูดจริง เสียง 3 ที่อยู่หน้าเสียงอื่นแทบไม่กระดกขึ้นเลย แค่กดเสียงต่ำนิ่งๆ (ครึ่งเสียงสาม) จึงทำให้ภาษาจีนจริงฟังดูไหลลื่นมาก',
            'Bí quyết của người bản xứ: khi nói tự nhiên, thanh 3 đứng trước thanh khác hầu như không vút lên mà chỉ giữ trầm gọn (nửa thanh 3), nhờ đó câu nói trôi chảy hơn nhiều.',
          ),
          pactKind: CounselPactKind.toneEar,
          actionLabel: optionId == 'speed'
              ? (snap.bct
                  ? t('Latih Shadowing Kalimat BCT', 'Practice BCT Shadowing', 'ฝึกพูดตามประโยค BCT', 'Luyện Shadowing BCT')
                  : t('Latih Shadowing Kalimat', 'Practice Sentence Shadowing', 'ฝึกพูดตามประโยค', 'Luyện Shadowing câu'))
              : t('Buka Latihan Telinga & Nada', 'Open Ear & Tone Drill', 'เปิดแบบฝึกฟังและวรรณยุกต์', 'Mở bài luyện nghe & thanh điệu'),
          action: optionId == 'speed'
              ? (snap.bct ? LaoshiAction.shadowBct : LaoshiAction.shadowHsk)
              : (snap.bct ? LaoshiAction.shadowBct : LaoshiAction.ear),
        );

      case 'hanzi_twins':
        return build(
          empathy: t(
            'Hanzi memang tidak bisa dihafal seperti alfabet Latin — merasa huruf mirip saling bertukar adalah tanda otakmu sedang berpindah dari membaca pinyin ke membaca bentuk utuh.',
            'Hanzi cannot be memorized like an alphabet — mixing up look-alike characters is actually a sign your brain is transitioning from pinyin to true visual reading.',
            'อักษรจีนจำแบบตัวอักษรภาษาอังกฤษไม่ได้ การสับสนตัวที่คล้ายกันคือสัญญาณว่าสมองกำลังเปลี่ยนผ่านจากการพึ่งพินอินไปสู่การอ่านรูปอักษรจริง',
            'Chữ Hán không thể nhớ như bảng chữ cái Latin — hay lẫn chữ giống nhau thực chất là dấu hiệu não đang chuyển từ đọc phiên âm sang nhận diện mặt chữ thật.',
          ),
          diagnosis: topLeech != null
              ? t(
                  'Coba bedah 1 huruf dulu (${topLeech.hanzi} · ${topLeech.pinyin}): cari bagian radikal maknanya, lalu tulis perlahan 1–2 kali di kotak 田字格. Gerak tangan mengunci jalur memori yang tidak tersentuh saat cuma menatap layar.',
                  'Dissect one character first (${topLeech.hanzi} · ${topLeech.pinyin}): spot its meaning radical, then trace it slowly 1–2 times in the 田字格 grid. Hand motion locks visual details that passive staring misses.',
                  'ลองเจาะทีละตัว (${topLeech.hanzi} · ${topLeech.pinyin}): มองหาหมวดนำความหมายแล้วลากเส้นช้าๆ 1–2 รอบในช่อง 田字格 การขยับมือช่วยล็อกรายละเอียดที่การมองผ่านๆ จับไม่ได้',
                  'Hãy mổ xẻ từng chữ một (${topLeech.hanzi} · ${topLeech.pinyin}): nhận ra bộ thủ mang nghĩa rồi viết chậm 1–2 lượt trong ô 田字格. Chuyển động tay khóa chi tiết mà nhìn lướt khó giữ.',
                )
              : t(
                  'Jangan hafalkan guratan satu-satu secara acak: pecah huruf jadi 2 bagian — sisi petunjuk makna dan sisi petunjuk bunyi — lalu tulis 1 kali di kotak 田字格.',
                  'Never memorize strokes blindly: split each character into its meaning clue and sound clue, then trace it once in the 田字格 grid.',
                  'อย่าจำขีดแบบสะเปะสะปะ ให้แบ่งตัวอักษรเป็นส่วนบอกความหมายกับส่วนบอกเสียง แล้วลองเขียน 1 รอบในช่อง 田字格',
                  'Đừng học thuộc từng nét rời rạc: tách chữ thành phần gợi nghĩa và phần gợi âm, rồi viết chậm 1 lần trong ô 田字格.',
                ),
          tip: t(
            'Lebih dari 80% Hanzi modern punya logika komponen (mis. 氵 selalu berhubungan dengan air/cairan, 讠 dengan kata/bahasa, 亻 dengan manusia). Begitu kamu mengenali 20 komponen utama, huruf baru tak lagi terlihat asing.',
            'Over 80% of modern Hanzi share component logic (e.g. 氵 relates to water, 讠 to speech, 亻 to people). Once you spot the core 20 radicals, new characters stop looking like random drawings.',
            'อักษรจีนสมัยใหม่กว่า 80% มีตรรกะของหมวดนำ (เช่น 氵 เกี่ยวกับน้ำ, 讠 เกี่ยวกับคำพูด, 亻 เกี่ยวกับคน) เมื่อคุ้นกับหมวดหลัก 20 ตัว คำใหม่จะไม่ดูเป็นภาพวาดสุ่มอีกต่อไป',
            'Hơn 80% chữ Hán hiện đại có logic bộ thủ rõ ràng (như 氵 liên quan đến nước, 讠 đến lời nói, 亻 đến con người). Nắm 20 bộ lõi là chữ mới hết xa lạ.',
          ),
          pactKind: CounselPactKind.hanziWrite,
          actionLabel: t('Tulis di Kotak 田字格 Sekarang', 'Practice in 田字格 Grid Now', 'ฝึกเขียนในช่อง 田字格 ตอนนี้', 'Viết trong ô 田字格 ngay'),
          action: LaoshiAction.writeSheet,
        );

      case 'grammar_flow':
        return build(
          empathy: t(
            'Tahu arti tiap kata tapi bingung menyambungnya itu fase paling wajar — karena bahasa Mandarin memotret kejadian dari latar besar dulu baru masuk ke tindakannya, berbeda dari kebiasaan urutan bahasa kita.',
            'Knowing every word yet freezing when building a sentence is completely natural — Mandarin frames the big backdrop first before the action, unlike everyday word order in many other languages.',
            'รู้ความหมายทุกคำแต่เชื่อมประโยคไม่ถูกเป็นช่วงที่เจอกันทุกคน เพราะภาษาจีนวางฉากใหญ่ก่อนแล้วค่อยเข้าสู่การกระทำ ซึ่งต่างจากลำดับคำที่คุ้นเคย',
            'Biết nghĩa từng từ nhưng lúng túng khi ghép câu là điều ai cũng gặp — tiếng Trung đặt bối cảnh lớn trước rồi mới tới hành động, khác thói quen trật tự câu quen thuộc.',
          ),
          diagnosis: optionId == 'particles'
              ? t(
                  'Kunci cepat partikel: 了 menandai perubahan keadaan atau aksi selesai dalam bingkai waktu; 着 menandai keadaan yang sedang bertahan (mis. pintu terbuka); 过 menandai pengalaman pernah terjadi. Latih lewat 3 contoh kalimat pendek, bukan definisi panjang.',
                  'Quick particle compass: 了 marks a change of state or completed event; 着 marks a lasting state (e.g. a door staying open); 过 marks past life experience. Anchor each with 3 short example sentences.',
                  'หลักจำคำเสริมแบบสั้น: 了 บอกการเปลี่ยนแปลงหรือเหตุการณ์ที่จบลง; 着 บอกสภาพที่คงอยู่ (เช่น ประตูเปิดค้างไว้); 过 บอกประสบการณ์ที่เคยผ่านมา จำผ่านประโยคตัวอย่างสั้นๆ 3 ประโยคจะแม่นกว่าจำนิยามยาว',
                  'Mẹo nhanh cho trợ từ: 了 đánh dấu thay đổi trạng thái hoặc hành động hoàn tất; 着 chỉ trạng thái đang duy trì; 过 chỉ trải nghiệm từng có. Neo bằng 3 câu ngắn sẽ nhớ bền hơn định nghĩa dài.',
                )
              : t(
                  'Gunakan bingkai emas kalimat Mandarin: [Siapa] + [Kapan] + [Di mana] + [Melakukan apa]. Begitu tempat dan waktu ditaruh sebelum kata kerja, 80% kalimat HSK 1–6 langsung terasa alami.',
                  'Use Mandarin’s golden frame: [Who] + [When] + [Where] + [Does what]. Once time and place sit before the verb, 80% of HSK 1–6 sentences immediately click into place.',
                  'ใช้โครงทองของประโยคจีน: [ใคร] + [เมื่อไร] + [ที่ไหน] + [ทำอะไร] แค่วางเวลาและสถานที่ไว้หน้ากริยา ประโยค HSK 1–6 กว่า 80% จะเป็นธรรมชาติทันที',
                  'Dùng khung vàng của câu tiếng Trung: [Ai] + [Khi nào] + [Ở đâu] + [Làm gì]. Chỉ cần đặt thời gian và địa điểm trước động từ là 80% câu HSK 1–6 tự nhiên ngay.',
                ),
          tip: t(
            'Cara pikir budaya Mandarin adalah "bingkai besar -> rincian kecil": dari tahun -> bulan -> hari, dari negara -> kota -> jalan, dan dari latar waktu/tempat -> aksi inti.',
            'Chinese cultural framing always zooms from big to small: year -> month -> day, country -> city -> street, and time/place backdrop -> core action.',
            'วิธีคิดของภาษาและวัฒนธรรมจีนเรียงจาก "กรอบใหญ่ -> รายละเอียดเล็ก" เสมอ เช่น ปี -> เดือน -> วัน, ประเทศ -> เมือง -> ถนน และฉากเวลา/สถานที่ -> การกระทำหลัก',
            'Tư duy ngôn ngữ – văn hóa Trung Hoa luôn đi từ "khung lớn -> chi tiết nhỏ": năm -> tháng -> ngày, quốc gia -> thành phố -> đường, và bối cảnh -> hành động chính.',
          ),
          pactKind: CounselPactKind.grammar,
          actionLabel: t('Buka Buku Pola Tata Bahasa', 'Open Grammar Pattern Book', 'เปิดคู่มือโครงสร้างไวยากรณ์', 'Mở Sổ Mẫu Câu Ngữ Pháp'),
          action: LaoshiAction.grammar,
        );

      case 'speak_block':
        return build(
          empathy: t(
            'Takut salah nada saat bersuara adalah hambatan nomor satu pembelajar Mandarin di seluruh dunia — padahal lidah baru bisa lentur justru setelah berani meniru suara pelan-pelan.',
            'Fearing wrong tones is the #1 speaking block worldwide — yet pronunciation only loosens up once you gently echo real rhythm out loud.',
            'ความกลัวออกเสียงผิดคืออุปสรรคอันดับหนึ่งของคนเรียนจีนทั่วโลก แต่ลิ้นจะคล่องขึ้นได้ก็ต่อเมื่อเริ่มเลียนแบบจังหวะเสียงเบาๆ ออกมาจริง',
            'Sợ sai thanh điệu là rào cản số 1 khi nói tiếng Trung — nhưng miệng chỉ linh hoạt khi bạn mạnh dạn bắt chước theo nhịp câu thật thật chậm rãi.',
          ),
          diagnosis: optionId == 'spontaneous'
              ? t(
                  'Untuk mematahkan "blank saat balas spontan", jangan menyusun kalimat dari nol di kepala — simpan 3–4 frasa pembuka siap pakai di latihan percakapan harian agar mulutmu sempat mengambil napas.',
                  'To break freezing in live replies, stop building sentences from scratch — keep 3–4 ready opening phrases via daily dialogue drills so your mind gets breathing room.',
                  'เพื่อแก้อาการคิดคำตอบไม่ทัน อย่าแต่งประโยคใหม่ตั้งแต่ศูนย์ ให้สะสมวลีเปิดประโยคที่ใช้บ่อยผ่านการฝึกสนทนาจริง',
                  'Để hết bị đơ khi phản xạ, đừng ghép câu từ số 0 trong đầu — hãy tập sẵn 3–4 mẫu mở lời qua hội thoại thực tế để có nhịp thở.',
                )
              : t(
                  'Jembatan terbaik dari baca ke bicara adalah meniru kalimat utuh 1 langkah di belakang audio (shadowing) dengan suara sedang — fokus pada alunan kalimat dulu, baru rapikan satu per satu.',
                  'The smoothest bridge from reading to speaking is shadowing whole sentences right behind the audio — ride the sentence melody first, then polish details.',
                  'สะพานเชื่อมจากการอ่านไปสู่การพูดที่ดีที่สุดคือการพูดตามทั้งประโยค (Shadowing) โฟกัสที่ทำนองและจังหวะประโยคก่อนแล้วค่อยเก็บรายละเอียด',
                  'Cây cầu êm nhất từ đọc sang nói là shadowing trọn câu ngay sau giọng đọc — bắt lấy giai điệu câu trước rồi mới tinh chỉnh từng âm.',
                ),
          tip: t(
            'Dalam percakapan Mandarin nyata, penutur asli sangat memaklumi aksen orang asing selama ritme jeda dan konteks kalimatmu jelas — keberanian menyambung kalimat jauh lebih dihargai daripada kesempurnaan buku teks.',
            'In real Chinese conversations, native speakers warmly understand learners as long as your phrasing rhythm and context are clear — willing communication always earns more goodwill than textbook perfection.',
            'ในการสนทนาจริง เจ้าของภาษาเข้าใจและเอ็นดูผู้เรียนต่างชาติมาก ตราบใดที่จังหวะและบริบทสื่อความได้ ความกล้าสื่อสารสำคัญกว่าความเป๊ะตามตำราเสมอ',
            'Trong giao tiếp thực tế, người bản xứ rất thông cảm với người học miễn là nhịp ngắt câu và ngữ cảnh rõ ràng — sự chủ động luôn được trân trọng hơn sự hoàn hảo sách vở.',
          ),
          pactKind: CounselPactKind.speakCulture,
          actionLabel: optionId == 'spontaneous'
              ? (snap.bct
                  ? t('Buka Simulasi Bicara BCT', 'Open BCT Roleplay', 'เปิดจำลองคุยธุรกิจ BCT', 'Mở mô phỏng nói BCT')
                  : t('Buka Percakapan Sehari-hari', 'Open Daily Conversation', 'เปิดบทสนทนาประจำวัน', 'Mở Hội thoại hằng ngày'))
              : (snap.bct
                  ? t('Mulai Shadowing BCT', 'Start BCT Shadowing', 'เริ่มฝึกพูดตาม BCT', 'Bắt đầu Shadowing BCT')
                  : t('Mulai Shadowing Kalimat', 'Start Sentence Shadowing', 'เริ่มฝึกพูดตามประโยค', 'Bắt đầu Shadowing câu')),
          action: optionId == 'spontaneous'
              ? (snap.bct ? LaoshiAction.bctTalk : LaoshiAction.dailyTalk)
              : (snap.bct ? LaoshiAction.shadowBct : LaoshiAction.shadowHsk),
        );

      default: // culture_bct
        final isRefuse = optionId == 'refuse';
        final isWork = optionId == 'workplace' || snap.bct;
        return build(
          empathy: t(
            'Memperhatikan rasa bahasa dan sopan santun berarti levelmu sudah melampaui sekadar menghafal kata — inilah bagian yang membuat lawan bicara Mandarin merasa sangat dihargai.',
            'Caring about tone and politeness means you have already moved beyond raw memorization — this is what makes Chinese speakers feel genuinely respected.',
            'การใส่ใจน้ำเสียงและมารยาทภาษาแปลว่าคุณก้าวข้ามการท่องศัพท์ไปแล้ว นี่คือสิ่งที่ทำให้คู่สนทนาชาวจีนรู้สึกประทับใจและให้เกียรติอย่างแท้จริง',
            'Để tâm đến sắc thái lịch sự nghĩa là bạn đã vượt qua mức học thuộc từ đơn thuần — đây chính là điều khiến người đối thoại cảm thấy được tôn trọng.',
          ),
          diagnosis: isRefuse
              ? t(
                  'Dalam komunikasi Tionghoa, menolak langsung dengan 不行 (tidak bisa) sering terdengar keras. Gunakan pelunak seperti 不太方便 (kurang memungkinkan), 恐怕… (khawatirnya…), atau 不好意思 (maaf merepotkan) sebelum menyampaikan alasan.',
                  'Saying a flat 不行 (no / cannot) often feels harsh in Chinese. Soften refusals with 不太方便 (a bit inconvenient), 恐怕… (I am afraid…), or 不好意思 (sorry to trouble you) before giving your reason.',
                  'การปฏิเสธตรงๆ ว่า 不行 มักฟังดูแข็งเกินไปในวัฒนธรรมจีน ลองใช้คำเชื่อมอย่าง 不太方便 (อาจไม่ค่อยสะดวก), 恐怕… (เกรงว่า…), หรือ 不好意思 (ขอโทษที่รบกวน) นำก่อนบอกเหตุผล',
                  'Từ chối thẳng bằng 不行 thường nghe khá gắt. Hãy thêm lớp làm mềm như 不太方便 (hơi bất tiện), 恐怕… (e rằng…), hoặc 不好意思 (ngại quá) trước khi nêu lý do.',
                )
              : isWork
                  ? t(
                      'Di situasi kerja BCT${weakTopicLabel.isNotEmpty ? ' (terutama topik $weakTopicLabel)' : ''}, dahulukan apresiasi singkat seperti 辛苦了 (terima kasih atas kerja kerasnya) atau 感谢您的支持 (terima kasih atas dukungannya) sebelum masuk ke permintaan atau negosiasi.',
                      'In BCT workplace settings${weakTopicLabel.isNotEmpty ? ' (especially $weakTopicLabel)' : ''}, lead with warm acknowledgment like 辛苦了 (thank you for your hard work) or 感谢您的支持 (thank you for your support) before making requests or negotiating.',
                      'ในการทำงาน BCT${weakTopicLabel.isNotEmpty ? ' (โดยเฉพาะหัวข้อ $weakTopicLabel)' : ''} เริ่มด้วยการให้เกียรติสั้นๆ เช่น 辛苦了 หรือ 感谢您的支持 ก่อนเข้าสู่คำขอหรือการเจรจา',
                      'Trong môi trường BCT${weakTopicLabel.isNotEmpty ? ' (đặc biệt chủ đề $weakTopicLabel)' : ''}, hãy mở đầu bằng lời ghi nhận như 辛苦了 hoặc 感谢您的支持 trước khi đề xuất hay thương lượng.',
                    )
                  : t(
                      'Gunakan 您 (nín) untuk atasan, klien, atau orang yang lebih tua, dan tambah 请问 (qǐngwèn — permisi tanya) di awal pertanyaan — dua kata kecil ini langsung mengangkat kesan profesional dan ramah.',
                      'Use 您 (nín) with seniors, clients, or elders, and open questions with 请问 (qǐngwèn — may I ask) — these two tiny touches immediately signal warmth and respect.',
                      'ใช้ 您 กับผู้ใหญ่ หัวหน้า หรือลูกค้า และขึ้นต้นคำถามด้วย 请问 (ขออนุญาตสอบถาม) เพียงสองคำเล็กๆ นี้ช่วยยกระดับความสุภาพและมืออาชีพได้ทันที',
                      'Dùng 您 với cấp trên, khách hàng hay người lớn tuổi, và mở câu hỏi bằng 请问 (xin hỏi) — hai từ nhỏ này lập tức tạo ấn tượng lịch sự và chuyên nghiệp.',
                    ),
          tip: t(
            'Budaya komunikasi Tionghoa menjaga "keharmonisan & muka" (面子 miànzi): menyampaikan koreksi lewat sudut pandang "kita" (我们可以… / kita bisa…) jauh lebih diterima daripada menunjuk "kamu salah".',
            'Chinese communication protects harmony and mutual face (面子 miànzi): framing suggestions around "we" (我们可以… / we could…) lands far warmer than pointing out mistakes directly.',
            'วัฒนธรรมการสื่อสารจีนให้ความสำคัญกับความกลมเกลียวและการรักษาหน้า (面子): การเสนอทางออกในมุม "พวกเรา" (我们可以…) ได้รับการตอบรับดีกว่าการชี้ความผิดตรงๆ เสมอ',
            'Văn hóa giao tiếp Trung Hoa đề cao sự hài hòa và giữ thể diện (面子): góp ý theo hướng "chúng ta" (我们可以…) luôn dễ được đón nhận hơn chỉ thẳng lỗi sai.',
          ),
          pactKind: CounselPactKind.speakCulture,
          actionLabel: isWork
              ? t('Latih Simulasi Bicara BCT', 'Practice BCT Roleplay', 'ฝึกจำลองคุยธุรกิจ BCT', 'Luyện mô phỏng nói BCT')
              : t('Latih Percakapan Sehari-hari', 'Practice Daily Conversation', 'ฝึกบทสนทนาประจำวัน', 'Luyện Hội thoại hằng ngày'),
          action: isWork ? LaoshiAction.bctTalk : LaoshiAction.dailyTalk,
        );
    }
  }
}
