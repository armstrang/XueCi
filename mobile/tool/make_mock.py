#!/usr/bin/env python3
"""The HSK simulation bank: content/mock/<level>.txt → assets/data/mock.json, plus the pictures it names
(assets/scenes/<name>.webp).

The papers follow 汉考国际, 新版HSK（1–6级）考试结构与样题 (2025-12, in force 13 Dec 2026). A bank file is a list of
blocks; each block is one screen of the paper (a group of questions that share a recording, a text, pictures or a
word bank):

    ## <kind> <id>
    key: value                      one per line
    - <item> = <answer> | <id> | <en>   a numbered question of a group (pic, pair, gap), with its translation
                                    (" | " with spaces separates the fields)

kinds and their keys:
    pic   img: A=<scene> B=… (3–6 pictures); items = what is heard (listen) or read (read), answer = the picture
    pq    one question, three pictures: say: (heard) or text: (read), img: A=… B=… C=…, ans:
    dq    say: the recording (男：…/女：… lines, 问：the question); opt: A/B/C(/D); ans:
    dq2/dq4  the same, BCT B's two-line and four-line dialogues (four options)
    mq    say: one recording; then ask:/opt:/ans: per question (two or three questions)
    pair  opt: A=…/B=…/… (replies); items = sentences, answer = the reply that goes with it
    gap   opt: A=…/…/F=… (a word bank); items = sentences with （ ）, answer = the word
    rq    text: a short text; then ask: (★ …)/opt:/ans: per question
    cz    text: a passage with numbered gaps （1）（2）…; then ask: （1）/opt:/ans: per gap (words or sentences)
    ins   text: a passage with numbered gaps; opt: A=…/…/F=… sentences (one spare); items = - （1） = C
    po    opt: A=…/…/E=… sentences out of order; items = - 第一句 = C … (each sentence once)
    ord   items = - piece · piece · piece = the sentence(；another order that is also right)
    es/el ask: the task; word: words to use (/); min: least characters; ex: a model essay (el = the long one)
    ml    as mq: a longer talk (HSK 6 part 3)
    py    items = sentences with {字|pīnyīn}: write the character for the pinyin
    mk    img: <scene>; word: <word>; ex: model sentences (/); write a sentence with the word
    tr:   (any kind) the translation of the whole block: <id> | <en>

The BCT papers (Business Chinese Test, 汉考国际 sample papers BCTA0001 / BCTB0001: practice in that print, not official
questions) live in bct-a.txt (level 101) and bct-b.txt (level 102), checked against HSK 1–2 + the BCT A words, or
HSK 1–5 + all BCT words. They add:
    tf    items = - <heard word> @ <scene> = √ (or ×): a picture and a heard word, true or false (BCT A listening 1)
    form  text: a form, fields split by "/" ("姓名：张明/（36）：销售部"); opt: A–F bank; items = - （36） = C
    mt    opt: A=<text>/B=…/D=… four texts; items = statements, answer = the text (a letter may come back; each
          text is used at least once) (BCT B reading 3)
    rq    may add look: email|sms|web|notice|card|table|sign|chart|article, head: lines over the text (/),
          chart: <spec> (below); in a table the text's rows are split by "/" and the cells by "|"
    es/el may add text: a document to answer (look: as rq), chart: <spec>, need: what a good answer covers, groups
          split by "/", alternatives inside a group by "|" (not shown; the guide mark checks them)
    chart spec: bar|<unit>|<series,series>|<category>=<v,v>|…  or  pie|<unit>|<label>=<v>|…  or  line|<unit>|…
Options may run to G (BCT B reading 2: seven sentences, two spare).

Options are separated by "/", dialogue lines too ("男：…/女：…"). Checks: every hanzi is in the bundled fonts, no word
above the paper's level outside a block's "allow:" line, every picture exists, every answer is one of the options,
each option of a word bank or reply list is the answer of at most one item, no secret word.

Pictures: Fluent Emoji High Contrast (Microsoft, MIT; @iconify-json/fluent-emoji-high-contrast 1.2.6), the bodies
kept in content/mock/scenes.json, drawn white on transparent so the app tints them with the theme's ink.
"""
import json
import os
import random
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
MOCK = os.path.join(ROOT, 'content', 'mock')
OUT_DATA = os.path.join(ROOT, 'mobile', 'assets', 'data')
OUT_SCENES = os.path.join(ROOT, 'mobile', 'assets', 'scenes')
CHARSET = os.path.join(ROOT, 'mobile', 'assets', 'fonts', 'charset.txt')

