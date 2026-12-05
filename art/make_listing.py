#!/usr/bin/env python3
"""Play listing screenshots as designed pages (no phone frame, no status bar): a caption on the app's own painted
sky, the app's screen below it as a rounded card that runs off the bottom edge.

Uses the raw shots in store/device/<device>-<lang>/ (STORE=1 flutter test --no-pub --update-goldens
test/store_listing_test.dart) and art/banner-sky.png (BANNER=1 flutter test --no-pub test/banner_sky_test.dart);
renders with Playwright's Chromium. Writes store/listing/<device>-<lang>/<n>.png (24-bit, no alpha).

    python3 art/make_listing.py [device ...]
"""
import base64
import io
import pathlib
import sys

from PIL import Image
from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / 'mobile/assets/fonts'
SKY = ROOT / 'art/banner-sky.png'
_t = Image.open(SKY).convert('RGB')
SKY_TOP, SKY_MID = ('rgb(%d,%d,%d)' % _t.getpixel((1024, 2))), ('rgb(%d,%d,%d)' % _t.getpixel((1024, 2)))

# device: (width, height, dpr of the raw shot, status bar dp, gesture bar dp)
DEV = {
    's26': (1080, 2160, 2.5, 36, 19),
    'galaxytab': (1600, 2560, 2.0, 28, 18),
    'oppopadmini': (1680, 2520, 2.1, 28, 18),
}

SHOTS = ['1-home', '2-soul', '3-quiz', '4-grammar', '5-exam', '6-bct', '7-hskk', '8-talk']

CAP = {
    'id': [
        ('Sedikit, tapi setiap hari', 'Rencana harian tahu kata mana yang perlu kamu ulang hari ini.'),
        ('Lihat kata-katamu tumbuh', 'Setiap titik satu kata. Makin terang, makin kuat ingatanmu.'),
        ('Kuis yang menguji sungguhan', 'Arti, tulisan, nada, dengar, dan kalimat.'),
        ('Tata bahasa HSK 3.0', 'Pola per level, dengan contoh dan latihan.'),
        ('Simulasi HSK dan HSKK', 'Seperti ujian asli. Dinilai di akhir, lengkap dengan saran.'),
        ('Mandarin untuk kerja', 'Kosakata BCT dari 98 topik bisnis.'),
        ('Latihan bicara HSKK', 'Ulangi, jawab, baca keras. Dinilai per hanzi dan nada.'),
        ('Hadapi klien sungguhan', 'Bicara BCT: tenangkan klien dan selesaikan masalahnya.'),
    ],
    'en': [
        ('A little, every day', 'Your daily plan knows which words need you today.'),
        ('Watch your words grow', 'Every dot is a word. The brighter, the stronger you remember it.'),
        ('A quiz that really tests you', 'Meaning, writing, tones, listening and sentences.'),
        ('HSK 3.0 grammar', 'Patterns level by level, with examples and practice.'),
        ('HSK and HSKK mock exams', 'Like the real exam. Marked at the end, with advice.'),
        ('Mandarin for work', 'BCT vocabulary from 98 business topics.'),
        ('HSKK speaking practice', 'Repeat, answer, read aloud. Marked by character and tone.'),
        ('Talk to a real client', 'Speak BCT: calm the client and solve the problem.'),
    ],
    'th': [
        ('ทีละนิด ทุกวัน', 'แผนรายวันรู้ว่าคำไหนที่คุณควรทบทวนวันนี้'),
        ('ดูคำศัพท์ของคุณเติบโต', 'ทุกจุดคือหนึ่งคำ ยิ่งสว่าง ยิ่งจำได้แม่น'),
        ('แบบทดสอบที่วัดผลจริง', 'ความหมาย การเขียน วรรณยุกต์ การฟัง และประโยค'),
        ('ไวยากรณ์ HSK 3.0', 'รูปประโยคทีละระดับ พร้อมตัวอย่างและแบบฝึก'),
        ('สอบจำลอง HSK และ HSKK', 'เหมือนสอบจริง ตรวจตอนท้ายพร้อมคำแนะนำ'),
        ('ภาษาจีนเพื่อการทำงาน', 'คำศัพท์ BCT จาก 98 หัวข้อธุรกิจ'),
        ('ฝึกพูด HSKK', 'พูดตาม ตอบ อ่านออกเสียง ตรวจทีละตัวอักษรและวรรณยุกต์'),
        ('คุยกับลูกค้าจริง', 'พูด BCT: ทำให้ลูกค้าใจเย็นและแก้ปัญหา'),
    ],
    'vi': [
        ('Mỗi ngày một chút', 'Kế hoạch mỗi ngày biết từ nào bạn cần ôn hôm nay.'),
        ('Xem vốn từ của bạn lớn lên', 'Mỗi chấm là một từ. Càng sáng, bạn nhớ càng chắc.'),
        ('Trắc nghiệm kiểm tra thật sự', 'Nghĩa, chữ viết, thanh điệu, nghe và câu.'),
        ('Ngữ pháp HSK 3.0', 'Mẫu câu theo từng cấp, có ví dụ và bài luyện.'),
        ('Thi thử HSK và HSKK', 'Như kỳ thi thật. Chấm điểm cuối bài, kèm lời khuyên.'),
        ('Tiếng Trung cho công việc', 'Từ vựng BCT từ 98 chủ đề kinh doanh.'),
        ('Luyện nói HSKK', 'Nhắc lại, trả lời, đọc to. Chấm theo từng chữ và thanh điệu.'),
        ('Nói chuyện với khách hàng', 'Nói BCT: làm khách bình tĩnh và giải quyết vấn đề.'),
    ],
}


