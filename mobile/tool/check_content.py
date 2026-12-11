#!/usr/bin/env python3
"""The content checker (v2.1 "Bab Hidup", Ultra Prompt doc 10): the rules every chapter's content must keep.

    python3 mobile/tool/check_content.py [--strict] [--update-known] [--quiet]

Run from the repo root; needs Python 3 and jieba (pip install jieba), no Flutter. Exit 1 on a problem. CI runs it
on every pull request (.github/workflows/content-check.yml); mobile/test/content_check_test.dart checks the same
essentials on the generated assets.

Hard rules (a problem fails the run):
  level     a chapter dialogue (the first and, from HSK 3, the second) says no word above the chapter's level that
            content/review/known_above.tsv does not already list for it (the words the dialogues said when the
            checker came, Dec 2026; --update-known writes the list again, so it only shrinks by hand)
  pattern   every grammar point of a chapter (lib/app/syllabus_core.g.dart) is used in one of its dialogues, and
            every chapter has one; the generated map is the one make_syllabus_core.py would write now
  titles    no two dialogues share a title in any language
  meanings  every core word of a chapter has its meaning in Indonesian, English, Thai and Vietnamese
  art       every picture in content/art/manifest.tsv (when it exists) names its licence
  secret    no secret word in the public content (the sealed files and the i18n seal blocks aside)
Lenient rules (reported; --strict fails on them too), for content/lesson/*.txt, content/story/h*.txt and cast.txt:
  every hanzi is in the font subset, no word above the chapter's level (cast names and `allow:` words aside), a
  lesson's `pat:` is a grammar point its chapter's dialogues use.
"""
import glob
import json
import os
import re
import sys
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import make_grammar as mg  # noqa: E402
import make_syllabus_core as msc  # noqa: E402  (needs jieba)

CONTENT = os.path.join(ROOT, 'content')
KNOWN = os.path.join(CONTENT, 'review', 'known_above.tsv')
CHARSET = os.path.join(ROOT, 'mobile', 'assets', 'fonts', 'charset.txt')
CORE_DART = os.path.join(ROOT, 'mobile', 'lib', 'app', 'syllabus_core.g.dart')
CAST = os.path.join(CONTENT, 'story', 'cast.txt')
MANIFEST = os.path.join(CONTENT, 'art', 'manifest.tsv')
LANGS = ('id', 'en', 'th', 'vi')
MEANING = {'id': 'm', 'en': 'em', 'th': 'hm', 'vi': 'vm'}  # content/vocab.json fields
HAN = re.compile(r'[㐀-鿿]')
HANS = re.compile(r'[㐀-鿿]+')
TOP_LEVEL = 6  # the public levels; a chapter's level is 1..TOP_LEVEL
# the same list as make_assets.py and test/secret_test.dart
SECRET = ['真仙', '玄仙', '大罗', '仙门', 'HSK 7', 'HSK 8', 'HSK 9', '7–9', '7-9', 'xiānmén', 'zhēnxiān', 'xuánxiān',
          'dàluó']
# public files that may hold a secret word on purpose: the sealed band and its use texts, and SVG path data
SEALED = {'grammar/7.txt', 'grammar/use7.tsv', 'mock/scenes.json'}
TEXT_EXT = ('.txt', '.tsv', '.json', '.js', '.md')


class Report:
    def __init__(self):
        self.hard, self.soft, self.info = defaultdict(list), defaultdict(list), []

    def problem(self, rule, msg):
        self.hard[rule].append(msg)

    def lenient(self, rule, msg):
        self.soft[rule].append(msg)


# ---------------------------------------------------------------- shared data

def vocab():
    with open(msc.VOCAB, encoding='utf8') as fh:
        return [json.loads(x.strip().rstrip(',')) for x in fh if x.strip().startswith('{')]


def levels(words):
    """hanzi -> the lowest level of a word written so"""
    out = {}
    for d in words:
        out[d['h']] = min(int(d['l']), out.get(d['h'], 99))
    return out


def cast_names():
    """the cast's names (hanzi) and ids from content/story/cast.txt"""
    names, ids = set(), set()
    if os.path.exists(CAST):
        for line in open(CAST, encoding='utf8'):
            if line.strip() and not line.startswith('#'):
                parts = [p.strip() for p in line.split('|')]
                ids.add(parts[0])
                names.add(parts[1])
    return names, ids


