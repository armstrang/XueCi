"""Data and text for the app, from content/ (vocab.json, i18n/*.js).

    python3 mobile/tool/make_assets.py          (needs node + acorn for the text: see make_i18n.js)

Writes (not committed; CI and local builds run this first):
  mobile/assets/data/core.json        HSK 1–6 words: {cols, rows} (everything but the meanings)
  mobile/assets/data/<lang>.json      their meanings + sentence translations in each study language, same order
  mobile/assets/data/s0.bin           sealed: HSK 7–9 words, and what the app needs past the gate (realm names,
                                      the gate's text in every language, the glossary entry)
  mobile/assets/data/s-<lang>.bin     sealed: HSK 7–9 meanings in each language
  mobile/assets/i18n/<lang>.json      interface text (functions as expression trees, lib/i18n/l10.dart)

The seal (zlib, then a xoshiro128** keystream seeded by SHA-256 of a phrase, the HSK 6
words and the file name), opened by lib/data/seal.dart. Not real secrecy, only nothing to find by unzipping the app.
"""
import hashlib
import json
import os
import subprocess
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MOBILE = os.path.join(ROOT, 'mobile')
GEN = os.path.join(MOBILE, 'build', 'gen')
OUT_DATA = os.path.join(MOBILE, 'assets', 'data')
OUT_I18N = os.path.join(MOBILE, 'assets', 'i18n')
CORE = ['l', 'n', 'u', 'h', 'p', 's', 'z', 'zp', 'f', 'g', 'pm']
LANG_COLS = {'id': ('m', 't'), 'en': ('em', 'et'), 'th': ('hm', 'ht'), 'vi': ('vm', 'vt')}
SECRET = ['真仙', '玄仙', '大罗', '仙门', 'HSK 7', 'HSK 8', 'HSK 9', '7–9', '7-9', 'xiānmén', 'zhēnxiān', 'xuánxiān', 'dàluó']

SEAL_HEAD = ('封 · 天外有天\n'
             'This scroll is sealed. Cultivate, and it opens by itself.\n'
             'Gulungan ini tersegel. Berkultivasilah, dan ia terbuka sendiri.\n').encode() + b'\0'


def seal(obj, name, material):
    raw = zlib.compress(json.dumps(obj, ensure_ascii=False, separators=(',', ':')).encode(), 9)
    seed = hashlib.sha256((material + '|' + name).encode()).digest()
    a, b, c, d = (int.from_bytes(seed[i:i + 4], 'little') for i in (0, 4, 8, 12))
    M = 0xFFFFFFFF
    rotl = lambda x, k: ((x << k) | (x >> (32 - k))) & M
    out = bytearray(raw)
    for i in range(0, len(out), 4):
        r = (rotl((b * 5) & M, 7) * 9) & M
        t = (b << 9) & M
        c ^= a
        d ^= b
        b ^= c
        a ^= d
        c ^= t
        d = rotl(d, 11)
        for k in range(min(4, len(out) - i)):
            out[i + k] ^= (r >> (8 * k)) & 255
    return SEAL_HEAD + bytes(out)


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    mode = 'wb' if isinstance(data, bytes) else 'w'
    with open(path, mode, **({} if mode == 'wb' else {'encoding': 'utf8'})) as f:
        f.write(data)


