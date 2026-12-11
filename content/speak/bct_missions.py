#!/usr/bin/env python3
"""The BCT modules' speaking missions (Claude, Dec 2026): one short business dialogue per module of BCT A and B,
written in the daily-talk format so the same screen plays them. Each scenario gets `"bct": true` (kept out of the
HSK 1-6 daily lists) and the module's id (ba-01 … bb-08); BCT A is pitched at HSK 2, BCT B at HSK 4.

Edit the texts here, then run:  python3 content/speak/bct_missions.py
It rewrites those entries inside content/speak/daily_talk.json (pinyin read by content/tools/sentence_pinyin.py,
which needs pypinyin and jieba) and checks every hanzi against the font subset.
"""
import json
import os
import re
import sys

from pypinyin import Style, pinyin

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
DAILY = os.path.join(ROOT, 'content', 'speak', 'daily_talk.json')
CHARSET = os.path.join(ROOT, 'mobile', 'assets', 'fonts', 'charset.txt')
VOCAB = os.path.join(ROOT, 'content', 'vocab.json')
L = ('id', 'en', 'th', 'vi')

# one turn: (what the client says [id, en, th, vi], keywords [(hanzi, id, en, th, vi)], accepted words regex,
#            a model answer [zh, id, en, th, vi])
S = []


def sc(sid, lv, title, role, turns, close, slots):
    S.append((sid, lv, title, role, turns, close, slots))


# ------------------------------------------------------------------ BCT A
sc('ba-01', 2,
   ['Hari pertama kerja', 'First day at work', 'วันแรกที่ทำงาน', 'Ngày đầu đi làm'],
   ['Rekan dari bagian SDM', 'HR colleague', 'เพื่อนร่วมงานฝ่ายบุคคล', 'Đồng nghiệp phòng nhân sự'],
   [
       (['你好！你是新来的同事吧？请介绍一下你自己。', 'Halo! Kamu rekan baru, ya? Silakan perkenalkan dirimu.', 'Hello! You must be our new colleague. Please introduce yourself.', 'สวัสดีครับ คุณเป็นเพื่อนร่วมงานใหม่ใช่ไหม ช่วยแนะนำตัวหน่อยครับ', 'Chào bạn! Bạn là đồng nghiệp mới phải không? Hãy giới thiệu bản thân nhé.'],
        [('介绍', 'memperkenalkan', 'introduce', 'แนะนำ', 'giới thiệu'), ('认识', 'kenal', 'get to know', 'รู้จัก', 'quen biết')],
        '我叫|我是|姓|新来|名字|认识|高兴|销售|市场',
        ['您好，我叫王明，是新来的销售，很高兴认识大家。', 'Halo, nama saya Wang Ming, staf penjualan baru, senang berkenalan dengan semuanya.', 'Hello, I am Wang Ming, the new salesperson. Nice to meet everyone.', 'สวัสดีครับ ผมชื่อหวังหมิง เป็นพนักงานขายคนใหม่ ยินดีที่ได้รู้จักทุกคนครับ', 'Chào mọi người, tôi là Vương Minh, nhân viên bán hàng mới, rất vui được làm quen.']),
       (['你在哪个部门工作？以前做过什么工作？', 'Kamu bekerja di bagian apa? Dulu pernah kerja apa?', 'Which department are you in? What work did you do before?', 'คุณทำงานแผนกไหน เมื่อก่อนเคยทำงานอะไรมาบ้าง', 'Bạn làm ở phòng nào? Trước đây từng làm công việc gì?'],
        [('部门', 'bagian', 'department', 'แผนก', 'phòng ban'), ('以前', 'dulu', 'before', 'เมื่อก่อน', 'trước đây')],
        '部门|市场|销售|以前|做过|公司|年|工作',
        ['我在市场部工作，以前在一家贸易公司做过两年。', 'Saya di bagian pemasaran, dulu dua tahun bekerja di perusahaan dagang.', 'I work in marketing; before that I spent two years at a trading company.', 'ผมทำงานฝ่ายการตลาด เมื่อก่อนเคยทำบริษัทการค้ามาสองปีครับ', 'Tôi làm ở phòng thị trường, trước đây từng làm ở một công ty thương mại hai năm.']),
       (['我们公司有三百多个员工。你有什么问题吗？', 'Perusahaan kita punya lebih dari 300 karyawan. Ada yang ingin kamu tanyakan?', 'Our company has over 300 staff. Do you have any questions?', 'บริษัทเรามีพนักงานกว่าสามร้อยคน คุณมีคำถามอะไรไหมครับ', 'Công ty mình có hơn ba trăm nhân viên. Bạn có câu hỏi gì không?'],
        [('上班', 'masuk kerja', 'start work', 'เข้างาน', 'đi làm'), ('请问', 'numpang tanya', 'may I ask', 'ขอถามหน่อย', 'xin hỏi')],
        '几点|上班|下班|午饭|哪儿|怎么|请问|问题',
        ['请问我们每天几点上班？在哪儿吃午饭？', 'Numpang tanya, setiap hari kita masuk jam berapa? Makan siang di mana?', 'May I ask what time we start each day, and where we have lunch?', 'ขอถามหน่อยครับ เราเข้างานกี่โมง กินข้าวเที่ยงที่ไหนครับ', 'Xin hỏi mỗi ngày mấy giờ vào làm? Ăn trưa ở đâu ạ?']),
       (['好的。{slot}我带你去认识一下经理，可以吗？', 'Baik. {slot} aku ajak kamu berkenalan dengan manajer, ya?', 'Sure. {slot} I will take you to meet the manager, OK?', 'ได้ครับ {slot}ผมจะพาไปรู้จักผู้จัดการ ได้ไหมครับ', 'Được. {slot} mình dẫn bạn đi gặp giám đốc nhé?'],
        [('没问题', 'tidak masalah', 'no problem', 'ไม่มีปัญหา', 'không vấn đề'), ('谢谢', 'terima kasih', 'thank you', 'ขอบคุณ', 'cảm ơn')],
        '可以|好的|没问题|谢谢|行',
        ['可以，没问题，谢谢你的帮助！', 'Boleh, tidak masalah, terima kasih atas bantuannya!', 'Sure, no problem, thanks for your help!', 'ได้ครับ ไม่มีปัญหา ขอบคุณที่ช่วยนะครับ', 'Được, không vấn đề gì, cảm ơn bạn đã giúp!']),
   ],
   ['不客气！欢迎你加入我们公司！', 'Sama-sama! Selamat bergabung di perusahaan kami!', 'You are welcome! Welcome to the company!', 'ไม่เป็นไรครับ ยินดีต้อนรับสู่บริษัทเรา', 'Không có gì! Chào mừng bạn đến với công ty!'],
   [['今天下午', 'siang ini', 'This afternoon', 'บ่ายนี้', 'Chiều nay'], ['明天上午', 'besok pagi', 'Tomorrow morning', 'พรุ่งนี้เช้า', 'Sáng mai']])

sc('ba-02', 2,
   ['Urusan kantor sehari-hari', 'Everyday office matters', 'เรื่องในออฟฟิศทุกวัน', 'Việc văn phòng hằng ngày'],
   ['Teman satu kantor', 'Office mate', 'เพื่อนร่วมออฟฟิศ', 'Bạn cùng văn phòng'],
   [
       (['中午了，你想在公司食堂吃饭还是出去吃？', 'Sudah siang, kamu mau makan di kantin kantor atau keluar?', 'It is noon. Do you want to eat in the canteen or go out?', 'เที่ยงแล้ว คุณอยากกินที่โรงอาหารบริษัทหรือออกไปกินข้างนอก', 'Trưa rồi, bạn muốn ăn ở căng tin công ty hay ra ngoài ăn?'],
        [('食堂', 'kantin', 'canteen', 'โรงอาหาร', 'căng tin'), ('方便', 'praktis', 'convenient', 'สะดวก', 'tiện')],
        '食堂|出去|吃|方便|便宜|贵',
        ['我想在食堂吃，比较方便，也不贵。', 'Saya mau makan di kantin saja, lebih praktis dan tidak mahal.', 'I would rather eat in the canteen; it is easier and not expensive.', 'ผมอยากกินที่โรงอาหาร สะดวกกว่าแล้วก็ไม่แพงด้วย', 'Tôi muốn ăn ở căng tin, tiện hơn mà cũng không đắt.']),
       (['你要寄的文件准备好了吗？快递员下午来。', 'Dokumen yang mau kamu kirim sudah siap? Kurirnya datang sore.', 'Is the document you are sending ready? The courier comes this afternoon.', 'เอกสารที่จะส่งเตรียมเสร็จหรือยัง คนส่งของจะมาตอนบ่าย', 'Tài liệu bạn cần gửi chuẩn bị xong chưa? Chiều nay người giao hàng đến.'],
        [('准备好', 'sudah siap', 'ready', 'เตรียมเสร็จ', 'chuẩn bị xong'), ('前台', 'resepsionis', 'front desk', 'เคาน์เตอร์ต้อนรับ', 'quầy lễ tân')],
        '准备好|放在|前台|文件|好了|还没',
        ['准备好了，我放在前台了，谢谢你提醒我。', 'Sudah siap, saya taruh di resepsionis, terima kasih sudah mengingatkan.', 'It is ready; I left it at the front desk. Thanks for reminding me.', 'เตรียมเสร็จแล้ว ผมวางไว้ที่เคาน์เตอร์ ขอบคุณที่เตือนนะ', 'Xong rồi, tôi để ở quầy lễ tân, cảm ơn bạn đã nhắc.']),
       (['你的电脑有问题吗？要不要找技术部帮忙？', 'Komputermu bermasalah? Mau minta bantuan bagian teknis?', 'Is something wrong with your computer? Shall we ask IT for help?', 'คอมพิวเตอร์มีปัญหาเหรอ ให้ฝ่ายไอทีช่วยไหม', 'Máy tính bạn có vấn đề à? Có cần nhờ phòng kỹ thuật không?'],
        [('麻烦', 'merepotkan', 'trouble someone', 'รบกวน', 'làm phiền'), ('帮忙', 'membantu', 'help', 'ช่วย', 'giúp đỡ')],
        '慢|问题|麻烦|帮|技术部|不用|没有',
        ['有一点问题，电脑太慢了，麻烦你帮我找一下技术部。', 'Ada sedikit masalah, komputernya lambat sekali, tolong panggilkan bagian teknis.', 'A little; it is very slow. Could you get IT for me?', 'มีปัญหานิดหน่อย คอมช้ามาก รบกวนช่วยเรียกฝ่ายไอทีให้หน่อย', 'Có chút vấn đề, máy chậm quá, phiền bạn gọi phòng kỹ thuật giúp tôi.']),
       (['好的，我{slot}再跟你联系，行吗？', 'Oke, aku hubungi kamu lagi {slot}, ya?', 'OK, I will get back to you {slot}, all right?', 'ได้เลย {slot}ผมจะติดต่อกลับนะ', 'Được, {slot} mình liên lạc lại với bạn nhé?'],
        [('谢谢', 'terima kasih', 'thank you', 'ขอบคุณ', 'cảm ơn'), ('等', 'menunggu', 'wait', 'รอ', 'chờ')],
        '行|好|可以|谢谢|等',
        ['行，谢谢，我等你的电话。', 'Boleh, terima kasih, saya tunggu teleponmu.', 'Fine, thanks, I will wait for your call.', 'ได้ ขอบคุณนะ ผมจะรอโทรศัพท์', 'Được, cảm ơn, tôi chờ điện thoại của bạn.']),
   ],
   ['没问题，有事随时找我！', 'Tidak masalah, kalau ada apa-apa cari aku saja!', 'No problem, come to me any time!', 'ไม่มีปัญหา มีอะไรมาหาได้ตลอดนะ', 'Không vấn đề, có gì cứ tìm mình!'],
   [['一会儿', 'sebentar lagi', 'in a moment', 'อีกสักครู่', 'lát nữa'], ['下班前', 'sebelum pulang kerja', 'before the end of the day', 'ก่อนเลิกงาน', 'trước giờ tan làm']])