def generated_maps():
    src = open(CORE_DART, encoding='utf8').read()

    def block(name):
        m = re.search(r'const %s = <String, List<String>>\{(.*?)\n\};' % name, src, re.S)
        return {k: re.findall(r"'([^']+)'", v) for k, v in re.findall(r"'([a-z]\w-\d\d)': \[(.*?)\]", m.group(1))}

    return block('syllabusDialogCore'), block('syllabusGrammar')


def said_words(lines, lex, maxlen, lv_of, skip=()):
    """the words of the list said in these lines (the longest match, without pieces jieba reads inside other
    words), with their lowest level"""
    out = []
    for line in lines:
        for part in HANS.findall(line):
            for t in msc.cut_said(part, lex, maxlen):
                if t in lv_of and t not in skip:
                    out.append(t)
    return out


def dialogue_lines(sc):
    """every Chinese line a dialogue shows: the other person's turns, the model answers, the close, the slot values"""
    lines = []
    for t in sc.get('turns', []):
        lines += [t.get('zh', ''), t.get('ex', '')]
    lines.append((sc.get('close') or {}).get('zh', ''))
    for v in sc.get('vars', []):
        for slot in v.values():
            lines.append(slot.get('zh', '') if isinstance(slot, dict) else '')
    return [x for x in lines if x]


# ---------------------------------------------------------------- hard rules

def check_level(rep, ctx, update):
    known = {}
    if os.path.exists(KNOWN):
        for line in open(KNOWN, encoding='utf8'):
            if line.strip() and not line.startswith('#'):
                sid, _, ws = line.rstrip('\n').partition('\t')
                known[sid] = set(ws.split())
    found = {}
    for lv, did, sc in ctx['dialogues']:
        hi = sorted({w for w in said_words(dialogue_lines(sc), ctx['lex'], ctx['maxlen'], ctx['lv_of'], ctx['names'])
                     if ctx['lv_of'][w] > lv})
        if hi:
            found[sc['id']] = hi
        new = [w for w in hi if w not in known.get(sc['id'], ())]
        if new and not update:
            rep.problem('level', '%s (chapter %s, HSK %d) says words above its level: %s'
                        % (sc['id'], did, lv, ' '.join(new)))
    gone = sum(len(ws - set(found.get(sid, ()))) for sid, ws in known.items())
    total = sum(len(v) for v in found.values())
    rep.info.append('level: %d words above their chapter\'s level are known (content/review/known_above.tsv)%s'
                    % (total, '; %d listed there are no longer said' % gone if gone else ''))
    if update:
        with open(KNOWN, 'w', encoding='utf8') as fh:
            fh.write('# Words above their chapter\'s level that the chapter dialogues already said when the content '
                     'checker came\n# (Dec 2026). mobile/tool/check_content.py fails on any word not listed here; '
                     'shrink this list by\n# rewriting a line within its level. dialogue id <TAB> words\n')
            for sid in sorted(found):
                fh.write('%s\t%s\n' % (sid, ' '.join(found[sid])))
        rep.info.append('wrote %s' % os.path.relpath(KNOWN, ROOT))


def check_pattern(rep, ctx):
    gram = ctx['gram']
    hz_words = {d['h'] for d in ctx['words'] if len(d['h']) > 1}
    rows = []
    for lv, ids in ctx['chapters'].items():
        pts = {p['id']: p for p in mg.parse(os.path.join(mg.DIR, '%d.txt' % lv), lv)}
        placed = 0
        for k, did in enumerate(ids):
            sents = [z for sc in msc.dialogues(ctx['daily'], did, ctx['second']) for z in msc.sentences(sc)]
            mine = gram.get(did, [])
            if not mine:
                rep.problem('pattern', 'h%d-%02d (%s) has no grammar point its dialogues use' % (lv, k + 1, did))
            for g in mine:
                p = pts.get(g)
                if p is None:
                    rep.problem('pattern', '%s: %s is no point of the HSK %d book' % (did, g, lv))
                elif not any(mg.fits(p, z, mg.inside(p, hz_words)) for z in sents):
                    rep.problem('pattern', 'h%d-%02d (%s): %s %s is not used in its dialogues'
                                % (lv, k + 1, did, g, p['zh']))
                else:
                    placed += 1
        rows.append('HSK %d %d/%d' % (lv, placed, len(pts)))
    rep.info.append('pattern: points taught by a chapter whose dialogues use them: ' + ', '.join(rows))
    # the generated map must be the tool's current answer (a dialogue edited without re-running it)
    for lv, ids in ctx['chapters'].items():
        now, _free, _n = msc.grammar_places(lv, ids, ctx['daily'], ctx['words'], ctx['second'])
        stale = [d for d in ids if now[d] != gram.get(d, [])]
        if stale:
            rep.problem('pattern', 'syllabus_core.g.dart is stale for %s: run python3 mobile/tool/make_syllabus_core.py'
                        % ' '.join(stale))


