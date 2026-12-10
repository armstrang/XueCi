#!/usr/bin/env python3
"""Play Store feature graphic (1024 × 500), Indonesian, English, Thai and Vietnamese.

Uses the app's painted sky (art/banner-sky.png), the phone screenshots in store/device/s26-<lang>/ (STORE=1 flutter test --no-pub --update-goldens
test/store_listing_test.dart, then art/make_device_bars.py), the Play icon and the app's own fonts; renders with Playwright's Chromium.
Writes store/feature-<lang>.png (24-bit, no alpha, as Play wants).

    python3 art/make_banner.py
"""
import base64
import io
import pathlib

from PIL import Image
from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / 'mobile/assets/fonts'
W, H = 1024, 500
SKY = ROOT / 'art/banner-sky.png'  # the app's dusk sky, painted by mobile/test/banner_sky_test.dart (BANNER=1)

TEXT = {
    'id': dict(
        tag='Kuasai 5.334 kata HSK 1–6,<br>sedikit demi sedikit setiap hari.',
        chips=['Kartu', 'Kuis', 'HSKK', 'Simulasi HSK', 'Bicara BCT'],
    ),
    'en': dict(
        tag='Master all 5,334 HSK 1–6 words,<br>a little every day.',
        chips=['Cards', 'Quiz', 'HSKK', 'HSK mock exam', 'Speak BCT'],
    ),
    'th': dict(
        tag='ท่องศัพท์ HSK 1–6 ครบ 5,334 คำ<br>ทีละนิดทุกวัน',
        chips=['การ์ด', 'แบบทดสอบ', 'HSKK', 'สอบจำลอง HSK', 'พูด BCT'],
    ),
    'vi': dict(
        tag='Nắm vững 5.334 từ HSK 1–6,<br>mỗi ngày một chút.',
        chips=['Thẻ', 'Trắc nghiệm', 'HSKK', 'Thi thử HSK', 'Nói BCT'],
    ),
}


def data_url(path, size=None, fmt='PNG', crop=None):
    im = Image.open(path).convert('RGB')
    if crop:
        im = im.crop(crop)
    if size:
        im = im.resize(size, Image.LANCZOS)
    b = io.BytesIO()
    im.save(b, fmt, quality=92)
    return f'data:image/{fmt.lower()};base64,' + base64.b64encode(b.getvalue()).decode()


def font(name, file, weight):
    return f"@font-face{{font-family:{name};src:url('file://{FONTS / file}');font-weight:{weight}}}"


def page(lang):
    t = TEXT[lang]
    shots = ROOT / 'store/device' / f's26-{lang}'  # made by test/store_listing_test.dart + make_device_bars.py
    app = (0, 90, 1080, 2160 - 48)  # the app alone: no status bar, no gesture bar (s26: 36 and 19 dp at 2.5)
    home = data_url(shots / '1-home.png', (540, 1011), 'JPEG', app)
    soul = data_url(shots / '2-soul.png', (540, 1011), 'JPEG', app)
    icon = data_url(ROOT / 'art/play-icon-512.png', (192, 192))
    sky = data_url(SKY, None, 'JPEG')  # the app's own painted sky (dusk), see sky_band() below
    faces = ''.join([
        font('J', 'hg-500.ttf', 500), font('J', 'hg-600.ttf', 600), font('J', 'hg-700.ttf', 700),
        font('N', 'news-500.ttf', 500),
        font('S', 'serif-sc-900.ttf', 900),
        font('T', 'thai-600.ttf', 500), font('T', 'thai-600.ttf', 600), font('T', 'thai-700.ttf', 700),
    ])
    chips = ''.join(f'<span>{c}</span>' for c in t['chips'])
    return f'''<!doctype html><html><head><meta charset="utf-8"><style>
{faces}
*{{margin:0;padding:0;box-sizing:border-box}}
html,body{{width:{W}px;height:{H}px;overflow:hidden}}
body{{position:relative;font-family:J,T,S,sans-serif;color:#2b2130;
  background:url({sky}) center/cover no-repeat}}
.veil{{position:absolute;inset:0;background:linear-gradient(90deg,rgba(250,240,236,.62) 0%,rgba(250,240,236,.30) 46%,rgba(250,240,236,0) 62%)}}
.left{{position:absolute;left:60px;top:0;bottom:0;width:500px;display:flex;flex-direction:column;justify-content:center}}
.brand{{display:flex;align-items:center;gap:18px}}
.brand img{{width:84px;height:84px;border-radius:22px;
  box-shadow:0 14px 28px -12px rgba(60,30,50,.45),0 0 0 1px rgba(255,255,255,.6)}}
.cn{{margin-top:8px;font-family:S,J;font-weight:900;font-size:15px;letter-spacing:4px;color:#a83a2a}}
h1{{font-family:N;font-weight:500;font-size:56px;letter-spacing:-.5px;line-height:1.02;color:#2b2130}}
.tag{{margin-top:24px;font-weight:600;font-size:24px;line-height:1.34;color:#2b2130}}
.chips{{margin-top:20px;display:flex;gap:7px;flex-wrap:wrap;max-width:520px}}
.chips span{{font-weight:600;font-size:14px;padding:7px 12px;border-radius:999px;color:#3a2c36;
  background:rgba(255,250,246,.78);border:1px solid rgba(255,255,255,.9);
  box-shadow:0 6px 14px -10px rgba(60,30,50,.5)}}
.phone{{position:absolute;width:224px;border-radius:26px;overflow:hidden;
  box-shadow:0 26px 48px -22px rgba(60,25,50,.55),0 0 0 1.5px rgba(255,255,255,.8)}}
.phone img{{width:100%;display:block}}
.p1{{left:796px;top:44px}}
.p2{{left:592px;top:88px;z-index:2}}
</style></head><body>
<div class="veil"></div>
<div class="phone p1"><img src="{soul}"></div>
<div class="phone p2"><img src="{home}"></div>
<div class="left">
  <div class="brand"><img src="{icon}"><div><h1>Huhu Chinese</h1><div class="cn">学词 · MANDARIN &amp; HSK</div></div></div>
  <div class="tag">{t['tag']}</div>
  <div class="chips">{chips}</div>
</div>
</body></html>'''


def main():
    tmp = ROOT / 'art/.banner'
    tmp.mkdir(exist_ok=True)
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path='/opt/pw-browsers/chromium' if pathlib.Path('/opt/pw-browsers/chromium').exists() else None)
        pg = b.new_page(viewport={'width': W, 'height': H}, device_scale_factor=1)
        for lang in TEXT:
            html = tmp / f'{lang}.html'
            html.write_text(page(lang), encoding='utf-8')
            pg.goto(html.as_uri())
            pg.wait_for_timeout(300)
            png = pg.screenshot(type='png')
            out = ROOT / f'store/feature-{lang}.png'
            Image.open(io.BytesIO(png)).convert('RGB').save(out, optimize=True)
            print(out.relative_to(ROOT), Image.open(out).size)
        b.close()
    for f in tmp.iterdir():
        f.unlink()
    tmp.rmdir()


if __name__ == '__main__':
    main()