sc('ba-03', 2,
   ['Membuat janji rapat', 'Booking a meeting', 'นัดประชุม', 'Hẹn lịch họp'],
   ['Sekretaris klien', "Client's secretary", 'เลขาของลูกค้า', 'Thư ký của khách hàng'],
   [
       (['您好，这里是东方公司。请问您有什么事？', 'Halo, ini Perusahaan Dongfang. Ada yang bisa dibantu?', 'Hello, Dongfang Company. How can I help you?', 'สวัสดีค่ะ บริษัทตงฟางค่ะ มีอะไรให้ช่วยคะ', 'Xin chào, đây là công ty Đông Phương. Anh/chị cần gì ạ?'],
        [('约', 'membuat janji', 'arrange', 'นัด', 'hẹn'), ('开会', 'rapat', 'have a meeting', 'ประชุม', 'họp')],
        '约|预约|时间|开会|见面|经理|想|讨论',
        ['您好，我想跟王经理预约个时间开会，讨论一下合作的问题。', 'Halo, saya ingin membuat janji rapat dengan Manajer Wang untuk membahas soal kerja sama.', 'Hello, I would like to book a meeting with Manager Wang to discuss our cooperation.', 'สวัสดีครับ ผมอยากนัดเวลาประชุมกับผู้จัดการหวัง เพื่อหารือเรื่องความร่วมมือครับ', 'Xin chào, tôi muốn hẹn thời gian họp với giám đốc Vương để bàn về việc hợp tác.']),
       (['王经理这周三和周四都有时间，您哪天方便？', 'Pak Wang ada waktu Rabu dan Kamis ini. Anda bisa hari apa?', 'Manager Wang is free on Wednesday and Thursday. Which day suits you?', 'ผู้จัดการหวังว่างวันพุธและพฤหัสนี้ คุณสะดวกวันไหนคะ', 'Giám đốc Vương rảnh thứ Tư và thứ Năm tuần này. Anh/chị tiện hôm nào?'],
        [('方便', 'bisa / cocok', 'suit', 'สะดวก', 'tiện'), ('上午', 'pagi', 'morning', 'ช่วงเช้า', 'buổi sáng')],
        '周三|周四|上午|下午|方便|点|可以|有空',
        ['周四上午我有空，十点方便吗？', 'Kamis pagi saya ada waktu, jam sepuluh bisa?', "I am free on Thursday morning. Does ten o'clock suit you?", 'เช้าวันพฤหัสผมว่างครับ สิบโมงสะดวกไหมครับ', 'Sáng thứ Năm tôi rảnh, mười giờ có tiện không ạ?']),
       (['好的。您那边一共几个人参加？', 'Baik. Dari pihak Anda ada berapa orang yang ikut?', 'All right. How many people are coming from your side?', 'ได้ค่ะ ฝั่งคุณมาทั้งหมดกี่คนคะ', 'Vâng. Bên anh/chị có tất cả mấy người tham gia?'],
        [('一共', 'semuanya', 'in total', 'ทั้งหมด', 'tất cả'), ('同事', 'rekan kerja', 'colleague', 'เพื่อนร่วมงาน', 'đồng nghiệp')],
        '一共|个人|两|三|四|同事|参加|会议',
        ['我们一共三个人参加会议，我和两个同事。', 'Kami bertiga yang ikut rapat, saya dan dua rekan kerja.', 'Three of us will attend the meeting: me and two colleagues.', 'เข้าประชุมทั้งหมดสามคนครับ ผมกับเพื่อนร่วมงานอีกสองคน', 'Chúng tôi có ba người dự họp, tôi và hai đồng nghiệp.']),
       (['明白了。我们{slot}再给您发一个邮件确认，好吗？', 'Baik. {slot} kami kirim email konfirmasi, ya?', 'Got it. We will send you a confirmation email {slot}, all right?', 'เข้าใจแล้วค่ะ {slot}เราจะส่งอีเมลยืนยันให้นะคะ', 'Rõ rồi. {slot} chúng tôi sẽ gửi email xác nhận nhé?'],
        [('回复', 'membalas', 'reply', 'ตอบกลับ', 'trả lời'), ('收到', 'menerima', 'receive', 'ได้รับ', 'nhận được')],
        '好的|可以|回复|收到|谢谢|没问题|通知|打电话',
        ['好的，收到邮件我马上回复。如果要换时间，请打电话通知我。', 'Baik, begitu emailnya sampai saya langsung balas. Kalau perlu ganti waktu, tolong telepon saya.', 'Great, I will reply as soon as I get it. If we need to change the time, please call me.', 'ได้ครับ ได้รับอีเมลแล้วผมจะตอบทันที ถ้าต้องเปลี่ยนเวลาช่วยโทรแจ้งผมด้วยครับ', 'Vâng, nhận được email tôi sẽ trả lời ngay. Nếu cần đổi giờ, xin gọi điện báo tôi.']),
   ],
   ['不客气，周四见！', 'Sama-sama, sampai jumpa Kamis!', 'You are welcome. See you on Thursday!', 'ไม่เป็นไรค่ะ เจอกันวันพฤหัสนะคะ', 'Không có gì, hẹn gặp thứ Năm!'],
   [['今天下班前', 'sebelum jam pulang hari ini', 'before the end of today', 'ก่อนเลิกงานวันนี้', 'trước giờ tan làm hôm nay'], ['明天早上', 'besok pagi', 'tomorrow morning', 'พรุ่งนี้เช้า', 'sáng mai']])

sc('ba-04', 2,
   ['Menanyakan harga produk', 'Asking about a product', 'สอบถามราคาสินค้า', 'Hỏi giá sản phẩm'],
   ['Calon pembeli', 'Potential buyer', 'ลูกค้าที่สนใจ', 'Khách hàng tiềm năng'],
   [
       (['你好，我想了解一下你们的新产品。这个多少钱？', 'Halo, saya ingin tahu produk baru Anda. Yang ini berapa harganya?', 'Hello, I would like to know about your new product. How much is this?', 'สวัสดีครับ ผมอยากรู้เรื่องสินค้าใหม่ อันนี้ราคาเท่าไร', 'Chào bạn, tôi muốn tìm hiểu sản phẩm mới. Cái này bao nhiêu tiền?'],
        [('价格', 'harga', 'price', 'ราคา', 'giá'), ('质量', 'kualitas', 'quality', 'คุณภาพ', 'chất lượng')],
        '块|元|钱|多少|一个|价格|质量',
        ['这个产品一百五十块一个，质量很好，卖得也很好。', 'Produk ini 150 yuan per buah, kualitasnya bagus dan laris.', 'It is 150 yuan each; the quality is good and it sells well.', 'สินค้านี้ชิ้นละหนึ่งร้อยห้าสิบหยวน คุณภาพดี ขายดีด้วย', 'Sản phẩm này 150 tệ một cái, chất lượng tốt, bán cũng rất chạy.']),
       (['如果我买一百个，能便宜一点吗？', 'Kalau saya beli seratus, bisa lebih murah sedikit?', 'If I buy a hundred, can you make it a bit cheaper?', 'ถ้าผมซื้อร้อยชิ้น ลดได้หน่อยไหม', 'Nếu tôi mua một trăm cái, có rẻ hơn chút không?'],
        [('打折', 'diskon', 'discount', 'ลดราคา', 'giảm giá'), ('一共', 'totalnya', 'in total', 'รวมทั้งหมด', 'tổng cộng')],
        '打|折|便宜|一共|可以|块',
        ['买一百个可以打九折，一共一万三千五百块。', 'Kalau beli seratus bisa diskon 10%, totalnya 13.500 yuan.', 'For a hundred we can give ten percent off: 13,500 yuan in total.', 'ซื้อร้อยชิ้นลดสิบเปอร์เซ็นต์ได้ รวมทั้งหมดหนึ่งหมื่นสามพันห้าร้อยหยวน', 'Mua một trăm cái được giảm 10%, tổng cộng 13.500 tệ.']),
       (['有没有别的颜色？我想要黑色的。', 'Ada warna lain? Saya mau yang hitam.', 'Do you have other colours? I would like black.', 'มีสีอื่นไหม ผมอยากได้สีดำ', 'Có màu khác không? Tôi muốn màu đen.'],
        [('颜色', 'warna', 'colour', 'สี', 'màu sắc'), ('样品', 'contoh barang', 'sample', 'ตัวอย่างสินค้า', 'hàng mẫu')],
        '有|黑色|白色|颜色|样品|没有',
        ['有，黑色和白色都有，我给您看看样品。', 'Ada, hitam dan putih ada semua, saya tunjukkan contohnya.', 'Yes, we have black and white. Let me show you a sample.', 'มีครับ มีทั้งสีดำและสีขาว เดี๋ยวผมเอาตัวอย่างให้ดู', 'Có ạ, cả màu đen và trắng đều có, để tôi cho anh xem hàng mẫu.']),
       (['好，我{slot}给你确定数量，可以吗？', 'Baik, {slot} saya kabari jumlah pastinya, ya?', 'Good. I will confirm the quantity {slot}, OK?', 'ดี {slot}ผมจะยืนยันจำนวนให้ ได้ไหม', 'Được, {slot} tôi báo số lượng chính xác nhé?'],
        [('消息', 'kabar', 'news', 'ข่าว', 'tin tức'), ('谢谢', 'terima kasih', 'thank you', 'ขอบคุณ', 'cảm ơn')],
        '可以|好|等|消息|谢谢',
        ['可以，我等您的消息，谢谢！', 'Boleh, saya tunggu kabar Anda, terima kasih!', 'Sure, I will wait to hear from you. Thanks!', 'ได้ครับ ผมรอข่าวจากคุณนะ ขอบคุณครับ', 'Được ạ, tôi chờ tin của anh, cảm ơn!']),
   ],
   ['好的，合作愉快！', 'Baik, semoga kerja samanya lancar!', 'Great, I look forward to working together!', 'ได้ครับ ร่วมงานกันด้วยดีนะครับ', 'Vâng, hợp tác vui vẻ!'],
   [['明天', 'besok', 'tomorrow', 'พรุ่งนี้', 'ngày mai'], ['这个周末', 'akhir pekan ini', 'this weekend', 'สุดสัปดาห์นี้', 'cuối tuần này']])

