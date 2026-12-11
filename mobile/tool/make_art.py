"""Huhu's own pictures (docs/bab-hidup.md, plan 5.4/5.4A): drawn in code, no third-party art, no photos, no image
models. The drawings live in mobile/tool/artlib/ (cast, places, word pictures).

    python3 mobile/tool/make_art.py              writes the SVG sources (committed) into content/art/:
                                                 cast/, scenes/ (one per chapter), words/, manifest.tsv,
                                                 LICENSES.tsv, scene_spots.tsv, words_todo.tsv
    python3 mobile/tool/make_art.py --render     renders them to WebP (words 256 px, scenes 720 px, cast 256 px)
                                                 into the art pack's assets (git-ignored build output):
                                                 mobile/android/art_pack/src/main/assets/art/ + index.txt
    python3 mobile/tool/make_art.py --check      every manifest entry has a licence, no SVG holds text
    python3 mobile/tool/make_art.py --samples D  the style samples for Josh (contact sheet + single PNGs) into D

--render needs cairosvg (pip) and Pillow; with --soft it skips quietly when they are missing (CI never fails on art).
PENDING-JOSH: the whole style (the 10 samples in /mnt/project-files/huhu-art/samples/) waits for Josh's yes.
"""
import io
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.dirname(os.path.dirname(HERE))
ART = os.path.join(ROOT, 'content', 'art')
PACK = os.path.join(ROOT, 'mobile', 'android', 'art_pack', 'src', 'main', 'assets', 'art')
LESSON = os.path.join(ROOT, 'content', 'lesson')

from artlib import words_food, words_things, words_world, words_people, words_do  # noqa: E402,F401 (registers)
from artlib.cast import person, face, huhu, NAMED, NI, SHIYOU, CAST  # noqa: E402
from artlib.ink import svg, fmt, tr  # noqa: E402
from artlib.scenes import CHAPTERS, compose  # noqa: E402
from artlib.wordbase import W  # noqa: E402

SOURCE = 'karya sendiri'
LICENCE = 'own work (Huhu Chinese), drawn in code by mobile/tool/make_art.py; no third-party assets'
WORD_PX, SCENE_PX, CAST_PX = 256, 720, 256
WORD_BOX = 100
SCENE_W, SCENE_H = 360, 240
MAX_LEVEL = 6  # words past this level are never named here
PICTURE_LEVEL = 3  # word pictures are for HSK 1-3 (plan 5.4); a drawn word of a higher level is kept too
CONCRETE = ('n', 'v', 'vn', 'nr', 'ns', 's')
WEBP_Q = 82


def word_file(h):
    """content/art/words/<file>.svg: the hanzi's code points in hex (lib/ui/art_img.dart builds the same name)"""
    return '_'.join(f'{ord(c):x}' for c in h)


def vocab():
    with open(os.path.join(ROOT, 'content', 'vocab.json'), encoding='utf-8') as f:
        return [w for w in json.load(f) if w['l'] <= MAX_LEVEL]


def lesson_spots():
    """{chapter: [(word, x, y)]} from content/lesson/<level>.txt `spot:` lines (other workstreams write them)"""
    out = {}
    if not os.path.isdir(LESSON):
        return out
    for fn in sorted(os.listdir(LESSON)):
        if not fn.endswith('.txt'):
            continue
        cid = None
        with open(os.path.join(LESSON, fn), encoding='utf-8') as f:
            for raw in f:
                line = raw.split('#', 1)[0].strip()
                if line.startswith('## '):
                    cid = line[3:].split()[0]
                elif line.startswith('spot:') and cid:
                    m = re.match(r'spot:\s*(\S+)\s*\|\s*([\d.]+)\s+([\d.]+)', line)
                    if m:
                        out.setdefault(cid, []).append((m.group(1), float(m.group(2)), float(m.group(3))))
    return out


BOARD_W, BOARD_H, BOARD_TOP = 400, 136, 96  # the row of six: from above the tallest hair to below the feet


