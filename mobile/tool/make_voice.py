"""Chapter dialogue voices ("versi 2", Kokoro v1.1-zh) for the Play pack `:voice_pack` (docs/bab-hidup.md).

What it makes: one clip per spoken line of every HSK 1–6 chapter dialogue in content/speak/daily_talk.json (ids
h<level>-NN, both dialogues of each chapter; the BCT missions ba-/bb- keep the phone's TTS):
  <talkId>-<turn>-zh.webm      the counterpart's line (turn 0..3; turn 4 = the closing line)
  <talkId>-<turn>-re<k>.webm   the counterpart's answer to the learner's k-th other right answer (a `pick` line in
                               content/lesson/<level>.txt, on the chapter's first dialogue)
  (the learner's own lines, `ex`, are 你's: no clip. The learner hears them by the phone's TTS or their own
  recording; voice-pack-v1 had them in 王丹's voice, voice-pack-v2 drops them.)
A line with a {slot} gets one clip per variant instead: <talkId>-<turn>-<part>-<variant>.webm (variant 0, 1, …,
the order of `vars` in the json, the same index DailySession picks).
Audio: Opus mono 24 kbps in WebM, 24 kHz. Each sentence is spoken on its own (it keeps its own rise and fall), ends
trimmed, 0.32 s between sentences, highpass 70 Hz, loudness −18 LUFS. Never pitch-shifted.

Who speaks: content/story/voices.tsv (talkId | counterpart cast id | learner cast id), made by `--map` from each
dialogue's role with the rules in `role_voice` below (PENDING-JOSH: Josh reviews the mapping). The learner is always
`ni` (你, the person using the app, Josh Dec 2026), who has no voice; a counterpart line must not hold a 你 token
({ME} {TA} {GUO}), since the pack cannot know the learner's name or country.

Usage (repo root):
  python3 mobile/tool/make_voice.py --check          every chapter dialogue line has a mapped voice (no deps)
  python3 mobile/tool/make_voice.py --map            (re)write content/story/voices.tsv from the role rules
  python3 mobile/tool/make_voice.py --zip <out dir>  pack <out dir> as <out dir>/../voice-pack-v3.zip (index.json +
      clips/*.webm, stored): the release asset CI unpacks into the Play pack (mobile/tool/fetch_voice_pack.sh)
  nice -n 19 python3 mobile/tool/make_voice.py --gen --tts <kokoro dir> --asr <zipformer dir> --out <dir>
      [--threads 2] [--only h1-01,h1-02]
      needs sherpa-onnx, numpy, soundfile, pypinyin and ffmpeg (libopus). Resumable: a clip whose text and voice are
      already in <out>/index.json is skipped. Every clip is read back by an offline recogniser; a clip that does not
      read back (syllable error rate above MAX_SER) is made again in other ways and the best take is kept. Writes
      <out>/index.json (per clip: text, voice, ms, bytes, cer) and <out>/voice_index.json (the clip names, shipped
      in the pack so the app knows what exists).
  … --gen --verify   hears every clip again (scores without `ser` first) and re-makes the ones that don't read back
Models (sherpa-onnx GitHub release assets): tts-models/kokoro-multi-lang-v1_1.tar.bz2 and
asr-models/sherpa-onnx-streaming-zipformer-multi-zh-hans-2023-12-12.tar.bz2.
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TALK = os.path.join(ROOT, 'content', 'speak', 'daily_talk.json')
VOICES_TSV = os.path.join(ROOT, 'content', 'story', 'voices.tsv')

# the cast's voices, approved by Josh (11 Dec 2026): Kokoro speaker id and speed
# (speakers 0–2 English, 3–57 female Mandarin, 58–102 male Mandarin)
CAST_VOICE = {
    'wangdan': (76, 0.95),
    'liuxiaolu': (8, 0.95),
    'suhaimi': (85, 1.0),
    'zhengximo': (68, 0.9),
    'aina': (23, 1.0),
    # 你's flatmate (室友): unnamed, the same gender as 你, so every line has a male and a female clip
    # (<name>-m, <name>-f). PENDING-JOSH: the two voices (not one of the cast's).
    'shiyou-m': (60, 1.0),
    'shiyou-f': (40, 1.0),
}
# strangers (a doctor, a clerk, a landlord …) are unnamed roles, never one of the cast: voices.tsv names them
# role:<hanzi>:<m|f> (the hanzi is the name the lesson shows), and they speak with one of these voices, picked by the
# role's hanzi so one role keeps its voice. PENDING-JOSH: Josh hears them (none is a cast voice).
ROLE = re.compile(r'^role:([\u4e00-\u9fff]+):([mf])$')
ROLE_VOICES = {
    'm': [(64, 1.0), (72, 0.95), (94, 1.0)],
    'f': [(14, 1.0), (30, 0.95), (50, 1.0)],
}


def voice_of(who):
    """(Kokoro speaker id, speed) of a cast id, a flatmate clip voice (shiyou-m/-f) or a role speaker"""
    m = ROLE.match(who)
    if m:
        pool = ROLE_VOICES[m.group(2)]
        return pool[sum(map(ord, m.group(1))) % len(pool)]
    return CAST_VOICE[who]


SAME_GENDER = 'shiyou'  # a counterpart heard with 你's gender: voices.tsv names it, the clips get -m / -f
LEARNER = 'ni'          # 你: the learner's own lines get no clip
ME_TOKEN = re.compile(r'\{(ME|TA|GUO)\}')
CHAPTER_TALK = re.compile(r'^h[1-6]-\d\d$')
SLOT = re.compile(r'\{(\w+)\}')
SENTENCE = re.compile(r'[^。！？]+[。！？]?')
PACK = 'voice-pack-v3.zip'  # v3: each dialogue voiced by the person its chapter shows (audit fix); v2 had no 你 clips, re<k> picks
CLOSE_TURN = 4  # the closing line is turn 4 (after the four turns)

SR = 24000             # Kokoro's sample rate; the clips keep it
GAP_S = 0.32           # silence between sentences
TRIM_TH = 0.01         # amplitude under which the ends count as silence
TRIM_HEAD_S = 0.03     # kept before the first sound
TRIM_TAIL_S = 0.08     # kept after the last sound
FADE_S = 0.03
PEAK = 0.89
HIGHPASS_HZ = 70
LUFS = -18
OPUS_KBPS = 24
ASR_SR = 16000
MAX_SER = 0.2          # a clip reads back when at most a fifth of its syllables (pinyin without tones) are heard
                       # wrong; syllables, not characters, so a homophone the recogniser picks (冰/兵) is no error
RETAKE_SPEEDS = (0.92, 1.06)  # factors on the voice's speed for a second and third take

# --- who speaks -------------------------------------------------------------------------------------------------
BOSS = re.compile(r'manager|director|boss|\blead\b|supervisor|landlord|owner|professor|investor|officer|police|'
                  r'interviewer|doctor|mentor|chair|curator|planner|analyst|master|head', re.I)
PEER = re.compile(r'classmate|colleague|coworker|teammate|desk mate|study partner|partner|schoolmate', re.I)
FRIEND = re.compile(r'friend|roommate|buddy|neighbo|acquaintance', re.I)
FEMALE = re.compile(r'\b(she|her|woman|female|girl|lady|mother|mom|aunt)\b', re.I)
MALE = re.compile(r'\b(he|him|man|male|boy|father|dad|uncle)\b', re.I)


def role_voice(role_en, alt):
    """The counterpart's cast voice for a role text (PENDING-JOSH: rules proposed, Josh reviews voices.tsv).
    manager/boss-like → 郑西莫; a friend, neighbour, acquaintance or a classmate/colleague (no woman stated) → 王丹,
    the learner's close friend, so he is heard most; a woman peer → 刘晓露; roommate → 室友 (你's flatmate, same gender as 你); everyone else (staff,
    clerks, service) → 刘晓露 / 艾娜 alternating.
    alt is a running counter for the alternation; returns (cast id, new alt)."""
    if re.search(r'roommate', role_en, re.I):
        return SAME_GENDER, alt
    if PEER.search(role_en) and not BOSS.search(role_en.replace('lead of', '')):
        return ('liuxiaolu' if FEMALE.search(role_en) else 'wangdan'), alt
    if BOSS.search(role_en):
        return 'zhengximo', alt
    if FRIEND.search(role_en):
        return ('liuxiaolu' if FEMALE.search(role_en) else 'wangdan'), alt
    return ('liuxiaolu', 'aina')[alt % 2], alt + 1


def load_talks():
    with open(TALK, encoding='utf-8') as f:
        return [t for t in json.load(f) if CHAPTER_TALK.match(t['id'])]


def chapter_speakers():
    """dialogue id → who speaks its other part in the guided lesson: the chapter block's first cast member after 你
    (content/lesson), the same for both dialogues of a chapter, so the name the lesson shows is the voice heard"""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import make_lesson
    data, _ = make_lesson.build()
    out = {}
    for cid, ds in make_lesson.chapters().items():
        who = make_lesson.block_speaker(data['ch'].get(cid) or {})
        if who:
            for d in ds:
                out[d] = who
    return out


def make_map(talks):
    """the chapter's speaker (chapter_speakers) for its dialogues; the role rules for dialogues in no chapter"""
    rows, alt, spk, kept = [], 0, chapter_speakers(), {k: v[0] for k, v in read_map().items()}
    for t in talks:
        if ROLE.match(kept.get(t['id'], '')):  # a stranger set by hand stays
            who = kept[t['id']]
        elif t['id'] in spk:
            who = spk[t['id']]
        else:
            who, alt = role_voice(t['role']['en'], alt)
        rows.append((t['id'], who, LEARNER, t['role']['en']))
    with open(VOICES_TSV, 'w', encoding='utf-8') as f:
        f.write('# Who speaks each chapter dialogue (made by mobile/tool/make_voice.py --map, then edited by hand).\n'
                '# A chapter dialogue with a friend, classmate, flatmate or the manager is spoken by that cast member; a stranger\n'
                '# (doctor, clerk, landlord …) is an unnamed role, role:<hanzi>:<m|f>, with a voice outside the cast (make_voice\n'
                '# ROLE_VOICES). Dialogues in no chapter follow the role rules. PENDING-JOSH: Josh checks.\n'
                '# talkId | counterpart cast id | learner cast id | role (en, for reading only)\n')
        for r in rows:
            f.write(' | '.join(r) + '\n')
    return len(rows)