SPEAKERS = ('男', '女', '问')
# names any paper may use (places and people, as on the real papers)
NAMES = ('北京', '上海', '西安', '王丽', '张明', '李明', '大卫', '小王', '小李', '小张', '小明', '王经理', '李经理')
SPLIT_OK = ('学会', '才能', '得了', '一道')
GROUPS = ('pic', 'picr', 'pair', 'gap', 'gapw', 'ins', 'po', 'form')  # questions sharing pictures, replies or a list
LETTERS = 'ABCDEFG'
LOOKS = ('email', 'sms', 'web', 'notice', 'card', 'table', 'sign', 'chart', 'article')
# the BCT papers: file, the HSK level their words may reach, the BCT word lists they add
BCT = {101: ('bct-a.txt', 2, ('words-a.txt',)), 102: ('bct-b.txt', 5, ('words-a.txt', 'words.txt'))}


def is_han(c):
    return '一' <= c <= '鿿' or '㐀' <= c <= '䶿'


def split_opts(v):
    """'A=好/B=不好' → [('A','好'),('B','不好')]; '好/不好/还行' → [('A','好'),…]"""
    parts = [p.strip() for p in v.split('/') if p.strip()]
    out = []
    for i, p in enumerate(parts):
        m = re.match(r'^([A-G])\s*=\s*(.*)$', p)
        out.append((m.group(1), m.group(2).strip()) if m else (LETTERS[i], p))
    return out


def lines_of(say):
    """'男：…/女：…/问：…' → [{'w': '男', 'z': '…'}, …]; text without a speaker is the narrator ('')"""
    out = []
    for p in [x.strip() for x in say.split('/') if x.strip()]:
        m = re.match(r'^(男|女|问)[：:](.*)$', p)
        out.append({'w': m.group(1), 'z': m.group(2).strip()} if m else {'w': '', 'z': p})
    return out


def parse(path, level):
    blocks, cur = [], None
    for n, raw in enumerate(open(path, encoding='utf8'), 1):
        line = raw.rstrip('\n')
        s = line.strip()
        if not s or s.startswith('#') and not s.startswith('##'):
            continue
        if s.startswith('## '):
            kind, bid = s[3:].split()[:2]
            cur = {'k': kind, 'id': f'{level}-{kind}-{bid}', 'line': n, 'qs': [], 'raw': {}}
            blocks.append(cur)
            continue
        assert cur, f'{path}:{n}: text before the first block'
        if s.startswith('- '):
            body = s[2:]
            segs = [x.strip() for x in body.split(' | ')]
            q = {'line': n}
            head = segs[0]
            if cur['k'] == 'py':
                q['z'] = head
            elif cur['k'] == 'tf':
                m = re.match(r'^(.+?)\s*@\s*(\S+)\s*=\s*(√|×)$', head)
                assert m, f'{path}:{n}: a tf item is "- <word> @ <scene> = √|×"'
                q['z'], q['img'], q['ans'] = m.group(1).strip(), m.group(2), m.group(3)
            else:
                assert '=' in head, f'{path}:{n}: an item needs "= answer"'
                q['z'], q['ans'] = [x.strip() for x in head.rsplit('=', 1)]
            q['tr'] = {'id': segs[1] if len(segs) > 1 else '', 'en': segs[2] if len(segs) > 2 else ''}
            cur['qs'].append(q)
            continue
        m = re.match(r'^(\w+):\s*(.*)$', s)
        assert m, f'{path}:{n}: cannot read "{s}"'
        key, val = m.group(1), m.group(2).strip()
        if key in ('ask', 'opt', 'ans') and cur['k'] in ('mq', 'ml', 'rq', 'cz'):
            if key == 'ask':
                cur['qs'].append({'ask': val, 'line': n})
            else:
                assert cur['qs'], f'{path}:{n}: {key} before ask'
                cur['qs'][-1][key] = val
            continue
        if key == 'allow' and cur['raw'].get('allow'):
            val = cur['raw']['allow'] + '/' + val  # several allow: lines add up
        cur['raw'][key] = val
    ids = [b['id'] for b in blocks]
    dup = {x for x in ids if ids.count(x) > 1}
    assert not dup, f'{path}: blocks named twice: {sorted(dup)}'
    return blocks


