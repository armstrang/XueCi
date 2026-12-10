#!/usr/bin/env python3
"""Make every app icon from art/icon.html (Josh, Dec 2026: Huhu Chinese, concept H3: Huhu the tiger cub in a cream
moon with a gold ring, on seal red). Renders the drawing with Playwright (Chromium), then:

    python3 art/make_icons.py

  mobile/android/app/src/main/res/mipmap-*/ic_launcher_background.png        adaptive icon (Android 8+): the whole
                                                    design is the background layer (108 dp, 72 dp of it show); the
                                                    foreground is transparent (mipmap-anydpi-v26); Huhu stays inside
                                                    the 66 dp circle every launcher keeps
  mobile/android/app/src/main/res/mipmap-*/ic_launcher_monochrome.png        Android 13 themed icon: head and ears, eyes and 王 cut out
  mobile/android/app/src/main/res/mipmap-*/ic_launcher[_round].png           legacy icons (Android 7): rounded square
                                                    and circle
  art/play-icon-512.png                             Google Play icon (512 x 512, full square, Play rounds it)
  art/icon-badge.png                                the circle, cut out (store feature graphics)
  docs/privacy/icon.png                             small icon for the privacy policy page
  art/icon-preview.png                              the icon in a circle, a squircle and a rounded square, at 48 dp,
                                                    and the themed icon
The red reads on light and dark wallpapers, so there is no night variant (the earlier mipmap-night-* were removed).
(art/icon-source-*.png are the earlier artwork, no longer used.)
"""
import asyncio
import io
import os

from PIL import Image, ImageDraw
from playwright.async_api import async_playwright

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'mobile', 'android', 'app', 'src', 'main', 'res')
SRC = 'file://' + os.path.join(ROOT, 'art', 'icon.html')
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


async def render(b, m, px):
    pg = await b.new_page(viewport={'width': px, 'height': px})
    await pg.goto(f'{SRC}?m={m}&px={px}')
    await pg.wait_for_timeout(150)
    png = await pg.screenshot(omit_background=True)
    await pg.close()
    return Image.open(io.BytesIO(png)).convert('RGBA')


def fit(img, size, share):
    """[img] at [share] of a transparent [size] square (the legacy icons keep a small margin)"""
    c = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    w = round(size * share)
    c.alpha_composite(img.resize((w, w), Image.LANCZOS), ((size - w) // 2, (size - w) // 2))
    return c


def save(img, *path):
    p = os.path.join(*path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    img.save(p, optimize=True)


async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(args=['--allow-file-access-from-files'])
        art = {m: await render(b, m, 1024) for m in ('layer', 'rounded', 'round', 'square', 'mono')}
        await b.close()
    for name, k in DENSITIES.items():
        d = os.path.join(RES, f'mipmap-{name}')
        save(art['layer'].resize((round(108 * k),) * 2, Image.LANCZOS), d, 'ic_launcher_background.png')
        save(fit(art['rounded'], round(48 * k), 0.92), d, 'ic_launcher.png')
        save(fit(art['round'], round(48 * k), 0.94), d, 'ic_launcher_round.png')
        save(art['mono'].resize((round(108 * k),) * 2, Image.LANCZOS), d, 'ic_launcher_monochrome.png')
    save(art['square'].resize((512, 512), Image.LANCZOS), ROOT, 'art', 'play-icon-512.png')
    save(art['round'], ROOT, 'art', 'icon-badge.png')
    save(art['round'].resize((128, 128), Image.LANCZOS), ROOT, 'docs', 'privacy', 'icon.png')

    # preview: a circle, a squircle and a rounded square (cut from the adaptive layer), the same circle at 48 dp
    # (xxhdpi), and the themed icon, on a light and a dark wallpaper
    prev = Image.new('RGBA', (5 * 212 + 20, 2 * 212 + 20), (0, 0, 0, 255))
    for row, wall in enumerate(((226, 230, 238, 255), (18, 20, 34, 255))):
        ImageDraw.Draw(prev).rectangle((0, row * 232, prev.width, row * 232 + 232), fill=wall)
        lay = art['layer'].resize((288, 288), Image.LANCZOS).crop((48, 48, 240, 240))
        for i, kind in enumerate(('circle', 'squircle', 'rounded')):
            mk = Image.new('L', (192, 192), 0)
            dr = ImageDraw.Draw(mk)
            if kind == 'circle':
                dr.ellipse((0, 0, 191, 191), fill=255)
            else:
                dr.rounded_rectangle((0, 0, 191, 191), radius=64 if kind == 'squircle' else 28, fill=255)
            c = Image.new('RGBA', (192, 192), (0, 0, 0, 0))
            c.paste(lay, (0, 0), mk)
            prev.alpha_composite(c, (20 + i * 212, 20 + row * 212))
        small = art['layer'].resize((216, 216), Image.LANCZOS).crop((36, 36, 180, 180))
        mk = Image.new('L', (144, 144), 0)
        ImageDraw.Draw(mk).ellipse((0, 0, 143, 143), fill=255)
        c = Image.new('RGBA', (144, 144), (0, 0, 0, 0))
        c.paste(small, (0, 0), mk)
        prev.alpha_composite(c, (20 + 3 * 212 + 24, 20 + row * 212 + 24))
        th = Image.new('RGBA', (192, 192), (0, 0, 0, 0))
        ImageDraw.Draw(th).ellipse((0, 0, 191, 191), fill=(214, 227, 255, 255) if row == 0 else (40, 52, 90, 255))
        ml = art['mono'].resize((288, 288), Image.LANCZOS).crop((48, 48, 240, 240))
        tint = Image.new('RGBA', (192, 192), (30, 50, 110, 255) if row == 0 else (200, 214, 255, 255))
        th.paste(tint, (0, 0), ml)
        prev.alpha_composite(th, (20 + 4 * 212, 20 + row * 212))
    prev.convert('RGB').save(os.path.join(ROOT, 'art', 'icon-preview.png'))
    print('icons written')


asyncio.run(main())