def read_map():
    m = {}
    if not os.path.exists(VOICES_TSV):
        return m
    with open(VOICES_TSV, encoding='utf-8') as f:
        for ln in f:
            ln = ln.strip()
            if not ln or ln.startswith('#'):
                continue
            p = [x.strip() for x in ln.split('|')]
            m[p[0]] = (p[1], p[2] if len(p) > 2 else LEARNER)
    return m


_PICKS = None


def picks():
    """{first dialogue id of a chapter: [(turn, k, back zh)]} from content/lesson (make_lesson.build)"""
    global _PICKS
    if _PICKS is None:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import make_lesson
        data, _ = make_lesson.build()
        chs = make_lesson.chapters()
        _PICKS = {}
        for cid, b in data['ch'].items():
            talk = (chs.get(cid) or [None])[0]
            seen = {}
            for p in b.get('pick', []):
                k = seen.get(p['t'], 0)
                seen[p['t']] = k + 1
                if talk and k < 2:
                    _PICKS.setdefault(talk, []).append((p['t'], k, p['back']['zh']))
    return _PICKS


def clips(talks, vmap):
    """[(name, text, cast id)] for every spoken line"""
    out = []
    for t in talks:
        other, learner = vmap[t['id']]
        lines = []
        for i, tu in enumerate(t['turns']):
            lines.append((i, 'zh', tu['zh'], other))
            if learner in CAST_VOICE:          # 你 (ni) has no voice
                lines.append((i, 'ex', tu['ex'], learner))
        lines.append((CLOSE_TURN, 'zh', t['close']['zh'], other))
        # how the other person answers each other right answer the learner can pick in the role-play
        # (content/lesson pick lines; k = the pick's place among its turn's picks, as Lesson.choicesFor numbers them)
        for turn, k, text in picks().get(t['id'], []):
            lines.append((turn, f're{k}', text, other))
        for turn, part, text, who in lines:
            base = f"{t['id']}-{turn}-{part}"
            named = []
            if SLOT.search(text):
                for v, var in enumerate(t.get('vars') or []):
                    filled = SLOT.sub(lambda m, var=var: var.get(m.group(1), {}).get('zh', m.group(0)), text)
                    named.append((f'{base}-{v}', filled))
            else:
                named.append((base, text))
            for name, said in named:
                if who == SAME_GENDER:
                    out += [(f'{name}-{g}', said, f'{who}-{g}') for g in ('m', 'f')]
                else:
                    out.append((name, said, who))
    return out