def cast_board():
    """all six, standing in a row (the style sample)"""
    body = ''.join(person(k, 40 + i * 62, 214, 1.0, arm='wave' if k == 'suhaimi' else 'down', mood='smile')
                   for i, k in enumerate(NAMED))
    body += huhu(352, 214, 1.15, 'wave')
    return svg(tr(body, 0, -BOARD_TOP), BOARD_W, BOARD_H)


def ni_board():
    """你's eight looks in a row (for Josh to look at)"""
    body = ''.join(person(k, 32 + i * 48, 214, .85) for i, k in enumerate(NI))
    return svg(tr(body, 0, -BOARD_TOP), BOARD_W, BOARD_H)


def avatar(k):
    """a round-ready head-and-shoulders square (ArtImg.person)"""
    if k == 'huhu':
        return svg(huhu(50, 98, 1.5), WORD_BOX, WORD_BOX)
    return svg(face(k, 50, 210, 1.9), WORD_BOX, WORD_BOX)


def sources():
    """{relative path: svg text} for everything, plus the rows of the manifest and the extra reports"""
    files, rows = {}, []
    for k in list(NAMED) + ['huhu']:
        files[f'cast/{k}.svg'] = avatar(k)
        rows.append((k, k if k == 'huhu' else CAST[k]['name'], f'cast/{k}.svg'))
        if k != 'huhu':
            files[f'cast/{k}-full.svg'] = svg(person(k, 50, 116, 1.0, arm='wave' if k == 'suhaimi' else 'down'), 100, 120)
            rows.append((k + '-full', CAST[k]['name'], f'cast/{k}-full.svg'))
    for k in NI:  # 你's looks: the round avatar and the full figure
        files[f'cast/{k}.svg'] = avatar(k)
        rows.append((k, '你', f'cast/{k}.svg'))
        files[f'cast/{k}-full.svg'] = svg(person(k, 50, 116, 1.0), 100, 120)
        rows.append((k + '-full', '你', f'cast/{k}-full.svg'))
    for k in SHIYOU:  # 你's unnamed flatmate, one round avatar per gender
        files[f'cast/{k}.svg'] = avatar(k)
        rows.append((k, '室友', f'cast/{k}.svg'))
    files['cast/ni-board.svg'] = ni_board()
    rows.append(('ni-board', '你', 'cast/ni-board.svg'))
    files['cast/board.svg'] = cast_board()
    rows.append(('board', '', 'cast/board.svg'))
    spots = lesson_spots()
    spot_rows = []
    for cid in CHAPTERS:
        body, pts, ppl = compose(cid, spots.get(cid))
        files[f'scenes/{cid}.svg'] = svg(body, SCENE_W, SCENE_H)
        rows.append((cid, '', f'scenes/{cid}.svg'))
        spot_rows += [(cid, w, x, y, 'thing') for w, x, y in pts] + [(cid, k, x, y, 'person') for k, x, y in ppl]
    words = vocab()
    known = {w['h']: w for w in words}
    for h in W:
        if h in known:
            files[f'words/{word_file(h)}.svg'] = svg(W[h](), WORD_BOX, WORD_BOX)
            rows.append((f'L{known[h]["l"]}', h, f'words/{word_file(h)}.svg'))
    todo = [w for w in words if w['l'] <= PICTURE_LEVEL and w.get('g') in CONCRETE and w['h'] not in W]
    return {p: fmt(s) for p, s in files.items()}, rows, spot_rows, todo