class Checker:
    def __init__(self, vocab, level, extra=()):
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import make_speak
        self.reader = make_speak.Reader(vocab)
        self.level = level
        self.extra = tuple(sorted(set(extra), key=len, reverse=True))  # a BCT paper's own words, longest first
        self.charset = set(open(CHARSET, encoding='utf8').read())
        self.problems = []

    def text(self, where, z, allow=()):
        for a in allow:  # names and the odd word the block allows: checked for the fonts only
            for c in a:
                if is_han(c) and c not in self.charset:
                    self.problems.append(f'{where}: {c} is not in the fonts')
            z = z.replace(a, '，')
        for c in z:
            if (is_han(c) or 0x2460 <= ord(c) <= 0x24ff) and c not in self.charset:
                self.problems.append(f'{where}: {c} is not in the fonts')
        for w in self.extra:
            z = z.replace(w, '，')
        for w, s, l in self.reader.cut(z):
            if s is None or w in allow:
                continue
            # the fewest-words reading glues common phrases into rarer words (学会了 = learned, 才能 = only then
            # can, 得了第二名, 一道题); 成 alone (变成, 成了) is fine on the HSK 5–6 papers
            if w in SPLIT_OK or (w == '成' and self.level >= 5):
                continue
            if l > self.level:
                self.problems.append(f'{where}: {w} is HSK {l}')
            if l == 0 and len(w) == 1 and is_han(w) and w not in self.reader.char:
                self.problems.append(f'{where}: {w} is not in any HSK word')

    def pinyin(self, z):
        return self.reader.pinyin(z)


def bct_words(names):
    out = []
    for n in names:
        for line in open(os.path.join(ROOT, 'content', 'bct', n), encoding='utf8'):
            if line.strip() and not line.startswith('#'):
                out.append(line.split('|')[0].strip())
    return out


def parse_chart(spec, where, ck, allow):
    """'bar|单位：万元|2011,2012|亚洲=4.3,2.5|欧洲=2.5,4.5' → {t, unit, series, rows: [[label, [v…]]]}"""
    f = [x.strip() for x in spec.split('|')]
    t = f[0]
    if t not in ('bar', 'line', 'pie') or len(f) < 3:
        ck.problems.append(f'{where}: chart is bar|unit|series|label=v,…, line|… or pie|unit|label=v|…')
        return None
    c = {'t': t, 'unit': f[1]}
    rest = f[2:]
    if t != 'pie':
        c['series'] = [x.strip() for x in rest[0].split(',') if x.strip()]
        rest = rest[1:]
    rows = []
    for x in rest:
        lab, _, vals = x.partition('=')
        try:
            vs = [float(v) for v in vals.split(',') if v.strip()]
        except ValueError:
            vs = []
        n = 1 if t == 'pie' else len(c['series'])
        if len(vs) != n:
            ck.problems.append(f'{where}: chart row "{x}" needs {n} value(s)')
        rows.append([lab.strip(), vs])
        ck.text(where, lab, allow)
    if len(rows) < 2:
        ck.problems.append(f'{where}: a chart needs two rows or more')
    c['rows'] = rows
    for x in [c['unit'], *c.get('series', [])]:
        ck.text(where, x, allow)
    return c