def check(talks, vmap):
    errs = []
    for t in talks:
        if t['id'] not in vmap:
            errs.append(f"{t['id']}: no voice in voices.tsv")
            continue
        other, learner = vmap[t['id']]
        if learner != LEARNER:
            errs.append(f"{t['id']}: the learner must be '{LEARNER}' (你), not '{learner}'")
        if other not in CAST_VOICE and other != SAME_GENDER and not ROLE.match(other):
            errs.append(f"{t['id']}: unknown cast voice '{other}'")
    for tid in vmap:
        if tid not in {t['id'] for t in talks}:
            errs.append(f'{tid}: in voices.tsv but not a chapter dialogue')
    if not errs:
        for name, text, _ in clips(talks, vmap):
            if ME_TOKEN.search(text):
                errs.append(f'{name}: a 你 token in a voiced line: {text}')
            elif SLOT.search(text):
                errs.append(f'{name}: slot left unfilled: {text}')
            if not re.search(r'[一-鿿]', text):
                errs.append(f'{name}: nothing to say')
    return errs


# --- making the sound ---------------------------------------------------------------------------------------------
def hanzi(s):
    return re.findall(r'[一-鿿]', s)


def cer(ref, hyp):
    return cer_list(hanzi(ref), hanzi(hyp))


def ser(ref, hyp):
    """syllable error rate on toneless pinyin (pypinyin)"""
    from pypinyin import lazy_pinyin
    return cer_list(lazy_pinyin(''.join(hanzi(ref))), lazy_pinyin(''.join(hanzi(hyp))))