sc('ba-05', 2,
   ['Kapan barangnya dikirim?', 'When will the order ship?', 'สินค้าจะส่งเมื่อไร', 'Khi nào giao hàng?'],
   ['Klien yang memesan barang', 'Client who placed an order', 'ลูกค้าที่สั่งสินค้า', 'Khách hàng đã đặt hàng'],
   [
       (['你好，我上周订的货什么时候能发出？', 'Halo, barang yang saya pesan minggu lalu kapan bisa dikirim?', 'Hello, when will the goods I ordered last week be sent?', 'สวัสดีครับ ของที่ผมสั่งเมื่อสัปดาห์ก่อนจะส่งออกเมื่อไร', 'Chào bạn, hàng tôi đặt tuần trước khi nào gửi đi được?'],
        [('发货', 'mengirim barang', 'ship goods', 'ส่งสินค้า', 'gửi hàng'), ('大概', 'kira-kira', 'about', 'ประมาณ', 'khoảng')],
        '明天|今天|发|到|天|大概|周|仓库|现货',
        ['您好，您的货是现货，明天从仓库发出，大概三天能到。', 'Halo, barang Anda ada stoknya, besok dikirim dari gudang, kira-kira tiga hari sampai.', 'Hello, your goods are in stock. They leave the warehouse tomorrow and should arrive in about three days.', 'สวัสดีครับ สินค้ามีพร้อมส่ง พรุ่งนี้ส่งออกจากคลัง ประมาณสามวันถึงครับ', 'Chào anh, hàng có sẵn, ngày mai xuất kho, khoảng ba ngày là đến.']),
       (['你们用什么方式运输？坐飞机还是坐船？', 'Pengirimannya pakai apa? Pesawat atau kapal?', 'How do you ship it? By air or by sea?', 'ส่งด้วยวิธีไหน ทางเครื่องบินหรือทางเรือ', 'Các bạn vận chuyển bằng cách nào? Máy bay hay tàu thủy?'],
        [('快递', 'kurir / ekspres', 'express delivery', 'ขนส่งด่วน', 'chuyển phát nhanh'), ('安全', 'aman', 'safe', 'ปลอดภัย', 'an toàn')],
        '快递|飞机|船|火车|汽车|快|安全|空运|海运',
        ['我们用空运，比海运快，也比较安全。', 'Kami kirim lewat udara, lebih cepat daripada lewat laut dan lebih aman.', 'We ship by air: faster than by sea, and safer too.', 'เราส่งทางอากาศ เร็วกว่าทางเรือแล้วก็ปลอดภัยกว่าด้วยครับ', 'Chúng tôi gửi đường hàng không, nhanh hơn đường biển mà cũng an toàn hơn.']),
       (['运费是多少？谁来付？', 'Ongkos kirimnya berapa? Siapa yang bayar?', 'How much is shipping, and who pays it?', 'ค่าขนส่งเท่าไร ใครจ่าย', 'Phí vận chuyển bao nhiêu? Ai trả?'],
        [('运费', 'ongkos kirim', 'shipping fee', 'ค่าขนส่ง', 'phí vận chuyển'), ('付', 'membayar', 'pay', 'จ่าย', 'trả')],
        '运费|块|元|付|公司|我们|您|公斤',
        ['货一共二十公斤，运费是两百块，这次我们公司来付。', 'Barangnya total 20 kilo, ongkos kirimnya 200 yuan, kali ini perusahaan kami yang bayar.', 'The goods weigh 20 kilos in all; shipping is 200 yuan, and this time our company pays.', 'สินค้าทั้งหมดยี่สิบกิโล ค่าขนส่งสองร้อยหยวน ครั้งนี้บริษัทเราจ่ายเองครับ', 'Hàng tổng cộng 20 kg, phí vận chuyển là 200 tệ, lần này công ty chúng tôi trả.']),
       (['好的，请{slot}把订单号发给我。', 'Baik, tolong kirim nomor pesanannya {slot}.', 'All right, please send me the order number {slot}.', 'ได้ครับ ช่วยส่งเลขคำสั่งซื้อให้ผม{slot}', 'Được, {slot} bạn gửi mã đơn hàng cho tôi nhé.'],
        [('订单', 'pesanan', 'order', 'คำสั่งซื้อ', 'đơn hàng'), ('马上', 'segera', 'right away', 'ทันที', 'ngay')],
        '好|马上|发|订单|可以|没问题|交货',
        ['好，我马上把订单号和交货时间发给您。', 'Baik, saya segera kirimkan nomor pesanan dan waktu pengirimannya.', 'Sure, I will send you the order number and the delivery date right away.', 'ได้ครับ ผมจะส่งเลขคำสั่งซื้อกับวันส่งของให้ทันที', 'Vâng, tôi gửi ngay mã đơn hàng và thời gian giao hàng cho anh.']),
   ],
   ['谢谢！收到货我再联系你。', 'Terima kasih! Nanti saya hubungi lagi setelah barang sampai.', 'Thanks! I will contact you again once the goods arrive.', 'ขอบคุณครับ ได้ของแล้วผมจะติดต่อกลับไป', 'Cảm ơn! Nhận hàng rồi tôi sẽ liên lạc lại.'],
   [['今天', 'hari ini', 'today', 'วันนี้', 'hôm nay'], ['下午三点前', 'sebelum jam tiga sore', 'before 3 p.m.', 'ก่อนบ่ายสามโมง', 'trước 3 giờ chiều']])

sc('ba-06', 2,
   ['Faktur dan pembayaran', 'Invoices and payment', 'ใบแจ้งหนี้และการชำระเงิน', 'Hóa đơn và thanh toán'],
   ['Staf keuangan mitra', "Partner's accountant", 'พนักงานบัญชีของคู่ค้า', 'Kế toán của đối tác'],
   [
       (['你好，这个月的发票你收到了吗？', 'Halo, faktur bulan ini sudah kamu terima?', 'Hello, did you get this month\'s invoice?', 'สวัสดีครับ ใบแจ้งหนี้เดือนนี้ได้รับหรือยัง', 'Chào bạn, hóa đơn tháng này bạn nhận được chưa?'],
        [('发票', 'faktur', 'invoice', 'ใบแจ้งหนี้', 'hóa đơn'), ('财务', 'keuangan', 'finance', 'การเงิน', 'tài vụ')],
        '收到|发票|财务|交给|已经|还没|会计',
        ['收到了，我已经交给会计了。', 'Sudah, saya sudah serahkan ke bagian akuntansi.', 'Yes, I have already passed it to accounting.', 'ได้รับแล้วครับ ผมส่งให้ฝ่ายบัญชีแล้ว', 'Nhận rồi, tôi đã chuyển cho kế toán.']),
       (['这笔钱你们打算什么时候付？', 'Uang ini rencananya kapan kalian bayar?', 'When do you plan to pay this amount?', 'เงินก้อนนี้จะจ่ายเมื่อไร', 'Khoản tiền này khi nào các bạn định trả?'],
        [('付款', 'membayar', 'make payment', 'ชำระเงิน', 'thanh toán'), ('转账', 'transfer', 'bank transfer', 'โอนเงิน', 'chuyển khoản')],
        '周|之前|付|转账|银行|月底|付款|现金',
        ['我们这周五之前付款，用银行转账，不用现金。', 'Kami bayar sebelum Jumat ini, lewat transfer bank, bukan tunai.', 'We will pay before this Friday by bank transfer, not in cash.', 'เราจะชำระก่อนวันศุกร์นี้ โดยโอนผ่านธนาคาร ไม่ใช้เงินสด', 'Chúng tôi thanh toán trước thứ Sáu này, bằng chuyển khoản ngân hàng, không dùng tiền mặt.']),
       (['请问你们需要发票上写公司名字吗？', 'Apakah nama perusahaan perlu ditulis di faktur?', 'Do you need the company name on the invoice?', 'ต้องการให้เขียนชื่อบริษัทในใบแจ้งหนี้ไหม', 'Các bạn có cần ghi tên công ty trên hóa đơn không?'],
        [('公司', 'perusahaan', 'company', 'บริษัท', 'công ty'), ('税号', 'nomor pajak', 'tax number', 'เลขผู้เสียภาษี', 'mã số thuế')],
        '需要|公司|名字|税号|不用|要|总共',
        ['需要，请写我们公司的全名和税号，还有总共多少钱。', 'Perlu, tolong tulis nama lengkap perusahaan, nomor pajak, dan jumlah totalnya.', 'Yes, please write our full company name, the tax number and the total amount.', 'ต้องการครับ ช่วยเขียนชื่อเต็มของบริษัท เลขผู้เสียภาษี และยอดรวมด้วย', 'Cần ạ, hãy ghi tên đầy đủ của công ty, mã số thuế và tổng số tiền.']),
       (['好的，钱到了以后我{slot}告诉你。', 'Oke, setelah uangnya masuk aku kabari kamu {slot}.', 'OK, once the money arrives I will tell you {slot}.', 'ได้ พอเงินเข้าแล้วผมจะบอก{slot}', 'Được, tiền về rồi {slot} mình báo bạn.'],
        [('谢谢', 'terima kasih', 'thank you', 'ขอบคุณ', 'cảm ơn'), ('麻烦', 'merepotkan', 'trouble', 'รบกวน', 'phiền')],
        '好|谢谢|麻烦|可以',
        ['好，谢谢你，麻烦你了。', 'Baik, terima kasih, maaf merepotkan.', 'Great, thank you, sorry for the trouble.', 'ได้ครับ ขอบคุณ รบกวนด้วยนะ', 'Vâng, cảm ơn bạn, phiền bạn rồi.']),
   ],
   ['不麻烦，这是我应该做的。', 'Tidak merepotkan, ini memang tugas saya.', 'No trouble at all, it is my job.', 'ไม่รบกวนเลย เป็นหน้าที่ของผม', 'Không phiền đâu, đó là việc tôi nên làm.'],
   [['当天', 'hari itu juga', 'the same day', 'วันเดียวกัน', 'ngay trong ngày'], ['第二天', 'keesokan harinya', 'the next day', 'วันรุ่งขึ้น', 'ngày hôm sau']])