def build_level(level, vocab, scenes, secret):
    bct = BCT.get(level)
    path = os.path.join(MOCK, bct[0] if bct else f'{level}.txt')
    if not os.path.exists(path):
        return None, []
    ck = Checker(vocab, bct[1] if bct else level, bct_words(bct[2]) if bct else ())
    fname = os.path.basename(path)
    out = []
    for b in parse(path, level):
        k, raw, where = b['k'], b['raw'], f'{fname}:{b["line"]} {b["id"]}'
        allow = tuple(x for x in raw.get('allow', '').split('/') if x) + NAMES
        u = {'k': k, 'id': b['id']}
        tr = raw.get('tr', '')
        if tr:
            p = [x.strip() for x in tr.split(' | ')]
            u['tr'] = {'id': p[0], 'en': p[1] if len(p) > 1 else ''}
        if 'img' in raw:
            imgs = split_opts(raw['img'].replace(' ', '/'))
            for _, s in imgs:
                if s not in scenes:
                    ck.problems.append(f'{where}: no picture "{s}"')
            u['img'] = [[a, s] for a, s in imgs]
        if 'say' in raw:
            u['say'] = lines_of(raw['say'])
            for x in u['say']:
                ck.text(where, x['z'], allow)
        if 'text' in raw:
            u['text'] = raw['text']
            ck.text(where, raw['text'].replace('__', '').replace('|', '，'), allow)
        if 'look' in raw:
            u['look'] = raw['look']
            if raw['look'] not in LOOKS:
                ck.problems.append(f'{where}: look: is one of {LOOKS}')
        if 'head' in raw:
            u['head'] = [x.strip() for x in raw['head'].split('/') if x.strip()]
            for x in u['head']:
                ck.text(where, x, allow)
        if 'chart' in raw:
            c = parse_chart(raw['chart'], where, ck, allow)
            if c:
                u['chart'] = c
        if 'need' in raw:
            u['need'] = [x.strip() for x in raw['need'].split('/') if x.strip()]
        if 'opt' in raw:
            u['opt'] = [[a, z] for a, z in split_opts(raw['opt'])]
            for _, z in u['opt']:
                ck.text(where, z, allow)
        if k == 'mt' and raw.get('ask'):
            u['ask'] = raw['ask']  # the frame some groups have ("你的老板要去北京出差，请你预订一家宾馆。…")
            ck.text(where, u['ask'], allow)
        if k in ('es', 'el'):
            u['ask'] = raw.get('ask', '')
            u['words'] = [x.strip() for x in raw.get('word', '').split('/') if x.strip()]
            u['min'] = int(raw.get('min', '0'))
            u['ex'] = [raw.get('ex', '').strip()]
            ck.text(where, u['ask'], allow)
            ck.text(where, u['ex'][0], allow)
            han = len([c for c in u['ex'][0] if is_han(c)])
            if han < u['min']:
                ck.problems.append(f'{where}: the model essay has {han} characters, under {u["min"]}')
            for w in u['words']:
                if w not in u['ex'][0]:
                    ck.problems.append(f'{where}: the model essay does not use {w}')
            for g in u.get('need', []):
                if not any(x in u['ex'][0] for x in g.split('|')):
                    ck.problems.append(f'{where}: the model essay covers none of {g}')
            if not (u['words'] or u.get('need')) or not u['min']:
                ck.problems.append(f'{where}: es needs word: (or need:) and min:')
        elif 'word' in raw:
            u['word'] = raw['word']
            u['ex'] = [x.strip() for x in raw.get('ex', '').split('/') if x.strip()]
            for z in u['ex']:
                ck.text(where, z, allow)
            if not u['ex']:
                ck.problems.append(f'{where}: mk needs ex:')
        if 'ans' in raw:
            u['ans'] = raw['ans']
        qs = []
        for q in b['qs']:
            qq = {}
            if k == 'tf':
                qq['z'], qq['img'], qq['ans'] = q['z'], q['img'], q['ans']
                if q['img'] not in scenes:
                    ck.problems.append(f'{where}: no picture "{q["img"]}"')
                ck.text(where, q['z'], allow)
            elif k == 'py':
                m = re.search(r'\{(.+?)\|(.+?)\}', q['z'])
                assert m, f'{where}: py item needs {{字|pīnyīn}}'
                qq['z'] = q['z'][:m.start()] + '{}' + q['z'][m.end():]
                qq['hz'], qq['py'] = m.group(1), m.group(2)
                ck.text(where, q['z'].replace(m.group(0), m.group(1)), allow)
            elif 'ask' in q:
                qq['ask'] = q['ask']
                qq['opt'] = [[a, z] for a, z in split_opts(q.get('opt', ''))]
                qq['ans'] = q.get('ans', '')
                ck.text(where, q['ask'], allow)
                for _, z in qq['opt']:
                    ck.text(where, z, allow)
                if qq['ans'] not in [a for a, _ in qq['opt']]:
                    ck.problems.append(f'{where}: answer {qq["ans"]} is not an option')
            elif k == 'ord':
                qq['z'] = q['z']
                qq['ans'] = q['ans']
                pieces = [x.strip() for x in q['z'].split('·') if x.strip()]
                if len(pieces) < 3:
                    ck.problems.append(f'{where}: an ord item needs three pieces or more')
                han = sorted(c for c in ''.join(pieces) if is_han(c))
                for a in q['ans'].split('；'):
                    ck.text(where, a, allow)
                    if sorted(c for c in a if is_han(c)) != han:
                        ck.problems.append(f'{where}: "{a}" is not made of the pieces')
            else:
                qq['z'] = q['z']
                qq['ans'] = q['ans']
                if k in GROUPS or k == 'mt':
                    ck.text(where, re.sub(r'^(男|女)[：:]', '', q['z']).replace('/', '。'), allow)
            if q.get('tr', {}).get('id'):
                qq['tr'] = q['tr']
            qs.append(qq)
        if qs:
            u['qs'] = qs
        # answers: one of the options; in a shared list each option answers at most one item
        if k in GROUPS:
            letters = [a for a, _ in (u.get('img') or u.get('opt') or [])]
            got = [q['ans'] for q in qs]
            for a in got:
                if a not in letters:
                    ck.problems.append(f'{where}: answer {a} is not an option')
            dup = {a for a in got if got.count(a) > 1}
            if dup:
                ck.problems.append(f'{where}: {sorted(dup)} answer two items')
        if k == 'mt':
            letters = [a for a, _ in u.get('opt', [])]
            got = [q['ans'] for q in qs]
            if len(letters) != 4:
                ck.problems.append(f'{where}: mt needs four texts A–D')
            for a in got:
                if a not in letters:
                    ck.problems.append(f'{where}: answer {a} is not a text')
            for a in letters:
                if a not in got:
                    ck.problems.append(f'{where}: text {a} answers nothing')
        if k == 'tf':
            got = [q['ans'] for q in qs]
            if len(qs) >= 4 and (got.count('√') == 0 or got.count('×') == 0):
                ck.problems.append(f'{where}: tf needs both √ and ×')
        if k in ('dq', 'dq2', 'dq4', 'pq', 'pq2'):
            letters = [a for a, _ in (u.get('opt') or u.get('img') or [])]
            if u.get('ans') not in letters:
                ck.problems.append(f'{where}: answer {u.get("ans")} is not an option')
        blob = json.dumps(u, ensure_ascii=False)
        found = [w for w in secret if w in blob]
        if found:
            ck.problems.append(f'{where}: names {found}')
        # pinyin for HSK 1–2 papers (printed on the real paper)
        if level <= 2:
            for x in u.get('say', []):
                x['p'] = ck.pinyin(x['z'])
            if 'text' in u:
                u['tp'] = ck.pinyin(u['text'])
            for q in qs:
                for key in ('z', 'ask'):
                    if key in q and '{}' not in q[key]:
                        py = ck.pinyin(re.sub(r'(^|/)(男|女)[：:]', r'\1', q[key]).replace('/', ' '))
                        q[key + 'p'] = re.sub(r'\(\s*\)', '____', py)
                for o in q.get('opt', []):
                    o.append(ck.pinyin(o[1]))
            for o in u.get('opt', []):
                o.append(ck.pinyin(o[1]))
        shuffle_letters(u)
        out.append(u)
    return out, ck.problems