def cer_list(a, b):
    if not a:
        return 0.0
    prev = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        cur = [i] + [0] * len(b)
        for j, y in enumerate(b, 1):
            cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x != y))
        prev = cur
    return prev[-1] / len(a)


class Maker:
    def __init__(self, tts_dir, asr_dir, threads):
        import numpy as np
        import sherpa_onnx
        self.np, self.so = np, sherpa_onnx
        k = tts_dir
        self.tts = sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(
            model=sherpa_onnx.OfflineTtsModelConfig(kokoro=sherpa_onnx.OfflineTtsKokoroModelConfig(
                model=f'{k}/model.onnx', voices=f'{k}/voices.bin', tokens=f'{k}/tokens.txt',
                data_dir=f'{k}/espeak-ng-data', dict_dir=f'{k}/dict',
                lexicon=f'{k}/lexicon-us-en.txt,{k}/lexicon-zh.txt'), num_threads=threads),
            rule_fsts=f'{k}/date-zh.fst,{k}/phone-zh.fst,{k}/number-zh.fst', max_num_sentences=1))
        self.asr = None
        if asr_dir:
            a, tag = asr_dir, 'epoch-20-avg-1-chunk-16-left-128'
            self.asr = sherpa_onnx.OnlineRecognizer.from_transducer(
                tokens=f'{a}/tokens.txt', encoder=f'{a}/encoder-{tag}.int8.onnx', decoder=f'{a}/decoder-{tag}.onnx',
                joiner=f'{a}/joiner-{tag}.int8.onnx', num_threads=1, sample_rate=ASR_SR, feature_dim=80,
                decoding_method='modified_beam_search', max_active_paths=6, enable_endpoint_detection=False)

    def _trim(self, x):
        np = self.np
        idx = np.where(np.abs(x) > TRIM_TH)[0]
        if len(idx) == 0:
            return x
        return x[max(0, idx[0] - int(TRIM_HEAD_S * SR)):min(len(x), idx[-1] + int(TRIM_TAIL_S * SR))]

    def say(self, text, sid, speed, whole=False):
        np = self.np
        parts = [text] if whole else [p for p in SENTENCE.findall(text) if p.strip()]
        out = []
        for i, p in enumerate(parts):
            a = self.tts.generate(p, sid=sid, speed=speed)
            out.append(self._trim(np.array(a.samples, dtype=np.float32)))
            if i < len(parts) - 1:
                out.append(np.zeros(int(GAP_S * SR), dtype=np.float32))
        x = np.concatenate(out)
        f = min(int(FADE_S * SR), len(x) // 2)
        x[:f] *= np.linspace(0, 1, f)
        x[-f:] *= np.linspace(1, 0, f)
        return x / max(1e-6, float(np.abs(x).max())) * PEAK

    def encode(self, x, path):
        import soundfile as sf
        with tempfile.NamedTemporaryFile(suffix='.wav') as w:
            sf.write(w.name, x, SR)
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-threads', '1', '-i', w.name, '-af',
                            f'highpass=f={HIGHPASS_HZ},loudnorm=I={LUFS}:TP=-1.5:LRA=11', '-ar', str(SR), '-ac', '1',
                            '-c:a', 'libopus', '-b:a', f'{OPUS_KBPS}k', '-application', 'audio', '-f', 'webm', path],
                           check=True)

    def hear(self, path):
        """the recogniser's reading of the encoded clip (decoded the way a phone would)"""
        np = self.np
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-threads', '1', '-i', path, '-ar', str(ASR_SR), '-ac', '1',
                              '-f', 'f32le', '-'], check=True, capture_output=True).stdout
        x = np.frombuffer(raw, dtype=np.float32)
        x = np.concatenate([np.zeros(ASR_SR // 4, np.float32), x, np.zeros(ASR_SR // 2, np.float32)])
        s = self.asr.create_stream()
        s.accept_waveform(ASR_SR, x)
        s.input_finished()
        while self.asr.is_ready(s):
            self.asr.decode_stream(s)
        r = self.asr.get_result(s)
        return (r if isinstance(r, str) else r.text), len(x) / ASR_SR

    def make(self, name, text, who, out):
        sid, speed = voice_of(who)
        path = os.path.join(out, name + '.webm')
        takes = [(speed, False)] + [(speed * f, False) for f in RETAKE_SPEEDS] + [(speed, True)]
        best = None
        for n, (sp, whole) in enumerate(takes):
            tmp = path + f'.take{n}.webm'
            self.encode(self.say(text, sid, sp, whole), tmp)
            heard, _ = self.hear(tmp) if self.asr else ('', 0)
            e = ser(text, heard) if self.asr else 0.0
            if best is None or e < best[0]:
                if best:
                    os.remove(best[1])
                best = (e, tmp, heard, n)
            else:
                os.remove(tmp)
            if e <= MAX_SER:
                break
        os.replace(best[1], path)
        dur = float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0',
                                    path], capture_output=True, text=True).stdout.strip() or 0)
        return {'text': text, 'voice': who, 'ms': round(dur * 1000), 'bytes': os.path.getsize(path),
                'ser': round(best[0], 3), 'cer': round(cer(text, best[2]), 3), 'heard': best[2], 'take': best[3]}