sc('ba-07', 2,
   ['Minta rekan menerjemahkan laporan', 'Asking a coworker to translate a report', 'ขอให้เพื่อนร่วมงานช่วยแปลรายงาน', 'Nhờ đồng nghiệp dịch báo cáo'],
   ['Rekan satu tim', 'Teammate', 'เพื่อนร่วมทีม', 'Đồng nghiệp cùng nhóm'],
   [
       (['小李，你现在忙吗？能帮我一下吗？', 'Xiao Li, sedang sibuk? Bisa bantu sebentar?', 'Xiao Li, are you busy? Could you help me for a moment?', 'เสี่ยวหลี่ ตอนนี้ยุ่งไหม ช่วยฉันหน่อยได้ไหม', 'Tiểu Lý, bây giờ bạn bận không? Giúp mình một chút được không?'],
        [('帮', 'membantu', 'help', 'ช่วย', 'giúp'), ('需要', 'perlu', 'need', 'ต้องการ', 'cần')],
        '不忙|不太忙|可以|帮|说|什么|有空|着急',
        ['我现在不太忙，你别着急，需要我帮你做什么？', 'Aku sedang tidak terlalu sibuk, jangan buru-buru, perlu aku bantu apa?', 'I am not too busy now. No rush: what do you need me to do?', 'ตอนนี้ไม่ค่อยยุ่ง ไม่ต้องรีบนะ ต้องให้ช่วยอะไร', 'Giờ mình không bận lắm, bạn đừng vội, cần mình giúp gì?']),
       (['这份报告要翻译成英文，你会吗？', 'Laporan ini harus diterjemahkan ke bahasa Inggris, kamu bisa?', 'This report has to be translated into English. Can you do it?', 'รายงานฉบับนี้ต้องแปลเป็นภาษาอังกฤษ ทำได้ไหม', 'Bản báo cáo này cần dịch sang tiếng Anh, bạn làm được không?'],
        [('翻译', 'menerjemahkan', 'translate', 'แปล', 'dịch'), ('可以', 'bisa', 'can', 'ได้', 'được')],
        '会|可以|下午|英文|翻译|给你|简单|容易',
        ['会，这个很简单，我下午可以给你。', 'Bisa, ini gampang, sore ini bisa aku berikan.', 'Yes, that is easy. You can have it this afternoon.', 'ได้ อันนี้ง่าย บ่ายนี้ส่งให้ได้', 'Được, cái này đơn giản, chiều nay mình gửi bạn.']),
       (['太好了！翻译完以后，请放在共享文件夹里。', 'Bagus! Setelah selesai, tolong taruh di folder bersama.', 'Great! When you finish, please put it in the shared folder.', 'เยี่ยมเลย แปลเสร็จแล้วช่วยใส่ไว้ในโฟลเดอร์ที่แชร์นะ', 'Tuyệt! Dịch xong bạn để vào thư mục chung nhé.'],
        [('完成', 'selesai', 'finish', 'เสร็จ', 'hoàn thành'), ('告诉', 'memberi tahu', 'tell', 'บอก', 'báo')],
        '好|完成|以后|放|告诉|知道|重要',
        ['好的，这个很重要，完成以后我放进去，再告诉你。', 'Baik, ini penting, setelah selesai aku taruh di sana lalu kabari kamu.', 'Sure, this is important. I will put it there when it is done and let you know.', 'ได้ อันนี้สำคัญ พอเสร็จแล้วจะใส่ไว้แล้วบอกนะ', 'Được, cái này quan trọng, xong rồi mình để vào đó rồi báo bạn.']),
       (['谢谢！{slot}我请你喝咖啡。', 'Terima kasih! {slot} aku traktir kopi.', 'Thanks! {slot} the coffee is on me.', 'ขอบคุณนะ {slot}ฉันเลี้ยงกาแฟ', 'Cảm ơn! {slot} mình mời bạn cà phê.'],
        [('客气', 'sungkan', 'polite', 'เกรงใจ', 'khách sáo'), ('一起', 'bersama', 'together', 'ด้วยกัน', 'cùng nhau')],
        '客气|一起|好|谢谢|不用|高兴',
        ['太客气了，我很高兴能帮你，那我们一起去吧！', 'Jangan sungkan, aku senang bisa membantu, ayo kita pergi bersama!', "You are too kind, I am glad to help. Let's go together then!", 'เกรงใจจัง ดีใจที่ได้ช่วยนะ งั้นไปด้วยกันนะ', 'Khách sáo quá, mình rất vui được giúp bạn, vậy mình cùng đi nhé!']),
   ],
   ['好的，到时候见！', 'Oke, sampai nanti!', 'Great, see you then!', 'ได้ เจอกันนะ', 'Được, gặp nhau sau nhé!'],
   [['下班后', 'setelah pulang kerja', 'After work', 'หลังเลิกงาน', 'Sau giờ làm'], ['明天中午', 'besok siang', 'Tomorrow at noon', 'พรุ่งนี้เที่ยง', 'Trưa mai']])

sc('ba-08', 2,
   ['Menutup kesepakatan', 'Closing the deal', 'ปิดการเจรจา', 'Chốt hợp đồng'],
   ['Wakil perusahaan mitra', 'Partner company rep', 'ตัวแทนบริษัทคู่ค้า', 'Đại diện công ty đối tác'],
   [
       (['合同我们已经看过了，你们还有什么问题吗？', 'Kontraknya sudah kami baca. Masih ada pertanyaan dari pihak Anda?', 'We have read the contract. Do you have any more questions?', 'เราอ่านสัญญาแล้ว ฝั่งคุณยังมีคำถามอะไรอีกไหม', 'Chúng tôi đã xem hợp đồng. Bên anh còn câu hỏi gì không?'],
        [('确认', 'memastikan', 'confirm', 'ยืนยัน', 'xác nhận'), ('交货', 'menyerahkan barang', 'deliver goods', 'ส่งมอบสินค้า', 'giao hàng')],
        '没有|问题|确认|时间|交货|价格|明白',
        ['我明白了。没有大问题，只是想确认一下交货时间。', 'Saya mengerti. Tidak ada masalah besar, hanya ingin memastikan waktu pengiriman.', 'I see. No big issues; we just want to confirm the delivery date.', 'เข้าใจแล้วครับ ไม่มีปัญหาใหญ่ แค่อยากยืนยันเวลาส่งมอบสินค้า', 'Tôi hiểu rồi. Không có vấn đề lớn, chỉ muốn xác nhận thời gian giao hàng.']),
       (['交货时间是下个月十号，可以吗？', 'Pengirimannya tanggal sepuluh bulan depan, bisa?', 'Delivery is on the tenth of next month. Is that OK?', 'ส่งมอบวันที่สิบเดือนหน้า ได้ไหม', 'Thời gian giao hàng là mùng mười tháng sau, được không?'],
        [('没问题', 'tidak masalah', 'no problem', 'ไม่มีปัญหา', 'không vấn đề'), ('号', 'tanggal', 'date', 'วันที่', 'ngày')],
        '可以|没问题|号|月|行|当然|一定',
        ['当然可以，下个月十号一定没问题。', 'Tentu bisa, tanggal sepuluh bulan depan pasti tidak masalah.', 'Of course, the tenth of next month is definitely fine.', 'ได้แน่นอนครับ วันที่สิบเดือนหน้าไม่มีปัญหาแน่นอน', 'Tất nhiên được, mùng mười tháng sau chắc chắn không vấn đề gì.']),
       (['好。签合同以后，我们先付百分之三十。', 'Baik. Setelah kontrak ditandatangani, kami bayar dulu 30 persen.', 'Good. After signing, we pay thirty percent first.', 'ดี หลังเซ็นสัญญา เราจะจ่ายก่อนสามสิบเปอร์เซ็นต์', 'Tốt. Ký hợp đồng xong, chúng tôi trả trước 30%.'],
        [('收到', 'menerima', 'receive', 'ได้รับ', 'nhận được'), ('生产', 'memproduksi', 'produce', 'ผลิต', 'sản xuất')],
        '好|收到|马上|开始|生产|可以|应该',
        ['好的，我们收到钱以后应该马上就能开始生产。', 'Baik, setelah uangnya kami terima, produksi seharusnya bisa langsung dimulai.', 'Fine, we should be able to start production as soon as we receive the money.', 'ได้ครับ พอได้รับเงินแล้วเราน่าจะเริ่มผลิตได้ทันที', 'Vâng, nhận được tiền là chúng tôi chắc sẽ bắt đầu sản xuất ngay.']),
       (['那我们{slot}签合同吧。', 'Kalau begitu, kita tanda tangan kontrak {slot}.', 'Then let\'s sign the contract {slot}.', 'งั้นเราเซ็นสัญญากัน{slot}นะ', 'Vậy {slot} chúng ta ký hợp đồng nhé.'],
        [('合作', 'kerja sama', 'cooperate', 'ร่วมมือ', 'hợp tác'), ('签', 'menandatangani', 'sign', 'เซ็น', 'ký')],
        '好|可以|见|合作|签|辛苦|关照',
        ['好的，到时候见。辛苦了，以后请多关照！', 'Baik, sampai bertemu nanti. Terima kasih atas kerja kerasnya, mohon kerja samanya ke depan!', 'Great, see you then. Thanks for all your work, and we look forward to working with you!', 'ได้ครับ แล้วเจอกัน ขอบคุณที่เหนื่อยนะครับ ต่อไปฝากตัวด้วยครับ', 'Vâng, hẹn gặp lúc đó. Vất vả cho anh rồi, sau này mong anh giúp đỡ!']),
   ],
   ['合作愉快！', 'Semoga kerja samanya lancar!', 'Here\'s to working together!', 'ขอให้ร่วมงานกันด้วยดี', 'Hợp tác vui vẻ!'],
   [['明天上午', 'besok pagi', 'tomorrow morning', 'พรุ่งนี้เช้า', 'sáng mai'], ['下周一', 'Senin depan', 'next Monday', 'วันจันทร์หน้า', 'thứ Hai tuần sau']])

