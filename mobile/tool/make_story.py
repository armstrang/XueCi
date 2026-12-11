#!/usr/bin/env python3
"""The graded readings of HSK 4-6 chapters ("cerita pendek bab", Bab Hidup 2.1, plan 5.7).

Each HSK 4-6 chapter gets one short reading (content/story/h4.txt, h5.txt, h6.txt; format in docs/bab-hidup.md):
one paragraph of 120-250 hanzi about a moment of the cast's arc, written only with words up to the chapter's level,
using 15-25 words of that level that no chapter's dialogue teaches yet (`new:`), with 3 questions. The readings
raise how many of a level's words some chapter teaches (core-word coverage).

Checks every block (a problem stops the build): every hanzi is in the font subset, no secret word, every word of
the text and questions is a word of the list at or below the chapter's level (the same longest match over the
whole word list as content/speak/talk2.py; cast names are left out first), length, the `new:` words are said in
the text, are of the chapter's level, are taught by no chapter yet (syllabus_core.g.dart) and by no other reading,
three questions with three options and an answer, four translations everywhere.

Writes mobile/assets/data/story.json:
    {chapterId: {cast: [ids], zh, py, tr: {id, en, th, vi}, words: [hanzi], q: [{zh, o: [A, B, C], a: 0-2, tr}]}}
and mobile/lib/app/syllabus_story.g.dart (chapterId -> its `new:` words; the chapter's storyWords).

    python3 mobile/tool/make_story.py              check and write (make_assets.py runs this)
    python3 mobile/tool/make_story.py --report     core-word coverage per level, dialogues alone and with readings
    python3 mobile/tool/make_story.py --free h4-05 the level's words no chapter or reading teaches yet, by frequency
    python3 mobile/tool/make_story.py --py h4-05   a draft pinyin line for that block's text (read it over by hand)
    python3 mobile/tool/make_story.py --said       per block, the untaught level words its text says (for `new:`)
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
STORY = os.path.join(ROOT, 'content', 'story')
CAST = os.path.join(STORY, 'cast.txt')
VOCAB = os.path.join(ROOT, 'content', 'vocab.json')
CHARSET = os.path.join(ROOT, 'mobile', 'assets', 'fonts', 'charset.txt')
CORE = os.path.join(ROOT, 'mobile', 'lib', 'app', 'syllabus_core.g.dart')
OUT_JSON = os.path.join(ROOT, 'mobile', 'assets', 'data', 'story.json')
OUT_DART = os.path.join(ROOT, 'mobile', 'lib', 'app', 'syllabus_story.g.dart')
LEVELS = (4, 5, 6)
LANGS = ('id', 'en', 'th', 'vi')
SECRET = ['真仙', '玄仙', '大罗', '仙门', 'HSK 7', 'HSK 8', 'HSK 9', '7–9', '7-9', 'xiānmén', 'zhēnxiān', 'xuánxiān',
          'dàluó']
HAN = re.compile(r'[㐀-鿿]')
HANS = re.compile(r'[㐀-鿿]+')
MIN_HANZI, MAX_HANZI = 120, 250
# words a reading brings to its level: 15-25 (plan 5.7). HSK 5 lacks 511 words for 60 % with 20 readings (25.6 a
# reading), so it may bring up to 28. PENDING-JOSH: 28 for HSK 5; HSK 6 keeps 25 and so stays under its 60 % goal.
MIN_NEW = 15
MAX_NEW = {4: 25, 5: 28, 6: 25}
QUESTIONS = 3
OPTIONS = 'ABC'
TARGET = {4: 70, 5: 60, 6: 60}  # core-word coverage goals in percent (plan 5.7)
COPY_MIN = 6  # a right option this long (hanzi) may not be copied word for word from the text
# the cast when content/story/cast.txt is not there yet (docs/bab-hidup.md)
FALLBACK_CAST = {'huhu': ('虎虎', 'Hǔhu'), 'wangdan': ('王丹', 'Wáng Dān'), 'liuxiaolu': ('刘晓露', 'Liú Xiǎolù'),
                 'suhaimi': ('苏海蜜', 'Sū Hǎimì'), 'zhengximo': ('郑西莫', 'Zhèng Xīmò'), 'aina': ('艾娜', 'Ài Nà')}
TITLES = ('经理', '老师', '先生')  # a cast member's surname before one of these is a name
# words above the level a reading may say (none yet); checked by hand
ALLOW = set(''.split())


def load_cast():
    """cast id -> (hanzi, pinyin), from cast.txt when it is there"""
    if not os.path.exists(CAST):
        return dict(FALLBACK_CAST)
    out = {}
    for line in open(CAST, encoding='utf8'):
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        parts = [p.strip() for p in line.split('|')]
        if len(parts) >= 3:
            out[parts[0]] = (parts[1], parts[2])
    return out or dict(FALLBACK_CAST)


def load_vocab():
    with open(VOCAB, encoding='utf8') as fh:
        return json.load(fh)


def dialog_core():
    """chapterId -> the words its dialogues teach (syllabusDialogCore of syllabus_core.g.dart)"""
    src = open(CORE, encoding='utf8').read()
    m = re.search(r'syllabusDialogCore = <String, List<String>>\{(.*?)\n\};', src, re.S)
    if not m:
        sys.exit('no syllabusDialogCore in syllabus_core.g.dart')
    return {k: re.findall(r"'([^']+)'", v) for k, v in re.findall(r"'(h\d-\d\d)': \[(.*?)\]", m.group(1))}


def parse(path):
    """the blocks of one story file: [{id, line, cast, zh, py, tr, new, q}]"""
    blocks, cur = [], None
    for n, raw in enumerate(open(path, encoding='utf8'), 1):
        line = raw.strip()
        if not line or (line.startswith('#') and not line.startswith('## ')):
            continue
        if line.startswith('## '):
            cur = {'id': line[3:].strip(), 'line': n, 'tr': {}, 'q': [], 'bad': []}
            blocks.append(cur)
            continue
        if cur is None or ':' not in line:
            if cur is not None:
                cur['bad'].append('line %d: not "key: value"' % n)
            continue
        key, val = line.split(':', 1)
        key, val = key.strip(), val.strip()
        if key == 'cast':
            cur['cast'] = val.split()
        elif key in ('zh', 'py'):
            cur[key] = val
        elif key in LANGS:
            cur['tr'][key] = val
        elif key == 'new':
            cur['new'] = val.split()
        elif key == 'q':
            cur['q'].append(val)
        else:
            cur['bad'].append('line %d: unknown key %s' % (n, key))
    return blocks


def cut(s, lex, maxlen, level=None, top=99):
    """the split of s into the fewest words of the list (a hanzi that is no word costs as much as ten words), so a
    word is not read across its neighbours' boundary as a plain longest match does (有时|候 -> 有|时候); between splits
    as short, the one whose words lie less far above [top] wins"""
    n = len(s)
    best = [(0, 0)] + [None] * n
    back = [0] * (n + 1)
    for j in range(1, n + 1):
        for i in range(max(0, j - maxlen), j):
            if best[i] is None:
                continue
            w = s[i:j]
            if w in lex:
                c = (best[i][0] + 1, best[i][1] + (max(0, level.get(w, 0) - top) if level else 0))
            elif j - i == 1:
                c = (best[i][0] + 10, best[i][1])
            else:
                continue
            if best[j] is None or c < best[j]:
                best[j], back[j] = c, i
    out, j = [], n
    while j > 0:
        out.append(s[back[j]:j])
        j = back[j]
    return out[::-1]


# splits the shortest split gets wrong: a counted thing after a number (一个人, 每个人: no 个人 "personal"),
# 都会 "will all", 把手上 "hand over what is in hand"
SPLITS = [re.compile(r'(?<=[一二两三四五六七八九十几每这那哪])个(?=人)'), re.compile(r'都(?=会)'),
          re.compile(r'把(?=手上)')]


def tokens(text, lex, maxlen, names, level=None, top=99):
    """the words of a Chinese text; a cast name (also a surname before a title: 郑经理) counts as no word"""
    for nm in names:
        text = text.replace(nm, '|')
    for sp in SPLITS:
        text = sp.sub(lambda m: m.group(0) + '|', text)
    out = []
    for run in HANS.findall(text):
        out += cut(run, lex, maxlen, level, top)
    return out


def parse_q(raw):
    """'汉字 | A=… | B=… | C=… | ans | id | en | th | vi' -> dict, or an error string"""
    p = [x.strip() for x in raw.split('|')]
    if len(p) != 9:
        return 'a question needs 9 parts (question, A, B, C, answer, 4 translations), has %d' % len(p)
    opts = []
    for k, letter in enumerate(OPTIONS):
        if not p[1 + k].startswith(letter + '='):
            return 'option %s must start "%s="' % (letter, letter)
        opts.append(p[1 + k][2:].strip())
    if p[4] not in OPTIONS:
        return 'answer must be A, B or C'
    if len(set(opts)) != len(opts) or not all(opts):
        return 'options empty or twice'
    return {'zh': p[0], 'o': opts, 'a': OPTIONS.index(p[4]), 'tr': dict(zip(LANGS, p[5:9]))}


class Ctx:
    def __init__(self):
        self.vocab = load_vocab()
        self.level = {w['h']: int(w['l']) for w in self.vocab}
        self.lex = set(self.level)
        self.maxlen = max(len(h) for h in self.lex)
        self.cast = load_cast()
        full = [h for h, _ in self.cast.values()]
        self.names = sorted(full + [h[0] + t for h in full for t in TITLES], key=len, reverse=True)
        self.core = dialog_core()
        self.charset = set(open(CHARSET, encoding='utf8').read())
        self.taught = {lv: {h for k, ws in self.core.items() if k[1] == str(lv) for h in ws} for lv in LEVELS}
        self.total = {lv: sum(1 for w in self.vocab if w['l'] == lv) for lv in LEVELS}
        # glyphs of cast names the font subset lacks: make_fonts.py reads content/story, so its next run adds them;
        # a notice, not a problem, as the cast is shared by every content file
        self.name_glyphs = set()
        self._met = {}

    def met(self, hanzi, lv):
        if (hanzi, lv) not in self._met:
            self._met[(hanzi, lv)] = any(hanzi in h for h, l in self.level.items() if l <= lv)
        return self._met[(hanzi, lv)]

    def notice(self):
        if self.name_glyphs:
            print('story: cast names need %s in the fonts: re-run mobile/tool/make_fonts.py'
                  % ''.join(sorted(self.name_glyphs)))


def files():
    return [(lv, os.path.join(STORY, 'h%d.txt' % lv)) for lv in LEVELS if os.path.exists(os.path.join(STORY, 'h%d.txt' % lv))]


def check(cx):
    """every block of every story file -> (stories by chapter id, problems)"""
    stories, problems, owner = {}, [], {}
    for lv, path in files():
        name = os.path.basename(path)
        txt = open(path, encoding='utf8').read()
        for w in SECRET:
            if w in txt:
                problems.append('%s: secret word %s' % (name, w))
        for b in parse(path):
            where = '%s %s' % (name, b['id'])
            pr = ['%s: %s' % (where, x) for x in b['bad']]
            if not re.fullmatch(r'h%d-\d\d' % lv, b['id']):
                pr.append('%s: chapter id must be h%d-nn' % (where, lv))
            if b['id'] in stories:
                pr.append('%s: chapter twice' % where)
            for k in ('cast', 'zh', 'py', 'new'):
                if not b.get(k):
                    pr.append('%s: no %s:' % (where, k))
            if pr:
                problems += pr
                continue
            zh = b['zh']
            unknown = [c for c in b['cast'] if c not in cx.cast]
            if unknown:
                pr.append('%s: cast not in cast.txt: %s' % (where, ' '.join(unknown)))
            for c in b['cast']:
                if c in cx.cast and not any(x in zh for x in [cx.cast[c][0]] + [cx.cast[c][0][0] + t for t in TITLES]):
                    pr.append('%s: %s is in cast: but not in the text' % (where, cx.cast[c][0]))
            n = len(HAN.findall(zh))
            if not MIN_HANZI <= n <= MAX_HANZI:
                pr.append('%s: %d hanzi (needs %d-%d)' % (where, n, MIN_HANZI, MAX_HANZI))
            if '\n' in zh or HAN.search(b['py']):
                pr.append('%s: text not one paragraph, or hanzi in the pinyin' % where)
            missing = [l for l in LANGS if not b['tr'].get(l)]
            if missing:
                pr.append('%s: no translation %s' % (where, ' '.join(missing)))
            qs = []
            for raw in b['q']:
                q = parse_q(raw)
                if isinstance(q, str):
                    pr.append('%s: %s' % (where, q))
                else:
                    qs.append(q)
            if len(b['q']) != QUESTIONS:
                pr.append('%s: %d questions (needs %d)' % (where, len(b['q']), QUESTIONS))
            # every Chinese line the learner reads: words up to the level, hanzi in the fonts
            shown = [zh] + [q['zh'] for q in qs] + [o for q in qs for o in q['o']]
            miss = sorted({c for s in shown for c in s if HAN.match(c) and c not in cx.charset})
            named = {c for nm in cx.names for c in nm}
            if [c for c in miss if c not in named]:
                pr.append('%s: not in the fonts: %s' % (where, ''.join(c for c in miss if c not in named)))
            cx.name_glyphs.update(c for c in miss if c in named)
            hi, odd = [], []
            for s in shown:
                for t in tokens(s, cx.lex, cx.maxlen, cx.names, cx.level, lv):
                    if t in ALLOW:
                        continue
                    if t not in cx.level:
                        # a hanzi that is no word alone is fine where the learner met it in a word of the level
                        if not cx.met(t, lv):
                            odd.append(t)
                    elif cx.level[t] > lv:
                        hi.append(t)
            if hi:
                pr.append('%s: above the level: %s' % (where, ' '.join(sorted(set(hi)))))
            if odd:
                pr.append('%s: not a word of the list: %s' % (where, ' '.join(sorted(set(odd)))))
            said = set(tokens(zh, cx.lex, cx.maxlen, cx.names, cx.level, lv))
            for h in b['new']:
                if h not in said:
                    pr.append('%s: new word %s is not said in the text' % (where, h))
                elif cx.level.get(h) != lv:
                    pr.append('%s: new word %s is not an HSK %d word' % (where, h, lv))
                elif h in cx.taught[lv]:
                    pr.append('%s: new word %s is already taught by a chapter dialogue' % (where, h))
                elif h in owner:
                    pr.append('%s: new word %s is already new in %s' % (where, h, owner[h]))
                else:
                    owner[h] = b['id']
            if len(set(b['new'])) != len(b['new']):
                pr.append('%s: a new word twice' % where)
            top = MAX_NEW[lv]
            if not MIN_NEW <= len(b['new']) <= top:
                pr.append('%s: %d new words (needs %d-%d)' % (where, len(b['new']), MIN_NEW, top))
            flat = re.sub(r'[^㐀-鿿]', '', zh)
            for k, q in enumerate(qs):
                right = re.sub(r'[^㐀-鿿]', '', q['o'][q['a']])
                if len(right) >= COPY_MIN and right in flat:
                    pr.append('%s: question %d: the answer is copied from the text' % (where, k + 1))
                if not all(q['tr'].get(l) for l in LANGS):
                    pr.append('%s: question %d: a translation is empty' % (where, k + 1))
            problems += pr
            stories[b['id']] = {'cast': b['cast'], 'zh': zh, 'py': b['py'], 'tr': {l: b['tr'][l] for l in LANGS},
                                'words': b['new'], 'q': qs}
    return stories, problems


def coverage(cx, stories):
    rows = []
    for lv in LEVELS:
        base = cx.taught[lv]
        new = {h for k, s in stories.items() if k[1] == str(lv) for h in s['words']}
        n = sum(1 for k in stories if k[1] == str(lv))
        tot = cx.total[lv]
        rows.append('HSK %d: dialogues %d of %d = %.1f%%; with %d readings %d = %.1f%% (target %d%%)'
                    % (lv, len(base), tot, 100 * len(base) / tot, n, len(base | new), 100 * len(base | new) / tot,
                       TARGET[lv]))
    return rows


def free(cx, stories, chapter):
    lv = int(chapter[1])
    used = {h for s in stories.values() for h in s['words']} | cx.taught[lv]
    ws = sorted((w for w in cx.vocab if w['l'] == lv and w['h'] not in used), key=lambda w: -(w.get('f') or 0))
    return ['%s %s  %s' % (w['h'], w['p'], w.get('em', '')) for w in ws]


TONES = {'ā': 1, 'ē': 1, 'ī': 1, 'ō': 1, 'ū': 1, 'ǖ': 1, 'á': 2, 'é': 2, 'í': 2, 'ó': 2, 'ú': 2, 'ǘ': 2,
         'ǎ': 3, 'ě': 3, 'ǐ': 3, 'ǒ': 3, 'ǔ': 3, 'ǚ': 3, 'à': 4, 'è': 4, 'ì': 4, 'ò': 4, 'ù': 4, 'ǜ': 4}
PUNCT = {'，': ',', '。': '.', '？': '?', '！': '!', '：': ':', '；': ';', '、': ',', '”': '"', '）': ')', '》': '"',
         '…': '...', '—': '-'}
OPEN = '“（《'
CHAR_FIX = {'只': 'zhǐ'}  # the usual reading in a story (only), not the measure word


def tone(syl):
    return next((TONES[c] for c in syl if c in TONES), 5)


NUM = '零一二三四五六七八九十百千'
DIGIT = dict(zip(NUM, ['líng', 'yī', 'èr', 'sān', 'sì', 'wǔ', 'liù', 'qī', 'bā', 'jiǔ', 'shí', 'bǎi', 'qiān']))


def draft_pinyin(cx, text):
    """a first pinyin line from the word list's own readings (一/不 changes, numbers, names); read it over by hand:
    some readings depend on the sense (得 děi, 数 shù, 长 zhǎng …)"""
    byh = {w['h']: w for w in cx.vocab}
    char = {}  # a hanzi that is no word alone: its reading in the first word that has it
    for w in cx.vocab:
        if len(w['h']) == len(w['s']):
            for c, sy in zip(w['h'], w['s']):
                char.setdefault(c, sy.lower())
    names = {h: p for h, p in cx.cast.values()}
    names.update({h[0] + t: p.split()[0] + ' ' + byh[t]['p'] for h, p in cx.cast.values() for t in TITLES})
    for sp in SPLITS:
        text = sp.sub(lambda m: m.group(0) + '|', text)
    parts = []  # [pinyin, first syllable, hanzi] or punctuation
    i = 0
    while i < len(text):
        nm = next((h for h in cx.names if text.startswith(h, i)), None)
        if nm:
            parts.append([names[nm], names[nm], nm])
            i += len(nm)
            continue
        c = text[i]
        if c == '|':
            i += 1
            continue
        if not HAN.match(c):
            parts.append(c if c in OPEN else PUNCT.get(c, c))
            i += 1
            continue
        j = i
        while j < len(text) and HAN.match(text[j]) and not any(text.startswith(h, j) for h in cx.names):
            j += 1
        k = i
        while k < j:
            n = k
            while n < j and text[n] in NUM:
                n += 1
            if n - k >= 2 and any(x in text[k:n] for x in '十百千'):  # a number read as one word: 二十八
                sy = ''.join(DIGIT[x] for x in text[k:n])
                parts.append([sy, sy, text[k:n]])
                k = n
                continue
            n = k + 1
            while n < j and not (text[n] in NUM and n + 1 < j and text[n + 1] in NUM + '十'):
                n += 1
            for t in cut(text[k:n], cx.lex, cx.maxlen, cx.level, 1):
                w = byh.get(t)
                if w:
                    parts.append([CHAR_FIX.get(t, w['p']), w['s'][0], t])
                else:
                    parts.append([char.get(t, '?' + t), char.get(t, '?'), t])
            k = n
        i = j
    words = [p for p in parts if isinstance(p, list)]
    for k, p in enumerate(words):
        nxt = words[k + 1][1] if k + 1 < len(words) else ''
        prev = words[k - 1][2] if k else ''
        if p[2] == '不' and tone(nxt) == 4:
            p[0] = 'bú'
        elif p[2] == '一' and prev != '第' and nxt and tone(nxt) in (1, 2, 3):
            p[0] = 'yì'
        elif p[2] == '一' and prev != '第' and tone(nxt) == 4:
            p[0] = 'yí'
    out, cap, glue = '', True, True
    for p in parts:
        if isinstance(p, list):
            s = p[0]
            if cap:
                s = s[:1].upper() + s[1:]
                cap = False
            out += ('' if glue else ' ') + s
            glue = False
        elif p in OPEN:
            out += ('' if glue else ' ') + '"'
            cap = glue = True
        else:
            out += p
            cap = cap or p in '.?!'
    return out


def write(stories):
    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    with open(OUT_JSON, 'w', encoding='utf8') as fh:
        fh.write(json.dumps(stories, ensure_ascii=False, separators=(',', ':'), sort_keys=True))
    lines = ['// GENERATED by mobile/tool/make_story.py from content/story/h4.txt … h6.txt. Do not edit by hand.',
             '',
             '/// chapterId -> the words of its level its graded reading brings (`new:`; no chapter dialogue says them).',
             '/// They count for the chapter (SyllabusChapter.storyWords) but the word pillar does not ask for them.',
             'const syllabusStoryWords = <String, List<String>>{']
    for k in sorted(stories):
        lines.append("  '%s': [%s]," % (k, ', '.join("'%s'" % h for h in stories[k]['words'])))
    lines += ['};', '']
    with open(OUT_DART, 'w', encoding='utf8') as fh:
        fh.write('\n'.join(lines))


def build(quiet=False):
    """make_assets.py's entry: checks and writes; nothing at all when no story file exists. Returns the problems."""
    if not files():
        return []
    cx = Ctx()
    stories, problems = check(cx)
    cx.notice()
    if problems:
        return problems
    write(stories)
    if not quiet:
        print('story: %d readings; %s' % (len(stories), '; '.join(coverage(cx, stories))))
    return []


