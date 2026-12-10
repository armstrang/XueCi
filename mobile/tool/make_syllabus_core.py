#!/usr/bin/env python3
"""The core words of each syllabus chapter, taken from the chapter's own dialogue.

Every HSK chapter in `lib/app/syllabus.dart` is tied to one scenario of `content/speak/daily_talk.json`
(its `dailyId`). A word of the chapter's level that is actually said in that scenario belongs to that
chapter first, so "Sewa Apartemen" teaches the words its renting dialogue uses (Josh, Dec 2026: the
titles and the words must match).

How: every scenario text (turns, sample answers, keywords, the closing line, the slot values) is cut
with a greedy longest match over the whole word list (levels 1-9, so a long word is never read as its
pieces); a level-N word is counted in each level-N scenario that says it. It goes to the chapter whose
dialogue says it most (ties: the earlier chapter). Words said in half or more of the level's dialogues
(是, 的, 我 …) are left to the engine's other passes: they belong to no one topic.

The dialogues are short (four turns), so a second source follows: a word not said in any dialogue of its
level goes to the chapter whose topic words (`TOPICS`, English stems) its English meaning (`em`) uses most
(ties: the earlier chapter). What neither source places is a general word of the level: the engine
appends it to a chapter as an extra word that the chapter's pillar does not ask for.

Also places each grammar point of the level in the chapter whose sentences use it (`grammar_places`).

Writes `lib/app/syllabus_core.g.dart` (hanzi and grammar point ids, levels 1-6). Run after editing the dialogues, the
word list or the chapters' dailyIds:  python3 mobile/tool/make_syllabus_core.py
"""
import json
import os
import re
import sys
from collections import Counter, defaultdict

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
VOCAB = os.path.join(ROOT, 'content', 'vocab.json')
DAILY = os.path.join(ROOT, 'content', 'speak', 'daily_talk.json')
SYLLABUS = os.path.join(ROOT, 'mobile', 'lib', 'app', 'syllabus.dart')
OUT = os.path.join(ROOT, 'mobile', 'lib', 'app', 'syllabus_core.g.dart')
HAN = re.compile(r'[㐀-鿿]+')
UBIQUITOUS = 0.5  # said in this share of a level's dialogues or more: no topic of its own