# ------------------------------------------------------------------ BCT B
sc('bb-01', 4,
   ['Memimpin tim baru', 'Leading a new team', 'นำทีมใหม่', 'Dẫn dắt nhóm mới'],
   ['Direktur SDM', 'HR director', 'ผู้อำนวยการฝ่ายบุคคล', 'Giám đốc nhân sự'],
   [
       (['欢迎加入！你的团队一共有八个人，你打算怎么安排工作？', 'Selamat bergabung! Timmu delapan orang, bagaimana kamu akan membagi pekerjaan?', 'Welcome aboard! Your team has eight people. How will you organise the work?', 'ยินดีต้อนรับ ทีมของคุณมีแปดคน คุณจะจัดงานอย่างไร', 'Chào mừng! Nhóm của bạn có tám người, bạn định sắp xếp công việc thế nào?'],
        [('分配', 'membagi', 'assign', 'แบ่งงาน', 'phân công'), ('了解', 'memahami', 'get to know', 'ทำความเข้าใจ', 'tìm hiểu')],
        '了解|安排|分配|任务|先|每个人|沟通|谈',
        ['我打算先跟每个人谈一谈，了解他们的特点，再分配任务。', 'Saya akan bicara dulu dengan setiap orang, memahami kelebihan mereka, lalu membagi tugas.', 'I will talk with each person first, learn their strengths, then assign tasks.', 'ผมจะคุยกับทุกคนก่อน ทำความเข้าใจจุดเด่นของแต่ละคน แล้วค่อยแบ่งงาน', 'Tôi sẽ nói chuyện với từng người trước, tìm hiểu điểm mạnh của họ rồi mới phân công.']),
       (['如果团队里有人经常迟到，你会怎么处理？', 'Kalau ada anggota tim yang sering terlambat, bagaimana kamu menanganinya?', 'If someone on the team is often late, how will you handle it?', 'ถ้ามีคนในทีมมาสายบ่อย คุณจะจัดการอย่างไร', 'Nếu trong nhóm có người hay đi muộn, bạn sẽ xử lý thế nào?'],
        [('沟通', 'berkomunikasi', 'communicate', 'สื่อสาร', 'trao đổi'), ('规定', 'aturan', 'rule', 'กฎ', 'quy định')],
        '沟通|原因|规定|处理|了解|提醒|私下',
        ['我会先私下跟他沟通，了解原因，如果还是这样，再按公司规定处理。', 'Saya akan bicara empat mata dulu untuk tahu alasannya; kalau tetap begitu, saya tangani sesuai aturan perusahaan.', 'I would talk to him privately first to find out why; if it continues, I would follow company rules.', 'ผมจะคุยกับเขาเป็นการส่วนตัวก่อนเพื่อรู้สาเหตุ ถ้ายังเป็นแบบเดิมค่อยจัดการตามกฎบริษัท', 'Tôi sẽ nói riêng với người đó để biết lý do, nếu vẫn vậy thì xử lý theo quy định công ty.']),
       (['我们每年有两次绩效考核，你对考核有什么建议吗？', 'Kita punya dua kali penilaian kinerja setahun. Ada saran untuk penilaiannya?', 'We have two performance reviews a year. Any suggestions about them?', 'เรามีการประเมินผลงานปีละสองครั้ง คุณมีข้อเสนอแนะอะไรไหม', 'Mỗi năm có hai lần đánh giá hiệu suất, bạn có đề xuất gì không?'],
        [('建议', 'saran', 'suggestion', 'ข้อเสนอแนะ', 'đề xuất'), ('合作', 'kerja sama', 'teamwork', 'การร่วมมือ', 'hợp tác')],
        '建议|结果|进步|合作|标准|员工',
        ['我建议除了结果，也要看员工的进步和团队合作。', 'Saran saya, selain hasil, kemajuan karyawan dan kerja sama tim juga dinilai.', 'I suggest we look not only at results but also at progress and teamwork.', 'ผมเสนอว่านอกจากผลงาน ควรดูพัฒนาการของพนักงานและการทำงานเป็นทีมด้วย', 'Tôi đề xuất ngoài kết quả, cũng nên xem sự tiến bộ và tinh thần hợp tác.']),
       (['很好。{slot}前请把团队的工作计划发给我，可以吗？', 'Bagus. Tolong kirim rencana kerja tim sebelum {slot}, bisa?', 'Very good. Please send me the team\'s work plan before {slot}, OK?', 'ดีมาก ช่วยส่งแผนงานของทีมให้ก่อน{slot}ได้ไหม', 'Rất tốt. Trước {slot} gửi tôi kế hoạch làm việc của nhóm nhé?'],
        [('按时', 'tepat waktu', 'on time', 'ตรงเวลา', 'đúng hạn'), ('计划', 'rencana', 'plan', 'แผน', 'kế hoạch')],
        '没问题|按时|发|可以|一定|好的|计划',
        ['没问题，我会按时把计划发给您。', 'Tidak masalah, saya kirim rencananya tepat waktu.', 'No problem, I will send you the plan on time.', 'ไม่มีปัญหาครับ ผมจะส่งแผนให้ตรงเวลา', 'Không vấn đề, tôi sẽ gửi kế hoạch đúng hạn.']),
   ],
   ['辛苦了，期待你们的成绩！', 'Terima kasih atas kerja kerasnya, kami tunggu hasil kalian!', 'Thanks for your hard work. We look forward to your results!', 'ขอบคุณที่ทุ่มเท รอดูผลงานของทีมนะ', 'Vất vả rồi, mong chờ thành tích của các bạn!'],
   [['周五下班', 'Jumat sore', 'Friday close of business', 'เลิกงานวันศุกร์', 'cuối giờ thứ Sáu'], ['下周一中午', 'Senin siang depan', 'next Monday noon', 'เที่ยงวันจันทร์หน้า', 'trưa thứ Hai tuần sau']])

sc('bb-02', 4,
   ['Laporan bulanan', 'The monthly report', 'รายงานประจำเดือน', 'Báo cáo hằng tháng'],
   ['Manajer penjualan', 'Sales manager', 'ผู้จัดการฝ่ายขาย', 'Trưởng phòng kinh doanh'],
   [
       (['这个月的销售报告写完了吗？', 'Laporan penjualan bulan ini sudah selesai?', 'Is this month\'s sales report finished?', 'รายงานยอดขายเดือนนี้เขียนเสร็จหรือยัง', 'Báo cáo doanh số tháng này viết xong chưa?'],
        [('数据', 'data', 'data', 'ข้อมูล', 'số liệu'), ('检查', 'memeriksa', 'check', 'ตรวจสอบ', 'kiểm tra')],
        '写完|已经|检查|数据|下午|交|还没',
        ['已经写完了，正在检查数据，今天下午可以交。', 'Sudah selesai, sedang cek data, sore ini bisa diserahkan.', 'It is done; I am checking the data and can hand it in this afternoon.', 'เขียนเสร็จแล้ว กำลังตรวจข้อมูล บ่ายนี้ส่งได้', 'Viết xong rồi, đang kiểm tra số liệu, chiều nay nộp được.']),
       (['报告里最重要的结论是什么？', 'Kesimpulan terpenting di laporan itu apa?', 'What is the most important finding in the report?', 'ข้อสรุปที่สำคัญที่สุดในรายงานคืออะไร', 'Kết luận quan trọng nhất trong báo cáo là gì?'],
        [('增长', 'naik / tumbuh', 'growth', 'เติบโต', 'tăng trưởng'), ('百分之', 'persen', 'percent', 'เปอร์เซ็นต์', 'phần trăm')],
        '增长|下降|百分之|销售|结论|比|线上',
        ['最重要的是，线上销售比上个月增长了百分之十五。', 'Yang terpenting, penjualan daring naik 15 persen dibanding bulan lalu.', 'Most importantly, online sales grew fifteen percent over last month.', 'ที่สำคัญที่สุดคือยอดขายออนไลน์เพิ่มขึ้นสิบห้าเปอร์เซ็นต์จากเดือนที่แล้ว', 'Quan trọng nhất là doanh số trực tuyến tăng 15% so với tháng trước.']),
       (['请把报告做成正式文件，发给所有部门经理。', 'Tolong jadikan laporan itu dokumen resmi dan kirim ke semua manajer bagian.', 'Please make it a formal document and send it to all department managers.', 'ช่วยทำรายงานเป็นเอกสารทางการ แล้วส่งให้ผู้จัดการทุกแผนก', 'Hãy làm báo cáo thành văn bản chính thức và gửi cho tất cả trưởng phòng.'],
        [('格式', 'format', 'format', 'รูปแบบ', 'định dạng'), ('抄送', 'tembusan (CC)', 'copy in (CC)', 'ส่งสำเนา', 'gửi đồng gửi (CC)')],
        '好|格式|发|抄送|正式|邮件|部门',
        ['好的，我会用公司的格式，再抄送给您。', 'Baik, saya pakai format perusahaan dan tembuskan ke Bapak.', 'Sure, I will use the company format and copy you in.', 'ได้ครับ ผมจะใช้รูปแบบของบริษัทแล้วส่งสำเนาให้คุณด้วย', 'Vâng, tôi sẽ dùng định dạng của công ty và gửi đồng gửi cho anh.']),
       (['另外，{slot}之前请准备一个十分钟的汇报。', 'Selain itu, siapkan presentasi sepuluh menit sebelum {slot}.', 'Also, please prepare a ten-minute briefing before {slot}.', 'อีกอย่าง ช่วยเตรียมการรายงานสิบนาทีก่อน{slot}', 'Ngoài ra, trước {slot} hãy chuẩn bị một bài báo cáo mười phút.'],
        [('准备', 'menyiapkan', 'prepare', 'เตรียม', 'chuẩn bị'), ('汇报', 'melapor', 'brief', 'รายงาน', 'báo cáo')],
        '明白|准备|图表|按时|汇报|好的',
        ['明白，我会准备好图表，按时汇报。', 'Mengerti, saya siapkan grafiknya dan melapor tepat waktu.', 'Understood, I will prepare the charts and present on time.', 'เข้าใจครับ ผมจะเตรียมกราฟให้พร้อมและรายงานตรงเวลา', 'Rõ, tôi sẽ chuẩn bị biểu đồ và báo cáo đúng giờ.']),
   ],
   ['很好，辛苦你了！', 'Bagus, terima kasih atas kerja kerasnya!', 'Very good, thanks for the hard work!', 'ดีมาก ขอบคุณที่ทุ่มเทนะ', 'Rất tốt, vất vả cho bạn rồi!'],
   [['周四上午', 'Kamis pagi', 'Thursday morning', 'เช้าวันพฤหัส', 'sáng thứ Năm'], ['月底', 'akhir bulan', 'the end of the month', 'สิ้นเดือน', 'cuối tháng']])