def shuffle_letters(u):
    """the bank is written with the right answer wherever it fell (often B); like a real paper, the options are put
    in an order of their own, the same on every build (seeded by the page's id), and the letters follow them"""
    if u['k'] in ('py', 'mk', 'ord', 'es', 'el', 'tf'):
        return
    rnd = random.Random(u['id'])

    def remap(opts):
        order = list(range(len(opts)))
        rnd.shuffle(order)
        old = [o[0] for o in opts]
        new = [list(opts[i]) for i in order]
        to = {}
        for j, o in enumerate(new):
            to[o[0]] = LETTERS[j]
            o[0] = LETTERS[j]
        opts[:] = new
        return to

    shared = u.get('img') or u.get('opt')
    if shared:
        to = remap(shared)
        if u.get('ans'):
            u['ans'] = to[u['ans']]
        for q in u.get('qs', []):
            if not q.get('opt') and q.get('ans') in to:
                q['ans'] = to[q['ans']]
    for q in u.get('qs', []):
        if q.get('opt'):
            to = remap(q['opt'])
            q['ans'] = to[q['ans']]


def _to_webp(png):
    """the PNG Chromium drew → a lossless WebP with the same pixels (art/png_to_webp.py)"""
    sys.path.insert(0, os.path.join(ROOT, 'art'))
    from png_to_webp import convert
    convert(png)