def check_titles(rep, ctx):
    for lang in LANGS:
        seen = defaultdict(list)
        for sc in ctx['daily'].values():
            seen[(sc.get('title') or {}).get(lang, '').strip().lower()].append(sc['id'])
        for title, ids in seen.items():
            if not title:
                rep.problem('titles', '%s: no %s title' % (' '.join(ids), lang))
            elif len(ids) > 1:
                rep.problem('titles', '%s share the %s title "%s"' % (' '.join(ids), lang, title))


def check_meanings(rep, ctx):
    entries = defaultdict(list)
    for d in ctx['words']:
        entries[(d['h'], int(d['l']))].append(d)
    for lv, ids in ctx['chapters'].items():
        for did in ids:
            for h in ctx['core'].get(did, []):
                ds = entries.get((h, lv)) or [d for (hh, _), v in entries.items() if hh == h for d in v]
                if not ds:
                    rep.problem('meanings', '%s: core word %s is not in the word list' % (did, h))
                    continue
                for d in ds:
                    miss = [lang for lang in LANGS if not str(d.get(MEANING[lang]) or '').strip()]
                    if miss:
                        rep.problem('meanings', '%s: %s (HSK %s) has no meaning in %s' % (did, h, d['l'], ' '.join(miss)))


def check_art(rep):
    if not os.path.exists(MANIFEST):
        rep.info.append('art: no content/art/manifest.tsv yet')
        return
    rows = [line.rstrip('\n') for line in open(MANIFEST, encoding='utf8') if line.strip() and not line.startswith('#')]
    head = rows[0].split('\t') if rows else []
    col = next((i for i, c in enumerate(head) if 'licen' in c.lower()), None)
    body = rows[1:] if col is not None else rows
    for n, row in enumerate(body, 2 if col is not None else 1):
        cells = row.split('\t')
        lic = (cells[col] if col is not None and col < len(cells) else cells[-1]).strip()
        if not lic or lic == cells[0].strip():
            rep.problem('art', 'manifest.tsv row %d (%s) names no licence' % (n, cells[0]))
    rep.info.append('art: %d pictures in the manifest' % len(body))


def check_secret(rep):
    for path in sorted(glob.glob(os.path.join(CONTENT, '**', '*'), recursive=True)):
        rel = os.path.relpath(path, CONTENT).replace(os.sep, '/')
        if not os.path.isfile(path) or not path.endswith(TEXT_EXT) or rel in SEALED:
            continue
        text = open(path, encoding='utf8').read()
        text = re.sub(r'/\*<seal>\*/.*?/\*</seal>\*/', '', text, flags=re.S)
        hits = [w for w in SECRET if w in text]
        if hits:
            rep.problem('secret', 'content/%s names %s' % (rel, ' '.join(hits)))


# ---------------------------------------------------------------- lenient rules: lessons, stories, the cast

def blocks(path):
    """`## <chapter id>` blocks of `key: value` lines"""
    out, cur = [], None
    for n, line in enumerate(open(path, encoding='utf8'), 1):
        line = line.split('#', 1)[0].rstrip() if not line.startswith('##') else line.rstrip()
        if line.startswith('## '):
            cur = {'id': line[3:].split()[0], 'line': n, 'kv': []}
            out.append(cur)
        elif cur is not None and ':' in line:
            k, _, v = line.partition(':')
            cur['kv'].append((k.strip(), v.strip()))
    return out