def data_url(im, fmt='JPEG'):
    b = io.BytesIO()
    im.convert('RGB').save(b, fmt, quality=92)
    return f'data:image/{fmt.lower()};base64,' + base64.b64encode(b.getvalue()).decode()


def font(name, file, weight):
    return f"@font-face{{font-family:{name};src:url('file://{FONTS / file}');font-weight:{weight}}}"


FACES = ''.join([
    font('J', 'hg-500.ttf', 500), font('J', 'hg-600.ttf', 600),
    font('N', 'news-500.ttf', 500),
    font('T', 'thai-600.ttf', 500), font('T', 'thai-600.ttf', 600), font('T', 'thai-700.ttf', 700),
])


def page(dev, lang, i, shot, sky):
    W, H, dpr, top, bottom = DEV[dev]
    title, sub = CAP[lang][i]
    raw = Image.open(shot)
    # the app without the phone: no status bar, no gesture bar
    raw = raw.crop((0, round(top * dpr), raw.width, raw.height - round(bottom * dpr)))
    tablet = dev != 's26'
    cw = round(W * (.74 if tablet else .84))  # the card's width
    s = W / 1080  # type scale
    title_px, sub_px = round((82 if not tablet else 72) * s), round((38 if not tablet else 33) * s)
    card_top = round((560 if not tablet else 600) * s * (1 if not tablet else .82))
    return f'''<!doctype html><html><head><meta charset="utf-8"><style>
{FACES}
*{{margin:0;padding:0;box-sizing:border-box}}
html,body{{width:{W}px;height:{H}px;overflow:hidden}}
body{{position:relative;font-family:J,T,sans-serif;color:#2b2130;
  background:linear-gradient(180deg,{SKY_TOP} 0%,{SKY_MID} {round(H * .2)}px,#f6efea {round(H * .62)}px)}}
.sky{{position:absolute;left:0;right:0;top:{round(H * .17)}px;height:{round(H * .45)}px;
  background:url({sky}) center bottom/cover no-repeat;
  -webkit-mask-image:linear-gradient(180deg,transparent,#000 22%)}}
.mist{{position:absolute;left:0;right:0;top:{round(H * .40)}px;height:{round(H * .24)}px;
  background:linear-gradient(180deg,rgba(246,239,234,0),#f6efea 85%)}}
.cap{{position:absolute;left:{round(84 * s)}px;right:{round(84 * s)}px;top:{round(118 * s)}px;text-align:center}}
h1{{font-family:N,T,serif;font-weight:500;font-size:{title_px}px;line-height:1.08;letter-spacing:-.5px;
  text-wrap:balance}}
p{{margin:{round(22 * s)}px auto 0;max-width:{round(820 * s)}px;font-weight:600;font-size:{sub_px}px;
  line-height:1.36;color:#4d3f49;text-wrap:balance}}
.card{{position:absolute;left:{(W - cw) // 2}px;top:{card_top}px;width:{cw}px;
  border-radius:{round(58 * s)}px;overflow:hidden;
  box-shadow:0 {round(40 * s)}px {round(90 * s)}px -{round(30 * s)}px rgba(70,35,55,.38),
             0 0 0 {max(1, round(2 * s))}px rgba(255,255,255,.75)}}
.card img{{display:block;width:100%}}
</style></head><body>
<div class="sky"></div><div class="mist"></div>
<div class="cap"><h1>{title}</h1><p>{sub}</p></div>
<div class="card"><img src="{data_url(raw)}"></div>
</body></html>'''


def main():
    devs = sys.argv[1:] or list(DEV)
    sky = data_url(Image.open(SKY))
    tmp = ROOT / 'art/.listing'
    tmp.mkdir(exist_ok=True)
    with sync_playwright() as p:
        b = p.chromium.launch()
        for dev in devs:
            W, H = DEV[dev][:2]
            pg = b.new_page(viewport={'width': W, 'height': H}, device_scale_factor=1)
            for lang in CAP:
                out_dir = ROOT / 'store/listing' / f'{dev}-{lang}'
                out_dir.mkdir(parents=True, exist_ok=True)
                for i, name in enumerate(SHOTS):
                    shot = ROOT / 'store/device' / f'{dev}-{lang}' / f'{name}.png'
                    html = tmp / 'page.html'
                    html.write_text(page(dev, lang, i, shot, sky), encoding='utf-8')
                    pg.goto(html.as_uri())
                    pg.wait_for_timeout(200)
                    png = pg.screenshot(type='png')
                    Image.open(io.BytesIO(png)).convert('RGB').save(out_dir / f'{name}.png', optimize=True)
                print(dev, lang)
            pg.close()
        b.close()
    for f in tmp.iterdir():
        f.unlink()
    tmp.rmdir()


if __name__ == '__main__':
    main()