def render_scenes(names, scenes, prune=False):
    """each picture as a 256 px white-on-transparent lossless WebP (tinted in the app; drawn as PNG, then turned into
    WebP, v2.0.7); [prune] removes pictures no bank uses"""
    os.makedirs(OUT_SCENES, exist_ok=True)
    todo = [n for n in sorted(names) if not os.path.exists(os.path.join(OUT_SCENES, n + '.webp'))]
    if prune:
        for f in os.listdir(OUT_SCENES):
            if f.endswith('.webp') and f[:-5] not in names:
                os.remove(os.path.join(OUT_SCENES, f))
    if not todo:
        return 0
    from playwright.sync_api import sync_playwright
    with sync_playwright() as p:
        b = p.chromium.launch()
        pg = b.new_page(viewport={'width': 256, 'height': 256})
        for n in todo:
            body = scenes[n]
            pg.set_content(
                '<html><body style="margin:0;background:transparent">'
                f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 32 32" style="color:#fff">{body}</svg>'
                '</body></html>'
            )
            png = os.path.join(OUT_SCENES, n + '.png')
            pg.locator('svg').screenshot(path=png, omit_background=True)
            _to_webp(png)
        b.close()
    return len(todo)


# ---------------------------------------------------------------------------------------------------- item quality
# How the real papers are written (Josh, Dec 2026: "follow the standard even though the questions are our own"):
# the options of a question are alike in kind and length, so the right one is not the longest more often than
# chance; from HSK 4 the right answer is said in other words and the recording or text also mentions what a wrong
# option says, so a learner cannot answer by spotting the one option that was heard word for word; no item twice.
# Checked over each level's choice questions of a kind (20 or more); a bank that misses a line is refused.
CHOICE = ('dq', 'dq2', 'dq4', 'mq', 'ml', 'rq')
LONGEST_MAX = 0.12  # right = strictly longest at most chance + 12 points (and strictly shortest the same)
VERBATIM_MAX = {3: 0.35, 4: 0.30, 5: 0.25, 6: 0.22, 101: 0.35, 102: 0.25}  # only the right option is found word for word
OPT_RATIO = 2.0  # within one question: longest option ≤ 2 × the shortest (+2 characters)
QUALITY_STRICT = True


def _han(s):
    return re.sub(r'[^一-鿿0-9A-Za-z]', '', s)


def choice_items(u):
    """(where, what is heard or read, options, answer) of a page's choice questions"""
    if u['k'] not in CHOICE:
        return []
    if u.get('say'):
        src = ''.join(x['z'] for x in u['say'] if x.get('w') != '问')
    else:
        src = u.get('text', '')
    out = []
    if u.get('opt') and u.get('ans'):
        out.append((u['id'], src, u['opt'], u['ans']))
    for i, q in enumerate(u.get('qs', [])):
        if q.get('opt') and q.get('ans'):
            out.append((f'{u["id"]}#{i + 1}', src, q['opt'], q['ans']))
    return out