sc('bb-03', 4,
   ['Merencanakan promosi', 'Planning a promotion', 'วางแผนโปรโมชัน', 'Lên kế hoạch quảng bá'],
   ['Kepala pemasaran', 'Head of marketing', 'หัวหน้าฝ่ายการตลาด', 'Trưởng phòng marketing'],
   [
       (['下个月我们要推广新产品，你觉得用什么方式比较好？', 'Bulan depan kita promosikan produk baru. Menurutmu cara apa yang paling baik?', 'Next month we launch a new product. What way of promoting it do you think works best?', 'เดือนหน้าเราจะโปรโมตสินค้าใหม่ คุณคิดว่าใช้วิธีไหนดี', 'Tháng sau chúng ta quảng bá sản phẩm mới, bạn thấy dùng cách nào tốt?'],
        [('广告', 'iklan', 'advert', 'โฆษณา', 'quảng cáo'), ('推广', 'promosi', 'promote', 'โปรโมต', 'quảng bá')],
        '广告|网上|活动|媒体|推广|直播|社交',
        ['我觉得可以在网上做广告，再在社交媒体上做活动。', 'Menurut saya bisa pasang iklan daring, lalu bikin kegiatan di media sosial.', 'I think online ads plus a campaign on social media.', 'ผมคิดว่าลงโฆษณาออนไลน์ แล้วจัดกิจกรรมบนโซเชียลมีเดียด้วย', 'Tôi nghĩ có thể quảng cáo trên mạng, rồi tổ chức hoạt động trên mạng xã hội.']),
       (['我们的目标客户主要是哪些人？', 'Target pelanggan kita terutama siapa saja?', 'Who are our target customers, mainly?', 'ลูกค้าเป้าหมายของเราส่วนใหญ่เป็นใคร', 'Khách hàng mục tiêu của chúng ta chủ yếu là ai?'],
        [('客户', 'pelanggan', 'customer', 'ลูกค้า', 'khách hàng'), ('主要', 'terutama', 'mainly', 'ส่วนใหญ่', 'chủ yếu')],
        '年轻人|岁|客户|主要|喜欢|网购|学生',
        ['主要是二十到三十五岁、喜欢网购的年轻人。', 'Terutama anak muda usia 20 sampai 35 tahun yang suka belanja daring.', 'Mainly young people aged 20 to 35 who like shopping online.', 'ส่วนใหญ่เป็นคนหนุ่มสาวอายุยี่สิบถึงสามสิบห้าที่ชอบช้อปออนไลน์', 'Chủ yếu là người trẻ từ 20 đến 35 tuổi thích mua sắm trực tuyến.']),
       (['这次活动的预算大概需要多少？', 'Anggaran untuk kegiatan ini kira-kira berapa?', 'Roughly what budget does this campaign need?', 'กิจกรรมนี้ต้องใช้งบประมาณประมาณเท่าไร', 'Ngân sách cho hoạt động lần này khoảng bao nhiêu?'],
        [('预算', 'anggaran', 'budget', 'งบประมาณ', 'ngân sách'), ('大概', 'kira-kira', 'about', 'ประมาณ', 'khoảng')],
        '万|块|预算|大概|一半|需要',
        ['大概需要五万块，其中一半用来做广告。', 'Kira-kira 50.000 yuan, setengahnya untuk iklan.', 'About 50,000 yuan, half of it for advertising.', 'ประมาณห้าหมื่นหยวน ครึ่งหนึ่งใช้ทำโฆษณา', 'Khoảng 50.000 tệ, một nửa dùng cho quảng cáo.']),
       (['好，{slot}之前把方案发给我看看。', 'Oke, kirim rancangannya sebelum {slot} supaya saya lihat.', 'Good. Send me the plan before {slot}.', 'ดี ส่งแผนมาให้ดูก่อน{slot}นะ', 'Được, trước {slot} gửi phương án cho tôi xem.'],
        [('方案', 'rancangan', 'plan', 'แผนงาน', 'phương án'), ('尽快', 'secepatnya', 'as soon as possible', 'โดยเร็ว', 'sớm nhất')],
        '好|尽快|方案|按时|发|没问题',
        ['好的，我会尽快完成方案，按时发给您。', 'Baik, saya selesaikan rancangannya secepatnya dan kirim tepat waktu.', 'Sure, I will finish the plan quickly and send it on time.', 'ได้ครับ ผมจะทำแผนให้เสร็จโดยเร็วและส่งให้ตรงเวลา', 'Vâng, tôi sẽ sớm hoàn thành phương án và gửi đúng hạn.']),
   ],
   ['期待你的好方案！', 'Saya tunggu rancangan terbaikmu!', 'Looking forward to a great plan!', 'รอดูแผนดีๆ ของคุณนะ', 'Mong chờ phương án hay của bạn!'],
   [['周三', 'Rabu', 'Wednesday', 'วันพุธ', 'thứ Tư'], ['下周五', 'Jumat depan', 'next Friday', 'วันศุกร์หน้า', 'thứ Sáu tuần sau']])

sc('bb-04', 4,
   ['Pasokan terlambat', 'A late supply', 'วัตถุดิบส่งช้า', 'Hàng cung ứng bị trễ'],
   ['Manajer pabrik pelanggan', "Client's plant manager", 'ผู้จัดการโรงงานของลูกค้า', 'Quản lý nhà máy của khách'],
   [
       (['我们的零件为什么还没到？生产线快要停了。', 'Kenapa suku cadang kami belum datang? Lini produksi hampir berhenti.', 'Why haven\'t our parts arrived? The production line is about to stop.', 'ทำไมชิ้นส่วนของเรายังไม่มาถึง สายการผลิตใกล้จะหยุดแล้ว', 'Tại sao linh kiện của chúng tôi vẫn chưa đến? Dây chuyền sắp phải dừng rồi.'],
        [('抱歉', 'mohon maaf', 'sorry', 'ขออภัย', 'xin lỗi'), ('供应商', 'pemasok', 'supplier', 'ผู้จัดหา', 'nhà cung cấp')],
        '抱歉|原材料|供应商|晚|价格|原因|上涨',
        ['非常抱歉，原材料价格上涨，供应商发货晚了三天。', 'Mohon maaf, harga bahan baku naik dan pemasok terlambat kirim tiga hari.', 'We are very sorry: raw material prices rose and our supplier shipped three days late.', 'ขออภัยจริงๆ ราคาวัตถุดิบขึ้น ผู้จัดหาส่งของช้าไปสามวัน', 'Thành thật xin lỗi, giá nguyên liệu tăng nên nhà cung cấp giao trễ ba ngày.']),
       (['那你们有什么解决办法？', 'Lalu apa solusi dari kalian?', 'So what is your solution?', 'แล้วพวกคุณมีวิธีแก้ไขอย่างไร', 'Vậy các bạn có cách giải quyết gì?'],
        [('保证', 'menjamin', 'guarantee', 'รับประกัน', 'đảm bảo'), ('解决', 'mengatasi', 'solve', 'แก้ไข', 'giải quyết')],
        '空运|先|一部分|保证|解决|办法|可以',
        ['我们可以先用空运送一部分零件，保证生产不停。', 'Kami bisa kirim sebagian lewat udara dulu, supaya produksi tidak berhenti.', 'We can fly part of the order first so production does not stop.', 'เราส่งชิ้นส่วนบางส่วนทางอากาศก่อนได้ เพื่อให้การผลิตไม่หยุด', 'Chúng tôi có thể gửi trước một phần linh kiện bằng đường hàng không để sản xuất không bị dừng.']),
       (['空运的费用由谁负责？', 'Biaya kirim lewat udara ditanggung siapa?', 'Who pays for the air freight?', 'ค่าขนส่งทางอากาศใครรับผิดชอบ', 'Chi phí vận chuyển hàng không do ai chịu?'],
        [('费用', 'biaya', 'cost', 'ค่าใช้จ่าย', 'chi phí'), ('负责', 'menanggung', 'be responsible', 'รับผิดชอบ', 'chịu trách nhiệm')],
        '负责|我们|费用|由|承担',
        ['这次是我们的问题，空运费用由我们负责。', 'Kali ini kesalahan kami, biaya udaranya kami tanggung.', 'This one is on us; we will cover the air freight.', 'ครั้งนี้เป็นความผิดของเรา ค่าขนส่งทางอากาศเรารับผิดชอบเอง', 'Lần này là lỗi của chúng tôi, chi phí hàng không chúng tôi chịu.']),
       (['好吧，希望{slot}之前能收到第一批零件。', 'Baiklah, semoga gelombang pertama bisa diterima sebelum {slot}.', 'All right. I hope we get the first batch before {slot}.', 'ก็ได้ หวังว่าจะได้รับชิ้นส่วนล็อตแรกก่อน{slot}', 'Thôi được, mong là trước {slot} nhận được lô linh kiện đầu tiên.'],
        [('按时', 'tepat waktu', 'on time', 'ตรงเวลา', 'đúng hạn'), ('进度', 'perkembangan', 'progress', 'ความคืบหน้า', 'tiến độ')],
        '没问题|一定|按时|进度|报告|保证',
        ['没问题，我们一定按时送到，并且每天报告进度。', 'Tidak masalah, pasti kami kirim tepat waktu dan laporkan perkembangannya setiap hari.', 'No problem. It will arrive on time, and we will report progress daily.', 'ไม่มีปัญหาครับ เราจะส่งให้ตรงเวลาแน่นอน และรายงานความคืบหน้าทุกวัน', 'Không vấn đề, chúng tôi nhất định giao đúng hạn và báo cáo tiến độ mỗi ngày.']),
   ],
   ['好，我们随时保持联系。', 'Baik, kita tetap saling berkabar.', 'Good, let\'s keep in touch.', 'ดี เราติดต่อกันตลอดนะ', 'Được, chúng ta luôn giữ liên lạc.'],
   [['周二', 'Selasa', 'Tuesday', 'วันอังคาร', 'thứ Ba'], ['本周末', 'akhir pekan ini', 'this weekend', 'สุดสัปดาห์นี้', 'cuối tuần này']])

sc('bb-05', 4,
   ['Membahas keuangan kuartal', 'Quarterly results', 'ผลประกอบการรายไตรมาส', 'Kết quả tài chính quý'],
   ['Calon investor', 'Potential investor', 'นักลงทุนที่สนใจ', 'Nhà đầu tư tiềm năng'],
   [
       (['公司这个季度的收入怎么样？', 'Bagaimana pendapatan perusahaan kuartal ini?', 'How was the company\'s revenue this quarter?', 'รายได้ของบริษัทไตรมาสนี้เป็นอย่างไร', 'Doanh thu quý này của công ty thế nào?'],
        [('收入', 'pendapatan', 'revenue', 'รายได้', 'doanh thu'), ('增长', 'tumbuh', 'grow', 'เติบโต', 'tăng trưởng')],
        '收入|增长|百分之|同期|季度|比',
        ['这个季度收入比去年同期增长了百分之二十。', 'Pendapatan kuartal ini naik 20 persen dibanding periode yang sama tahun lalu.', 'Revenue this quarter was up twenty percent on the same period last year.', 'รายได้ไตรมาสนี้เพิ่มขึ้นยี่สิบเปอร์เซ็นต์เมื่อเทียบกับช่วงเดียวกันปีที่แล้ว', 'Doanh thu quý này tăng 20% so với cùng kỳ năm ngoái.']),
       (['成本方面有什么变化？', 'Dari sisi biaya, ada perubahan apa?', 'What changed on the cost side?', 'ด้านต้นทุนมีอะไรเปลี่ยนแปลงไหม', 'Về chi phí có thay đổi gì không?'],
        [('成本', 'biaya', 'cost', 'ต้นทุน', 'chi phí'), ('增加', 'bertambah', 'increase', 'เพิ่มขึ้น', 'tăng thêm')],
        '成本|上升|增加|费用|主要|因为',
        ['成本也上升了一些，主要是因为人工费用增加了。', 'Biaya juga naik sedikit, terutama karena biaya tenaga kerja bertambah.', 'Costs rose a little too, mainly because labour costs went up.', 'ต้นทุนก็สูงขึ้นบ้าง ส่วนใหญ่เพราะค่าแรงเพิ่มขึ้น', 'Chi phí cũng tăng một chút, chủ yếu do chi phí nhân công tăng.']),
       (['你们下一步有什么投资计划？', 'Apa rencana investasi kalian berikutnya?', 'What are your next investment plans?', 'ขั้นต่อไปพวกคุณมีแผนลงทุนอะไร', 'Bước tiếp theo các bạn có kế hoạch đầu tư gì?'],
        [('投资', 'investasi', 'invest', 'ลงทุน', 'đầu tư'), ('效率', 'efisiensi', 'efficiency', 'ประสิทธิภาพ', 'hiệu suất')],
        '投资|计划|提高|效率|降低|打算',
        ['我们打算投资新的生产线，提高效率，降低成本。', 'Kami berencana berinvestasi di lini produksi baru untuk menaikkan efisiensi dan menekan biaya.', 'We plan to invest in a new production line to raise efficiency and lower costs.', 'เราวางแผนลงทุนสายการผลิตใหม่ เพื่อเพิ่มประสิทธิภาพและลดต้นทุน', 'Chúng tôi định đầu tư dây chuyền mới để nâng hiệu suất, giảm chi phí.']),
       (['好，{slot}我们再详细讨论一下风险。', 'Baik, {slot} kita bahas risikonya lebih rinci.', 'Good, {slot} let\'s discuss the risks in detail.', 'ได้ {slot}เรามาคุยเรื่องความเสี่ยงอย่างละเอียดกัน', 'Được, {slot} chúng ta bàn kỹ hơn về rủi ro.'],
        [('准备', 'menyiapkan', 'prepare', 'เตรียม', 'chuẩn bị'), ('数据', 'data', 'data', 'ข้อมูล', 'số liệu')],
        '好|提前|准备|数据|详细|可以',
        ['好的，我会提前准备好详细的数据。', 'Baik, saya siapkan data rincinya lebih awal.', 'Sure, I will have the detailed figures ready in advance.', 'ได้ครับ ผมจะเตรียมข้อมูลโดยละเอียดไว้ล่วงหน้า', 'Vâng, tôi sẽ chuẩn bị trước số liệu chi tiết.']),
   ],
   ['谢谢，期待下次见面。', 'Terima kasih, sampai jumpa di pertemuan berikutnya.', 'Thank you, I look forward to our next meeting.', 'ขอบคุณครับ แล้วพบกันครั้งหน้า', 'Cảm ơn, mong gặp lại lần sau.'],
   [['下周', 'minggu depan', 'Next week', 'สัปดาห์หน้า', 'Tuần sau'], ['月底', 'akhir bulan', 'At the end of the month', 'สิ้นเดือน', 'Cuối tháng']])