def generate(args, talks, vmap):
    os.makedirs(args.out, exist_ok=True)
    idx_path = os.path.join(args.out, 'index.json')
    index = json.load(open(idx_path, encoding='utf-8')) if os.path.exists(idx_path) else {}
    todo = clips(talks, vmap)
    if args.only:
        keep = set(args.only.split(','))
        todo = [c for c in todo if '-'.join(c[0].split('-')[:2]) in keep]
    mk = Maker(args.tts, args.asr, args.threads)
    done = 0
    if args.verify:
        for name, text, who in todo:
            old = index.get(name)
            if old and 'ser' not in old and os.path.exists(os.path.join(args.out, name + '.webm')):
                old['heard'], _ = mk.hear(os.path.join(args.out, name + '.webm'))
                old['ser'], old['cer'] = round(ser(text, old['heard']), 3), round(cer(text, old['heard']), 3)
        save_index(args.out, index)
    for name, text, who in todo:
        old = index.get(name)
        if old and old['text'] == text and old['voice'] == who and os.path.exists(os.path.join(args.out, name + '.webm')) \
                and not (args.verify and old.get('ser', 0) > MAX_SER and not old.get('remade')):
            continue
        if old and args.verify:
            index[name] = dict(mk.make(name, text, who, args.out), remade=1)
            done += 1
            continue
        index[name] = mk.make(name, text, who, args.out)
        done += 1
        if done % 20 == 0:
            save_index(args.out, index)
            print(f'{done} made, last {name} ser {index[name]["ser"]}', flush=True)
    save_index(args.out, index)
    report(index)