def main():
    # interface text: node converts the JS sources (public text + the sealed part)
    subprocess.run(['node', os.path.join(MOBILE, 'tool', 'make_i18n.js'), GEN], check=True)
    langs = list(LANG_COLS)
    for lang in langs:
        with open(os.path.join(GEN, f'i18n-{lang}.json'), encoding='utf8') as f:
            text = f.read()
        found = [w for w in SECRET if w in text]
        assert not found, f'i18n {lang}: the public text names {found}'
        write(os.path.join(OUT_I18N, f'{lang}.json'), text)
    with open(os.path.join(GEN, 'i18n-sealed.json'), encoding='utf8') as f:
        sealed_text = json.load(f)

    with open(os.path.join(ROOT, 'content', 'vocab.json'), encoding='utf8') as f:
        words = json.load(f)
    for d in words:
        d['pm'] = 1 if d['l'] <= 6 and len(d['m'].split(';')[0]) <= 28 else 0
    pack = lambda o: json.dumps(o, ensure_ascii=False, separators=(',', ':'))
    low = [d for d in words if d['l'] <= 6]
    band = [d for d in words if d['l'] >= 7]
    material = '天外有天|' + ''.join(d['h'] for d in low if d['l'] == 6)
    write(os.path.join(OUT_DATA, 'core.json'), pack({'cols': CORE, 'rows': [[d.get(k) for k in CORE] for d in low]}))
    for lang, (m, t) in LANG_COLS.items():
        write(os.path.join(OUT_DATA, f'{lang}.json'), pack({'lang': lang, 'rows': [[d[m], d[t]] for d in low]}))
    # what lies past the gate: the words, and the few things the app shows about it
    extra = {
        'rn': ['真仙', '玄仙', '大罗'],
        'rpy': ['zhēnxiān', 'xuánxiān', 'dàluó'],
        'rs': ['真', '玄', '罗'],
        'gate': {'hz': '仙门', 'py': 'xiānmén', 'door': ['仙', '门']},
        'gl': [['仙门', 'xiānmén', 'xm', 1]],
        'i18n': sealed_text,
    }
    # the grammar book: HSK 1–6 public, the advanced band sealed with the words past the gate
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import make_grammar
    gram_pub, gram_band, gram_problems = make_grammar.build(words)
    for p in gram_problems:
        print('grammar:', p)
    gram_txt = pack({'pts': gram_pub})
    found = [w for w in SECRET if w in gram_txt]
    assert not found, f'grammar.bin names {found}'
    write(os.path.join(OUT_DATA, 'grammar.bin'), zlib.compress(gram_txt.encode('utf8'), 9))
    for stale in ('grammar.json', 'bct.json', 'bct_words.json'):
        sp = os.path.join(OUT_DATA, stale)
        if os.path.exists(sp):
            os.remove(sp)
    extra['gram'] = gram_band
    core_b = {'cols': CORE, 'rows': [[d.get(k) for k in CORE] for d in band]}
    write(os.path.join(OUT_DATA, 's0.bin'), seal({'core': core_b, 'x': extra}, 's0.bin', material))
    for lang, (m, t) in LANG_COLS.items():
        name = f's-{lang}.bin'
        write(os.path.join(OUT_DATA, name), seal({'lang': lang, 'rows': [[d[m], d[t]] for d in band]}, name, material))
    # the BCT-style practice sentences (built by content/tools/bct_build.py, which needs pypinyin + jieba)
    import shutil
    with open(os.path.join(ROOT, 'content', 'bct', 'bct.json'), encoding='utf8') as fh:
        bct_txt = fh.read()
    assert not [w for w in SECRET if w in bct_txt], 'bct.bin contains secret'
    write(os.path.join(OUT_DATA, 'bct.bin'), zlib.compress(bct_txt.encode('utf8'), 9))
    bct_words_src = os.path.join(ROOT, 'content', 'bct', 'words.json')
    if os.path.exists(bct_words_src):
        with open(bct_words_src, encoding='utf8') as fh:
            bw_txt = fh.read()
        assert not [w for w in SECRET if w in bw_txt], 'bct_words.bin contains secret'
        write(os.path.join(OUT_DATA, 'bct_words.bin'), zlib.compress(bw_txt.encode('utf8'), 9))
    # the talk engine's small classifier (Bicara BCT; trained by make_talk_model.py, kept in content/talk/model/)
    shutil.copyfile(os.path.join(ROOT, 'content', 'talk', 'model', 'talk_model.json'), os.path.join(OUT_DATA, 'talk_model.json'))
    # Hanzi stroke order data (MakeMeAHanzi / Arphic Public License): HSK 1–6 + BCT public, HSK 7–9-only sealed
    st_pub = os.path.join(ROOT, 'content', 'strokes', 'public.z')
    st_seal = os.path.join(ROOT, 'content', 'strokes', 'sealed.z')
    if os.path.exists(st_pub):
        shutil.copyfile(st_pub, os.path.join(OUT_DATA, 'strokes.bin'))
    if os.path.exists(st_seal):
        with open(st_seal, 'rb') as fh:
            sealed_strokes = json.loads(zlib.decompress(fh.read()).decode('utf8'))
        write(os.path.join(OUT_DATA, 's-strokes.bin'), seal(sealed_strokes, 's-strokes.bin', material))
    # the speaking bank (HSKK practice and mock tests): make_speak.py
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import make_speak
    bank, problems = make_speak.build(words)
    for p in problems:
        print('speak:', p)
    write(os.path.join(OUT_DATA, 'speak.json'), pack(bank))
    # the HSK simulation bank and its pictures: make_mock.py (a problem stops the build)
    import make_mock
    speak_scenes = [x for lv in bank['L'] for k in ('p', 'g') for it in lv.get(k, []) for x in it['img'].split()]
    mock, mock_problems, _ = make_mock.build([d for d in words if d['l'] <= 6], SECRET, speak_scenes, prune=True)
    for p in mock_problems:
        print('mock:', p)
    assert not mock_problems, 'fix content/mock first'
    write(os.path.join(OUT_DATA, 'mock.json'), json.dumps(mock, ensure_ascii=False, separators=(',', ':')))
    # Telinga tajam: pairs of HSK 1-6 words that sound alike (make_ear.py)
    import make_ear
    ear, _ = make_ear.build(words)
    write(os.path.join(OUT_DATA, 'ear.json'), json.dumps({'v': 1, 'pairs': ear}, ensure_ascii=False, separators=(',', ':')))
    # graded readings for HSK 4-6 chapters: make_story.py writes story.json and syllabus_story.g.dart (a problem stops
    # the build; without content/story files it does nothing)
    import make_story
    story_problems = make_story.build()
    for p in story_problems:
        print('story:', p)
    assert not story_problems, 'fix content/story first'
    daily_src = os.path.join(ROOT, 'content', 'speak', 'daily_talk.json')
    if os.path.exists(daily_src):
        with open(daily_src, encoding='utf8') as fh:
            dt_txt = fh.read()
        assert not [w for w in SECRET if w in dt_txt], 'daily_talk.bin contains secret'
        write(os.path.join(OUT_DATA, 'daily_talk.bin'), zlib.compress(dt_txt.encode('utf8'), 9))
        # Dikte: the dialogue lines with one syllable per hanzi (make_dikte.py)
        import make_dikte
        dikte, _ = make_dikte.build(words)
        write(os.path.join(OUT_DATA, 'dikte.json'), json.dumps({'v': 1, 'l': dikte}, ensure_ascii=False, separators=(',', ':')))
    # the guided lesson's blocks (content/lesson/<level>.txt, checked by make_lesson.py; none = an empty file)
    import make_lesson
    lesson, lesson_problems = make_lesson.build()
    for p in lesson_problems:
        print('lesson:', p)
    assert not lesson_problems, 'fix content/lesson first'
    write(os.path.join(OUT_DATA, 'lesson.json'), json.dumps(lesson, ensure_ascii=False, separators=(',', ':')))
    for f in sorted(os.listdir(OUT_DATA)):
        if f.endswith('.json'):
            with open(os.path.join(OUT_DATA, f), encoding='utf8') as fh:
                found = [w for w in SECRET if w in fh.read()]
            assert not found, f'{f} names {found}'
    sizes = {f: os.path.getsize(os.path.join(OUT_DATA, f)) for f in sorted(os.listdir(OUT_DATA))}
    print('assets:', len(low), 'words +', len(band), 'sealed;', ', '.join(f'{k} {v / 1024:.0f} KB' for k, v in sizes.items()))


if __name__ == '__main__':
    sys.exit(main())