sc('bb-06', 4,
   ['Membahas pasal kontrak', 'Contract terms', 'เงื่อนไขในสัญญา', 'Điều khoản hợp đồng'],
   ['Penasihat hukum mitra', "Partner's legal adviser", 'ที่ปรึกษากฎหมายของคู่ค้า', 'Cố vấn pháp lý của đối tác'],
   [
       (['合同第五条说，如果晚交货要付罚款，你们同意吗？', 'Pasal lima kontrak menyebut ada denda jika barang telat. Kalian setuju?', 'Clause five says late delivery means a penalty. Do you agree?', 'สัญญาข้อห้าบอกว่าถ้าส่งของช้าต้องจ่ายค่าปรับ พวกคุณเห็นด้วยไหม', 'Điều năm của hợp đồng nói giao hàng trễ phải nộp phạt, các bạn đồng ý không?'],
        [('同意', 'setuju', 'agree', 'เห็นด้วย', 'đồng ý'), ('比例', 'persentase', 'rate', 'อัตรา', 'tỷ lệ')],
        '同意|原则上|比例|降低|百分之|希望',
        ['我们原则上同意，但希望比例能降低到百分之五。', 'Pada prinsipnya kami setuju, tapi berharap persentasenya diturunkan jadi lima persen.', 'We agree in principle but would like the rate lowered to five percent.', 'โดยหลักการเราเห็นด้วย แต่หวังว่าจะลดอัตราลงเหลือห้าเปอร์เซ็นต์', 'Về nguyên tắc chúng tôi đồng ý, nhưng mong tỷ lệ giảm xuống 5%.']),
       (['如果因为天气等原因不能按时交货，怎么办？', 'Kalau barang tak bisa dikirim tepat waktu karena cuaca dan semacamnya, bagaimana?', 'What if weather or the like makes delivery late?', 'ถ้าส่งของไม่ทันเพราะสภาพอากาศหรือเหตุอื่น จะทำอย่างไร', 'Nếu vì thời tiết hay lý do tương tự mà không giao đúng hạn thì sao?'],
        [('双方', 'kedua pihak', 'both parties', 'ทั้งสองฝ่าย', 'hai bên'), ('情况', 'keadaan', 'situation', 'สถานการณ์', 'tình huống')],
        '双方|负责|情况|属于|天气|特殊|不用',
        ['这种情况属于特殊情况，双方都不用负责。', 'Keadaan seperti itu termasuk kondisi khusus, kedua pihak tidak menanggung denda.', 'That counts as a special circumstance; neither party is liable.', 'กรณีแบบนี้ถือเป็นเหตุสุดวิสัย ทั้งสองฝ่ายไม่ต้องรับผิดชอบ', 'Trường hợp đó thuộc tình huống đặc biệt, hai bên đều không phải chịu trách nhiệm.']),
       (['关于产品的设计，你们有什么要求？', 'Soal desain produk, apa permintaan kalian?', 'What do you require regarding the product design?', 'เรื่องการออกแบบสินค้า พวกคุณมีข้อกำหนดอะไรบ้าง', 'Về thiết kế sản phẩm, các bạn có yêu cầu gì?'],
        [('设计', 'desain', 'design', 'การออกแบบ', 'thiết kế'), ('保护', 'melindungi', 'protect', 'ปกป้อง', 'bảo vệ')],
        '设计|归|所有|保护|不能|其他|客户',
        ['产品设计归我们公司所有，不能用于其他客户。', 'Desain produk milik perusahaan kami dan tidak boleh dipakai untuk klien lain.', 'The product design belongs to our company and must not be used for other clients.', 'การออกแบบสินค้าเป็นของบริษัทเรา ห้ามนำไปใช้กับลูกค้ารายอื่น', 'Thiết kế sản phẩm thuộc về công ty chúng tôi, không được dùng cho khách hàng khác.']),
       (['好，我们的律师{slot}之前会把修改后的合同发给你们。', 'Baik, pengacara kami akan kirim kontrak yang sudah direvisi sebelum {slot}.', 'Fine. Our lawyer will send the revised contract before {slot}.', 'ได้ ทนายของเราจะส่งสัญญาที่แก้แล้วให้ก่อน{slot}', 'Được, luật sư của chúng tôi sẽ gửi hợp đồng đã sửa trước {slot}.'],
        [('认真', 'teliti', 'carefully', 'อย่างละเอียด', 'kỹ lưỡng'), ('回复', 'membalas', 'reply', 'ตอบกลับ', 'phản hồi')],
        '收到|认真|回复|尽快|看|好的',
        ['好的，收到后我们会认真看，尽快回复。', 'Baik, setelah diterima akan kami baca dengan teliti dan segera balas.', 'Good, we will read it carefully once it arrives and reply soon.', 'ได้ครับ พอได้รับแล้วเราจะอ่านอย่างละเอียดและตอบกลับโดยเร็ว', 'Vâng, nhận được chúng tôi sẽ xem kỹ và phản hồi sớm.']),
   ],
   ['好，希望这次合作顺利。', 'Baik, semoga kerja sama kali ini lancar.', 'Good, I hope this partnership goes smoothly.', 'ดี หวังว่าการร่วมมือครั้งนี้จะราบรื่น', 'Được, mong lần hợp tác này suôn sẻ.'],
   [['周四', 'Kamis', 'Thursday', 'วันพฤหัส', 'thứ Năm'], ['下周一', 'Senin depan', 'next Monday', 'วันจันทร์หน้า', 'thứ Hai tuần sau']])

sc('bb-07', 4,
   ['Kurs, kebijakan, dan ekspor', 'Rates, policy and exports', 'ค่าเงิน นโยบาย และการส่งออก', 'Tỷ giá, chính sách và xuất khẩu'],
   ['Wartawan ekonomi', 'Business journalist', 'นักข่าวเศรษฐกิจ', 'Phóng viên kinh tế'],
   [
       (['最近汇率变化很大，对你们的出口有什么影响？', 'Kurs akhir-akhir ini berubah banyak. Apa pengaruhnya pada ekspor kalian?', 'Exchange rates have moved a lot lately. How has that affected your exports?', 'ช่วงนี้ค่าเงินเปลี่ยนแปลงมาก ส่งผลต่อการส่งออกของคุณอย่างไร', 'Gần đây tỷ giá biến động mạnh, ảnh hưởng thế nào đến xuất khẩu của các bạn?'],
        [('出口', 'ekspor', 'export', 'ส่งออก', 'xuất khẩu'), ('影响', 'pengaruh', 'effect', 'ผลกระทบ', 'ảnh hưởng')],
        '价格|出口|订单|减少|影响|汇率|上涨|人民币',
        ['人民币升值以后，我们的产品价格上涨，出口订单减少了。', 'Setelah yuan menguat, harga produk kami naik dan pesanan ekspor berkurang.', 'Since the yuan rose, our prices went up and export orders fell.', 'หลังเงินหยวนแข็งค่า ราคาสินค้าของเราสูงขึ้น คำสั่งซื้อส่งออกลดลง', 'Sau khi nhân dân tệ tăng giá, giá sản phẩm của chúng tôi tăng, đơn xuất khẩu giảm.']),
       (['新的贸易政策对你们有帮助吗？', 'Apakah kebijakan perdagangan baru membantu kalian?', 'Does the new trade policy help you?', 'นโยบายการค้าใหม่ช่วยพวกคุณได้ไหม', 'Chính sách thương mại mới có giúp ích cho các bạn không?'],
        [('关税', 'bea masuk', 'tariff', 'ภาษีศุลกากร', 'thuế quan'), ('成本', 'biaya', 'cost', 'ต้นทุน', 'chi phí')],
        '关税|降低|成本|帮助|进口|政策',
        ['有帮助，关税降低以后，我们进口原材料的成本低了。', 'Membantu; setelah bea masuk turun, biaya impor bahan baku kami jadi lebih rendah.', 'Yes. With lower tariffs, our raw material imports cost less.', 'ช่วยได้ครับ พอภาษีศุลกากรลดลง ต้นทุนนำเข้าวัตถุดิบของเราก็ต่ำลง', 'Có giúp, thuế quan giảm nên chi phí nhập khẩu nguyên liệu của chúng tôi thấp hơn.']),
       (['你们打算开拓哪些新市场？', 'Pasar baru mana yang ingin kalian buka?', 'Which new markets do you plan to open up?', 'พวกคุณวางแผนจะบุกตลาดใหม่ที่ไหนบ้าง', 'Các bạn định mở rộng sang những thị trường mới nào?'],
        [('市场', 'pasar', 'market', 'ตลาด', 'thị trường'), ('需求', 'permintaan', 'demand', 'ความต้องการ', 'nhu cầu')],
        '东南亚|市场|需求|开拓|增长|重点',
        ['我们打算重点开拓东南亚市场，那里需求增长很快。', 'Kami fokus membuka pasar Asia Tenggara, permintaan di sana tumbuh cepat.', 'We will focus on Southeast Asia, where demand is growing fast.', 'เราจะเน้นบุกตลาดเอเชียตะวันออกเฉียงใต้ เพราะความต้องการที่นั่นโตเร็ว', 'Chúng tôi tập trung mở rộng thị trường Đông Nam Á, nơi nhu cầu tăng rất nhanh.']),
       (['好，{slot}的贸易会上我们再详细聊。', 'Baik, kita lanjutkan lebih rinci di pameran dagang {slot}.', 'Great, let\'s talk more at the trade fair {slot}.', 'ดี ไว้คุยกันละเอียดในงานแสดงสินค้า{slot}', 'Được, ở hội chợ thương mại {slot} chúng ta nói chi tiết hơn.'],
        [('报告', 'laporan', 'report', 'รายงาน', 'báo cáo'), ('到时候', 'nanti saat itu', 'then', 'ถึงตอนนั้น', 'đến lúc đó')],
        '好|报告|带|到时候|市场|没问题',
        ['好的，到时候我带上最新的市场报告。', 'Baik, nanti saya bawa laporan pasar terbaru.', 'Sure, I will bring the latest market report.', 'ได้ครับ ถึงตอนนั้นผมจะเอารายงานตลาดล่าสุดไปด้วย', 'Vâng, đến lúc đó tôi sẽ mang báo cáo thị trường mới nhất.']),
   ],
   ['好，贸易会上见！', 'Baik, sampai jumpa di pameran dagang!', 'Great, see you at the trade fair!', 'ได้ แล้วเจอกันที่งานแสดงสินค้า', 'Được, hẹn gặp ở hội chợ!'],
   [['下个月', 'bulan depan', 'next month', 'เดือนหน้า', 'tháng sau'], ['秋天', 'musim gugur', 'in the autumn', 'ฤดูใบไม้ร่วง', 'mùa thu']])