# English stems per chapter (dailyId): a word whose English meaning starts a word with one of them belongs to the topic
TOPICS = {
 # HSK 1
 'h1-01': 'name hello goodbye friend meet introduc thank sorry country nationality polite',
 'h1-02': 'eat drink food meal rice noodle tea water coffee milk dish restaurant cup bowl hungry thirsty fruit apple egg dumpling bun',
 'h1-03': 'buy sell money price cheap expensive yuan shop store thing how much number one two three four five six seven eight nine ten hundred thousand',
 'h1-04': 'time day week month year today tomorrow yesterday morning afternoon evening night hour minute clock o\'clock now date monday',
 'h1-05': 'family father mother dad mom son daughter brother sister child husband wife grand work job doctor teacher student worker company',
 'h1-18': 'place where here there left right front back behind near far inside outside next above below middle side toilet exit',
 'h1-19': 'car bus taxi train plane airport station drive ride go come return walk road ticket',
 'h1-07': 'weather rain snow sun cold hot warm wind cloud sleep wake get up wash clothes wear daily',
 'h1-15': 'study learn book read write word character school class lesson homework hobby like music movie sing play film watch listen',
 'h1-09': 'phone call number message contact plan meet wait together invite free busy',
 # HSK 2
 'h2-01': 'road street direction left right straight turn cross light corner taxi driver stop map lost',
 'h2-03': 'train ticket travel trip journey seat luggage suitcase passport tour visit leave depart arriv',
 'h2-04': 'reserv book guest host invite dinner banquet table seat menu dish order serve toast',
 'h2-06': 'cloth shirt pants skirt dress shoe hat size color bargain discount price fit try',
 'h2-12': 'bank money cash card exchange account pay save phone data internet network sim',
 'h2-18': 'health sick ill doctor hospital medicine pharmacy pain hurt fever cough cold body head stomach',
 'h2-09': 'service deliver package send mail haircut barber repair clean wash fix',
 'h2-10': 'sport gym exercis run swim ball football basketball game match win lose weekend tired relax',
 'h2-15': 'library book borrow return movie film cinema show perform dance song story newspaper magazine',
 'h2-17': 'compare than more most experience before already ever once past remember forget change',
 # HSK 3
 'h3-01': 'hotel room check key reception floor elevator lift clean quiet breakfast stay',
 'h3-02': 'doctor hospital medicine pharmacy symptom ill sick pain injection check examin fever treat',
 'h3-03': 'appointment schedule reschedul postpone delay earlier later confirm cancel arrange time',
 'h3-04': 'send package parcel deliver mail post express weight fill form box fragile receiv',
 'h3-05': 'colleague help favor trouble solve office document material boss team report',
 'h3-06': 'repair fix broken screen battery charge electric computer phone machine quality',
 'h3-07': 'birthday gift present cake celebrat congratulat surprise wish choose party',
 'h3-08': 'movie film book story actor role character author plot impression recommend touching',
 'h3-09': 'lose lost forget leave behind wallet bag card find found register claim',
 'h3-10': 'course class enrol register sign up level score grade exam practice improve teacher',
 'h3-13': 'roommate rent share room kitchen bathroom habit clean hygiene split cost apartment',
 'h3-14': 'flight plane airport board delay change ticket seat gate cabin fare',
 'h3-16': 'holiday vacation trip travel plan scenery photo guide book reserv beach mountain',
 'h3-17': 'landlord repair leak air condition noise broken fix worker master house',
 'h3-18': 'size exchange return receipt tag try on stock store clothes shoe',
 'h3-20': 'sleep stay up night early habit health diet food exercis spirit energy keep',
 # HSK 4
 'h4-01': 'return exchange refund quality receipt invoice after-sales damaged defect goods product complaint',
 'h4-02': 'interview job resume experience position salary career apply hire employ advantage skill',
 'h4-03': 'rent apartment lease landlord deposit contract house room furniture neighbo transport',
 'h4-04': 'bank pay payment transfer account card cash digital scan code online money fee',
 'h4-05': 'trip travel plan route sightseeing budget hotel book itinerar destination tour',
 'h4-06': 'flight airport delay cancel board security check luggage baggage compensat gate',
 'h4-07': 'deliver courier package order shipping arrive late lost damage track address',
 'h4-08': 'health healthy lifestyle diet nutrition exercis weight sleep habit fitness',
 'h4-09': 'leave absence permission boss manager request sick reason approve vacation',
 'h4-10': 'study method learn language memoriz review practic grammar vocabulary pronunc',
 'h4-11': 'lease renew rent contract landlord price raise increase negotiat term',
 'h4-12': 'order online wrong mistake send return seller customer service shop',
 'h4-13': 'intern internship interview technology tech program software company skill',
 'h4-14': 'account bank mobile app password balance transfer interest loan card',
 'h4-15': 'stress pressure diet anxious worry tired check-up doctor nutrition mood',
 'h4-16': 'reunion classmate alumni gather party organiz invit contact memory',
 'h4-17': 'leave handover colleague task work responsib replace arrange hand over',
 'h4-18': 'book film novel movie author director plot character review favorite',
 'h4-19': 'student visa permit extend extension document certificate immigration material',
 'h4-20': 'laptop computer spec performance memory screen battery price brand compar weight',
 # HSK 5
 'h5-01': 'project deadline timeline progress schedule risk coordinat deliver phase milestone',
 'h5-02': 'complain complaint escalat service compensat solution efficien manager customer',
 'h5-03': 'culture workplace custom habit respect communicat adapt difference etiquette',
 'h5-04': 'technolog remote online meeting software network device digital tool',
 'h5-05': 'task priorit urgent important assign divide responsib efficien deadline',
 'h5-06': 'online education class teaching face learning school course student teacher',
 'h5-07': 'lease rent negotiat term contract condition landlord deposit price',
 'h5-08': 'community event activit volunteer organiz plan participat neighbo festival',
 'h5-09': 'online shopping store retail shop price delivery product consumer',
 'h5-10': 'balance work life stress rest family leisure overtime health tired',
 'h5-11': 'performance review evaluat annual goal achieve feedback promot salary',
 'h5-12': 'remote office debate commute efficien flexib home colleague',
 'h5-13': 'schedule conflict team meeting coordinat cross department time clash',
 'h5-14': 'saving save risk invest insurance fund interest money financ loss profit',
 'h5-15': 'environment eco volunteer proposal pollution protect project green waste',
 'h5-16': 'technolog career job impact automat artificial skill industr future',
 'h5-17': 'noise complaint renovat neighbo mediat compromis disturb resident',
 'h5-18': 'business plan pitch invest market profit strategy present product',
 'h5-19': 'green office policy energy recycl paper waste environment save',
 'h5-20': 'bilingual education child children language school parent foreign',
 # HSK 6
 'h6-01': 'environment ecolog green carbon emission recycl sustainab pollut nature climate',
 'h6-02': 'market economy econom trend consum inflation cycle growth price demand supply',
 'h6-03': 'mediat conflict disagree team consensus position opinion balance listen',
 'h6-04': 'social media privacy data platform information personal online network',
 'h6-05': 'product strategy long-term plan market user brand competit develop',
 'h6-06': 'smart city traffic mobility transport urban vehicle public future',
 'h6-07': 'heritage tradition culture modern preserv history ancient custom art',
 'h6-08': 'specialist generalist career skill profession expert field knowledge',
 'h6-09': 'tourism tourist sustainab travel scenic local resource visitor',
 'h6-10': 'mental health rest psycholog sleep anxiety emotion relax pressure',
 'h6-11': 'heritage media interview journalist report culture preserv',
 'h6-12': 'crisis public relation reputation media respond apolog statement scandal',
 'h6-13': 'urban green economy panel city industry investment energy',
 'h6-14': 'health data privacy ethic medical patient record consent',
 'h6-15': 'car vehicle restrict traffic downtown congestion parking pollution',
 'h6-16': 'youth creative economy consum trend culture design innovat',
 'h6-17': 'public space renewal renovat park square community design',
 'h6-18': 'reflect life balance meaning value pursu happiness',
 'h6-19': 'research university industry cooperat partner academic innovat technolog',
 'h6-20': 'cross-cultural culture foreign custom adapt identit global',
}


