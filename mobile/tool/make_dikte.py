#!/usr/bin/env python3
"""Dikte (Dictation, Phase 3 of "Bab Hidup"): the chapter dialogue lines of HSK 1-6 with their pinyin cut per hanzi.

    python3 mobile/tool/make_dikte.py --report     prints the counts per level and the lines left out

make_assets.py calls build() and writes assets/data/dikte.json:
  {"v": 1, "l": [[talkId, turn, level, zh, syllables, words, voice], ...]}
  talkId   the dialogue (content/speak/daily_talk.json id, = a chapter's dailyId or talk2)
  turn     the turn's index in that dialogue, -1 = the closing line
  zh       the line as heard (a {slot} filled with the dialogue's first variant)
  syllables  one syllable per hanzi of zh, space separated, tone marks as written (ü kept)
  words    the line cut into words: [[syllable count, "level:hanzi" or ""], ...] ("" = no HSK 1-6 word: a name)
  voice    1 when the recorded voice may say this line (no {slot} in it), else 0 (the phone's voice says it)
Pinyin: the dialogue's own (HSK 1-3, written by hand) when it splits into one syllable per hanzi; otherwise read from
the word list by make_speak.Reader (the fewest words, 一/不 tone changes, neutral particles). Erhua's 儿 is written as its own
syllable r. Lines with fewer than MIN_HAN or more than MAX_HAN hanzi, or whose pinyin does not line up, are left out.
"""
import json
import os
import re
import sys
import unicodedata

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_speak  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'content', 'speak', 'daily_talk.json')
MIN_HAN = 4    # shorter lines (好的！) say too little to write down
MAX_HAN = 26   # PENDING-JOSH: longer lines are too much to hold in the ear at once
SLOT = re.compile(r'\{(\w+)\}')
TONE_COMB = {0x304, 0x301, 0x30C, 0x300}


def bare(s):
    """the letters of pinyin without tone marks, ü as v, one character out for one character in"""
    out = []
    for c in s:
        d = unicodedata.normalize('NFD', c)
        base = ''.join(x for x in d if ord(x) not in TONE_COMB)
        base = unicodedata.normalize('NFC', base)
        out.append('v' if base in ('ü', 'Ü') else (base.lower() if len(base) == 1 else c.lower()))
    return ''.join(out)


def syllable_set(vocab):
    # 'r' = an erhua 儿 written as its own syllable (哪儿 nǎ r), so it lines up with its hanzi
    return {bare(x) for d in vocab for x in d['s'] if x and bare(x).isalpha()} | {'r'}


def split_hand(py, sylset):
    """hand-written pinyin → its syllables with their marks (None when a word does not split into known syllables)"""
    out = []
    for tok in re.split(r"[\s,.?!:;\"'’“”()…—·，。？！、：；]+", py):
        if not tok:
            continue
        b = bare(tok)
        if not b.isalpha():
            return None
        n = len(b)
        best = [None] * (n + 1)
        best[0] = (0, -1)
        for i in range(n):
            if best[i] is None:
                continue
            for j in range(i + 1, min(n, i + 6) + 1):
                if b[i:j] in sylset and (best[j] is None or best[j][0] > best[i][0] + 1):
                    best[j] = (best[i][0] + 1, i)
        if best[n] is None:
            return None
        cuts, j = [], n
        while j > 0:
            cuts.append(j)
            j = best[j][1]
        cuts.append(0)
        cuts.reverse()
        out += [tok[cuts[k]:cuts[k + 1]] for k in range(len(cuts) - 1)]
    return out


def per_han(w, s, sylset):
    """a word's syllables, one per hanzi: a name written as one string is split, erhua's r stands alone"""
    s = list(s)
    if len(s) == 1 and len(w) > 1:
        s = split_hand(s[0], sylset) or s
    if len(s) == len(w) - 1 and w.endswith('儿') and bare(s[-1]).endswith('r') and bare(s[-1]) not in ('er',):
        s = s[:-1] + [s[-1][:-1], 'r']
    return s


