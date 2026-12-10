#!/usr/bin/env python3
"""The fourth turn of the first ten daily dialogues of each HSK level (Claude, Dec 2026).

Those 60 dialogues ended on one of eight generic wrap-up questions ("太好了！还有什么需要我帮忙的吗？", "整体安排都很清楚了。
如果{slot}之前…", …) shared by ten or more dialogues, so the last turn taught nothing about the scene and fed the same words
into every chapter. Each now ends on a question that belongs to its own scene and leads into its closing line.

Edit the texts here, then run:  python3 content/speak/closing_turns.py
It replaces turn 4 of these dialogues inside content/speak/daily_talk.json (pinyin read by sentence_pinyin.py) and
checks every hanzi against the font subset. {slot} is the dialogue's own time slot (its `vars`).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bct_missions as bm  # noqa: E402  (py(), tr(), paths)

# id: (the partner says [zh, id, en, th, vi], keywords [(hanzi, id, en, th, vi)], accepted words, model answer [5])
T = {
    # ------------------------------------------------------------------ HSK 1 ({slot}: 明天上午 / 今天下午)
    'h1-01': (['我{slot}去学校学习汉语，你想一起去吗？', '{slot} aku mau belajar bahasa Mandarin di sekolah, kamu mau ikut?', 'I am going to school to study Chinese {slot}. Do you want to come?', '{slot}ฉันจะไปเรียนภาษาจีนที่โรงเรียน อยากไปด้วยไหม', '{slot} mình đến trường học tiếng Trung, bạn muốn đi cùng không?'],
              [('一起', 'bersama', 'together', 'ด้วยกัน', 'cùng nhau'), ('想', 'mau', 'want', 'อยาก', 'muốn')],
              '想|好|一起|去|可以|没问题|有时间',
              ['好，我想和你一起去！', 'Boleh, aku mau pergi bersamamu!', 'Sure, I would like to go with you!', 'ได้สิ อยากไปด้วยกัน', 'Được chứ, mình muốn đi cùng bạn!']),
    'h1-02': (['好的。您还要吃什么吗？', 'Baik. Masih mau makan apa lagi?', 'Sure. Would you like anything else to eat?', 'ได้ครับ ต้องการทานอะไรอีกไหมครับ', 'Vâng. Anh/chị còn muốn ăn gì nữa không?'],
              [('不要了', 'tidak usah lagi', 'no more', 'ไม่เอาแล้ว', 'không cần nữa'), ('谢谢', 'terima kasih', 'thank you', 'ขอบคุณ', 'cảm ơn')],
              '不要|不用|就这些|够了|还要|谢谢|没有',
              ['不要了，谢谢。', 'Tidak usah, terima kasih.', 'No more, thank you.', 'ไม่แล้วครับ ขอบคุณ', 'Không cần nữa, cảm ơn.']),
    'h1-03': (['这个水果也很好吃，你要吗？', 'Buah ini juga enak, mau?', 'This fruit is good too. Would you like some?', 'ผลไม้นี้ก็อร่อยนะ เอาไหม', 'Loại quả này cũng ngon lắm, bạn lấy không?'],
              [('下次', 'lain kali', 'next time', 'ครั้งหน้า', 'lần sau'), ('不要', 'tidak mau', "don't want", 'ไม่เอา', 'không lấy')],
              '不要|下次|再|要|好|谢谢|一个',
              ['今天不要了，谢谢，下次再买。', 'Hari ini tidak dulu, terima kasih, lain kali saya beli.', "Not today, thanks. I'll buy some next time.", 'วันนี้ไม่เอาครับ ขอบคุณ ไว้ครั้งหน้าจะมาซื้อ', 'Hôm nay thôi, cảm ơn, lần sau mình mua.']),
    'h1-04': (['好！我们在哪儿见？电影院门口吗？', 'Oke! Kita ketemu di mana? Di depan bioskop?', 'Great! Where shall we meet? At the cinema entrance?', 'ได้ เจอกันที่ไหน หน้าโรงหนังไหม', 'Được! Mình gặp nhau ở đâu? Trước cửa rạp chiếu phim nhé?'],
              [('门口', 'depan pintu', 'entrance', 'หน้าประตู', 'cửa'), ('见', 'bertemu', 'meet', 'เจอ', 'gặp')],
              '门口|见|电影院|好|可以|学校|那儿',
              ['好，我们在电影院门口见。', 'Oke, kita ketemu di depan bioskop.', "OK, let's meet at the cinema entrance.", 'ได้ เจอกันหน้าโรงหนัง', 'Được, mình gặp ở cửa rạp chiếu phim.']),
    'h1-05': (['你星期天和家人做什么？', 'Hari Minggu kamu ngapain dengan keluarga?', 'What do you do with your family on Sundays?', 'วันอาทิตย์คุณทำอะไรกับครอบครัว', 'Chủ nhật bạn làm gì với gia đình?'],
              [('家人', 'keluarga', 'family', 'ครอบครัว', 'gia đình'), ('一起', 'bersama', 'together', 'ด้วยกัน', 'cùng nhau')],
              '家人|一起|吃饭|看|去|休息|星期|爸爸|妈妈',
              ['星期天我和家人一起吃饭、看电视。', 'Hari Minggu saya makan dan nonton TV bersama keluarga.', 'On Sundays I eat and watch TV with my family.', 'วันอาทิตย์ฉันกินข้าวและดูทีวีกับครอบครัว', 'Chủ nhật mình ăn cơm, xem tivi cùng gia đình.']),
    'h1-06': (['好的。您要大杯还是小杯？', 'Baik. Mau gelas besar atau kecil?', 'Sure. Large or small?', 'ได้ค่ะ แก้วใหญ่หรือแก้วเล็กคะ', 'Vâng. Bạn lấy ly lớn hay ly nhỏ?'],
              [('大杯', 'gelas besar', 'large', 'แก้วใหญ่', 'ly lớn'), ('小杯', 'gelas kecil', 'small', 'แก้วเล็ก', 'ly nhỏ')],
              '大|小|杯|中|要|谢谢',
              ['我要大杯的，谢谢。', 'Saya mau yang besar, terima kasih.', 'A large one, please.', 'เอาแก้วใหญ่ครับ ขอบคุณ', 'Cho mình ly lớn, cảm ơn.']),
    'h1-07': (['{slot}你要出去吗？外面可能有点冷。', '{slot} kamu mau keluar? Di luar mungkin agak dingin.', 'Are you going out {slot}? It may be a bit cold outside.', '{slot}จะออกไปข้างนอกไหม ข้างนอกอาจจะหนาวหน่อย', '{slot} bạn có ra ngoài không? Bên ngoài có thể hơi lạnh.'],
              [('衣服', 'baju', 'clothes', 'เสื้อผ้า', 'quần áo'), ('穿', 'memakai', 'wear', 'สวม', 'mặc')],
              '穿|衣服|出去|不出去|在家|要|冷',
              ['要，我会多穿一件衣服。', 'Iya, saya akan pakai baju lebih tebal.', "Yes, I'll put on an extra layer.", 'ไป จะใส่เสื้อเพิ่มอีกตัว', 'Có, mình sẽ mặc thêm một chiếc áo.']),
    'h1-08': (['好的。你是学生吗？学生买书便宜一点。', 'Baik. Kamu pelajar? Pelajar dapat harga sedikit lebih murah.', 'Sure. Are you a student? Students get it a little cheaper.', 'ได้ครับ เป็นนักเรียนไหม นักเรียนซื้อถูกลงหน่อย', 'Được. Bạn là sinh viên à? Sinh viên mua rẻ hơn một chút.'],
              [('学生', 'pelajar', 'student', 'นักเรียน', 'học sinh'), ('大学', 'universitas', 'university', 'มหาวิทยาลัย', 'đại học')],
              '是|学生|不是|大学|工作',
              ['是，我是大学生。', 'Ya, saya mahasiswa.', "Yes, I'm a university student.", 'ใช่ ผมเป็นนักศึกษา', 'Vâng, mình là sinh viên đại học.']),
    'h1-09': (['好。我们几点见？六点可以吗？', 'Oke. Kita ketemu jam berapa? Jam enam bisa?', 'OK. What time shall we meet? Is six all right?', 'โอเค เจอกันกี่โมง หกโมงได้ไหม', 'Được. Mấy giờ mình gặp? Sáu giờ được không?'],
              [('几点', 'jam berapa', 'what time', 'กี่โมง', 'mấy giờ'), ('可以', 'bisa', 'OK / can', 'ได้', 'được')],
              '可以|点|好|没问题|见|行',
              ['可以，六点见。', 'Bisa, sampai jam enam.', 'Sure, see you at six.', 'ได้ เจอกันหกโมง', 'Được, sáu giờ gặp.']),
    'h1-10': (['那我们{slot}一起喝咖啡，好吗？', 'Kalau begitu {slot} kita minum kopi bareng, ya?', "Then let's have coffee together {slot}, OK?", 'งั้น{slot}ไปดื่มกาแฟด้วยกันนะ', 'Vậy {slot} mình đi uống cà phê nhé?'],
              [('咖啡', 'kopi', 'coffee', 'กาแฟ', 'cà phê'), ('请', 'mentraktir', 'treat', 'เลี้ยง', 'mời')],
              '好|可以|请|一起|喝|没问题|有空',
              ['好啊，我请你！', 'Boleh, aku yang traktir!', 'Sure, my treat!', 'ได้สิ ฉันเลี้ยงเอง', 'Được chứ, mình mời!']),
    # ------------------------------------------------------------------ HSK 2 ({slot}: 明天上午 / 明天下午)
    'h2-01': (['对了，你是第一次来这儿吗？', 'Ngomong-ngomong, ini pertama kali kamu ke sini?', 'By the way, is this your first time here?', 'ว่าแต่ มาที่นี่ครั้งแรกเหรอ', 'À mà, đây là lần đầu bạn đến đây à?'],
              [('第一次', 'pertama kali', 'first time', 'ครั้งแรก', 'lần đầu'), ('旅游', 'berwisata', 'travel', 'ท่องเที่ยว', 'du lịch')],
              '第一次|是|不是|旅游|来过|工作|学习',
              ['是的，我第一次来这儿旅游，谢谢您！', 'Iya, ini pertama kali saya berwisata ke sini, terima kasih!', "Yes, it's my first trip here. Thank you!", 'ใช่ มาเที่ยวที่นี่ครั้งแรก ขอบคุณนะครับ', 'Đúng vậy, lần đầu mình đến đây du lịch, cảm ơn ông!']),
    'h2-02': (['您是去坐火车吗？要我帮您拿一下箱子吗？', 'Anda mau naik kereta? Perlu saya bantu bawakan koper?', 'Are you catching a train? Shall I help you with your suitcase?', 'จะไปขึ้นรถไฟใช่ไหมครับ ให้ช่วยยกกระเป๋าไหม', 'Anh/chị đi tàu à? Để tôi giúp xách vali nhé?'],
              [('不用', 'tidak usah', 'no need', 'ไม่ต้อง', 'không cần'), ('箱子', 'koper', 'suitcase', 'กระเป๋าเดินทาง', 'vali')],
              '不用|箱子|谢谢|好|帮|重|可以',
              ['不用了，箱子不重，谢谢师傅。', 'Tidak usah, kopernya tidak berat, terima kasih, Pak.', "No need, it isn't heavy. Thanks.", 'ไม่ต้องครับ กระเป๋าไม่หนัก ขอบคุณครับ', 'Không cần đâu, vali không nặng, cảm ơn bác tài.']),
    'h2-03': (['一共五百五十三元。请给我看一下您的护照。', 'Totalnya 553 yuan. Tolong perlihatkan paspor Anda.', "That's 553 yuan. Please show me your passport.", 'ทั้งหมดห้าร้อยห้าสิบสามหยวน ขอดูพาสปอร์ตด้วยค่ะ', 'Tổng cộng 553 tệ. Vui lòng cho xem hộ chiếu.'],
              [('护照', 'paspor', 'passport', 'พาสปอร์ต', 'hộ chiếu'), ('这是', 'ini', 'here is', 'นี่คือ', 'đây là')],
              '护照|这是|给|好的|身份证',
              ['好的，这是我的护照。', 'Baik, ini paspor saya.', "Sure, here's my passport.", 'ได้ครับ นี่พาสปอร์ตของผม', 'Vâng, đây là hộ chiếu của tôi.']),
    'h2-04': (['请问有人过生日吗？需要我们准备蛋糕吗？', 'Apakah ada yang berulang tahun? Perlu kami siapkan kue?', 'Is anyone celebrating a birthday? Shall we prepare a cake?', 'มีใครฉลองวันเกิดไหมคะ ให้เราเตรียมเค้กไหม', 'Có ai sinh nhật không ạ? Có cần chúng tôi chuẩn bị bánh kem không?'],
              [('不用', 'tidak usah', 'no need', 'ไม่ต้อง', 'không cần'), ('朋友', 'teman', 'friend', 'เพื่อน', 'bạn bè')],
              '不用|需要|生日|蛋糕|朋友|吃饭|没有',
              ['不用了，我们只是朋友一起吃饭。', 'Tidak usah, kami hanya makan bersama teman.', "No need, we're just friends having dinner.", 'ไม่ต้องครับ แค่เพื่อนๆ มากินข้าวกัน', 'Không cần đâu, chỉ là bạn bè ăn cùng nhau.']),
    'h2-05': (['我的球拍坏了，你能多带一个吗？', 'Raketku rusak, kamu bisa bawakan satu lagi?', 'My racket is broken. Could you bring a spare?', 'ไม้แบดของฉันพัง เอามาเผื่ออีกอันได้ไหม', 'Vợt của mình hỏng rồi, bạn mang thêm một cái được không?'],
              [('带', 'membawa', 'bring', 'เอามา', 'mang'), ('没问题', 'tidak masalah', 'no problem', 'ไม่มีปัญหา', 'không vấn đề')],
              '有|带|没问题|可以|好|给你',
              ['没问题，我给你带一个。', 'Tidak masalah, aku bawakan satu.', "No problem, I'll bring one for you.", 'ไม่มีปัญหา จะเอามาให้หนึ่งอัน', 'Không vấn đề, mình mang cho bạn một cái.']),
    'h2-06': (['这件今天便宜二十块。您还想看看裤子吗？', 'Kemeja ini hari ini 20 yuan lebih murah. Mau lihat celana juga?', 'This one is twenty yuan cheaper today. Would you like to see some trousers too?', 'ตัวนี้วันนี้ถูกลงยี่สิบหยวน อยากดูกางเกงด้วยไหมคะ', 'Áo này hôm nay rẻ hơn hai mươi tệ. Anh/chị có muốn xem quần không?'],
              [('裤子', 'celana', 'trousers', 'กางเกง', 'quần'), ('就', 'saja', 'just', 'แค่', 'chỉ')],
              '不用|裤子|看看|就|买|要|好',
              ['不用了，今天就买这件衬衫。', 'Tidak usah, hari ini beli kemeja ini saja.', 'No thanks, just this shirt today.', 'ไม่ต้องครับ วันนี้เอาเสื้อตัวนี้ตัวเดียว', 'Không cần, hôm nay mua áo sơ mi này thôi.']),
    'h2-07': (['你是买来送朋友的吗？要不要帮你包得好看一点？', 'Untuk oleh-oleh teman? Mau saya bungkus lebih cantik?', 'Is it a gift for friends? Shall I wrap it nicely?', 'ซื้อไปฝากเพื่อนเหรอ ให้ห่อให้สวยๆ ไหม', 'Mua tặng bạn à? Có muốn mình gói đẹp hơn không?'],
              [('送', 'memberi', 'give as a gift', 'ให้', 'tặng'), ('包', 'membungkus', 'wrap', 'ห่อ', 'gói')],
              '送|朋友|包|好|谢谢|自己|喝',
              ['对，是送朋友的，谢谢你帮我包一下。', 'Iya, untuk teman, terima kasih sudah dibungkuskan.', "Yes, it's for friends. Thanks for wrapping it.", 'ใช่ ซื้อฝากเพื่อน ขอบคุณที่ช่วยห่อนะ', 'Đúng, tặng bạn, cảm ơn đã gói giúp.']),
    'h2-08': (['我们{slot}有一个汉语读书会，你想参加吗？', '{slot} kami ada klub baca bahasa Mandarin, mau ikut?', 'We have a Chinese reading club {slot}. Would you like to join?', '{slot}เรามีชมรมอ่านหนังสือภาษาจีน อยากเข้าร่วมไหม', '{slot} chúng tôi có câu lạc bộ đọc sách tiếng Trung, bạn muốn tham gia không?'],
              [('参加', 'ikut', 'join', 'เข้าร่วม', 'tham gia'), ('几楼', 'lantai berapa', 'which floor', 'ชั้นไหน', 'tầng mấy')],
              '参加|想|几楼|好|在哪|可以|时间',
              ['想参加，请问在几楼？', 'Mau, ada di lantai berapa?', 'Yes, which floor is it on?', 'อยากครับ อยู่ชั้นไหน', 'Muốn ạ, ở tầng mấy vậy?']),
    'h2-09': (['您要办一张会员卡吗？下次剪头发可以便宜十块。', 'Mau buat kartu member? Potong rambut berikutnya 10 yuan lebih murah.', 'Would you like a membership card? Your next haircut will be ten yuan cheaper.', 'ทำบัตรสมาชิกไหมคะ ครั้งหน้าตัดผมถูกลงสิบหยวน', 'Anh/chị có muốn làm thẻ hội viên không? Lần sau cắt tóc rẻ hơn mười tệ.'],
              [('办', 'membuat (kartu)', 'get (a card)', 'ทำ (บัตร)', 'làm (thẻ)'), ('下次', 'lain kali', 'next time', 'ครั้งหน้า', 'lần sau')],
              '办|好|不用|卡|下次|常来|便宜',
              ['好啊，办一张吧，我常来。', 'Boleh, saya buat satu, saya sering ke sini.', "Sure, I'll get one, I come here often.", 'ได้ครับ ทำสักใบ มาบ่อยอยู่แล้ว', 'Được, làm một thẻ đi, tôi hay đến.']),
    'h2-10': (['好的。您{slot}有时间吗？可以免费上一节游泳课。', 'Baik. {slot} Anda ada waktu? Bisa ikut satu kelas renang gratis.', 'Great. Are you free {slot}? You can take one free swimming lesson.', 'ได้ค่ะ {slot}ว่างไหม เรียนว่ายน้ำฟรีได้หนึ่งครั้ง', 'Vâng. {slot} anh/chị có rảnh không? Có thể học thử một buổi bơi miễn phí.'],
              [('免费', 'gratis', 'free', 'ฟรี', 'miễn phí'), ('试', 'mencoba', 'try', 'ลอง', 'thử')],
              '有时间|没时间|好|试|想|可以|去',
              ['有时间，我想去试一下。', 'Ada, saya mau coba.', "Yes, I'd like to try it.", 'ว่างครับ อยากลองดู', 'Có, tôi muốn thử.']),
    # ------------------------------------------------------------------ HSK 3 ({slot}: 明天中午 / 今晚八点)
    'h3-01': (['我先帮您查一下。另外，您需要叫醒服务吗？', 'Saya cek dulu. Selain itu, Anda perlu layanan panggilan bangun?', 'Let me check. Also, would you like a wake-up call?', 'ขอเช็กก่อนนะคะ แล้วต้องการบริการโทรปลุกไหมคะ', 'Để tôi kiểm tra. Ngoài ra, anh/chị có cần dịch vụ gọi báo thức không?'],
              [('不用', 'tidak usah', 'no need', 'ไม่ต้อง', 'không cần'), ('叫醒', 'membangunkan', 'wake up', 'ปลุก', 'đánh thức')],
              '不用|需要|叫|点|谢谢|手机',
              ['不用了，我手机上有闹钟，谢谢。', 'Tidak usah, di HP saya ada alarm, terima kasih.', 'No thanks, I have an alarm on my phone.', 'ไม่ต้องครับ ในมือถือมีนาฬิกาปลุกแล้ว ขอบคุณ', 'Không cần, điện thoại tôi có báo thức rồi, cảm ơn.']),
    'h3-02': (['我先看一下。你对什么药过敏吗？', 'Saya lihat dulu. Kamu alergi obat apa?', 'Let me see. Are you allergic to any medicine?', 'ขอดูก่อนนะ แพ้ยาอะไรไหม', 'Để tôi xem. Bạn có dị ứng với thuốc gì không?'],
              [('过敏', 'alergi', 'allergic', 'แพ้', 'dị ứng'), ('没有', 'tidak ada', 'none', 'ไม่มี', 'không có')],
              '没有|不|过敏|有|对',
              ['我没有药物过敏。', 'Saya tidak alergi obat.', "I'm not allergic to any medicine.", 'ไม่แพ้ยาอะไรครับ', 'Tôi không dị ứng thuốc.']),
    'h3-03': (['好，我{slot}打电话订位子。你想吃中餐还是西餐？', 'Oke, {slot} aku telepon untuk pesan tempat. Kamu mau makanan Tiongkok atau Barat?', "OK, I'll call to book {slot}. Chinese or Western food?", 'ได้ {slot}จะโทรจองโต๊ะ อยากกินอาหารจีนหรืออาหารฝรั่ง', 'Được, {slot} mình gọi điện đặt chỗ. Bạn muốn ăn món Trung hay món Tây?'],
              [('中餐', 'masakan Tiongkok', 'Chinese food', 'อาหารจีน', 'món Trung'), ('西餐', 'masakan Barat', 'Western food', 'อาหารฝรั่ง', 'món Tây')],
              '中餐|西餐|火锅|都|好|吃',
              ['吃中餐吧，我想吃火锅。', 'Makanan Tiongkok saja, aku mau hotpot.', "Chinese, I'd like hotpot.", 'อาหารจีนดีกว่า อยากกินหม้อไฟ', 'Ăn món Trung đi, mình muốn ăn lẩu.']),
    'h3-04': (['需要给包裹买保险吗？五块钱就可以。', 'Perlu asuransi untuk paketnya? Cukup lima yuan.', "Would you like insurance for the parcel? It's only five yuan.", 'ต้องการซื้อประกันพัสดุไหม แค่ห้าหยวน', 'Có cần mua bảo hiểm cho bưu kiện không? Chỉ năm tệ thôi.'],
              [('保险', 'asuransi', 'insurance', 'ประกัน', 'bảo hiểm'), ('贵', 'mahal', 'expensive', 'แพง', 'đắt')],
              '不用|需要|保险|贵|买|好',
              ['不用了，里面的东西不太贵。', 'Tidak usah, barangnya tidak terlalu mahal.', "No need, the things inside aren't expensive.", 'ไม่ต้องครับ ของข้างในไม่แพง', 'Không cần, đồ bên trong không đắt lắm.']),
    'h3-05': (['对了，下午的会在三楼还是五楼？你知道吗？', 'Oh iya, rapat sore ini di lantai tiga atau lima? Kamu tahu?', "By the way, is this afternoon's meeting on the third or fifth floor?", 'จริงสิ ประชุมบ่ายนี้อยู่ชั้นสามหรือชั้นห้า รู้ไหม', 'À, cuộc họp chiều nay ở tầng ba hay tầng năm, bạn biết không?'],
              [('会议室', 'ruang rapat', 'meeting room', 'ห้องประชุม', 'phòng họp'), ('楼', 'lantai', 'floor', 'ชั้น', 'tầng')],
              '楼|会议室|一起|知道|不知道|在',
              ['在五楼的大会议室，我们一起去吧。', 'Di ruang rapat besar lantai lima, ayo pergi bareng.', "In the big meeting room on the fifth floor. Let's go together.", 'ห้องประชุมใหญ่ชั้นห้า ไปด้วยกันเถอะ', 'Ở phòng họp lớn tầng năm, mình đi cùng nhé.']),
    'h3-06': (['换好电池以后，要不要顺便换一张新的手机膜？', 'Setelah ganti baterai, mau sekalian ganti pelindung layar baru?', 'After the battery, shall I put on a new screen protector too?', 'เปลี่ยนแบตเสร็จแล้ว เปลี่ยนฟิล์มใหม่ด้วยเลยไหม', 'Thay pin xong, có muốn thay luôn miếng dán màn hình mới không?'],
              [('顺便', 'sekalian', 'while at it', 'ไปด้วยเลย', 'tiện thể'), ('多少钱', 'berapa harganya', 'how much', 'เท่าไหร่', 'bao nhiêu tiền')],
              '好|不用|换|多少钱|要|可以',
              ['好的，顺便换一张吧，多少钱？', 'Boleh, sekalian ganti, berapa harganya?', 'Sure, change it too. How much is it?', 'ได้ครับ เปลี่ยนด้วยเลย เท่าไหร่', 'Được, thay luôn đi, bao nhiêu tiền?']),
    'h3-07': (['除了茶叶，我们要不要再写一张生日卡？', 'Selain teh, perlu kita tulis kartu ulang tahun juga?', 'Besides the tea, shall we write a birthday card too?', 'นอกจากใบชา เขียนการ์ดวันเกิดด้วยดีไหม', 'Ngoài trà, mình có nên viết thêm một tấm thiệp sinh nhật không?'],
              [('写', 'menulis', 'write', 'เขียน', 'viết'), ('一起', 'bersama', 'together', 'ด้วยกัน', 'cùng nhau')],
              '好|卡|写|祝|一起|不用',
              ['好主意，我们一起写几句祝他生日快乐的话。', 'Ide bagus, kita tulis beberapa kalimat ucapan ulang tahun bersama.', "Good idea, let's write a few birthday wishes together.", 'ความคิดดี มาเขียนคำอวยพรวันเกิดด้วยกัน', 'Ý hay, mình cùng viết vài lời chúc sinh nhật.']),
    'h3-08': (['这部电影在哪儿能看到？网上有吗？', 'Film itu bisa ditonton di mana? Ada di internet?', 'Where can I watch it? Is it online?', 'หนังเรื่องนี้ดูได้ที่ไหน มีในเน็ตไหม', 'Phim đó xem ở đâu được? Trên mạng có không?'],
              [('网上', 'daring', 'online', 'ออนไลน์', 'trên mạng'), ('中文', 'bahasa Mandarin', 'Chinese', 'ภาษาจีน', 'tiếng Trung')],
              '网上|中文|手机|电影院|能|可以|看',
              ['网上就能看，还有中文和英文的字。', 'Bisa ditonton daring, ada teks bahasa Mandarin dan Inggris juga.', "It's online, with Chinese and English subtitles too.", 'ดูในเน็ตได้ มีซับภาษาจีนและอังกฤษด้วย', 'Xem trên mạng được, còn có phụ đề tiếng Trung và tiếng Anh.']),
    'h3-09': (['请问背包里有没有您的证件？我们要检查一下。', 'Apakah di tas ada kartu identitas Anda? Kami perlu memeriksanya.', 'Is there any ID of yours in the bag? We need to check it.', 'ในกระเป๋ามีบัตรของคุณไหมคะ เราต้องตรวจสอบ', 'Trong ba lô có giấy tờ của anh/chị không? Chúng tôi cần kiểm tra.'],
              [('钱包', 'dompet', 'wallet', 'กระเป๋าสตางค์', 'ví'), ('有', 'ada', 'there is', 'มี', 'có')],
              '有|没有|证|钱包|护照|卡',
              ['有，里面有我的学生证和钱包。', 'Ada, di dalamnya ada kartu pelajar dan dompet saya.', 'Yes, my student card and wallet are inside.', 'มีครับ ข้างในมีบัตรนักศึกษากับกระเป๋าสตางค์', 'Có, bên trong có thẻ sinh viên và ví của tôi.']),
    'h3-10': (['上课前我们会做一个小考试，看看您的水平，可以吗？', 'Sebelum kelas kami adakan tes kecil untuk melihat tingkat Anda, boleh?', 'Before class we give a short test to check your level. Is that OK?', 'ก่อนเรียนจะมีแบบทดสอบสั้นๆ วัดระดับ ได้ไหมคะ', 'Trước buổi học có một bài kiểm tra nhỏ để xem trình độ, được không ạ?'],
              [('水平', 'tingkat', 'level', 'ระดับ', 'trình độ'), ('考试', 'ujian', 'test', 'สอบ', 'kiểm tra')],
              '可以|考试|有时间|好|没问题|水平',
              ['可以，我{slot}有时间考试。', 'Boleh, {slot} saya ada waktu untuk tes.', "Sure, I'm free {slot} for the test.", 'ได้ครับ {slot}ว่างทำแบบทดสอบ', 'Được, {slot} tôi có thời gian làm bài kiểm tra.']),
    # ------------------------------------------------------------------ HSK 4 ({slot}: 周五下班 / 周三中午)
    'h4-01': (['如果大一码还不合适，您可以选择退款，钱会在三个工作日内退回。', 'Kalau ukuran lebih besar pun tidak pas, Anda bisa minta pengembalian dana; uangnya kembali dalam tiga hari kerja.', "If the bigger size still doesn't fit, you can choose a refund; the money comes back within three working days.", 'ถ้าไซซ์ใหญ่ขึ้นยังไม่พอดี เลือกคืนเงินได้ เงินจะคืนภายในสามวันทำการ', 'Nếu cỡ lớn hơn vẫn không vừa, anh/chị có thể chọn hoàn tiền, tiền sẽ về trong ba ngày làm việc.'],
              [('退款', 'pengembalian dana', 'refund', 'คืนเงิน', 'hoàn tiền'), ('明白', 'mengerti', 'understand', 'เข้าใจ', 'hiểu')],
              '明白|退款|退|好|知道|换',
              ['明白了，如果不合适我就办理退款。', 'Mengerti, kalau tidak pas saya minta pengembalian dana.', "Got it, if it doesn't fit I'll get a refund.", 'เข้าใจครับ ถ้าไม่พอดีจะขอคืนเงิน', 'Tôi hiểu rồi, nếu không vừa tôi sẽ làm thủ tục hoàn tiền.']),
    'h4-02': (['最后一个问题：如果录用你，你最快什么时候可以入职？', 'Pertanyaan terakhir: kalau Anda diterima, paling cepat kapan bisa mulai bekerja?', 'Last question: if we hire you, how soon can you start?', 'คำถามสุดท้าย ถ้ารับเข้าทำงาน เริ่มงานได้เร็วที่สุดเมื่อไร', 'Câu hỏi cuối: nếu được nhận, sớm nhất khi nào bạn có thể đi làm?'],
              [('入职', 'mulai bekerja', 'start the job', 'เริ่มงาน', 'đi làm'), ('交接', 'serah terima', 'hand over', 'ส่งมอบงาน', 'bàn giao')],
              '入职|下个月|周|马上|交接|号|随时',
              ['我需要两周时间交接工作，下个月一号就可以入职。', 'Saya perlu dua minggu untuk serah terima, tanggal satu bulan depan bisa mulai.', 'I need two weeks to hand over my work; I can start on the first of next month.', 'ต้องใช้สองสัปดาห์ส่งมอบงาน เริ่มงานได้วันที่หนึ่งเดือนหน้า', 'Tôi cần hai tuần để bàn giao, ngày mùng một tháng sau có thể đi làm.']),
    'h4-03': (['看房的时候请带上护照，如果您满意可以当场签合同。', 'Saat melihat rumah tolong bawa paspor; kalau cocok bisa langsung tanda tangan kontrak.', 'Please bring your passport to the viewing; if you like it you can sign on the spot.', 'วันดูห้องช่วยนำพาสปอร์ตมาด้วย ถ้าพอใจเซ็นสัญญาได้เลย', 'Khi xem nhà nhớ mang hộ chiếu, nếu ưng có thể ký hợp đồng ngay.'],
              [('合同', 'kontrak', 'contract', 'สัญญา', 'hợp đồng'), ('护照', 'paspor', 'passport', 'พาสปอร์ต', 'hộ chiếu')],
              '好|带|护照|合同|看看|签',
              ['好的，我会带上护照，也想先看看合同内容。', 'Baik, saya bawa paspor, dan ingin lihat isi kontraknya dulu.', "Sure, I'll bring it, and I'd like to read the contract first.", 'ได้ครับ จะเอาพาสปอร์ตไป แต่อยากดูรายละเอียดสัญญาก่อน', 'Vâng, tôi sẽ mang hộ chiếu, và muốn xem trước nội dung hợp đồng.']),
    'h4-04': (['另外提醒您，银行不会打电话问您的密码，接到这种电话一定要小心。', 'Satu lagi, bank tidak akan menelepon menanyakan PIN Anda; hati-hati dengan telepon seperti itu.', 'One more reminder: the bank never calls to ask for your PIN, so be careful with such calls.', 'ขอเตือนว่าธนาคารจะไม่โทรถามรหัสผ่าน ถ้ามีสายแบบนี้ต้องระวัง', 'Xin nhắc thêm, ngân hàng không bao giờ gọi hỏi mật khẩu, gặp cuộc gọi như vậy phải cẩn thận.'],
              [('密码', 'PIN / kata sandi', 'PIN / password', 'รหัสผ่าน', 'mật khẩu'), ('小心', 'hati-hati', 'careful', 'ระวัง', 'cẩn thận')],
              '明白|不会|密码|小心|知道|谢谢',
              ['明白了，我不会把密码告诉任何人。', 'Mengerti, saya tidak akan memberi tahu PIN ke siapa pun.', "Understood, I won't tell anyone my PIN.", 'เข้าใจครับ จะไม่บอกรหัสใครเลย', 'Tôi hiểu rồi, tôi sẽ không nói mật khẩu cho ai.']),
    'h4-05': (['那我们{slot}前把票订好吧：你负责机票，我来订酒店，怎么样？', 'Kalau begitu kita pesan semuanya sebelum {slot}: kamu urus tiket pesawat, aku pesan hotel, bagaimana?', "Then let's book everything before {slot}: you handle the flights and I'll book the hotel?", 'งั้นจองให้เสร็จก่อน{slot} เธอดูตั๋วเครื่องบิน ฉันจองโรงแรม ดีไหม', 'Vậy mình đặt xong trước {slot}: bạn lo vé máy bay, mình đặt khách sạn, được không?'],
              [('负责', 'bertanggung jawab', 'be in charge of', 'รับผิดชอบ', 'phụ trách'), ('订', 'memesan', 'book', 'จอง', 'đặt')],
              '好|负责|订|没问题|可以|机票',
              ['好，我{slot}前订好机票。', 'Oke, aku pesan tiket pesawat sebelum {slot}.', "Sure, I'll book the flights before {slot}.", 'ได้ ฉันจะจองตั๋วเครื่องบินก่อน{slot}', 'Được, mình đặt vé máy bay trước {slot}.']),
    'h4-06': (['因为航班延误，我们为您准备了一张餐券，您可以在机场的餐厅使用。', 'Karena penundaan, kami siapkan voucher makan yang bisa dipakai di restoran bandara.', 'Because of the delay, here is a meal voucher for the airport restaurants.', 'เนื่องจากเที่ยวบินล่าช้า เราเตรียมคูปองอาหารให้ ใช้ได้ที่ร้านอาหารในสนามบิน', 'Do chuyến bay bị trễ, chúng tôi gửi anh/chị một phiếu ăn dùng ở nhà hàng trong sân bay.'],
              [('正好', 'kebetulan', 'just right', 'พอดี', 'vừa đúng lúc'), ('饿', 'lapar', 'hungry', 'หิว', 'đói')],
              '谢谢|好|饿|正好|用|吃',
              ['太好了，我正好有点饿，谢谢。', 'Bagus, kebetulan saya agak lapar, terima kasih.', "Great, I'm a bit hungry anyway. Thanks.", 'ดีเลย กำลังหิวพอดี ขอบคุณครับ', 'Tốt quá, tôi đang hơi đói, cảm ơn.']),
    'h4-07': (['为了改进服务，您愿意给这次处理打个分吗？', 'Untuk memperbaiki layanan, mau memberi nilai untuk penanganan ini?', 'To help us improve, would you rate how we handled this?', 'เพื่อปรับปรุงบริการ ช่วยให้คะแนนการแก้ปัญหาครั้งนี้ได้ไหมคะ', 'Để cải thiện dịch vụ, anh/chị có thể chấm điểm lần xử lý này không?'],
              [('满意', 'puas', 'satisfied', 'พอใจ', 'hài lòng'), ('愿意', 'bersedia', 'be willing', 'ยินดี', 'sẵn lòng')],
              '愿意|五星|分|满意|好|快',
              ['愿意，处理得很快，我很满意，给五星。', 'Mau, penanganannya cepat, saya puas, lima bintang.', 'Sure, it was quick and I am satisfied: five stars.', 'ได้ครับ แก้เร็วมาก พอใจ ให้ห้าดาว', 'Được, xử lý nhanh, tôi hài lòng, cho năm sao.']),
    'h4-08': (['那我们{slot}一起去公园跑步吧，互相监督，怎么样？', 'Kalau begitu {slot} kita lari bareng di taman, saling mengawasi, bagaimana?', "Then let's go running in the park together {slot} and keep each other on track?", 'งั้น{slot}ไปวิ่งที่สวนด้วยกัน คอยกระตุ้นกันและกัน ดีไหม', 'Vậy {slot} mình cùng chạy bộ ở công viên, giám sát lẫn nhau, được không?'],
              [('坚持', 'konsisten', 'keep it up', 'ทำต่อเนื่อง', 'kiên trì'), ('一起', 'bersama', 'together', 'ด้วยกัน', 'cùng nhau')],
              '好|一起|坚持|见|可以|跑步',
              ['好啊，有人一起更容易坚持，{slot}见。', 'Boleh, lebih mudah konsisten kalau ada teman, sampai jumpa {slot}.', "Sure, it's easier to keep going with a friend. See you {slot}.", 'ได้สิ มีเพื่อนทำด้วยกันจะทำได้ต่อเนื่องกว่า เจอกัน{slot}', 'Được, có người cùng thì dễ kiên trì hơn, {slot} gặp nhé.']),
    'h4-09': (['另外，你回来以后第一天能跟我说一下交接的情况吗？', 'Satu lagi, hari pertama kamu kembali, bisa ceritakan hasil serah terimanya ke saya?', 'Also, on your first day back, could you brief me on the handover?', 'แล้ววันแรกที่กลับมา ช่วยเล่าเรื่องการส่งมอบงานให้ฟังได้ไหม', 'Ngoài ra, ngày đầu quay lại bạn nói với tôi tình hình bàn giao được không?'],
              [('回来', 'kembali', 'come back', 'กลับมา', 'quay lại'), ('情况', 'keadaan', 'situation', 'สถานการณ์', 'tình hình')],
              '可以|回来|好|没问题|情况|说',
              ['可以，我回来的第一天上午就跟您说。', 'Bisa, pagi hari pertama saya kembali langsung saya ceritakan.', "Sure, I'll tell you on the morning of my first day back.", 'ได้ครับ เช้าวันแรกที่กลับมาจะเล่าให้ฟังทันที', 'Được, sáng ngày đầu quay lại tôi sẽ báo anh ngay.']),
    'h4-10': (['我们要不要每{slot}一起练习口语，互相纠正发音？', 'Bagaimana kalau tiap {slot} kita latihan bicara bersama dan saling membetulkan pelafalan?', "Shall we practise speaking together every {slot} and correct each other's pronunciation?", 'เรามาฝึกพูดด้วยกันทุก{slot} แล้วช่วยแก้การออกเสียงให้กันดีไหม', 'Mình cùng luyện nói vào mỗi {slot} và sửa phát âm cho nhau nhé?'],
              [('发音', 'pelafalan', 'pronunciation', 'การออกเสียง', 'phát âm'), ('练习', 'berlatih', 'practise', 'ฝึก', 'luyện tập')],
              '好|一起|练|可以|发音|主意',
              ['好主意，每{slot}练半个小时吧。', 'Ide bagus, tiap {slot} latihan setengah jam.', 'Good idea, half an hour every {slot}.', 'ความคิดดี ฝึกครึ่งชั่วโมงทุก{slot}', 'Ý hay, mỗi {slot} luyện nửa tiếng.']),
    # ------------------------------------------------------------------ HSK 5 ({slot}: 本月底 / 两周后)
    'h5-01': (['如果{slot}测试还是没做完，你觉得应该推迟上线，还是先上线核心功能？', 'Kalau sampai {slot} pengujian belum selesai, sebaiknya peluncuran ditunda atau fitur inti diluncurkan dulu?', 'If testing still is not done by {slot}, should we delay the launch or ship the core features first?', 'ถ้า{slot}ทดสอบยังไม่เสร็จ ควรเลื่อนเปิดตัวหรือเปิดฟีเจอร์หลักก่อน', 'Nếu đến {slot} vẫn chưa kiểm thử xong, nên hoãn ra mắt hay ra mắt chức năng cốt lõi trước?'],
              [('推迟', 'menunda', 'postpone', 'เลื่อน', 'hoãn'), ('核心', 'inti', 'core', 'หลัก', 'cốt lõi')],
              '推迟|核心|先|上线|建议|功能|质量',
              ['我建议先上线核心功能，保证质量，次要功能之后再补。', 'Saya sarankan fitur inti diluncurkan dulu dengan kualitas terjaga, fitur sekunder menyusul.', 'I suggest launching the core first, keeping quality, and adding the rest later.', 'ผมแนะนำให้เปิดฟีเจอร์หลักก่อน รักษาคุณภาพไว้ ฟีเจอร์รองค่อยตามมา', 'Tôi đề nghị ra mắt chức năng cốt lõi trước, đảm bảo chất lượng, chức năng phụ bổ sung sau.']),
    'h5-02': (['为了避免再发生这种情况，以后报修时，您希望我们怎么通知您进度？', 'Agar tidak terulang, ke depan bagaimana Anda ingin kami kabarkan perkembangan perbaikan?', "So this doesn't happen again, how would you like us to update you on repair progress?", 'เพื่อไม่ให้เกิดขึ้นอีก ต่อไปอยากให้เราแจ้งความคืบหน้าการซ่อมอย่างไร', 'Để tránh lặp lại, sau này anh/chị muốn chúng tôi thông báo tiến độ sửa chữa thế nào?'],
              [('进度', 'perkembangan', 'progress', 'ความคืบหน้า', 'tiến độ'), ('短信', 'SMS', 'text message', 'ข้อความ SMS', 'tin nhắn')],
              '短信|电话|通知|进度|时间|告诉|微信',
              ['最好每次派单以后发短信告诉我师傅几点到。', 'Sebaiknya tiap kali teknisi ditugaskan, kirim SMS jam kedatangannya.', "Ideally, text me the technician's arrival time each time one is sent.", 'ทุกครั้งที่ส่งช่าง ควรส่ง SMS บอกเวลาที่ช่างจะมาถึง', 'Tốt nhất mỗi lần cử thợ thì nhắn tin báo mấy giờ thợ đến.']),
    'h5-03': (['如果新同事刚加入跨国团队，你会给他什么建议？', 'Kalau ada rekan baru bergabung dengan tim lintas negara, apa saranmu untuknya?', 'What would you advise a new colleague joining an international team?', 'ถ้ามีเพื่อนร่วมงานใหม่เข้าทีมข้ามชาติ คุณจะแนะนำอะไร', 'Nếu có đồng nghiệp mới vào nhóm đa quốc gia, bạn sẽ khuyên họ điều gì?'],
              [('请教', 'minta petunjuk', 'ask for advice', 'ขอคำแนะนำ', 'thỉnh giáo'), ('建议', 'saran', 'advice', 'คำแนะนำ', 'lời khuyên')],
              '问|听|请教|错|建议|文化|多',
              ['多问多听，不要怕出错，遇到不懂的文化习惯就直接请教。', 'Banyak bertanya dan mendengar, jangan takut salah, kalau tidak paham suatu kebiasaan langsung tanyakan.', "Ask and listen a lot, don't fear mistakes, and ask directly about customs you don't understand.", 'ถามมากๆ ฟังมากๆ อย่ากลัวผิด ไม่เข้าใจธรรมเนียมไหนก็ถามตรงๆ', 'Hỏi nhiều nghe nhiều, đừng sợ sai, gặp tập quán chưa hiểu thì hỏi thẳng.']),
    'h5-04': (['混合办公的话，你怎么保证在家的时候也能高效工作？', 'Kalau kerja hybrid, bagaimana kamu memastikan tetap efektif saat di rumah?', 'With hybrid work, how do you stay productive at home?', 'ถ้าทำงานแบบไฮบริด คุณทำอย่างไรให้ทำงานที่บ้านได้มีประสิทธิภาพ', 'Làm việc kết hợp thì bạn làm thế nào để ở nhà vẫn hiệu quả?'],
              [('固定', 'tetap', 'fixed', 'แน่นอน', 'cố định'), ('任务', 'tugas', 'task', 'งาน', 'nhiệm vụ')],
              '固定|时间|任务|安静|计划|效率|清单',
              ['我会固定上班时间，准备一个安静的工作角落，每天列好任务。', 'Saya tetapkan jam kerja, siapkan sudut kerja yang tenang, dan buat daftar tugas tiap hari.', 'I keep fixed hours, a quiet work corner, and a daily task list.', 'กำหนดเวลาทำงานให้แน่นอน มีมุมทำงานเงียบๆ และจดรายการงานทุกวัน', 'Tôi cố định giờ làm, chuẩn bị một góc làm việc yên tĩnh và lập danh sách việc mỗi ngày.']),
    'h5-05': (['如果客户{slot}突然又加了新需求，我们怎么处理比较好？', 'Kalau klien tiba-tiba menambah permintaan baru {slot}, sebaiknya kita bagaimana?', 'If the client suddenly adds new requirements {slot}, how should we handle it?', 'ถ้า{slot}ลูกค้าเพิ่มความต้องการใหม่กะทันหัน เราควรจัดการอย่างไร', 'Nếu {slot} khách hàng đột nhiên thêm yêu cầu mới, mình nên xử lý thế nào?'],
              [('阶段', 'tahap', 'phase', 'เฟส', 'giai đoạn'), ('商量', 'berunding', 'discuss', 'ปรึกษา', 'bàn bạc')],
              '评估|商量|阶段|先|客户|时间|工作量',
              ['先评估工作量，再和客户商量把新需求放到下一阶段。', 'Nilai dulu beban kerjanya, lalu rundingkan dengan klien agar permintaan baru masuk tahap berikutnya.', 'First estimate the workload, then agree with the client to move it to the next phase.', 'ประเมินปริมาณงานก่อน แล้วคุยกับลูกค้าให้ย้ายความต้องการใหม่ไปเฟสถัดไป', 'Trước hết đánh giá khối lượng công việc, rồi bàn với khách hàng đưa yêu cầu mới sang giai đoạn sau.']),
    'h5-06': (['你打算怎么安排时间来学这些新技能？', 'Bagaimana kamu mengatur waktu untuk mempelajari keterampilan baru itu?', 'How will you find time to learn these new skills?', 'คุณจะจัดเวลาเรียนทักษะใหม่เหล่านี้อย่างไร', 'Bạn định sắp xếp thời gian học những kỹ năng mới này thế nào?'],
              [('安排', 'mengatur', 'arrange', 'จัด', 'sắp xếp'), ('周末', 'akhir pekan', 'weekend', 'สุดสัปดาห์', 'cuối tuần')],
              '每天|周末|分钟|小时|安排|时间|项目|学',
              ['我每天下班后学四十分钟，周末再做一个小练习项目。', 'Tiap hari setelah kerja saya belajar 40 menit, akhir pekan mengerjakan satu proyek latihan kecil.', 'Forty minutes after work each day, and a small practice project at weekends.', 'เรียนวันละสี่สิบนาทีหลังเลิกงาน แล้วทำโปรเจกต์ฝึกเล็กๆ ช่วงสุดสัปดาห์', 'Mỗi ngày sau giờ làm tôi học bốn mươi phút, cuối tuần làm một dự án luyện tập nhỏ.']),
    'h5-07': (['签合同前，你有什么需要我维修或者更换的东西吗？', 'Sebelum tanda tangan, ada yang perlu saya perbaiki atau ganti?', 'Before we sign, is there anything you need me to repair or replace?', 'ก่อนเซ็นสัญญา มีอะไรที่ต้องให้ผมซ่อมหรือเปลี่ยนไหม', 'Trước khi ký, có gì cần tôi sửa hoặc thay không?'],
              [('维修', 'memperbaiki', 'repair', 'ซ่อม', 'sửa chữa'), ('麻烦', 'merepotkan', 'trouble someone', 'รบกวน', 'làm phiền')],
              '修|漏|换|没有|厨房|空调|麻烦',
              ['厨房的水龙头有点漏水，麻烦您找人修一下。', 'Keran dapur agak bocor, tolong panggilkan orang untuk memperbaikinya.', 'The kitchen tap leaks a bit; could you get someone to fix it?', 'ก๊อกน้ำในครัวรั่วนิดหน่อย รบกวนหาช่างมาซ่อมด้วย', 'Vòi nước nhà bếp hơi rỉ, phiền anh gọi người sửa giúp.']),
    'h5-08': (['活动结束以后，你觉得怎么收集大家的反馈比较好？', 'Setelah acara, menurutmu bagaimana cara terbaik mengumpulkan masukan?', "After the event, what's the best way to collect feedback?", 'หลังจบงาน คิดว่าควรเก็บความคิดเห็นอย่างไรดี', 'Sau sự kiện, bạn thấy thu thập phản hồi thế nào thì tốt?'],
              [('反馈', 'masukan', 'feedback', 'ความคิดเห็น', 'phản hồi'), ('问卷', 'kuesioner', 'survey', 'แบบสอบถาม', 'bảng hỏi')],
              '问卷|码|反馈|填|意见|群|现场',
              ['可以在现场放一个二维码，让大家填一个简短的问卷。', 'Pasang kode QR di lokasi agar semua mengisi kuesioner singkat.', 'Put a QR code on site so people can fill in a short survey.', 'ติดคิวอาร์โค้ดไว้ในงาน ให้ทุกคนกรอกแบบสอบถามสั้นๆ', 'Có thể đặt mã QR tại chỗ để mọi người điền một bảng hỏi ngắn.']),
    'h5-09': (['如果网上买到的东西和描述不一样，你一般怎么处理？', 'Kalau barang belanja daring tidak sesuai deskripsi, biasanya kamu bagaimana?', "If something bought online isn't as described, what do you usually do?", 'ถ้าของที่ซื้อออนไลน์ไม่ตรงกับคำอธิบาย ปกติคุณทำอย่างไร', 'Nếu hàng mua online không giống mô tả, bạn thường xử lý thế nào?'],
              [('客服', 'layanan pelanggan', 'customer service', 'ฝ่ายบริการลูกค้า', 'chăm sóc khách hàng'), ('投诉', 'mengadu', 'complain', 'ร้องเรียน', 'khiếu nại')],
              '拍照|证据|客服|退货|投诉|平台|联系',
              ['我会先拍照留下证据，再联系客服申请退货，不行就投诉。', 'Saya foto dulu sebagai bukti, lalu hubungi CS minta retur; kalau gagal, saya mengadu.', 'I take photos as evidence, contact support for a return, and complain if that fails.', 'ถ่ายรูปเก็บหลักฐานก่อน แล้วติดต่อฝ่ายบริการขอคืนสินค้า ถ้าไม่ได้ก็ร้องเรียน', 'Tôi chụp ảnh làm bằng chứng, liên hệ CSKH xin trả hàng, không được thì khiếu nại.']),
    'h5-10': (['那你自己压力大的时候，会主动找朋友聊吗？', 'Kalau kamu sendiri sedang tertekan, apakah kamu mau bercerita ke teman lebih dulu?', "And when you're stressed yourself, do you reach out to friends to talk?", 'แล้วเวลาคุณเครียดเอง จะหาเพื่อนคุยก่อนไหม', 'Còn khi chính bạn căng thẳng, bạn có chủ động tìm bạn bè tâm sự không?'],
              [('主动', 'lebih dulu', 'take the first step', 'เป็นฝ่ายเริ่ม', 'chủ động'), ('轻松', 'lega', 'relaxed', 'สบายใจ', 'nhẹ nhõm')],
              '会|不会|聊|说|轻松|朋友|找',
              ['会的，我觉得说出来心里会轻松很多。', 'Iya, menurut saya kalau diceritakan hati jadi jauh lebih lega.', 'Yes, I find that talking it out makes me feel much lighter.', 'คุยสิ คิดว่าได้พูดออกมาแล้วใจจะเบาขึ้นเยอะ', 'Có, mình thấy nói ra thì lòng nhẹ nhõm hơn nhiều.']),
    # ------------------------------------------------------------------ HSK 6 ({slot}: 本季度末 / 下月中旬)
    'h6-01': (['如果{slot}要在社区试点一项环保措施，您会优先选择哪一项？为什么？', 'Kalau {slot} akan diuji coba satu langkah lingkungan di lingkungan warga, mana yang Anda prioritaskan dan mengapa?', 'If one green measure were piloted in the community by {slot}, which would you choose first, and why?', 'ถ้า{slot}จะทดลองมาตรการสิ่งแวดล้อมหนึ่งอย่างในชุมชน คุณจะเลือกอะไรก่อน เพราะอะไร', 'Nếu {slot} thí điểm một biện pháp môi trường trong cộng đồng, ông/bà sẽ ưu tiên biện pháp nào, vì sao?'],
              [('试点', 'uji coba', 'pilot', 'ทดลองนำร่อง', 'thí điểm'), ('优先', 'mendahulukan', 'prioritise', 'ให้ความสำคัญก่อน', 'ưu tiên')],
              '垃圾|分类|积分|优先|因为|试点|回收',
              ['我会优先推行垃圾分类积分制，因为参与门槛低，效果也容易看见。', 'Saya prioritaskan sistem poin pemilahan sampah, karena mudah diikuti dan hasilnya cepat terlihat.', "A points scheme for sorting waste: it's easy to join and results show quickly.", 'จะเลือกระบบสะสมแต้มคัดแยกขยะก่อน เพราะเข้าร่วมง่ายและเห็นผลเร็ว', 'Tôi ưu tiên chế độ tích điểm phân loại rác, vì dễ tham gia và hiệu quả dễ thấy.']),
    'h6-02': (['展望{slot}，您认为中小企业最应该提前准备应对哪种风险？', 'Menatap {slot}, risiko apa yang paling perlu disiapkan UMKM sejak awal?', 'Looking ahead to {slot}, what risk should small firms prepare for most?', 'มองไปถึง{slot} คุณคิดว่าธุรกิจขนาดกลางและเล็กควรเตรียมรับความเสี่ยงอะไรมากที่สุด', 'Nhìn tới {slot}, theo ông/bà doanh nghiệp vừa và nhỏ nên chuẩn bị trước cho rủi ro nào nhất?'],
              [('现金流', 'arus kas', 'cash flow', 'กระแสเงินสด', 'dòng tiền'), ('库存', 'stok', 'inventory', 'สต็อก', 'tồn kho')],
              '现金|资金|库存|风险|成本|汇率|提前',
              ['现金流风险最关键，要预留至少三个月的运营资金，并控制库存。', 'Risiko arus kas paling penting: sisihkan dana operasional minimal tiga bulan dan kendalikan stok.', 'Cash flow: keep at least three months of operating funds and control inventory.', 'ความเสี่ยงด้านกระแสเงินสดสำคัญที่สุด ต้องสำรองเงินทุนดำเนินงานอย่างน้อยสามเดือนและคุมสต็อก', 'Rủi ro dòng tiền quan trọng nhất, cần để dành ít nhất ba tháng vốn hoạt động và kiểm soát tồn kho.']),
    'h6-03': (['如果{slot}的版本还是赶不完，你会怎么向上级汇报这个情况？', 'Kalau versi untuk {slot} tetap tidak terkejar, bagaimana kamu melaporkannya ke atasan?', 'If the {slot} version still cannot be finished, how would you report it upward?', 'ถ้าเวอร์ชัน{slot}ยังทำไม่ทัน คุณจะรายงานหัวหน้าอย่างไร', 'Nếu phiên bản {slot} vẫn không kịp, bạn sẽ báo cáo cấp trên thế nào?'],
              [('如实', 'apa adanya', 'truthfully', 'ตามความจริง', 'trung thực'), ('方案', 'opsi', 'plan', 'แผน', 'phương án')],
              '如实|原因|风险|方案|汇报|备选|说明',
              ['我会如实说明原因和风险，同时给出两套备选方案，让领导来决定。', 'Saya jelaskan alasan dan risikonya apa adanya, sekaligus beri dua opsi cadangan untuk diputuskan pimpinan.', "I'd explain the cause and risks honestly and offer two fallback plans for management to choose.", 'จะอธิบายสาเหตุและความเสี่ยงตามจริง พร้อมเสนอแผนสำรองสองแผนให้หัวหน้าตัดสินใจ', 'Tôi sẽ nói rõ nguyên nhân và rủi ro một cách trung thực, đồng thời đưa ra hai phương án dự phòng để lãnh đạo quyết định.']),
    'h6-04': (['在结束之前，听众很好奇：您自己每天大概花多少时间在社交媒体上？', 'Sebelum selesai, pendengar penasaran: Anda sendiri kira-kira berapa lama di media sosial tiap hari?', 'Before we wrap up, listeners wonder: how long do you spend on social media each day?', 'ก่อนจบ ผู้ฟังอยากรู้ว่าคุณใช้โซเชียลมีเดียวันละประมาณเท่าไร', 'Trước khi kết thúc, khán giả tò mò: mỗi ngày ông/bà dành bao nhiêu thời gian cho mạng xã hội?'],
              [('上限', 'batas atas', 'upper limit', 'เพดาน', 'giới hạn'), ('控制', 'mengendalikan', 'control', 'ควบคุม', 'kiểm soát')],
              '小时|分钟|上限|离线|每天|周末|控制',
              ['我给自己定了每天一小时的上限，周末尽量完全不上网。', 'Saya tetapkan batas satu jam per hari, dan akhir pekan sebisa mungkin tidak online sama sekali.', 'I cap it at an hour a day and try to stay fully offline at weekends.', 'ตั้งเพดานไว้วันละชั่วโมง และพยายามไม่ออนไลน์เลยในวันหยุด', 'Tôi tự đặt giới hạn một giờ mỗi ngày, cuối tuần cố gắng không lên mạng.']),
    'h6-05': (['为了在{slot}前验证这个方向，你觉得我们应该先看哪一个关键指标？', 'Untuk menguji arah ini sebelum {slot}, indikator kunci apa yang sebaiknya kita lihat dulu?', 'To test this direction before {slot}, which key metric should we watch first?', 'เพื่อพิสูจน์ทิศทางนี้ก่อน{slot} ควรดูตัวชี้วัดหลักตัวไหนก่อน', 'Để kiểm chứng hướng đi này trước {slot}, mình nên xem chỉ số then chốt nào trước?'],
              [('指标', 'indikator', 'metric', 'ตัวชี้วัด', 'chỉ số'), ('用户', 'pengguna', 'user', 'ผู้ใช้', 'người dùng')],
              '留存|指标|用户|数据|活跃|复购',
              ['先看三十天的留存率，它最能说明用户是不是真的离不开我们。', 'Lihat retensi 30 hari dulu, itu paling menunjukkan apakah pengguna benar-benar butuh kita.', 'Thirty-day retention: it shows best whether users truly need us.', 'ดูอัตราการรักษาผู้ใช้สามสิบวันก่อน เพราะบอกได้ดีที่สุดว่าผู้ใช้ขาดเราไม่ได้จริงไหม', 'Trước hết xem tỷ lệ giữ chân 30 ngày, nó cho thấy rõ nhất người dùng có thật sự cần mình không.']),
    'h6-06': (['如果{slot}您所在的城市征集市民意见，您最想提的一条建议是什么？', 'Kalau {slot} kota Anda menghimpun pendapat warga, satu usulan apa yang paling ingin Anda sampaikan?', "If your city collected residents' views by {slot}, what's the one suggestion you'd make?", 'ถ้า{slot}เมืองของคุณเปิดรับความคิดเห็นประชาชน ข้อเสนอที่อยากเสนอที่สุดคืออะไร', 'Nếu {slot} thành phố của ông/bà lấy ý kiến người dân, kiến nghị ông/bà muốn đưa ra nhất là gì?'],
              [('建议', 'usulan', 'suggestion', 'ข้อเสนอ', 'kiến nghị'), ('增加', 'menambah', 'add more', 'เพิ่ม', 'tăng thêm')],
              '建议|地铁|公交|单车|停|步行|公园|增加',
              ['我建议在每个地铁站附近增加共享单车的停车点，解决最后一公里的问题。', "Saya usulkan tambah titik parkir sepeda bersama di dekat tiap stasiun MRT, untuk masalah 'kilometer terakhir'.", 'More shared-bike parking near every metro station, to solve the last-mile problem.', 'เสนอให้เพิ่มจุดจอดจักรยานสาธารณะใกล้สถานีรถไฟใต้ดินทุกแห่ง เพื่อแก้ปัญหาระยะทางช่วงสุดท้าย', 'Tôi kiến nghị tăng điểm đỗ xe đạp công cộng gần mỗi ga tàu điện ngầm, giải quyết chặng cuối.']),
    'h6-07': (['{slot}我们馆要办一个面向青少年的展览，您觉得用什么形式最能打动他们？', '{slot} museum kami akan menggelar pameran untuk remaja; bentuk apa yang menurut Anda paling menyentuh mereka?', 'Our museum is holding an exhibition for teenagers {slot}. What format would move them most?', '{slot}พิพิธภัณฑ์จะจัดนิทรรศการสำหรับวัยรุ่น คุณคิดว่ารูปแบบไหนจะโดนใจพวกเขาที่สุด', '{slot} bảo tàng chúng tôi tổ chức một triển lãm cho thanh thiếu niên, theo ông/bà hình thức nào chạm đến các em nhất?'],
              [('亲手', 'dengan tangan sendiri', 'by hand', 'ด้วยมือตัวเอง', 'tự tay'), ('互动', 'interaktif', 'interactive', 'โต้ตอบ', 'tương tác')],
              '亲手|体验|视频|互动|文物|工坊|参与',
              ['可以让他们亲手修复一件仿制的文物，再把过程拍成短视频分享。', 'Biarkan mereka memugar sendiri replika benda bersejarah, lalu rekam prosesnya jadi video pendek.', 'Let them restore a replica artefact by hand and share the process as short videos.', 'ให้พวกเขาลองซ่อมโบราณวัตถุจำลองด้วยมือตัวเอง แล้วถ่ายกระบวนการเป็นคลิปสั้นแชร์', 'Có thể cho các em tự tay phục chế một hiện vật mô phỏng, rồi quay quá trình thành video ngắn để chia sẻ.']),
    'h6-08': (['如果{slot}你有机会去另一个城市发展，但需要离开熟悉的环境，你会怎么决定？', 'Kalau {slot} kamu dapat kesempatan berkarier di kota lain tapi harus meninggalkan lingkungan yang akrab, bagaimana kamu memutuskannya?', 'If {slot} you could develop your career in another city but had to leave the familiar behind, how would you decide?', 'ถ้า{slot}มีโอกาสไปทำงานที่เมืองอื่นแต่ต้องจากสภาพแวดล้อมที่คุ้นเคย คุณจะตัดสินใจอย่างไร', 'Nếu {slot} bạn có cơ hội phát triển ở thành phố khác nhưng phải rời môi trường quen thuộc, bạn sẽ quyết định thế nào?'],
              [('代价', 'harga yang dibayar', 'cost / price paid', 'สิ่งที่ต้องแลก', 'cái giá'), ('商量', 'berunding', 'discuss', 'ปรึกษา', 'bàn bạc')],
              '商量|家人|代价|收获|尝试|考虑|机会',
              ['我会先列出长期的收获和代价，再和家人商量，如果收获更大就勇敢尝试。', 'Saya catat dulu manfaat jangka panjang dan harganya, lalu rundingkan dengan keluarga; kalau manfaatnya lebih besar, saya berani mencoba.', "I'd list the long-term gains and costs, talk it over with family, and if the gains win, I'd go for it.", 'จะเขียนข้อดีระยะยาวกับสิ่งที่ต้องแลกก่อน แล้วปรึกษาครอบครัว ถ้าได้มากกว่าเสียก็กล้าลอง', 'Tôi sẽ liệt kê lợi ích lâu dài và cái giá phải trả, bàn với gia đình, nếu lợi nhiều hơn thì mạnh dạn thử.']),
    'h6-09': (['如果{slot}您要带一个旅行团去古镇，您会怎么设计行程，才能减少对当地的打扰？', 'Kalau {slot} Anda membawa rombongan wisata ke kota tua, bagaimana merancang rutenya agar tidak mengganggu warga?', 'If you led a tour group to an old town {slot}, how would you plan it to disturb locals less?', 'ถ้า{slot}คุณพากรุ๊ปทัวร์ไปเมืองโบราณ จะออกแบบเส้นทางอย่างไรให้รบกวนคนท้องถิ่นน้อยที่สุด', 'Nếu {slot} ông/bà dẫn đoàn du lịch đến một thị trấn cổ, sẽ thiết kế lịch trình thế nào để ít làm phiền người dân?'],
              [('高峰', 'jam puncak', 'peak time', 'ช่วงคนเยอะ', 'giờ cao điểm'), ('本地', 'setempat', 'local', 'ท้องถิ่น', 'địa phương')],
              '控制|人数|避开|高峰|本地|错峰|安排',
              ['我会把人数控制在十五人以内，避开高峰时段，并安排在本地家庭餐馆吃饭。', 'Saya batasi rombongan maksimal 15 orang, hindari jam puncak, dan makan di warung keluarga setempat.', "I'd keep the group under fifteen, avoid peak hours and eat at local family restaurants.", 'จำกัดคนไม่เกินสิบห้าคน เลี่ยงช่วงคนเยอะ และให้กินที่ร้านอาหารครอบครัวท้องถิ่น', 'Tôi sẽ giới hạn dưới mười lăm người, tránh giờ cao điểm và ăn ở quán gia đình địa phương.']),
    'h6-10': (['在{slot}之前，您打算为自己安排一次怎样的休息？', 'Sebelum {slot}, istirahat seperti apa yang Anda rencanakan untuk diri sendiri?', 'Before {slot}, what kind of break do you plan to give yourself?', 'ก่อน{slot} คุณวางแผนจะพักผ่อนแบบไหนให้ตัวเอง', 'Trước {slot}, ông/bà định cho mình một kỳ nghỉ như thế nào?'],
              [('休息', 'istirahat', 'rest', 'พักผ่อน', 'nghỉ ngơi'), ('散步', 'jalan-jalan', 'take a walk', 'เดินเล่น', 'đi dạo')],
              '休息|关|散步|睡觉|旅行|读书|安排|天',
              ['我打算关掉工作消息，去海边住三天，每天只读书、散步和好好睡觉。', 'Saya mau mematikan pesan kerja, tinggal tiga hari di pantai, hanya membaca, jalan-jalan, dan tidur nyenyak.', "I'll switch off work messages and spend three days by the sea, just reading, walking and sleeping well.", 'จะปิดข้อความงาน ไปพักทะเลสามวัน แค่อ่านหนังสือ เดินเล่น และนอนให้เต็มที่', 'Tôi định tắt tin nhắn công việc, ra biển ở ba ngày, chỉ đọc sách, đi dạo và ngủ thật ngon.']),
}


def main():
    charset = set(open(bm.CHARSET, encoding='utf8').read())
    data = json.load(open(bm.DAILY, encoding='utf8'))
    by_id = {x['id']: x for x in data}
    for sid, (say, kws, accept, ex) in T.items():
        sc = by_id[sid]
        lv = sc['lv']
        bm.re.compile(accept)
        sc['turns'][3] = {
            'zh': say[0],
            'tr': bm.tr(say[1:]),
            'hint': {lang: ' | '.join(
                f'{k[0]} · {bm.py(k[0], cap=False)} · {k[1 + j]}' if lv <= 3 else f'{k[0]} · {k[1 + j]}' for k in kws)
                for j, lang in enumerate(bm.L)},
            're': accept,
            'ex': ex[0],
            'exTr': bm.tr(ex[1:]),
            'kw': [k[0] for k in kws],
        }
        # pinyin only where the dialogue's other lines carry it (HSK 1-3 and a few HSK 4 ones)
        if lv <= 3 or 'py' in sc['turns'][0]:
            sc['turns'][3]['py'] = bm.py(say[0])
    fix_fonts(by_id)
    text = json.dumps(data, ensure_ascii=False, separators=(',', ':'))
    # regexes (`re`) are never shown, so a character outside the fonts may stay there
    shown = json.dumps([{k: v for k, v in t.items() if k != 're'} for x in data for t in x['turns']]
                       + [{k: v for k, v in x.items() if k != 'turns'} for x in data], ensure_ascii=False)
    missing = sorted({c for c in shown if bm.HAN.match(c) and c not in charset})
    if missing:
        sys.exit('not in the font subset: ' + ''.join(missing))
    with open(bm.DAILY, 'w', encoding='utf8') as fh:
        fh.write(text)
    print('rewrote turn 4 of', len(T), 'dialogues')



# Characters the app's font subset lacks, in text the learner sees, reworded (Dec 2026): 草莓 刘海 加氟 信息茧房 双刃剑 噱头
# 推诿 沦为 愧疚. Applied after the closing turns; (sid, path, old, new); a path is turn index + field, or a var key.
FONT_FIXES = [
    ('h1-11', ('var', 1, 'item'), {'zh': '香蕉面包', 'tr': {'id': 'roti pisang', 'en': 'banana bread', 'th': 'ขนมปังกล้วย', 'vi': 'bánh mì chuối'}}),
    ('h1-14', ('var', 1, 'fruit'), {'zh': '葡萄', 'tr': {'id': 'Anggur', 'en': 'Grapes', 'th': 'องุ่น', 'vi': 'Nho'}}),
    ('h3-15', ('var', 0, 'flavor'), {'zh': '芒果奶油', 'tr': {'id': 'krim mangga', 'en': 'mango cream', 'th': 'ครีมมะม่วง', 'vi': 'kem xoài'}}),
]
TEXT_FIXES = [
    ('h2-09', '前面刘海', '前面的头发'),
    ('h2-09', 'liúhǎi · poni', 'qiánmiàn de tóufa · rambut depan'),
    ('h2-09', 'liúhǎi · bangs', 'qiánmiàn de tóufa · the front hair'),
    ('h2-09', 'liúhǎi · หน้าม้า', 'qiánmiàn de tóufa · ผมด้านหน้า'),
    ('h2-09', 'liúhǎi · tóc mái', 'qiánmiàn de tóufa · tóc phía trước'),
    ('h2-09', '刘海', '前面的头发'),
    ('h3-17', '加氟或者清理', '检查或者清理'),
    ('h6-04', '信息茧房', '信息的小圈子'),
    ('h6-04', '算法是把双刃剑', '算法有利也有弊'),
    ('h6-04', '双刃剑 · pedang bermata dua', '利弊 · untung rugi'),
    ('h6-04', '双刃剑 · double-edged sword', '利弊 · pros and cons'),
    ('h6-04', '双刃剑 · ดาบสองคม', '利弊 · ข้อดีข้อเสีย'),
    ('h6-04', '双刃剑 · con dao hai lưỡi', '利弊 · lợi và hại'),
    ('h6-11', '打卡噱头', '打卡花样'),
    ('h6-12', '推诿', '推卸'),
    ('h6-16', '沦为', '变成'),
    ('h6-18', '怀着愧疚感', '带着负罪感'),
]


def fix_fonts(by_id):
    for sid, (_, i, key), new in FONT_FIXES:
        v = by_id[sid]['vars'][i][key]
        v['zh'] = new['zh']
        v['tr'] = new['tr']
        v['py'] = bm.py(new['zh'])
    for sid, old, new in TEXT_FIXES:
        sc = by_id[sid]
        for t in sc['turns']:
            for k in ('zh', 'ex', 're'):
                if old in t.get(k, ''):
                    t[k] = t[k].replace(old, new)
            for lang, h in t.get('hint', {}).items():
                t['hint'][lang] = h.replace(old, new)
            t['kw'] = [w.replace(old, new) for w in t.get('kw', [])]
        if sid == 'h6-04':
            for t in sc['turns']:
                t['kw'] = ['利弊' if w == '双刃剑' else w for w in t['kw']]
                t['re'] = t['re'].replace('双刃剑', '利弊|有利|有弊')
    # pinyin of the lines that changed
    for sid in {s for s, _, _ in TEXT_FIXES}:
        for t in by_id[sid]['turns']:
            if 'py' in t:
                t['py'] = bm.py(t['zh'])


if __name__ == '__main__':
    main()