# Chapters whose dialogue and topic stems gave fewer than the word pillar's 12 words get a hand-picked handful of
# the level's words that fit their topic (Claude, Dec 2026). Each must be a word of that level that no dialogue
# placed; the tool stops when one is not.
HAND = {
 'h2-03': '机场 飞 出国 外国',
 'h2-04': '饭馆 红茶 绿茶 奶茶 咖啡 肉 鱼 介绍 准备',
 'h2-06': '白色 红色 绿色 条 手表',
 'h2-12': '万 完 快 告诉 让 事情 花 希望 名',
 'h2-09': '楼 门口 送 坏 快要 一会儿 下来 上来',
 'h2-10': '踢 打',
 'h2-15': '本子 书包 笔 词 意思 有意思 没意思 笑',
 'h2-17': '从小 小时候 个子 那么 这么 那样 这样 经常',
 'h2-18': '眼睛 手 洗手间',
 'h3-03': '迟到 工作日 见面 决定 同意 刻',
 'h3-05': '经理 关系 完成 回答 明白 清楚 怎么办',
 'h3-06': '关机 相机 网站 简单 旧 奇怪 突然 发现',
 'h3-07': '出生 可爱 照相 做客 客人 热情',
 'h3-13': '冰箱 沙发 洗澡 脏 邻居 小区',
 'h3-14': '起飞 出发 外地 地点',
 'h4-01': '合格 后悔 完全 复杂 修理 老是',
 'h4-03': '厨房 厕所 目前',
 'h4-08': '健身房 卫生 活动 生命',
 'h4-09': '假日 节假日 职业 管理 时间表',
 'h4-20': '数量 数字 尤其',
 'h5-01': '程序 环节',
 'h5-04': '操作 高科技 工程师 制作',
 'h5-05': '轻重 事先 先后 充分',
 'h6-04': '多媒体 隐藏 议论 争论 谈论',
 'h6-10': '身心 灰心 心灵',
 'h6-17': '争议 热议 民间 事务',
}


def load_vocab():
    words = []
    with open(VOCAB, encoding='utf8') as fh:
        for line in fh:
            line = line.strip().rstrip(',')
            if not line.startswith('{'):
                continue
            w = json.loads(line)
            words.append((int(w['l']), w['h'], (w.get('em') or '').lower()))
    return words


