#!/usr/bin/env python3
"""Josh's review results into the repo (v2.1 "Bab Hidup", plan 5.5).

    python3 mobile/tool/apply_review.py review.txt      (or: ... < review.txt)

Run from the repo root. Reads the plain text that the app's hidden review mode exports ("Salin hasil" / "Bagikan";
lib/app/review.dart): a `# huhu-review 1` header, then one line per checked row
`verdict<TAB>kind<TAB>id<TAB>yyyy-mm-dd<TAB>note<TAB>text`. Lines that a chat app wrapped or prefixed are skipped
with a warning. It then

  1. writes content/review/status.tsv (kind, id, status, date, note): one line per row, the newest verdict wins,
     sorted by kind and id; rows already there and not in this export stay;
  2. prints the edits to apply by hand (or by a Claude session) for every `ubah` and `buang` row, with the file
     where that content lives.

It never edits content itself: a fix needs a person (or a session) to read the note and change the right line.
"""
import os
import sys

HEAD = '# huhu-review 1'
STATUS = os.path.join('content', 'review', 'status.tsv')
STATUS_HEAD = 'kind\tid\tstatus\tdate\tnote'
VERDICTS = ('ok', 'ubah', 'buang')
# the export's one-letter kinds and their names in status.tsv (plan 6: kata, contoh, dialog, pola, cerita; PENDING-JOSH:
# `pelajaran` for lesson blocks is a name the plan does not list); a word
# row covers its example too, so `contoh` only comes from a note
KINDS = {'w': 'kata', 'd': 'dialog', 'g': 'pola', 'l': 'pelajaran', 's': 'cerita'}
WHERE = {
    'kata': 'content/vocab.json (h, p, m/em/hm/vm, z/zp, t/et/ht/vt)',
    'dialog': 'content/speak/daily_talk.json, or content/speak/talk2_h*.py for a second dialogue',
    'pola': 'content/grammar/<level>.txt (the point with this `i:`)',
    'pelajaran': 'content/lesson/<level>.txt (the block `## <chapter>`)',
    'cerita': 'content/story/h<level>.txt (the block `## <chapter>`)',
}
CELLS = 6


def clean(s):
    return ' '.join(s.replace('\t', ' ').split())


def parse(text):
    """the export's rows as (status-kind, id, verdict, date, note, text); warnings for lines it could not read"""
    rows, warn = [], []
    seen_head = False
    for n, line in enumerate(text.splitlines(), 1):
        line = line.rstrip('\r')
        if not line.strip():
            continue
        if line.strip() == HEAD:
            seen_head = True
            continue
        cells = line.split('\t')
        if len(cells) < CELLS - 1 or cells[0] not in VERDICTS or cells[1] not in KINDS:
            warn.append(f'line {n} skipped: {line[:60]}')
            continue
        cells += [''] * (CELLS - len(cells))
        verdict, kind, rid, day, note, txt = cells[:CELLS]
        rows.append((KINDS[kind], rid, verdict, day, clean(note), clean(txt)))
    if not seen_head:
        warn.append(f'no "{HEAD}" line: is this the review export?')
    return rows, warn


def read_status(path):
    """status.tsv as {(kind, id): [kind, id, status, date, note]}"""
    out = {}
    if not os.path.exists(path):
        return out
    with open(path, encoding='utf-8') as f:
        for line in f:
            line = line.rstrip('\n')
            if not line or line.startswith('#') or line == STATUS_HEAD:
                continue
            c = (line.split('\t') + [''] * 5)[:5]
            out[(c[0], c[1])] = c
    return out


def write_status(path, table):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(STATUS_HEAD + '\n')
        for k in sorted(table):
            f.write('\t'.join(table[k]) + '\n')


def main(argv):
    if len(argv) > 1 and argv[1] in ('-h', '--help'):
        print(__doc__)
        return 0
    text = open(argv[1], encoding='utf-8').read() if len(argv) > 1 else sys.stdin.read()
    rows, warn = parse(text)
    for w in warn:
        print('warning:', w, file=sys.stderr)
    table = read_status(STATUS)
    for kind, rid, verdict, day, note, _ in rows:
        old = table.get((kind, rid))
        if old is None or day >= old[3]:  # yyyy-mm-dd sorts as text
            table[(kind, rid)] = [kind, rid, verdict, day, note]
    write_status(STATUS, table)

    count = {v: sum(1 for r in rows if r[2] == v) for v in VERDICTS}
    print(f'{STATUS}: {len(table)} rows ({count["ok"]} ok, {count["ubah"]} ubah, {count["buang"]} buang in this export)')
    edits = [r for r in rows if r[2] != 'ok']
    if not edits:
        print('No edits to apply.')
        return 0
    print('\nEdits to apply:')
    for kind, rid, verdict, day, note, txt in sorted(edits):
        print(f'- [{verdict}] {kind} {rid}  ({WHERE[kind]})')
        if txt:
            print(f'    now:  {txt}')
        if note:
            print(f'    note: {note}')
        elif verdict == 'ubah':
            print('    note: (none: ask Josh what to change)')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