def main(argv):
    if '--said' in argv:
        # every block's level words that no chapter teaches yet and no earlier block lists: a `new:` line to start from
        cx = Ctx()
        owner = {}
        for lv, path in files():
            for b in parse(path):
                said = []
                for t in tokens(b.get('zh', ''), cx.lex, cx.maxlen, cx.names, cx.level, lv):
                    if cx.level.get(t) == lv and t not in cx.taught[lv] and owner.setdefault(t, b['id']) == b['id']:
                        if t not in said:
                            said.append(t)
                print('## %s (%d hanzi) new: %s' % (b['id'], len(HAN.findall(b.get('zh', ''))), ' '.join(said)))
        return 0
    if '--free' in argv or '--py' in argv:
        cx = Ctx()
        stories, _ = check(cx)
        if '--free' in argv:
            print('\n'.join(free(cx, stories, argv[argv.index('--free') + 1])))
        else:
            chapter = argv[argv.index('--py') + 1]
            block = next((b for _, p in files() for b in parse(p) if b['id'] == chapter), None)
            if not block:
                sys.exit('no block %s' % chapter)
            print('py: ' + draft_pinyin(cx, block['zh']))
        return 0
    if not files():
        print('story: no content/story/h4.txt … h6.txt, nothing to do')
        return 0
    cx = Ctx()
    stories, problems = check(cx)
    cx.notice()
    if '--report' in argv:
        print('\n'.join(coverage(cx, stories)))
        for lv in LEVELS:
            per = ['%s %d' % (k, len(s['words'])) for k, s in sorted(stories.items()) if k[1] == str(lv)]
            if per:
                print('  HSK %d new words per reading: %s' % (lv, ', '.join(per)))
    if problems:
        print('\n'.join(problems))
        print('%d problems: nothing written' % len(problems))
        return 1
    write(stories)
    print('wrote %s and %s (%d readings)' % (os.path.relpath(OUT_JSON, ROOT), os.path.relpath(OUT_DART, ROOT),
                                              len(stories)))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
