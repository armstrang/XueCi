#!/usr/bin/env python3
"""The second dialogue of every HSK 3-6 chapter (Claude, Dec 2026; Josh: "percakapan kedua per bab").

A chapter of the Syllabus Map taught the words, patterns and conversation of one dialogue; four turns left most of
the level's words without a scene. Each HSK 3-6 chapter now has a second dialogue: another person and another
moment of the same topic, written to say words of the level the first dialogue left out. Four HSK 3 chapters take a
dialogue the bank already had (REUSE); the others are written in talk2_h3.py … talk2_h6.py, in the format of
bct_missions.py (what the other person says in four languages, keywords, the accepted words, a model answer).

Edit the texts there, then run:  python3 content/speak/talk2.py
It writes those scenarios into content/speak/daily_talk.json (each level's own dialogues first, then its second
dialogues, then the BCT missions), writes mobile/lib/app/syllabus_talk2.g.dart (a chapter's first dailyId -> its
second dialogue) and checks every dialogue: the fonts the app ships, the model answer matches its accepted words
while nonsense does not, no last line said twice in the bank, and it lists the words above the chapter's level.
Then run mobile/tool/make_syllabus_core.py. Pinyin (HSK 3 only; HSK 4-6 shows none) is read by
content/tools/sentence_pinyin.py through bct_missions.py (needs pypinyin and jieba).
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bct_missions as bm  # noqa: E402  (its pinyin reader and helpers)

ROOT = bm.ROOT
DAILY = bm.DAILY
OUT_DART = os.path.join(ROOT, 'mobile', 'lib', 'app', 'syllabus_talk2.g.dart')
L = bm.L
HAN = re.compile(r'[㐀-鿿]+')
SECRET = ['真仙', '玄仙', '大罗', '仙门', 'HSK 7', 'HSK 8', 'HSK 9', '7–9', '7-9']

# chapters whose second dialogue was already in the bank (h3-11 … h3-19 had no chapter of their own)
REUSE = {'h3-06': 'h3-12', 'h3-07': 'h3-15', 'h3-10': 'h3-19', 'h3-20': 'h3-11'}

# words above a dialogue's level that it may say (names of things a scene needs, checked by hand)
ALLOW = set('''
'''.split())


def data():
    out = []
    for lv in (3, 4, 5, 6):
        path = os.path.join(HERE, 'talk2_h%d.py' % lv)
        if not os.path.exists(path):
            continue
        ns = {}
        exec(compile(open(path, encoding='utf8').read(), path, 'exec'), ns)
        out += ns['T']
    return out


# readings the cut gets wrong in these lines: names (王丹, the learner of content/story/cast.txt), the ordinal 一 of a floor
bm.FIX.update({'xiǎolín': 'Xiǎo Lín', 'yì lóu': 'yī lóu', 'wáng dān': 'Wáng Dān', 'Wáng dān': 'Wáng Dān'})


def py(s, cap=True):
    """bct_missions' reader, without the space it leaves between a {slot} and the punctuation after it"""
    return re.sub(r'\{slot\} ([,.?!])', r'{slot}\1', bm.py(s, cap=cap))


def build(items):
    out = []
    for sid, ch, title, role, turns, close, slots in items:
        lv = int(sid[1])
        assert sid[:2] == ch[:2], (sid, ch)
        assert len(turns) == 4, sid
        ts = []
        for say, kws, accept, ex in turns:
            re.compile(accept)
            t = {
                'zh': say[0],
                'tr': bm.tr(say[1:]),
                'hint': {lang: ' | '.join(
                    f'{k[0]} · {py(k[0], cap=False)} · {k[1 + j]}' if lv <= 3 else f'{k[0]} · {k[1 + j]}' for k in kws)
                    for j, lang in enumerate(L)},
                're': accept,
                'ex': ex[0],
                'exTr': bm.tr(ex[1:]),
                'kw': [k[0] for k in kws],
            }
            if lv <= 3:
                t['py'] = py(say[0])
            ts.append(t)
        cl = {'zh': close[0], 'tr': bm.tr(close[1:])}
        if lv <= 3:
            cl['py'] = py(close[0])
        sl = []
        for s in slots:
            v = {'zh': s[0], 'tr': bm.tr(s[1:])}
            if lv <= 3:
                v['py'] = py(s[0], cap=False)
            sl.append({'slot': v})
        out.append({'id': sid, 'lv': lv, 'title': bm.tr(title), 'role': bm.tr(role), 'turns': ts, 'close': cl,
                    'vars': sl})
    return out


def levels():
    """hanzi -> the lowest HSK level of a word written so"""
    lv = {}
    with open(bm.VOCAB, encoding='utf8') as fh:
        for d in json.load(fh):
            h, l = d['h'], int(d['l'])
            lv[h] = min(l, lv.get(h, 99))
    return lv