def read_words(rd, zh, sylset):
    """the reader's words of zh: [(hanzi, syllables, level)], one syllable per hanzi (None when one has no reading)"""
    toks = rd.cut(zh)
    flat = []
    for w, s, lv in toks:
        if s is None:
            continue
        if w == '儿' and flat:
            s = ['r']  # erhua: 儿 after a word is the r of the syllable before it
        s = per_han(w, s, sylset)
        if len(w) == 1 and w in make_speak.NEUTRAL:
            s = [make_speak.NEUTRAL[w]]
        if len(s) != len(w) or '?' in s:
            return None
        flat.append([w, s, lv])
    # 一 and 不 change their tone before the next syllable (as make_speak.Reader.pinyin)
    for i, (w, s, _) in enumerate(flat):
        if len(w) != 1 or w not in '一不' or i + 1 >= len(flat):
            continue
        n = make_speak.tone(flat[i + 1][1][0])
        if w == '不':
            s[0] = 'bú' if n == 4 else 'bù'
        elif n in (1, 2, 3):
            s[0] = 'yì'
        elif n == 4:
            s[0] = 'yí'
    return flat


def fill(text, var, key='zh'):
    """a {slot} filled from the dialogue's first variant (the same choice the app makes)"""
    def one(m):
        v = var.get(m.group(1))
        return v.get(key, '') if v else m.group(0)
    return SLOT.sub(one, text)


def build(vocab):
    vocab = [d for d in vocab if d['l'] <= 6]
    rd = make_speak.Reader(vocab)
    sylset = syllable_set(vocab)
    with open(SRC, encoding='utf8') as f:
        talks = json.load(f)
    lines, left = [], []
    for sc in talks:
        if sc.get('bct') or not 1 <= sc['lv'] <= 6:
            continue
        var = (sc.get('vars') or [{}])[0]
        rows = [(i, t['zh'], t.get('py', '')) for i, t in enumerate(sc['turns'])]
        rows.append((-1, sc['close']['zh'], sc['close'].get('py', '')))
        for turn, zh0, py0 in rows:
            slotted = bool(SLOT.search(zh0))
            zh = fill(zh0, var)
            han = [c for c in zh if make_speak.is_han(c)]
            if SLOT.search(zh) or not MIN_HAN <= len(han) <= MAX_HAN:
                left.append((sc['id'], turn, 'length' if not SLOT.search(zh) else 'slot'))
                continue
            words = read_words(rd, zh, sylset)
            if words is None:
                left.append((sc['id'], turn, 'reading'))
                continue
            syls = [x for _, s, _ in words for x in s]
            # the dialogue's own pinyin, when the slot is in it too and it splits one syllable per hanzi
            py = fill(py0, var, 'py') if py0 and len(SLOT.findall(py0)) == len(SLOT.findall(zh0)) else ''
            hand = split_hand(py, sylset) if py and not SLOT.search(py) else None
            if hand and len(hand) == len(han):
                syls = hand  # written by hand: it wins over the reader (a person chose each reading)
            if len(syls) != len(han):
                left.append((sc['id'], turn, 'count'))
                continue
            ws = [[len(w), f'{lv}:{w}' if 1 <= lv <= 6 else ''] for w, _, lv in words]
            lines.append([sc['id'], turn, sc['lv'], zh, ' '.join(syls), ws, 0 if slotted else 1])
    return lines, left


def main():
    with open(os.path.join(ROOT, 'content', 'vocab.json'), encoding='utf8') as f:
        vocab = json.load(f)
    lines, left = build(vocab)
    by = {}
    for x in lines:
        by[x[2]] = by.get(x[2], 0) + 1
    print('lines per level:', dict(sorted(by.items())), 'left out:', len(left))
    if '--report' in sys.argv:
        for x in left:
            print('  left', *x)


if __name__ == '__main__':
    main()