def chapter_ids():
    """dailyIds of each level's chapters, in chapter order, read from the _hskNSpecs lists."""
    src = open(SYLLABUS, encoding='utf8').read()
    out = {}
    for lv in range(1, 7):
        m = re.search(r'const _hsk%dSpecs = <_HskSpec>\[(.*?)\n\];' % lv, src, re.S) or re.search(
            r'final _hsk%dSpecs = _makeLevelSpecs\(%d, const \[(.*?)\n\]\);' % (lv, lv), src, re.S)
        if not m:
            sys.exit('no _hsk%dSpecs in syllabus.dart' % lv)
        out[lv] = re.findall(r"\(\s*'[^']*',\s*'(h\d-\d\d)'", m.group(1))
    return out


def texts(sc):
    """every Chinese line of a scenario"""
    out = []

    def walk(v):
        if isinstance(v, str):
            out.extend(HAN.findall(v))
        elif isinstance(v, list):
            for x in v:
                walk(x)
        elif isinstance(v, dict):
            for k, x in v.items():
                if k in ('tr', 'exTr', 'hint', 'title', 'role', 'py'):
                    continue  # translations, pinyin and hints are not the dialogue
                walk(x)

    walk(sc.get('turns', []))
    walk(sc.get('close', {}))
    walk(sc.get('vars', []))
    return out


def cut(s, lex, maxlen):
    i, toks = 0, []
    while i < len(s):
        for n in range(min(maxlen, len(s) - i), 0, -1):
            if s[i:i + n] in lex or n == 1:
                toks.append(s[i:i + n])
                i += n
                break
    return toks


def sentences(sc):
    """the dialogue's whole sentences (turns, sample answers, the closing line)"""
    out = []
    for t in sc.get('turns', []):
        out += [t.get('zh', ''), t.get('ex', '')]
    out.append((sc.get('close') or {}).get('zh', ''))
    return [x for x in out if x]


