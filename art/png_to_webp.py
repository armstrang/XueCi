#!/usr/bin/env python3
"""Turns every .png in the given folders into a lossless .webp with the same pixels, then removes the .png (v2.0.7:
the app's badges and scene pictures ship as WebP, less than half the size).

    python3 art/png_to_webp.py mobile/assets/badges
"""
import os
import sys

from PIL import Image


def convert(path):
    im = Image.open(path)
    im.load()
    out = path[:-4] + '.webp'
    im.save(out, 'WEBP', lossless=True, method=6, exact=True)
    if Image.open(out).convert('RGBA').tobytes() != im.convert('RGBA').tobytes():
        raise SystemExit(f'{path}: the WebP differs from the PNG')
    os.remove(path)
    return out


if __name__ == '__main__':
    n = 0
    for d in sys.argv[1:]:
        for f in sorted(os.listdir(d)):
            if f.endswith('.png'):
                convert(os.path.join(d, f))
                n += 1
    print(n, 'pictures turned into WebP')
