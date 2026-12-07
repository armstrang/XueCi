#!/usr/bin/env python3
"""Telinga tajam (Sharp Ear, Dec 2026): pairs of HSK 1-6 words that sound alike, made from the words' pinyin.

    python3 mobile/tool/make_ear.py --report      prints the pairs per level and kind, for checking by eye

make_assets.py calls build() and writes assets/data/ear.json: {"v": 1, "pairs": [[id, id, kind, level], ...]}, kind
t = the tone alone differs (买 mǎi / 卖 mài), i = the initial alone (zh/z, ch/c, sh/s, l/n, f/h, r/l), f = the final
alone (an/ang, en/eng, in/ing, ian/iang, uan/uang); level = the higher of the two words' levels.
Rules: one or two syllables, the same number in both words, exactly one syllable differs and in one feature only;
no neutral tone in the syllable that differs (it is hard to hear alone); no single-character word that has more than
one reading (the phone's voice may read it wrong); a word joins at most 3 pairs; up to 160 pairs a level, the most
frequent words first. HSK 7-9 words never go in (they stay sealed).
"""
import json
import os
import sys
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

TONES = {'̄': 1, '́': 2, '̌': 3, '̀': 4}
INITIALS = ['zh', 'ch', 'sh', 'b', 'p', 'm', 'f', 'd', 't', 'n', 'l', 'g', 'k', 'h', 'j', 'q', 'x', 'r', 'z', 'c', 's', 'y', 'w']
INIT_PAIRS = {frozenset(p) for p in [('zh', 'z'), ('ch', 'c'), ('sh', 's'), ('l', 'n'), ('f', 'h'), ('r', 'l')]}
FINAL_PAIRS = {frozenset(p) for p in [('an', 'ang'), ('en', 'eng'), ('in', 'ing'), ('ian', 'iang'), ('uan', 'uang')]}
# single characters with more than one common reading
POLY = set('系称行长都还重了得地着只觉便差发好为乐少数难教种中相空当背传调降量假间将结角看累没片强曲省似说应圈奇处朝冲答弹恶分干更号和横华几济将尽卷开空落蒙宁铺切亲曲任散丧扇上似宿提挑铁吐为相兴血咽要应与载择扎占涨正只种转钻作')
MAX_PER_WORD = 3
MAX_PER_LEVEL = 160


def parse(syl):
    """'mǎi' -> ('m', 'ai', 3); neutral tone = 0"""
    d = unicodedata.normalize('NFD', syl.lower())
    tone = 0
    base = ''
    for ch in d:
        if ch in TONES:
            tone = TONES[ch]
        elif unicodedata.category(ch) != 'Mn':
            base += ch
    base = base.replace('ü', 'v')
    ini = ''
    for i in INITIALS:
        if base.startswith(i):
            ini = i
            break
    return ini, base[len(ini):], tone


def one_diff(a, b):
    """the kind of difference between two parsed syllables, or None"""
    (ia, fa, ta), (ib, fb, tb) = a, b
    if ta == 0 or tb == 0:
        return None
    if ia == ib and fa == fb and ta != tb:
        return 't'
    if ta == tb and fa == fb and frozenset((ia, ib)) in INIT_PAIRS:
        return 'i'
    if ta == tb and ia == ib and frozenset((fa, fb)) in FINAL_PAIRS:
        return 'f'
    return None


def build(words):
    """words = vocab.json rows; returns (pairs, report lines)"""
    seen = set()
    ws = []
    for d in words:
        if d['l'] > 6 or d['h'] in seen:
            continue
        seen.add(d['h'])
        s = d.get('s') or []
        if not 1 <= len(s) <= 2 or len(s) != len(d['h']):
            continue
        if len(d['h']) == 1 and d['h'] in POLY:
            continue
        ws.append((d, [parse(x) for x in s]))
    cand = []
    by_len = {}
    for w in ws:
        by_len.setdefault(len(w[1]), []).append(w)
    for group in by_len.values():
        for i in range(len(group)):
            da, pa = group[i]
            for j in range(i + 1, len(group)):
                db, pb = group[j]
                diffs = [k for k in range(len(pa)) if pa[k] != pb[k]]
                if len(diffs) != 1:
                    continue
                kind = one_diff(pa[diffs[0]], pb[diffs[0]])
                if not kind:
                    continue
                lv = max(da['l'], db['l'])
                f = min(da.get('f') or 3, db.get('f') or 3)
                cand.append((lv, -f, f"{da['l']}:{da['h']}", f"{db['l']}:{db['h']}", kind, da, db))
    cand.sort(key=lambda x: (x[0], x[1]))
    used, per_lv, out, rep = {}, {}, [], []
    for lv, _, a, b, kind, da, db in cand:
        if used.get(a, 0) >= MAX_PER_WORD or used.get(b, 0) >= MAX_PER_WORD or per_lv.get(lv, 0) >= MAX_PER_LEVEL:
            continue
        used[a] = used.get(a, 0) + 1
        used[b] = used.get(b, 0) + 1
        per_lv[lv] = per_lv.get(lv, 0) + 1
        out.append([a, b, kind, lv])
        rep.append(f"HSK {lv} {kind}  {da['h']} {da['p']}  /  {db['h']} {db['p']}")
    return out, rep


def main():
    words = json.load(open(os.path.join(ROOT, 'content', 'vocab.json'), encoding='utf-8'))
    pairs, rep = build(words)
    if '--report' in sys.argv:
        print('\n'.join(rep))
    counts = {}
    for p in pairs:
        counts[(p[3], p[2])] = counts.get((p[3], p[2]), 0) + 1
    print(len(pairs), 'pairs', sorted(counts.items()))


if __name__ == '__main__':
    main()