def quality(bank, report=False):
    """the standard above, over the built bank; returns problems (and prints the numbers when [report])"""
    problems = []
    for lv, units in bank.items():
        level = int(lv)
        stats = {}
        seen = {}
        for u in units:
            for where, src, opt, ans in choice_items(u):
                lens = {o[0]: len(_han(o[1])) for o in opt}
                mx, mn = max(lens.values()), min(lens.values())
                if level >= 3 and mx > OPT_RATIO * mn + 2:
                    problems.append(f'{lv} {where}: options too unequal ({mn}–{mx} characters)')
                s = stats.setdefault(u['k'], {'n': 0, 'long': 0, 'short': 0, 'chance': 0.0, 'verb': 0, 'heard': 0})
                s['n'] += 1
                s['chance'] += 1 / len(opt)
                if list(lens.values()).count(mx) == 1 and lens[ans] == mx:
                    s['long'] += 1
                if list(lens.values()).count(mn) == 1 and lens[ans] == mn:
                    s['short'] += 1
                h = _han(src)
                inn = {o[0]: bool(_han(o[1])) and _han(o[1]) in h for o in opt}
                if inn[ans] and sum(inn.values()) == 1:
                    s['verb'] += 1
                if any(v for k, v in inn.items() if k != ans):
                    s['heard'] += 1
            # the same sentence on two pages of one level (question stems like 女的是什么意思 are fine)
            texts = [x['z'] for x in u.get('say', []) if x.get('w') != '问']
            texts += [q['z'] for q in u.get('qs', []) if q.get('z') and not re.fullmatch(r'（\d）|第.句', q['z'])]
            if u.get('text'):
                texts.append(u['text'])
            for t in texts:
                for part in t.split('/'):
                    key = _han(re.sub(r'^(男|女|问)[：:]', '', part))
                    if len(key) >= 8:
                        if key in seen and seen[key] != u['id']:
                            problems.append(f'{lv} {u["id"]}: "{part[:20]}" is also in {seen[key]}')
                        seen.setdefault(key, u['id'])
        for k, s in sorted(stats.items()):
            n = s['n']
            chance = s['chance'] / n
            line = (f'{lv} {k}: {n} questions · right is longest {s["long"]} · shortest {s["short"]} '
                    f'(chance ≈{chance * n:.0f}) · only right heard {s["verb"]} · a wrong option heard {s["heard"]}')
            if report:
                print(line)
            if n < 20:
                continue
            if s['long'] / n > chance + LONGEST_MAX:
                problems.append(f'{lv} {k}: the right option is the longest in {s["long"]} of {n} (chance ≈{chance * n:.0f})')
            if s['short'] / n > chance + LONGEST_MAX:
                problems.append(f'{lv} {k}: the right option is the shortest in {s["short"]} of {n} (chance ≈{chance * n:.0f})')
            vmax = VERBATIM_MAX.get(level)
            if vmax and s['verb'] / n > vmax:
                problems.append(f'{lv} {k}: only the right option is heard word for word in {s["verb"]} of {n} '
                                f'(at most {vmax:.0%})')
    return problems


def build(vocab, secret, extra=(), prune=False):
    """[extra]: pictures other banks use (the speaking bank's photo part)"""
    scenes = json.load(open(os.path.join(MOCK, 'scenes.json'), encoding='utf8'))
    bank, problems, used = {}, [], set(extra)
    for x in extra:
        if x not in scenes:
            problems.append(f'speak: no picture "{x}"')
    for level in (*range(1, 7), *BCT):
        units, pr = build_level(level, vocab, scenes, secret)
        problems += pr
        if units:
            bank[str(level)] = units
            for u in units:
                for _, s in u.get('img', []):
                    used.add(s)
                for q in u.get('qs', []):
                    if q.get('img'):
                        used.add(q['img'])
    q = quality(bank)
    if QUALITY_STRICT:
        problems += q
    made = render_scenes(used & set(scenes), scenes, prune)
    return bank, problems, made


if __name__ == '__main__':
    vocab = json.load(open(os.path.join(ROOT, 'content', 'vocab.json'), encoding='utf8'))
    bank, problems, made = build([d for d in vocab if d['l'] <= 6], [])
    for p in problems:
        print('mock:', p)
    print({k: len(v) for k, v in bank.items()}, 'pictures made:', made)
    if '--report' in sys.argv:
        for p in quality(bank, report=True):
            print('quality:', p)