def above(sc, lex):
    """the words of a scenario's Chinese lines above its level (longest match over the whole list), and the
    characters that are no word of the list at all"""
    lv = sc['lv']
    maxlen = max(len(h) for h in lex)
    lines = []
    for t in sc['turns']:
        lines += [t['zh'], t['ex']]
    lines.append(sc['close']['zh'])
    lines += [v['slot']['zh'] for v in sc['vars']]
    hi, odd = [], []
    for line in lines:
        for part in HAN.findall(line):
            for t in bm_cut(part, lex, maxlen):
                if t in ALLOW:
                    continue
                if t in lex and lex[t] > lv:
                    hi.append('%s(%d)' % (t, lex[t]))
                elif t not in lex:
                    odd.append(t)
    return hi, odd


def bm_cut(s, lex, maxlen):
    i, toks = 0, []
    while i < len(s):
        for n in range(min(maxlen, len(s) - i), 0, -1):
            if s[i:i + n] in lex or n == 1:
                toks.append(s[i:i + n])
                i += n
                break
    return toks


def check(items, all_scenarios, lex):
    charset = set(open(bm.CHARSET, encoding='utf8').read())
    problems = []
    lasts = {}
    for sc in all_scenarios:
        lasts.setdefault(sc['turns'][-1]['zh'], []).append(sc['id'])
    for sc in items:
        txt = json.dumps(sc, ensure_ascii=False)
        miss = sorted({c for c in txt if bm.HAN.match(c) and c not in charset})
        if miss:
            problems.append('%s: not in the fonts: %s' % (sc['id'], ''.join(miss)))
        for w in SECRET:
            if w in txt:
                problems.append('%s: secret word %s' % (sc['id'], w))
        slot = sc['vars'][0]['slot']['zh'] if sc['vars'] else ''
        for k, t in enumerate(sc['turns']):
            ex = t['ex'].replace('{slot}', slot)
            if not re.search(t['re'], ex):
                problems.append('%s turn %d: the model answer does not match %s: %s' % (sc['id'], k + 1, t['re'], ex))
            if re.search(t['re'], '石头木头。'):
                problems.append('%s turn %d: nonsense matches %s' % (sc['id'], k + 1, t['re']))
            for kw in t['kw']:
                if kw not in ex:
                    problems.append('%s turn %d: keyword %s not in the model answer' % (sc['id'], k + 1, kw))
        if len(lasts.get(sc['turns'][-1]['zh'], [])) > 1:
            problems.append('%s: last line also ends %s' % (sc['id'], lasts[sc['turns'][-1]['zh']]))
        if len(sc['vars']) < 2:
            problems.append('%s: fewer than two variants' % sc['id'])
        uses_slot = '{slot}' in txt
        if not uses_slot:
            problems.append('%s: no {slot} in its lines' % sc['id'])
    return problems


def write_dart(mapping):
    lines = [
        '// GENERATED by content/speak/talk2.py. Do not edit by hand: change the dialogues there and run it again.',
        '',
        '/// an HSK 3–6 chapter\'s first dialogue (its dailyId) -> its second dialogue (content/speak/daily_talk.json)',
        'const syllabusTalk2 = <String, String>{',
    ]
    for k in sorted(mapping):
        lines.append("  '%s': '%s'," % (k, mapping[k]))
    lines += ['};', '']
    with open(OUT_DART, 'w', encoding='utf8') as fh:
        fh.write('\n'.join(lines))


def main():
    raw = data()
    items = build(raw)
    ids = [x['id'] for x in items]
    assert len(ids) == len(set(ids)), 'an id twice'
    mapping = dict(REUSE)
    for (sid, ch, *_rest) in raw:
        assert ch not in mapping, 'two second dialogues for %s' % ch
        mapping[ch] = sid
    bank = json.load(open(DAILY, encoding='utf8'))
    known = {x['id'] for x in bank}
    for k, v in REUSE.items():
        assert v in known, v
    mine = set(ids)
    keep = [x for x in bank if x['id'] not in mine]
    clash = [i for i in ids if i in known and i not in mine]
    assert not clash, clash
    out = []
    for lv in range(1, 7):
        out += [x for x in keep if not x.get('bct') and x['lv'] == lv]
        out += sorted((x for x in items if x['lv'] == lv), key=lambda x: x['id'])
    out += [x for x in keep if x.get('bct')]
    assert len(out) == len(keep) + len(items)
    lex = levels()
    problems = check(items, out, lex)
    report = []
    for sc in items:
        hi, odd = above(sc, lex)
        if hi or odd:
            report.append('%s  above: %s  not words: %s' % (sc['id'], ' '.join(hi) or '-', ' '.join(odd) or '-'))
    print('\n'.join(report))
    if problems:
        print('\n'.join(problems))
        sys.exit('%d problems: nothing written' % len(problems))
    with open(DAILY, 'w', encoding='utf8') as fh:
        fh.write(json.dumps(out, ensure_ascii=False, separators=(',', ':')))
    write_dart(mapping)
    print('wrote %d second dialogues (%d reused); daily_talk.json now has %d scenarios' % (len(items), len(REUSE), len(out)))


if __name__ == '__main__':
    main()