sc('bb-08', 4,
   ['Negosiasi harga', 'Negotiating the price', 'เจรจาต่อรองราคา', 'Đàm phán giá'],
   ['Direktur pengadaan klien', "Client's purchasing director", 'ผู้อำนวยการฝ่ายจัดซื้อของลูกค้า', 'Giám đốc mua hàng của khách'],
   [
       (['你们的报价比别的公司高百分之十，为什么？', 'Penawaran kalian sepuluh persen lebih mahal dari perusahaan lain, kenapa?', 'Your quote is ten percent higher than others. Why?', 'ราคาที่เสนอของคุณสูงกว่าบริษัทอื่นสิบเปอร์เซ็นต์ เพราะอะไร', 'Báo giá của các bạn cao hơn công ty khác 10%, vì sao?'],
        [('质量', 'kualitas', 'quality', 'คุณภาพ', 'chất lượng'), ('售后', 'layanan purna jual', 'after-sales', 'บริการหลังการขาย', 'hậu mãi')],
        '质量|稳定|售后|服务|长期|成本|因为',
        ['因为我们的质量更稳定，售后服务也更好，长期来看成本更低。', 'Karena kualitas kami lebih stabil dan layanan purna jualnya lebih baik, dalam jangka panjang biayanya lebih rendah.', 'Our quality is more consistent and our after-sales service better, so it costs less in the long run.', 'เพราะคุณภาพของเราคงที่กว่า บริการหลังการขายก็ดีกว่า ในระยะยาวต้นทุนจึงต่ำกว่า', 'Vì chất lượng của chúng tôi ổn định hơn, hậu mãi tốt hơn, về lâu dài chi phí thấp hơn.']),
       (['如果我们签三年的合同，价格还能再降一点吗？', 'Kalau kami tanda tangan kontrak tiga tahun, harganya bisa turun lagi?', 'If we sign for three years, can the price come down a bit?', 'ถ้าเราเซ็นสัญญาสามปี ราคาลดลงได้อีกไหม', 'Nếu chúng tôi ký hợp đồng ba năm, giá có giảm thêm được không?'],
        [('优惠', 'potongan', 'discount', 'ส่วนลด', 'ưu đãi'), ('签', 'menandatangani', 'sign', 'เซ็น', 'ký')],
        '优惠|百分之|可以|降|签|三年',
        ['如果签三年，我们可以再给百分之五的优惠。', 'Kalau tiga tahun, kami bisa beri potongan lima persen lagi.', 'For three years we can give a further five percent off.', 'ถ้าเซ็นสามปี เราให้ส่วนลดเพิ่มได้อีกห้าเปอร์เซ็นต์', 'Nếu ký ba năm, chúng tôi có thể ưu đãi thêm 5%.']),
       (['除了价格，我们也希望你们提供技术培训。', 'Selain harga, kami juga berharap kalian memberi pelatihan teknis.', 'Besides price, we would also like you to provide technical training.', 'นอกจากราคา เรายังอยากให้คุณจัดอบรมด้านเทคนิคด้วย', 'Ngoài giá cả, chúng tôi cũng mong các bạn cung cấp đào tạo kỹ thuật.'],
        [('培训', 'pelatihan', 'training', 'การอบรม', 'đào tạo'), ('提供', 'menyediakan', 'provide', 'จัดให้', 'cung cấp')],
        '免费|培训|提供|可以|没问题|技术',
        ['没问题，我们可以免费提供两次技术培训。', 'Tidak masalah, kami bisa beri dua kali pelatihan teknis gratis.', 'No problem, we can provide two technical training sessions for free.', 'ไม่มีปัญหาครับ เราจัดอบรมด้านเทคนิคให้ฟรีสองครั้งได้', 'Không vấn đề, chúng tôi có thể đào tạo kỹ thuật miễn phí hai lần.']),
       (['好，我需要跟老板商量一下，{slot}给你答复。', 'Baik, saya perlu berunding dengan atasan, {slot} saya beri jawaban.', 'OK, I need to discuss it with my boss. I will give you an answer {slot}.', 'ได้ ผมต้องปรึกษาเจ้านายก่อน {slot}จะให้คำตอบ', 'Được, tôi cần bàn với sếp, {slot} sẽ trả lời bạn.'],
        [('消息', 'kabar', 'news', 'ข่าว', 'tin tức'), ('联系', 'menghubungi', 'contact', 'ติดต่อ', 'liên hệ')],
        '好|等|消息|联系|随时|没问题',
        ['好的，我们等您的好消息，有问题随时联系。', 'Baik, kami tunggu kabar baiknya, kalau ada pertanyaan hubungi kapan saja.', 'Sure, we will wait for good news. Contact us any time with questions.', 'ได้ครับ เรารอข่าวดีนะครับ มีคำถามติดต่อได้ตลอด', 'Vâng, chúng tôi chờ tin tốt, có gì cứ liên hệ bất cứ lúc nào.']),
   ],
   ['谢谢，希望我们能长期合作。', 'Terima kasih, semoga kita bisa bekerja sama dalam jangka panjang.', 'Thank you. We hope for a long partnership.', 'ขอบคุณครับ หวังว่าเราจะร่วมมือกันระยะยาว', 'Cảm ơn, mong chúng ta hợp tác lâu dài.'],
   [['明天', 'besok', 'tomorrow', 'พรุ่งนี้', 'ngày mai'], ['周五之前', 'sebelum Jumat', 'before Friday', 'ก่อนวันศุกร์', 'trước thứ Sáu']])


# ------------------------------------------------------------------ build
sys.path.insert(0, os.path.join(ROOT, 'content', 'tools'))
_SP = None
HAN = re.compile(r'[㐀-鿿]')


def _reader():
    """content/tools/sentence_pinyin.py set up as its main() does: the app's own pinyin for its words, 一/不 tone
    changes, neutral tones (needs pypinyin and jieba)"""
    global _SP
    if _SP is None:
        import warnings
        warnings.filterwarnings('ignore')
        import sentence_pinyin as sp
        with open(VOCAB, encoding='utf8') as fh:
            data = json.load(fh)
        vocab = {d['h']: d['s'] for d in data if d['l'] <= 6}
        sp.jieba.initialize()
        for w in sp.NOT_WORDS:
            sp.jieba.del_word(w)
        for w in vocab:
            if len(w) > 1 and w not in sp.jieba.dt.FREQ and w not in sp.NOT_WORDS:
                sp.jieba.add_word(w)
        _SP = (sp, vocab)
    return _SP


def py(s, cap=True):
    """a sentence's pinyin; a {slot} stays in place"""
    sp, vocab = _reader()
    parts = s.split('{slot}')
    out = []
    for k, part in enumerate(parts):
        if not part:
            continue
        r = sp.read_sentence(part, '\u0000', vocab)
        if k > 0 or not cap:
            r = r[:1].lower() + r[1:]
        out.append(r)
    r = ' {slot} '.join(out) if len(parts) > 1 else (out[0] if out else '')
    for x, y in FIX.items():
        r = r.replace(x, y)
    return r


# readings the cut gets wrong in these lines (百分之 + number, 一批零件, names)
FIX = {
    'bǎifēn zhīsān shí': 'bǎi fēn zhī sānshí',
    'bǎifēn zhī': 'bǎi fēn zhī',
    'pīlíng jiàn': 'pī língjiàn',
    'Xiǎo lǐ': 'Xiǎo Lǐ',
    'dōngfāng gōngsī': 'Dōngfāng gōngsī',
    'zuòchuán': 'zuò chuán',
}


def tr(v):
    return dict(zip(L, v))


def build():
    out = []
    for sid, lv, title, role, turns, close, slots in S:
        ts = []
        for say, kws, accept, ex in turns:
            re.compile(accept)
            ts.append({
                'zh': say[0],
                'tr': tr(say[1:]),
                'hint': {lang: ' | '.join(
                    f'{k[0]} · {py(k[0], cap=False)} · {k[1 + j]}' if lv <= 3 else f'{k[0]} · {k[1 + j]}' for k in kws)
                    for j, lang in enumerate(L)},
                're': accept,
                'ex': ex[0],
                'exTr': tr(ex[1:]),
                'kw': [k[0] for k in kws],
                'py': py(say[0]),
            })
        out.append({
            'id': sid, 'lv': lv, 'bct': True,
            'title': tr(title), 'role': tr(role), 'turns': ts,
            'close': {'zh': close[0], 'tr': tr(close[1:]), 'py': py(close[0])},
            'vars': [{'slot': {'zh': s[0], 'tr': tr(s[1:]), 'py': py(s[0], cap=False)}} for s in slots],
        })
    return out


def main():
    charset = set(open(CHARSET, encoding='utf8').read())
    items = build()
    missing = sorted({c for c in json.dumps(items, ensure_ascii=False) if HAN.match(c) and c not in charset})
    if missing:
        sys.exit('not in the font subset: ' + ''.join(missing))
    data = json.load(open(DAILY, encoding='utf8'))
    keep = [x for x in data if not x.get('bct')]
    data = keep + items
    with open(DAILY, 'w', encoding='utf8') as fh:
        fh.write(json.dumps(data, ensure_ascii=False, separators=(',', ':')))
    print('wrote', len(items), 'BCT missions;', len(keep), 'daily scenarios kept')


if __name__ == '__main__':
    main()