def save_index(out, index):
    tmp = os.path.join(out, 'index.json.tmp')
    with open(tmp, 'w', encoding='utf-8') as f:
        json.dump(index, f, ensure_ascii=False, indent=0, sort_keys=True)
    os.replace(tmp, os.path.join(out, 'index.json'))
    with open(os.path.join(out, 'voice_index.json'), 'w', encoding='utf-8') as f:
        json.dump({'v': 1, 'clips': sorted(index)}, f, separators=(',', ':'))


def report(index):
    n = len(index)
    if not n:
        return
    total = sum(c['bytes'] for c in index.values())
    retaken = sum(1 for c in index.values() if c.get('take', 0) > 0 or c.get('remade'))
    bad = [k for k, c in index.items() if c.get('ser', 0) > MAX_SER]
    cer_bad = sum(1 for c in index.values() if c['cer'] > MAX_SER)
    ms = sum(c['ms'] for c in index.values())
    print(f'{n} clips, {total / 1e6:.1f} MB, {ms / 3.6e6:.2f} h of speech; first take failed read-back: '
          f'{retaken} ({100 * retaken / n:.1f} %); still failing after retakes (syllables): {len(bad)} '
          f'({100 * len(bad) / n:.1f} %); by characters (homophones count): {cer_bad} ({100 * cer_bad / n:.1f} %)')
    for k in sorted(bad)[:40]:
        print(f'  {k} ser {index[k]["ser"]}: {index[k]["text"]} → {index[k]["heard"]}')


def make_zip(out, talks, vmap):
    """the release asset: only clips of the current lines (a changed line's old clip is left out)"""
    index = json.load(open(os.path.join(out, 'index.json'), encoding='utf-8'))
    want = {n: (t, w) for n, t, w in clips(talks, vmap)}
    names = sorted(n for n, c in index.items() if n in want and (c['text'], c['voice']) == want[n]
                   and os.path.exists(os.path.join(out, n + '.webm')))
    path = os.path.join(os.path.dirname(os.path.abspath(out)), PACK)
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_STORED) as z:
        z.writestr('index.json', json.dumps({'v': 1, 'clips': names}, separators=(',', ':')))
        for n in names:
            z.write(os.path.join(out, n + '.webm'), f'clips/{n}.webm')
    print(f'{path}: {len(names)} of {len(want)} clips, {os.path.getsize(path) / 1e6:.1f} MB')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--check', action='store_true')
    ap.add_argument('--map', action='store_true')
    ap.add_argument('--gen', action='store_true')
    ap.add_argument('--report', help='print the summary of an output folder')
    ap.add_argument('--zip', help='pack an output folder as %s next to it' % PACK)
    ap.add_argument('--tts')
    ap.add_argument('--asr')
    ap.add_argument('--out')
    ap.add_argument('--only')
    ap.add_argument('--verify', action='store_true')
    ap.add_argument('--threads', type=int, default=2)
    args = ap.parse_args()
    talks = load_talks()
    if args.map:
        print(f'voices.tsv: {make_map(talks)} dialogues')
    if args.report:
        report(json.load(open(os.path.join(args.report, 'index.json'), encoding='utf-8')))
        return
    vmap = read_map()
    errs = check(talks, vmap)
    if errs:
        print('\n'.join(errs))
        sys.exit(1)
    if args.zip:
        make_zip(args.zip, talks, vmap)
        return
    if args.check or not args.gen:
        print(f'voices ok: {len(talks)} chapter dialogues, {len(clips(talks, vmap))} clips to make')
        return
    generate(args, talks, vmap)


if __name__ == '__main__':
    main()