def write_sources():
    files, rows, spot_rows, todo = sources()
    for sub in ('cast', 'scenes', 'words'):
        d = os.path.join(ART, sub)
        os.makedirs(d, exist_ok=True)
        for fn in os.listdir(d):  # a word dropped from the drawings leaves no stale file behind
            if fn.endswith('.svg') and f'{sub}/{fn}' not in files:
                os.remove(os.path.join(d, fn))
    for p, s in files.items():
        with open(os.path.join(ART, p), 'w', encoding='utf-8') as f:
            f.write(s)
    with open(os.path.join(ART, 'manifest.tsv'), 'w', encoding='utf-8') as f:
        f.write('# id\thanzi\tfile\tsource\tlicence\tbytes  (made by mobile/tool/make_art.py; do not edit)\n')
        for i, h, p in rows:
            f.write(f'{i}\t{h}\t{p}\t{SOURCE}\t{LICENCE}\t{len(files[p].encode())}\n')
    with open(os.path.join(ART, 'LICENSES.tsv'), 'w', encoding='utf-8') as f:
        f.write('# file\tsource\tlicence\n')
        for _, _, p in rows:
            f.write(f'{p}\t{SOURCE}\t{LICENCE}\n')
    with open(os.path.join(ART, 'scene_spots.tsv'), 'w', encoding='utf-8') as f:
        f.write('# chapter\tword or cast id\tx\ty\tkind  (points as 0..1 of the scene; a lesson `spot:` line may use them)\n')
        for r in spot_rows:
            f.write('\t'.join(str(v) for v in r) + '\n')
    with open(os.path.join(ART, 'words_todo.tsv'), 'w', encoding='utf-8') as f:
        f.write('# HSK 1-3 nouns/verbs with no picture yet (abstract ones are not forced to have one)\n')
        f.write('# hanzi\tlevel\tpos\tmeaning\n')
        for w in todo:
            f.write(f'{w["h"]}\t{w["l"]}\t{w.get("g", "")}\t{w.get("em", "")}\n')
    nw = sum(1 for p in files if p.startswith('words/'))
    sizes = sorted(len(s.encode()) for p, s in files.items() if p.startswith('words/'))
    ssz = sorted(len(s.encode()) for p, s in files.items() if p.startswith('scenes/'))
    by_level = {}
    for i, _, p in rows:
        if p.startswith('words/'):
            by_level[i] = by_level.get(i, 0) + 1
    print(f'art: {nw} word pictures ({", ".join(f"{k} {v}" for k, v in sorted(by_level.items()))}), '
          f'{len(ssz)} scenes, {sum(1 for p in files if p.startswith("cast/"))} cast; '
          f'word SVG {sizes[0]}-{sizes[-1]} B (median {sizes[len(sizes) // 2]}), '
          f'scene SVG {ssz[0]}-{ssz[-1]} B (median {ssz[len(ssz) // 2]}); {len(todo)} HSK 1-3 n/v with no picture yet')
    return check()


def check():
    """every manifest entry has a licence and its file; no SVG holds text; nothing past HSK 6 is named"""
    from make_assets import SECRET
    problems = []
    with open(os.path.join(ART, 'manifest.tsv'), encoding='utf-8') as f:
        for n, raw in enumerate(f, 1):
            if raw.startswith('#') or not raw.strip():
                continue
            cols = raw.rstrip('\n').split('\t')
            if len(cols) != 6 or not cols[4].strip() or not cols[3].strip():
                problems.append(f'manifest line {n}: no source/licence')
                continue
            path = os.path.join(ART, cols[2])
            if not os.path.isfile(path):
                problems.append(f'manifest line {n}: missing {cols[2]}')
                continue
            with open(path, encoding='utf-8') as g:
                s = g.read()
            if re.search(r'<\s*(text|tspan|textPath)\b', s):
                problems.append(f'{cols[2]}: has text')
            if re.search(r'<\s*(image|use)\b|href=', s):
                problems.append(f'{cols[2]}: links or embeds another picture')
            if cols[0].startswith('L') and int(cols[0][1:]) > MAX_LEVEL:
                problems.append(f'{cols[2]}: word level')
    for fn in ('manifest.tsv', 'LICENSES.tsv', 'scene_spots.tsv', 'words_todo.tsv'):
        p = os.path.join(ART, fn)
        if os.path.isfile(p):
            with open(p, encoding='utf-8') as g:
                t = g.read()
            problems += [f'{fn}: secret word' for w in SECRET if w in t]
    for p in problems:
        print('art check:', p, file=sys.stderr)
    if not problems:
        print('art check: ok')
    return 1 if problems else 0


def renderer(soft):
    try:
        import cairosvg
        from PIL import Image
    except (ImportError, OSError) as e:  # no cairosvg / Pillow, or no cairo library on this machine
        if soft:
            print(f'art: {getattr(e, "name", None) or e} missing, pictures not rendered (the app shows the hanzi instead)')
            return None
        raise
    return cairosvg, Image