def grammar_places(lv, ids, daily, core, full):
    """Each grammar point of the level goes to the chapter whose dialogue or whose words' example sentences use it, nearest to where the book's order would put it (never more than a third of the level away), so a
    chapter teaches the patterns its own sentences show; a point no chapter uses keeps its place in the book's order.
    Returns dailyId -> point ids, and how many points a chapter's sentences placed."""
    import make_grammar as mg
    pts = mg.parse(os.path.join(mg.DIR, '%d.txt' % lv), lv)
    order = sorted(range(len(pts)), key=lambda i: (pts[i]['t'], i))
    pts = [pts[i] for i in order]
    hz_words = {d['h'] for d in full if len(d['h']) > 1}
    zs = {d['h']: d.get('z', '') for d in full if d['l'] == lv}
    # the chapter's other words as the engine spreads them (from HSK 3: most frequent first, each to the smallest
    # chapter), so their example sentences, which the chapter's cards show, count too
    words = [list(c) for c in core]
    if lv >= 3:
        taken = {h for c in core for h in c}
        rest = sorted((d for d in full if d['l'] == lv and d['h'] not in taken), key=lambda d: -(d.get('f') or 0))
        for d in rest:
            i = min(range(count := len(ids)), key=lambda i: (len(words[i]), i))
            words[i].append(d['h'])
    sents = []
    for i, did in enumerate(ids):
        sents.append(sentences(daily[did]) + [zs[h] for h in words[i] if zs.get(h)])
    n, count = len(pts), len(ids)
    cap = -(-n // count) + 2
    reach = max(2, round(count / 3))
    out = [[] for _ in ids]
    by_use = 0
    used = set()
    for k, p in enumerate(pts):
        pos = min(count - 1, k * count // n)
        longer = mg.inside(p, hz_words)
        uses = [i for i in range(count) if any(mg.fits(p, z, longer) for z in sents[i])]
        best = None
        for i in sorted(uses, key=lambda i: (abs(i - pos), i)):
            if abs(i - pos) <= reach and len(out[i]) < cap:
                best = i
                break
        if best is None:
            best = pos
        else:
            by_use += 1
            used.add(p['id'])
        out[best].append(p['id'])
    # no chapter without a pattern to practise: an empty one takes a book-order point from its nearest neighbour
    for i in range(count):
        while not out[i]:
            donors = sorted((j for j in range(count) if len(out[j]) > 1), key=lambda j: (abs(j - i), -len(out[j])))
            j = donors[0]
            free = [x for x in out[j] if x not in used] or out[j]
            x = free[0] if j > i else free[-1]
            out[j].remove(x)
            out[i].append(x)
    return {did: out[i] for i, did in enumerate(ids)}, by_use, n



def main():
    words = load_vocab()
    lex = {h for _, h, _ in words}
    maxlen = max(len(h) for h in lex)
    level_of = defaultdict(set)
    for l, h, _ in words:
        level_of[h].add(l)
    daily = {sc['id']: sc for sc in json.load(open(DAILY, encoding='utf8'))}
    with open(VOCAB, encoding='utf8') as fh:
        full = [json.loads(x.strip().rstrip(',')) for x in fh if x.strip().startswith('{')]
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    gram = {}
    chapters = chapter_ids()
    result = {}
    report = []
    for lv, ids in chapters.items():
        missing = [i for i in ids if i not in daily]
        if missing:
            sys.exit('dailyIds with no scenario: %s' % missing)
        counts = []  # per chapter: Counter of level-lv words said
        for did in ids:
            c = Counter()
            for line in texts(daily[did]):
                for t in cut(line, lex, maxlen):
                    if lv in level_of.get(t, ()):
                        c[t] += 1
            counts.append(c)
        seen_in = Counter()
        for c in counts:
            seen_in.update(set(c))
        limit = max(2, int(len(ids) * UBIQUITOUS + .999))
        core = [[] for _ in ids]
        for h, n in seen_in.items():
            if n >= limit:
                continue
            best = max(range(len(ids)), key=lambda i: (counts[i][h], -i))
            core[best].append(h)
        said = sum(len(x) for x in core)
        placed = {h for x in core for h in x}
        by_hand = 0
        for i, did in enumerate(ids):
            for h in HAND.get(did, '').split():
                if lv not in level_of.get(h, ()):
                    sys.exit('HAND %s: %s is not an HSK %d word' % (did, h, lv))
                if h in placed:
                    sys.exit('HAND %s: %s already has a chapter' % (did, h))
                core[i].append(h)
                placed.add(h)
                by_hand += 1
        # the third source: the word's English meaning against each chapter's topic stems
        pats = [[re.compile(r'(?<![a-z])' + re.escape(t)) for t in TOPICS[did].split()] for did in ids]
        by_topic = 0
        for l, h, em in words:
            if l != lv or h in placed:
                continue
            em = re.sub(r'\(.*?\)', ' ', em)
            scores = [sum(1 for p in ps if p.search(em)) for ps in pats]
            top = max(scores)
            if top == 0:
                continue
            best = scores.index(top)
            core[best].append(h)
            placed.add(h)
            by_topic += 1
        total = sum(1 for l, _, _ in words if l == lv)
        got = said + by_hand + by_topic
        report.append('HSK %d: %d of %d words have a chapter (dialogue %d, by hand %d, meaning %d) = %d%%; per chapter %s'
                      % (lv, got, total, said, by_hand, by_topic, round(100 * got / total), [len(x) for x in core]))
        for did, ws in zip(ids, core):
            result[did] = sorted(ws)
        places, by_use, npts = grammar_places(lv, ids, daily, core, full)
        gram.update(places)
        report.append('       grammar: %d of %d points placed by the chapter\'s own sentences; per chapter %s'
                      % (by_use, npts, [len(places[d]) for d in ids]))
    lines = [
        '// GENERATED by mobile/tool/make_syllabus_core.py from content/speak/daily_talk.json and content/vocab.json.',
        '// Do not edit by hand: change the dialogues or the chapters, then run the tool again.',
        '// dailyId -> the words of the chapter\'s level that its dialogue says (each word in one chapter only).',
        '',
        'const syllabusDialogCore = <String, List<String>>{',
    ]
    for did in sorted(result):
        ws = ', '.join("'%s'" % h for h in result[did])
        lines.append("  '%s': [%s]," % (did, ws))
    lines.append('};')
    lines.append('')
    lines.append('/// dailyId -> the grammar points (ids) its chapter teaches: the ones its dialogue and core words use first')
    lines.append('const syllabusGrammar = <String, List<String>>{')
    for did in sorted(gram):
        lines.append("  '%s': [%s]," % (did, ', '.join("'%s'" % g for g in gram[did])))
    lines.append('};')
    lines.append('')
    with open(OUT, 'w', encoding='utf8') as fh:
        fh.write('\n'.join(lines))
    print('\n'.join(report))
    print('wrote', os.path.relpath(OUT, ROOT))


if __name__ == '__main__':
    main()
