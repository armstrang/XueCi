/// Multilingual translations (English, Thai, Vietnamese) for Bicara BCT client lines.
/// Indonesian translations live alongside each Chinese template in `dialog.dart`.
library;

const _deadlines = <String, Map<String, String>>{
  '星期四': {'en': 'Thursday', 'th': 'วันพฤหัสบดี', 'vi': 'thứ Năm'},
  '星期五': {'en': 'Friday', 'th': 'วันศุกร์', 'vi': 'thứ Sáu'},
};

/// Returns the localized deadline name for [deadlineZh], falling back to [deadlineId].
String deadlineForLang(String deadlineZh, String deadlineId, String lang) {
  if (lang == 'id') return deadlineId;
  return _deadlines[deadlineZh]?[lang] ?? deadlineId;
}

/// Returns the translated template for a Chinese client line [zh] in [lang],
/// or [idFallback] when [lang] is `'id'` or no translation exists.
String dialogLineForLang(String zh, String idFallback, String lang) {
  if (lang == 'id') return idFallback;
  return _dialogTr[zh]?[lang] ?? idFallback;
}

/// All 62 client templates from `dialog.dart`, keyed by exact Chinese template.
const _dialogTr = <String, Map<String, String>>{
  // Practice follow-up & closing lines
  '好，我确认了，谢谢。': {
    'en': 'Great, I have confirmed it. Thank you.',
    'th': 'ครับ ผมยืนยันเรียบร้อยแล้ว ขอบคุณครับ',
    'vi': 'Tốt, tôi đã xác nhận rồi. Cảm ơn bạn.',
  },
  '这次先到这里吧。': {
    'en': 'Let us stop here for now.',
    'th': 'ครั้งนี้พอแค่นี้ก่อนนะครับ',
    'vi': 'Lần này chúng ta dừng ở đây trước nhé.',
  },
  '请说明你们具体能怎么安排。': {
    'en': 'Please explain specifically what you can arrange.',
    'th': 'กรุณาอธิบายให้ชัดเจนว่าทางคุณจะจัดการอย่างไรได้บ้าง',
    'vi': 'Xin hãy nói rõ phương án cụ thể mà bên bạn có thể sắp xếp.',
  },
  '有哪些细节是现在就能确认的？': {
    'en': 'Which details can you confirm right now?',
    'th': 'มีรายละเอียดใดบ้างที่ยืนยันได้ตอนนี้เลยครับ',
    'vi': 'Có những chi tiết nào bạn có thể xác nhận ngay bây giờ?',
  },

  // Forward-only fallbacks & session end
  '请直接告诉我你们具体打算怎么处理。': {
    'en': 'Please tell me directly how you plan to handle this.',
    'th': 'ช่วยบอกตรงๆ เลยครับว่าทางคุณตั้งใจจะจัดการเรื่องนี้อย่างไร',
    'vi': 'Xin hãy nói thẳng cho tôi biết bên bạn định xử lý cụ thể ra sao.',
  },
  '我需要明确的答复，请说明具体安排。': {
    'en': 'I need a clear answer. Please state your exact plan.',
    'th': 'ผมต้องการคำตอบที่ชัดเจน กรุณาระบุแผนการดำเนินการให้แน่นอน',
    'vi': 'Tôi cần câu trả lời rõ ràng, xin nêu kế hoạch cụ thể.',
  },
  '谢谢，今天先谈到这里。': {
    'en': 'Thank you, let us wrap up our talk for today.',
    'th': 'ขอบคุณครับ วันนี้คุยกันเท่านี้ก่อนนะครับ',
    'vi': 'Cảm ơn, hôm nay chúng ta trao đổi đến đây thôi.',
  },

  // lateDelivery (Mr. Wang)
  '喂，你好。我订的货已经晚了三天，到底是怎么回事？': {
    'en': 'Hello. The goods I ordered are already three days late—what is going on?',
    'th': 'สวัสดีครับ สินค้าที่ผมสั่งล่าช้ามาสามวันแล้ว เกิดอะไรขึ้นกันแน่ครับ',
    'vi': 'Alo, xin chào. Hàng tôi đặt đã trễ ba ngày rồi, rốt cuộc là chuyện gì vậy?',
  },
  '你好，我是王先生。我们的货怎么还没到？已经晚了三天了。': {
    'en': 'Hello, this is Mr. Wang. Why have our goods not arrived yet? They are three days late.',
    'th': 'สวัสดีครับ ผมคุณหวัง ทำไมสินค้าของเรายังไม่ถึงอีกครับ ล่าช้ามาสามวันแล้วนะ',
    'vi': 'Xin chào, tôi là ông Vương. Sao hàng của chúng tôi vẫn chưa tới? Đã trễ ba ngày rồi.',
  },
  '你先别解释。货晚了三天，你们连一句道歉都没有吗？': {
    'en': 'Hold your explanation. The shipment is three days late and you have not even apologized?',
    'th': 'ยังไม่ต้องอธิบายครับ สินค้าล่าช้าตั้งสามวัน ทางคุณไม่มีคำขอโทษสักคำเลยหรือครับ',
    'vi': 'Khoan giải thích đã. Hàng trễ ba ngày mà bên bạn không có lấy một lời xin lỗi sao?',
  },
  '我现在很生气。你们至少应该先道个歉吧？': {
    'en': 'I am very upset right now. Should you not apologize first at the very least?',
    'th': 'ตอนนี้ผมโกรธมาก อย่างน้อยทางคุณก็ควรขอโทษก่อนไม่ใช่หรือครับ',
    'vi': 'Bây giờ tôi rất bực mình. Ít nhất bên bạn cũng nên xin lỗi trước chứ?',
  },
  '我已经说了，你们到现在还没道歉。': {
    'en': 'I already told you—you still have not apologized.',
    'th': 'ผมบอกไปแล้วนะ จนถึงตอนนี้ทางคุณก็ยังไม่ขอโทษเลย',
    'vi': 'Tôi đã nói rồi, đến giờ bên bạn vẫn chưa xin lỗi.',
  },
  '说了半天，一句对不起都没有？': {
    'en': 'All this talking and still not a single "sorry"?',
    'th': 'พูดมาตั้งนาน ไม่มีคำว่าขอโทษสักคำเลยหรือครับ',
    'vi': 'Nói nãy giờ mà vẫn không có lấy một câu xin lỗi sao?',
  },
  '我先想弄清楚，货为什么会晚？': {
    'en': 'First I want to know: why is the shipment late?',
    'th': 'ก่อนอื่นผมอยากทราบให้ชัดว่าทำไมสินค้าถึงล่าช้าครับ',
    'vi': 'Trước hết tôi muốn làm rõ tại sao hàng lại bị trễ?',
  },
  '订单是在哪一步耽误的？': {
    'en': 'At which step was this order delayed?',
    'th': 'คำสั่งซื้อนี้ติดขัดที่ขั้นตอนไหนครับ',
    'vi': 'Đơn hàng bị chậm trễ ở khâu nào vậy?',
  },
  '好吧。那到底是什么原因晚了？': {
    'en': 'Alright. So what actually caused the delay?',
    'th': 'เอาล่ะครับ แล้วตกลงสาเหตุที่ล่าช้าคืออะไรกันแน่',
    'vi': 'Được rồi. Vậy rốt cuộc nguyên nhân bị trễ là gì?',
  },
  '道歉我收到了。可是为什么会晚这么久？': {
    'en': 'I accept your apology. But why has it been delayed this long?',
    'th': 'ผมรับคำขอโทษไว้ครับ แต่ทำไมถึงล่าช้านานขนาดนี้',
    'vi': 'Tôi nhận lời xin lỗi. Nhưng tại sao lại trễ lâu như vậy?',
  },
  '明白了。那你们什么时候能送到？我{d}之前一定要用。': {
    'en': 'Understood. Then when can you deliver it? I must have it before {d}.',
    'th': 'เข้าใจแล้วครับ แล้วทางคุณจะส่งถึงได้เมื่อไหร่ ผมต้องใช้ก่อน{d}ให้ได้นะครับ',
    'vi': 'Tôi hiểu rồi. Vậy khi nào bên bạn giao tới được? Tôi nhất định phải dùng trước {d}.',
  },
  '原因我知道了。现在最重要的是，货什么时候到？我{d}就要用。': {
    'en': 'I understand the reason. Most importantly, when will the goods arrive? I need them on {d}.',
    'th': 'ผมทราบสาเหตุแล้วครับ ตอนนี้สำคัญที่สุดคือสินค้าจะมาถึงเมื่อไหร่ ผมต้องใช้{d}นี้แล้ว',
    'vi': 'Nguyên nhân tôi biết rồi. Quan trọng nhất bây giờ là khi nào hàng tới? {d} tôi phải dùng rồi.',
  },
  '订单号是XC-2048。麻烦您帮我查一下。': {
    'en': 'The order number is XC-2048. Please look it up for me.',
    'th': 'หมายเลขคำสั่งซื้อคือ XC-2048 รบกวนช่วยตรวจสอบให้หน่อยครับ',
    'vi': 'Mã đơn hàng là XC-2048. Phiền bạn kiểm tra giúp tôi.',
  },
  '我{d}要用。最晚{d}得送到。你能确认到货时间吗？': {
    'en': 'I need it on {d}. It must arrive by {d} at the latest. Can you confirm the delivery date?',
    'th': 'ผมต้องใช้{d} อย่างช้าที่สุดต้องส่งถึงภายใน{d} ยืนยันวันส่งถึงได้ไหมครับ',
    'vi': '{d} tôi cần dùng. Muộn nhất là {d} phải giao tới. Bạn xác nhận ngày giao hàng được không?',
  },
  '你还是没告诉我哪天能到。': {
    'en': 'You still have not told me which day it will arrive.',
    'th': 'คุณก็ยังไม่บอกผมอยู่ดีว่าจะส่งถึงวันไหน',
    'vi': 'Bạn vẫn chưa nói cho tôi biết ngày nào hàng sẽ tới.',
  },
  '具体哪天能到？我{d}之前必须收到。': {
    'en': 'Which exact day will it arrive? I must receive it before {d}.',
    'th': 'จะถึงวันไหนแน่ครับ ผมต้องได้รับก่อน{d}',
    'vi': 'Chính xác ngày nào tới? Tôi bắt buộc phải nhận trước {d}.',
  },
  '你说会送，那是哪一天？': {
    'en': 'You say you will deliver it—on which day?',
    'th': 'คุณบอกว่าจะส่ง แล้วมันวันไหนล่ะครับ',
    'vi': 'Bạn nói sẽ giao, vậy cụ thể là ngày nào?',
  },
  '那太晚了。我{d}就要用，能不能快一点？': {
    'en': 'That is too late. I need it on {d}—can you make it faster?',
    'th': 'แบบนั้นช้าเกินไปครับ ผมต้องใช้{d} เร็วกว่านี้ได้ไหม',
    'vi': 'Thế thì muộn quá. {d} tôi cần dùng rồi, có thể nhanh hơn không?',
  },
  '不行，{d}之后我就用不上了。你们得想想办法。': {
    'en': 'No, after {d} it will be useless to me. You have to find a way.',
    'th': 'ไม่ได้ครับ หลัง{d}ผมก็ใช้ไม่ทันแล้ว ทางคุณต้องหาทางแก้ให้ได้',
    'vi': 'Không được, sau {d} thì tôi không dùng được nữa. Bên bạn phải tìm cách đi.',
  },
  '时间可以。可是这次耽误了我们的生产，你们打算怎么补偿？': {
    'en': 'That timing works. However, this delayed our production—how do you plan to compensate us?',
    'th': 'เวลาได้ครับ แต่ครั้งนี้ทำให้การผลิตของเราล่าช้า ทางคุณจะชดเชยอย่างไรครับ',
    'vi': 'Thời gian đó được. Nhưng lần này làm trễ tiến độ sản xuất của chúng tôi, bên bạn định bồi thường thế nào?',
  },
  '好，那就这么送。不过晚了这么久，总得给点补偿吧？': {
    'en': 'Okay, deliver it then. Still, after such a long delay, there should be some compensation, right?',
    'th': 'ได้ครับ ส่งตามนั้นเลย แต่ล่าช้ามานานขนาดนี้ คงต้องมีการชดเชยบ้างนะครับ',
    'vi': 'Được, vậy cứ giao như thế. Nhưng trễ lâu như vậy, ít nhiều cũng phải bồi thường chứ?',
  },
  '你们的态度我很满意。不过价格上能不能表示一下？': {
    'en': 'I appreciate your attitude. Still, could you offer a small gesture on the price?',
    'th': 'ผมพอใจกับท่าทีของทางคุณมากครับ แต่พอจะลดราคาให้บ้างได้ไหม',
    'vi': 'Tôi rất hài lòng với thái độ của bên bạn. Tuy nhiên về giá cả có thể ưu đãi một chút không?',
  },
  '优惠是多少？打几折？': {
    'en': 'How much is the discount? What percentage off?',
    'th': 'ส่วนลดเท่าไหร่ครับ ลดให้กี่เปอร์เซ็นต์',
    'vi': 'Ưu đãi bao nhiêu? Giảm mấy phần trăm?',
  },
  '{p}太少了，至少{m}吧。': {
    'en': '{p} is too little—at least {m}, please.',
    'th': '{p} น้อยเกินไปครับ อย่างน้อยต้อง {m} นะครับ',
    'vi': '{p} ít quá, ít nhất cũng phải {m} chứ.',
  },
  '{p}？这次的损失可不止这些。{m}怎么样？': {
    'en': '{p}? Our loss this time is much bigger than that. How about {m}?',
    'th': '{p} เองหรือครับ ความเสียหายครั้งนี้มากกว่านั้นเยอะเลย ขอ {m} ได้ไหมครับ',
    'vi': '{p} sao? Thiệt hại lần này đâu chỉ có thế. {m} thì sao?',
  },
  '一点补偿都没有？你们这样我很难跟老板交代。': {
    'en': 'No compensation at all? It will be hard for me to explain this to my boss.',
    'th': 'ไม่มีการชดเชยเลยหรือครับ แบบนี้ผมอธิบายกับเจ้านายลำบากนะ',
    'vi': 'Không bồi thường chút nào sao? Như vậy tôi rất khó ăn nói với sếp.',
  },
  '好吧，这次就算了。希望下次别再这样。': {
    'en': 'Alright, let it go this time. I hope this does not happen again.',
    'th': 'เอาเถอะครับ ครั้งนี้ปล่อยผ่านไปก่อน หวังว่าคราวหน้าจะไม่เป็นแบบนี้อีก',
    'vi': 'Thôi được, lần này bỏ qua vậy. Hy vọng lần sau đừng như thế nữa.',
  },
  '我不管是谁的问题，我只要我的货。': {
    'en': 'I do not care whose fault it is—I just want my goods.',
    'th': 'ผมไม่สนใจว่าเป็นความผิดของใคร ผมต้องการแค่สินค้าของผม',
    'vi': 'Tôi không quan tâm lỗi của ai, tôi chỉ cần hàng của tôi.',
  },
  '推来推去有什么用？你们是卖方，你们负责。': {
    'en': 'What is the point of shifting blame? You are the seller, so you are responsible.',
    'th': 'โยนความผิดไปมาจะมีประโยชน์อะไรครับ คุณเป็นผู้ขาย คุณต้องรับผิดชอบ',
    'vi': 'Đùn đẩy qua lại thì ích gì? Bên bạn là người bán, bên bạn phải chịu trách nhiệm.',
  },
  '好，那就按你说的办。': {
    'en': 'Alright, let us go with what you said.',
    'th': 'ตกลงครับ ทำตามที่คุณบอกเลย',
    'vi': 'Được, vậy cứ làm theo như bạn nói.',
  },
  '行，这样我可以接受。': {
    'en': 'Okay, I can accept that.',
    'th': 'โอเคครับ แบบนี้ผมรับได้',
    'vi': 'Được, như vậy tôi có thể chấp nhận.',
  },
  '谢谢你，处理得很好。我们以后继续合作。': {
    'en': 'Thank you, you handled this very well. Let us keep working together.',
    'th': 'ขอบคุณครับ จัดการได้ดีมาก ไว้เราร่วมงานกันต่อนะครับ',
    'vi': 'Cảm ơn bạn, xử lý rất tốt. Sau này chúng ta tiếp tục hợp tác nhé.',
  },
  '好的，辛苦了。再见。': {
    'en': 'Alright, thank you for your hard work. Goodbye.',
    'th': 'ครับ ขอบคุณที่เหนื่อยนะครับ สวัสดีครับ',
    'vi': 'Được rồi, vất vả cho bạn rồi. Tạm biệt.',
  },
  '好吧，先这样。再见。': {
    'en': 'Alright, let us leave it at that for now. Goodbye.',
    'th': 'เอาล่ะครับ แค่นี้ก่อนนะครับ สวัสดีครับ',
    'vi': 'Thôi được, tạm thế đã. Tạm biệt.',
  },
  '不好意思，我没听清楚，请你再说一遍。': {
    'en': 'Sorry, I did not catch that clearly. Could you say it again?',
    'th': 'ขอโทษครับ ผมฟังไม่ชัด รบกวนพูดอีกครั้งได้ไหมครับ',
    'vi': 'Xin lỗi, tôi nghe không rõ, bạn vui lòng nói lại lần nữa được không?',
  },
  '你说什么？我没明白。': {
    'en': 'What did you say? I did not understand.',
    'th': 'คุณพูดว่าอะไรนะครับ ผมไม่เข้าใจ',
    'vi': 'Bạn nói gì cơ? Tôi chưa hiểu.',
  },
  '算了，我直接找你们经理。': {
    'en': 'Forget it, I will speak directly to your manager.',
    'th': 'ช่างเถอะครับ ผมขอคุยกับผู้จัดการของคุณโดยตรงเลย',
    'vi': 'Thôi bỏ đi, tôi sẽ làm việc trực tiếp với quản lý của bên bạn.',
  },
  '这样的话，我们以后就不合作了。': {
    'en': 'In that case, we will not be working together anymore.',
    'th': 'ถ้าเป็นแบบนี้ ต่อไปเราคงไม่ร่วมงานกันอีกแล้วครับ',
    'vi': 'Nếu vậy thì sau này chúng tôi sẽ không hợp tác nữa.',
  },
  '好吧，先这样吧。': {
    'en': 'Alright, let us leave it at that for now.',
    'th': 'เอาล่ะครับ เอาเท่านี้ก่อนแล้วกัน',
    'vi': 'Thôi được, tạm như vậy đi.',
  },
  '再见。': {
    'en': 'Goodbye.',
    'th': 'สวัสดีครับ',
    'vi': 'Tạm biệt.',
  },

  // wrongBatch (Ms. Chen)
  '我是陈女士。我们订的是蓝色款，可收到的是红色款。{d}就要用，能给我们换吗？': {
    'en': 'This is Ms. Chen. We ordered the blue model, but received the red one. We need it on {d}—can you replace it?',
    'th': 'ดิฉันคุณเฉินค่ะ เราสั่งรุ่นสีน้ำเงินแต่ได้รุ่นสีแดงมา ต้องใช้{d}นี้แล้ว เปลี่ยนให้ได้ไหมคะ',
    'vi': 'Tôi là cô Trần. Chúng tôi đặt mẫu màu xanh dương nhưng lại nhận được màu đỏ. {d} cần dùng rồi, bên bạn đổi giúp được không?',
  },
  '我还是需要蓝色款。你能确认会换成蓝色的吗？': {
    'en': 'I still need the blue model. Can you confirm you will replace it with blue?',
    'th': 'ดิฉันยังต้องการรุ่นสีน้ำเงินค่ะ ยืนยันได้ไหมคะว่าจะเปลี่ยนเป็นสีน้ำเงินให้',
    'vi': 'Tôi vẫn cần mẫu màu xanh dương. Bạn xác nhận sẽ đổi sang màu xanh dương được không?',
  },
  '先确认一下，换来的会是我们订的蓝色款吗？': {
    'en': 'Let me confirm first: will the replacement be the blue model we ordered?',
    'th': 'ขอยืนยันก่อนนะคะ ที่จะส่งมาเปลี่ยนเป็นรุ่นสีน้ำเงินที่เราสั่งใช่ไหมคะ',
    'vi': 'Xác nhận trước nhé, hàng đổi lại có đúng là mẫu màu xanh dương chúng tôi đặt không?',
  },
  '订单编号是XC-3176。我们订的是蓝色款。': {
    'en': 'The order number is XC-3176. We ordered the blue model.',
    'th': 'หมายเลขคำสั่งซื้อคือ XC-3176 ค่ะ เราสั่งรุ่นสีน้ำเงิน',
    'vi': 'Mã đơn hàng là XC-3176. Chúng tôi đặt mẫu màu xanh dương.',
  },
  '蓝色的可以。具体哪天能送到？我们{d}就要用。': {
    'en': 'Blue is good. Which exact day can you deliver it? We need it on {d}.',
    'th': 'สีน้ำเงินได้ค่ะ จะส่งถึงวันไหนแน่คะ เราต้องใช้{d}นี้แล้ว',
    'vi': 'Màu xanh dương thì được. Chính xác ngày nào giao tới? {d} chúng tôi cần dùng rồi.',
  },
  '好，你们换成蓝色款，按说好的日期送到就行。': {
    'en': 'Good, replace it with the blue model and deliver it by the agreed date.',
    'th': 'ดีค่ะ เปลี่ยนเป็นรุ่นสีน้ำเงินแล้วส่งให้ถึงตามวันที่ตกลงกันไว้นะคะ',
    'vi': 'Được, bên bạn đổi sang mẫu màu xanh dương rồi giao đúng ngày đã hẹn là được.',
  },

  // invoiceMismatch (Mr. Lin)
  '你好，我是林先生。合同写的是一千元，你们却扣了一千二百元。发票金额也错了。请问怎么处理？': {
    'en': 'Hello, this is Mr. Lin. The contract says 1,000 yuan, yet you charged 1,200 yuan, and the invoice amount is wrong too. How will you handle this?',
    'th': 'สวัสดีครับ ผมคุณหลิน ในสัญญาระบุ 1,000 หยวน แต่ทางคุณหักเงินไป 1,200 หยวน ยอดในใบแจ้งหนี้ก็ผิดด้วย จะจัดการอย่างไรครับ',
    'vi': 'Xin chào, tôi là ông Lâm. Hợp đồng ghi 1.000 tệ nhưng bên bạn lại trừ 1.200 tệ. Số tiền trên hóa đơn cũng sai. Xin hỏi xử lý thế nào?',
  },
  '两百元。我们付了一千二，合同金额是一千。': {
    'en': '200 yuan. We paid 1,200, while the contract amount is 1,000.',
    'th': '200 หยวนครับ เราจ่ายไป 1,200 แต่ยอดในสัญญาคือ 1,000',
    'vi': '200 tệ. Chúng tôi đã trả 1.200, còn số tiền hợp đồng là 1.000.',
  },
  '发票编号是XC-2816。这一笔已经扣款了。': {
    'en': 'The invoice number is XC-2816. This payment has already been debited.',
    'th': 'เลขที่ใบแจ้งหนี้คือ XC-2816 รายการนี้หักเงินไปแล้วครับ',
    'vi': 'Số hóa đơn là XC-2816. Khoản này đã bị trừ tiền rồi.',
  },
  '我们实际多付了钱。请确认会退多少。': {
    'en': 'We actually overpaid. Please confirm how much you will refund.',
    'th': 'เราจ่ายเงินเกินไปจริงครับ กรุณายืนยันว่าจะคืนเงินเท่าไหร่',
    'vi': 'Thực tế chúng tôi đã trả thừa tiền. Xin xác nhận sẽ hoàn lại bao nhiêu.',
  },
  '请把多扣的款退回。你能确认金额吗？': {
    'en': 'Please refund the overcharged amount. Can you confirm the exact sum?',
    'th': 'กรุณาคืนเงินส่วนที่หักเกินมาด้วยครับ ยืนยันยอดเงินได้ไหม',
    'vi': 'Xin hoàn lại khoản tiền đã trừ thừa. Bạn có thể xác nhận số tiền không?',
  },
  '对不上。多扣的金额是两百元，请复核一下。': {
    'en': 'That does not match. The overcharge is 200 yuan—please double-check.',
    'th': 'ยอดไม่ตรงครับ ส่วนที่หักเกินคือ 200 หยวน กรุณาตรวจสอบอีกครั้ง',
    'vi': 'Không khớp rồi. Khoản trừ thừa là 200 tệ, xin kiểm tra lại giúp tôi.',
  },
  '退款金额对了。发票上的金额也能改正吗？': {
    'en': 'The refund amount is right. Can you also correct the amount on the invoice?',
    'th': 'ยอดเงินคืนถูกต้องครับ ช่วยแก้ไขยอดในใบแจ้งหนี้ด้วยได้ไหมครับ',
    'vi': 'Số tiền hoàn đúng rồi. Số tiền trên hóa đơn cũng sửa lại được chứ?',
  },
  '我只想把账对上。请核对合同、扣款和发票。': {
    'en': 'I just want the accounts to match. Please check the contract, payment, and invoice.',
    'th': 'ผมแค่อยากให้ยอดบัญชีตรงกัน กรุณาตรวจสอบสัญญา ยอดหักเงิน และใบแจ้งหนี้ครับ',
    'vi': 'Tôi chỉ muốn khớp sổ sách thôi. Xin đối chiếu hợp đồng, khoản trừ tiền và hóa đơn.',
  },
  '好，那就退回两百元，再发一张正确的发票给我们。': {
    'en': 'Good, please refund 200 yuan and send us a corrected invoice.',
    'th': 'ตกลงครับ คืนเงิน 200 หยวน แล้วส่งใบแจ้งหนี้ที่ถูกต้องมาให้เรานะครับ',
    'vi': 'Được, vậy hoàn lại 200 tệ rồi gửi cho chúng tôi một hóa đơn đúng nhé.',
  },
};