def to_png(cairosvg, s, px):
    return cairosvg.svg2png(bytestring=s.encode('utf-8'), output_width=px)


def render(soft=False, out=PACK):
    r = renderer(soft)
    if r is None:
        return 0
    cairosvg, Image = r
    if not os.path.isfile(os.path.join(ART, 'manifest.tsv')):
        print('art: no content/art/manifest.tsv; nothing rendered')
        return 0 if soft else 1
    index, total = [], {}
    with open(os.path.join(ART, 'manifest.tsv'), encoding='utf-8') as f:
        rows = [ln.rstrip('\n').split('\t') for ln in f if ln.strip() and not ln.startswith('#')]
    for cols in rows:
        rel = cols[2]
        kind = rel.split('/')[0]
        px = SCENE_PX if kind == 'scenes' else WORD_PX if kind == 'words' else CAST_PX
        with open(os.path.join(ART, rel), encoding='utf-8') as g:
            png = to_png(cairosvg, g.read(), px)
        img = Image.open(io.BytesIO(png)).convert('RGB')
        dst = os.path.join(out, rel[:-4] + '.webp')
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        img.save(dst, 'WEBP', quality=WEBP_Q, method=6)
        index.append(rel[:-4] + '.webp')
        total[kind] = total.get(kind, 0) + os.path.getsize(dst)
    with open(os.path.join(out, 'index.txt'), 'w', encoding='utf-8') as f:
        f.write('\n'.join(index) + '\n')
    print(f'art: rendered {len(index)} pictures into {os.path.relpath(out, ROOT)} '
          f'({", ".join(f"{k} {v / 1024:.0f} KB" for k, v in sorted(total.items()))}; '
          f'total {sum(total.values()) / 1048576:.1f} MB)')
    return 0


SAMPLE_SCENES = ('h1-02', 'h2-02', 'h3-02', 'h5-08')  # PENDING-JOSH: four different places


def samples(dst):
    """the 10 style samples for Josh: the cast board, 4 scenes, 5 words, one by one and on one sheet"""
    cairosvg, Image = renderer(False)
    os.makedirs(dst, exist_ok=True)
    picks = [('01-cast', cast_board(), 1200)]
    for i, cid in enumerate(SAMPLE_SCENES):
        picks.append((f'{i + 2:02d}-scene-{cid}', svg(compose(cid)[0], SCENE_W, SCENE_H), 1080))
    for i, h in enumerate(('苹果', '出租车', '医生', '打电话', '大熊猫')):
        picks.append((f'{i + 6:02d}-word-{word_file(h)}', svg(W[h](), WORD_BOX, WORD_BOX), 512))
    ims = []
    for name, s, px in picks:
        png = to_png(cairosvg, fmt(s), px)
        with open(os.path.join(dst, name + '.png'), 'wb') as f:
            f.write(png)
        ims.append(Image.open(io.BytesIO(png)).convert('RGB'))
    pad, cw = 24, 1640
    sheet = Image.new('RGB', (cw, 4000), (233, 226, 214))  # cropped to what it holds below
    cast = ims[0].resize((cw - 2 * pad, int(ims[0].height * (cw - 2 * pad) / ims[0].width)))
    sheet.paste(cast, (pad, pad))
    y = pad * 2 + cast.height
    sw = (cw - 3 * pad) // 2
    for i, im in enumerate(ims[1:5]):
        t = im.resize((sw, sw * 2 // 3))
        sheet.paste(t, (pad + (i % 2) * (sw + pad), y + (i // 2) * (t.height + pad)))
    y += 2 * (sw * 2 // 3 + pad)
    ww = (cw - 6 * pad) // 5
    for i, im in enumerate(ims[5:]):
        sheet.paste(im.resize((ww, ww)), (pad + i * (ww + pad), y))
    sheet = sheet.crop((0, 0, cw, y + ww + pad))
    sheet.save(os.path.join(dst, 'style-10.png'))
    print(f'art: samples in {dst}')
    return 0


def main(argv):
    if '--check' in argv:
        return check()
    if '--render' in argv:
        return render('--soft' in argv)
    if '--samples' in argv:
        return samples(argv[argv.index('--samples') + 1])
    return write_sources()


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