def check_chapter_text(rep, ctx, path, kind):
    charset = ctx['charset']
    for b in blocks(path):
        m = re.match(r'h(\d)-\d\d$', b['id'])
        if not m:
            rep.lenient(kind, '%s:%d: %s is no chapter id' % (os.path.basename(path), b['line'], b['id']))
            continue
        lv = int(m.group(1))
        allow = set(' '.join(v for k, v in b['kv'] if k == 'allow').split())
        text = [v for k, v in b['kv'] if k not in ('allow', 'cast', 'scene', 'pat')]
        where = '%s %s' % (os.path.basename(path), b['id'])
        miss = sorted({c for v in text for c in v if HAN.match(c) and c not in charset})
        if miss:
            rep.lenient(kind, '%s: not in the font subset: %s' % (where, ''.join(miss)))
        hi = sorted({w for w in said_words(text, ctx['lex'], ctx['maxlen'], ctx['lv_of'], ctx['names'] | allow)
                     if ctx['lv_of'][w] > lv})
        if hi:
            rep.lenient(kind, '%s: above HSK %d: %s' % (where, lv, ' '.join(hi)))
        for cid in ' '.join(v for k, v in b['kv'] if k == 'cast').split():
            if cid not in ctx['cast_ids']:
                rep.lenient(kind, '%s: %s is not in cast.txt' % (where, cid))
        for pid in [v for k, v in b['kv'] if k == 'pat']:
            did = ctx['did_of'].get(b['id'])
            if did and pid not in ctx['gram'].get(did, []):
                rep.lenient(kind, '%s: pat %s is not one of the chapter\'s points its dialogues use' % (where, pid))


def check_lenient(rep, ctx):
    for path in sorted(glob.glob(os.path.join(CONTENT, 'lesson', '*.txt'))):
        check_chapter_text(rep, ctx, path, 'lesson')
    for path in sorted(glob.glob(os.path.join(CONTENT, 'story', 'h*.txt'))):
        check_chapter_text(rep, ctx, path, 'story')
    if os.path.exists(CAST):
        text = open(CAST, encoding='utf8').read()
        miss = sorted({c for c in text if HAN.match(c) and c not in ctx['charset']})
        if miss:
            rep.lenient('cast', 'cast.txt: not in the font subset: %s (run mobile/tool/make_fonts.py)' % ''.join(miss))


# ---------------------------------------------------------------- main

def context():
    words = vocab()
    lv_of = levels(words)
    lex = set(lv_of)
    chapters = msc.chapter_ids()
    second = msc.talk2()
    with open(msc.DAILY, encoding='utf8') as fh:
        daily = {sc['id']: sc for sc in json.load(fh)}
    core, gram = generated_maps()
    names, cast_ids = cast_names()
    dialogues = []
    did_of = {}
    for lv, ids in chapters.items():
        for k, did in enumerate(ids):
            did_of['h%d-%02d' % (lv, k + 1)] = did
            for sc in msc.dialogues(daily, did, second):
                dialogues.append((lv, did, sc))
    charset = set(open(CHARSET, encoding='utf8').read()) if os.path.exists(CHARSET) else set()
    return {'words': words, 'lv_of': lv_of, 'lex': lex, 'maxlen': max(len(h) for h in lex), 'chapters': chapters,
            'second': second, 'daily': daily, 'core': core, 'gram': gram, 'names': names, 'cast_ids': cast_ids,
            'dialogues': dialogues, 'did_of': did_of, 'charset': charset}


def main(argv):
    strict, update, quiet = '--strict' in argv, '--update-known' in argv, '--quiet' in argv
    rep = Report()
    ctx = context()
    check_level(rep, ctx, update)
    check_pattern(rep, ctx)
    check_titles(rep, ctx)
    check_meanings(rep, ctx)
    check_art(rep)
    check_secret(rep)
    check_lenient(rep, ctx)
    if not quiet:
        for line in rep.info:
            print('  ' + line)
    for rule, msgs in rep.hard.items():
        print('PROBLEM %s (%d)' % (rule, len(msgs)))
        for m in msgs:
            print('  ' + m)
    for rule, msgs in rep.soft.items():
        print('%s %s (%d)' % ('PROBLEM' if strict else 'note', rule, len(msgs)))
        for m in msgs:
            print('  ' + m)
    n = sum(len(v) for v in rep.hard.values()) + (sum(len(v) for v in rep.soft.values()) if strict else 0)
    print('content check: %s' % ('%d problems' % n if n else 'ok'))
    return 1 if n else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
