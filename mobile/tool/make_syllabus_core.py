#!/usr/bin/env python3
"""The core words of each syllabus chapter, taken from the chapter's own dialogue.

Every HSK chapter in `lib/app/syllabus.dart` is tied to one scenario of `content/speak/daily_talk.json`
(its `dailyId`), and from HSK 3 to a second one too (`lib/app/syllabus_talk2.g.dart`, written by
content/speak/talk2.py). A word of the chapter's level that is actually said in its dialogues belongs to that
chapter first, so "Sewa Apartemen" teaches the words its renting dialogues use (Josh, Dec 2026: the
titles and the words must match).

How: every scenario text (turns, sample answers, keywords, the closing line, the slot values) is cut
with a greedy longest match over the whole word list (levels 1-9, so a long word is never read as its
pieces); a level-N word is counted in each level-N scenario that says it. It goes to the chapter whose
dialogue says it most (ties: the earlier chapter). Words said in half or more of the level's dialogues
(是, 的, 我 …) are left to the engine's other passes: they belong to no one topic. A one-hanzi word does not
count where jieba reads it inside one of `PIECES`: 熊 in 熊猫 or 海 in 上海 is a piece of a word the list lacks, not
the word itself, while 张 in 一张 or 尝 in 尝尝 still counts (needs jieba, MIT: pip install jieba).

The dialogues are short (four turns), so a second source follows: a word not said in any dialogue of its
level goes to the chapter whose topic words (`TOPICS`, English stems) its English meaning (`em`) uses most
(ties: the earlier chapter). What neither source places is a general word of the level: the engine
appends it to a chapter as an extra word that the chapter's pillar does not ask for.

Also places each grammar point of the level in a chapter whose own dialogues use it (`grammar_places`, v2.1); a point no
dialogue uses stays in the grammar book only (check_content.py checks the rule).

Writes `lib/app/syllabus_core.g.dart` (hanzi and grammar point ids, levels 1-6, keyed by the chapter's first dailyId).
Run after editing the dialogues, the word list or the chapters' dailyIds:  python3 mobile/tool/make_syllabus_core.py
"""
import json
import os
import re
import sys
import logging
from collections import Counter, defaultdict

try:
    import jieba
except ImportError:
    sys.exit('needs jieba (pip install jieba)')
jieba.setLogLevel(logging.WARNING)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
VOCAB = os.path.join(ROOT, 'content', 'vocab.json')
DAILY = os.path.join(ROOT, 'content', 'speak', 'daily_talk.json')
SYLLABUS = os.path.join(ROOT, 'mobile', 'lib', 'app', 'syllabus.dart')
TALK2 = os.path.join(ROOT, 'mobile', 'lib', 'app', 'syllabus_talk2.g.dart')
OUT = os.path.join(ROOT, 'mobile', 'lib', 'app', 'syllabus_core.g.dart')
HAN = re.compile(r'[㐀-鿿]+')
UBIQUITOUS = 0.5  # said in this share of a level's dialogues or more: no topic of its own

# English stems per chapter (dailyId): a word whose English meaning starts a word with one of them belongs to the topic
TOPICS = {
 # HSK 1
 'h1-01': 'name hello goodbye friend meet introduc thank sorry country nationality polite student teacher school chinese study learn',
 'h1-02': 'eat drink food meal rice noodle tea water coffee milk dish restaurant cup bowl hungry thirsty fruit apple egg dumpling bun',
 'h1-03': 'buy sell money price cheap expensive yuan shop store thing how much number one two three four five six seven eight nine ten hundred thousand',
 'h1-04': 'time day week month year today tomorrow yesterday morning afternoon evening night hour minute clock o\'clock now date monday',
 'h1-05': 'family father mother dad mom son daughter brother sister child husband wife grand work job doctor teacher student worker company',
 'h1-18': 'place where here there left right front back behind near far inside outside next above below middle side toilet exit',
 'h1-19': 'car bus taxi train plane airport station drive ride go come return walk road ticket',
 'h1-07': 'weather rain snow sun cold hot warm wind cloud sleep wake get up wash clothes wear daily',
 'h1-15': 'hobby like music movie sing dance play film watch listen sport ball swim run park weekend read book draw',
 'h1-09': 'phone call number message contact plan meet wait together invite free busy',
 # HSK 2
 'h2-01': 'road street direction left right straight turn cross light corner taxi driver stop map lost',
 'h2-03': 'train ticket travel trip journey seat luggage suitcase passport tour visit leave depart arriv',
 'h2-04': 'reserv book guest host invite dinner banquet table seat menu dish order serve toast',
 'h2-06': 'cloth shirt pants skirt dress shoe hat size color bargain discount price fit try',
 'h2-12': 'bank money cash exchange rate foreign currency count sign passport thousand hundred spend',
 'h2-18': 'health sick ill doctor hospital medicine pharmacy pain hurt fever cough cold body head stomach',
 'h2-09': 'haircut hair barber cut short long wash mirror member card wait',
 'h2-10': 'sport gym exercis run swim ball football basketball game match win lose weekend tired relax',
 'h2-15': 'movie film cinema ticket seat show watch evening dinner funny laugh interesting dance',
 'h2-17': 'lose lost find forget bag phone wallet colour color black table seat cafe coffee',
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
# placed; the tool stops when one is not of that level, and skips one a dialogue already placed.
HAND = {
 'h2-01': '告诉',
 'h2-03': '机场 飞 出国',
 'h2-04': '饭馆 红茶 绿茶 奶茶 咖啡 肉 鱼 介绍 准备',
 'h2-06': '白色 红色 绿色 条 手表',
 'h2-12': '万 花 完 从 外国 帮忙 名 近 最 快',  # 离 is said in h2-01 since v2.1
 'h2-09': '一会儿 快要 动 比 过去 让 正 着',
 'h2-10': '踢 打 经常',
 'h2-15': '意思 有意思 没意思 笑 门口',
 'h2-17': '别 可能 已经 自己 回来 出来 下面 外面',
 'h2-18': '眼睛 手 洗手间',
 'h3-03': '迟到 工作日 见面 决定 同意 刻',
 'h3-05': '经理 关系 完成 回答 明白 清楚 怎么办',
 'h3-06': '关机 相机 网站 简单 旧 奇怪 突然 发现',
 'h3-07': '出生 可爱 照相 做客 客人 热情',
 'h3-13': '冰箱 沙发 洗澡 脏 邻居 小区',
 'h3-02': '住院 牙 放心',
 'h3-04': '公斤 安全 一般 信 重要 邮箱',
 'h3-09': '不见',
 'h3-18': '衬衫 短裤 裙子 上衣 短 胖 瘦 双',
 'h3-14': '起飞 出发 外地 地点 晚点',
 'h4-01': '合格 后悔 完全 复杂 修理 老是',
 'h4-03': '厨房 厕所 目前 窗户',
 'h4-08': '健身房 卫生 活动 生命',
 'h4-07': '味道 辣 盒子',
 'h4-09': '假日 节假日 职业 管理 时间表 家庭 日子 打扰 解释 道歉 暂时',
 'h4-13': '互联网 队',
 'h4-20': '数量 数字 尤其 速度 购买 轻 区别 加快',
 'h5-01': '程序 环节',
 'h5-04': '操作 高科技 工程师 制作',
 'h5-05': '轻重 事先 先后 充分',
 'h5-12': '老板 领导',
 'h5-19': '措施 执行',
 'h5-20': '幼儿园 发音 好奇 词汇',
 'h6-05': '打造 潜力 收益',
 'h6-09': '景观 古迹 观光',
 'h6-04': '多媒体 隐藏 议论 争论 谈论 定位',
 'h6-10': '身心 灰心 心灵 疲劳 减压',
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


def talk2():
    """a chapter's first dailyId -> its second dialogue (HSK 3-6), read from syllabus_talk2.g.dart"""
    if not os.path.exists(TALK2):
        return {}
    return dict(re.findall(r"'(h\d-\d\d)': '(h\d-\d\d)'", open(TALK2, encoding='utf8').read()))


def dialogues(daily, did, second):
    """the chapter's scenarios: its own, then its second dialogue when it has one"""
    return [daily[did]] + ([daily[second[did]]] if did in second else [])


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


# jieba words in which a one-hanzi word of the list is only a piece (names, compounds the list lacks); checked by
# hand against every dialogue, Dec 2026. A host left out (一张, 尝尝, 交给, 退货, 关掉 …) keeps the word as said.
PIECES = set('''
一言为定 北京 越南 双人房 朝向 会议室 室友 楼层 差价 打包带 收件人 上海 云海 掉电 纸质 草莓 早睡早起 宫保鸡
云南 主修 反光 采光 全职 全额 周全 内胆 取证 台词 派上用场 绑定 舒心 省心 提神 六位数 整句 完好无损 一步到位 熊猫
实习生 居留 破损 明细 两者 转运 轻薄 重逢 事假 病假 登机牌 下期
盈亏 亲子 远亲不如近邻 替代 保底 一刀切 初稿 凝聚力 判断力 有创造力 可视化 差异化 书单 背单词 原价 不谋而合 团购
安顿 宽带 弯路 分批 投影 架构 浅层 硬性 优先级 降级 联调 贴心 配对 闲钱 无需 静音
豁免 公交 加密 局外人 人满为患 商户 折中 纹样 专款专用 心率 有理有据 复盘 盘点 云端 上线 离线 负罪感 中肯 误以为
银发 古镇 限流
'''.split())


def topic_re(stem, ems):
    """a topic stem as a pattern: a whole English word (car, cars; not care, card) when the meanings use it as one,
    else the start of a word (compar → compare, comparison; responsib → responsible)"""
    if re.search(r'(?<![a-z])' + re.escape(stem) + r'(?![a-z])', ems):
        return re.compile(r'(?<![a-z])' + re.escape(stem) + r'(?:s|es)?(?![a-z])')
    return re.compile(r'(?<![a-z])' + re.escape(stem))


# words whose English meaning shares a topic word only by chance (茶叶 "tea leaves" is no leave from work); checked
# by hand against every chapter's list, Dec 2026. They stay general words of their level.
NOT_TOPIC = set('''
看病 中学 上学 睡 起床 已经 最 比 过去 上网
检票 遍 受到 休假 请假 离开 当然 开机 根据
感受 报考 换乘 牌 网友 零花钱 入住 查看 收拾 网址 顺序 寒假 暑假 留 留下 茶叶 法 举 抬头 提出 期末 售票员
出现 大约 样子 约 约会 对方 剩 考虑 院长 性格 演出 观众 表现 专门
发表 门诊 时差 海关 久远 朝 面临 中期 存放 病情 状况 状态 事件 保质期 制订 命 强调 促销 促进 增进 推广 提倡
住址 处 邮局 古代 近代 现代 长久 首次 救 青 出席 在场 当前 赠 论文 试卷
电源 余额 动听 定位 方位 部位 农产品 制品 发育 竞赛 赛事 公 公安 定制 出场 场地 田 田径 人事 太空 实惠 救命 改编
'''.split())


# one-hanzi words a dialogue says only inside a newer word that jieba does not know either (宽基 index funds, 手冲
# coffee, 破局, 织染, 端侧, 服众, 内卷, 网红): dailyId -> those words, not counted for that dialogue
NOT_SAID = {
 'h5-14': '宽', 'h5-18': '冲', 'h6-08': '局', 'h6-11': '染', 'h6-14': '侧 端', 'h6-15': '服', 'h6-16': '网',
 'h6-18': '卷',
}

# words the longest match finds across jieba's boundaries that are still said (jieba cuts 将|近三成, 真实感|人)
SAID_ANYWAY = {'将近', '感人', '拍照'}


def cut_said(s, lex, maxlen):
    """the longest-match cut of [cut] without what the dialogue does not say: a one-hanzi word that jieba reads
    inside one of `PIECES`, and a longer word that straddles jieba's words (有时 in 有时间, 天上 in 天天上)"""
    host, ends, i = {}, {0}, 0
    for w in jieba.cut(s, HMM=False):
        for k in range(len(w)):
            host[i + k] = w
        i += len(w)
        ends.add(i)
    out, i = [], 0
    for t in cut(s, lex, maxlen):
        j = i + len(t)
        if len(t) == 1:
            keep = host.get(i) not in PIECES
        else:
            keep = t in SAID_ANYWAY or not (any(k in ends for k in range(i + 1, j)) and (i not in ends or j not in ends))
        if keep:
            out.append(t)
        i = j
    return out


def sentences(sc):
    """the dialogue's whole sentences (turns, sample answers, the closing line)"""
    out = []
    for t in sc.get('turns', []):
        out += [t.get('zh', ''), t.get('ex', '')]
    out.append((sc.get('close') or {}).get('zh', ''))
    return [x for x in out if x]


def example_text(p):
    """a grammar point's own example sentences as plain text (slot tags and the @ markers taken out)"""
    parts = [o[0] for o in p.get('own', [])]
    for e in p.get('e', []):
        line = e[0] if isinstance(e, (list, tuple)) else e
        parts.append(re.sub(r'@\w+|\[\d+\s*|\]|\s+', '', line.split('|')[0]))
    return ''.join(parts)


def place(pts, sents, core, inside, hz_words):
    """Puts each point (in the book's learning order) in the chapter whose sentences use it, nearest to where the order
    would put it (never more than a third of the chapters away, at most an even share + 2 each); else in the chapter
    whose core words its own examples use; else where the order puts it. Every chapter gets at least one.
    Returns the point ids per chapter and how many were placed by use and by topic."""
    import make_grammar as mg
    fits = mg.fits
    n, count = len(pts), len(sents)
    cap = -(-n // count) + 2
    reach = max(2, round(count / 3))
    out = [[] for _ in range(count)]
    by_use = by_theme = 0
    used = set()
    for k, p in enumerate(pts):
        pos = min(count - 1, k * count // n)
        longer = inside(p, hz_words)
        uses = [i for i in range(count) if any(fits(p, z, longer) for z in sents[i])]
        best = None
        for i in sorted(uses, key=lambda i: (abs(i - pos), i)):
            if abs(i - pos) <= reach and len(out[i]) < cap:
                best = i
                break
        if best is None:
            # the second source: the point's own example sentences use the chapter's topic words (two hanzi or more),
            # so practising it there shows sentences about the chapter's scene
            ex = example_text(p)
            theme = [(sum(1 for h in core[i] if len(h) > 1 and h in ex), i) for i in range(count)]
            for hits, i in sorted(theme, key=lambda t: (-t[0], abs(t[1] - pos), t[1])):
                if hits and abs(i - pos) <= reach and len(out[i]) < cap:
                    best = i
                    by_theme += 1
                    used.add(p['id'])
                    break
        else:
            by_use += 1
            used.add(p['id'])
        if best is None:
            best = pos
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
    return out, by_use, by_theme


def place_said(pts, sents, inside, hz_words, pinned=None):
    """The HSK chapters' rule (v2.1, Josh's content review: "pola bab wajib muncul di salah satu dari dua dialog"):
    a point goes only to a chapter whose own dialogues ([sents]: turns, model answers, the closing line) use it,
    every chapter first gets one (a matching), then each other point goes to the chapter nearest to where the book's
    order would put it (within a third of the level, at most an even share + 2 each). A point no dialogue of the level
    uses (and a read-only point, which no sentence can show) goes to no chapter: it stays in the grammar book.
    [pinned] (chapter index -> point id) seats a point first in the chapter whose guided lesson teaches it (its
    `pat:` line), when that chapter's dialogues use it, so the 法 step's own prompts and the chapter map agree.
    Returns the point ids per chapter (book order) and the ids no chapter takes."""
    import make_grammar as mg
    count = len(sents)
    uses = []
    for p in pts:
        longer = inside(p, hz_words)
        uses.append([i for i in range(count) if any(mg.fits(p, z, longer) for z in sents[i])])
    n = len(pts)
    pos = [min(count - 1, k * count // n) for k in range(n)]
    # first one point for every chapter (a matching: chapters whose dialogues use few points choose first, each
    # takes the usable point nearest to its place in the book's order, taking it over from another chapter only
    # when that one can find another)
    owner = {}
    held = set()
    kof = {p['id']: k for k, p in enumerate(pts)}
    for i, pid in sorted((pinned or {}).items()):
        k = kof.get(pid)
        if k is not None and k not in owner and i in uses[k]:
            owner[k] = i
            held.add(k)

    def seat(i, seen):
        for k in sorted((k for k in range(n) if i in uses[k]), key=lambda k: (abs(pos[k] - i), k)):
            if k in seen:
                continue
            seen.add(k)
            if k not in owner or seat(owner[k], seen):
                owner[k] = i
                return True
        return False

    have = set(owner.values())
    for i in sorted(range(count), key=lambda i: (sum(1 for u in uses if i in u), i)):
        if i not in have:
            seat(i, set(held))
    out = [[] for _ in range(count)]
    for k, i in owner.items():
        out[i].append(pts[k]['id'])
    # then the rest, each in the chapter nearest to the book's order that uses it
    cap = -(-sum(1 for u in uses if u) // count) + 2
    reach = max(2, round(count / 3))
    free = []
    for k, (p, u) in enumerate(zip(pts, uses)):
        if k in owner:
            continue
        if not u:
            free.append(p['id'])
            continue
        best = min(u, key=lambda i: (abs(i - pos[k]) > reach, len(out[i]) >= cap, abs(i - pos[k]), i))
        out[best].append(p['id'])
    order = {p['id']: k for k, p in enumerate(pts)}
    return [sorted(x, key=order.get) for x in out], free


def grammar_places(lv, ids, daily, full, second):
    """Each grammar point of the level goes to a chapter whose own dialogues use it ([place_said]), so a chapter
    teaches the patterns its story shows. Returns dailyId -> point ids, the ids no chapter takes, and the level's
    number of points."""
    import make_grammar as mg
    pts = mg.parse(os.path.join(mg.DIR, '%d.txt' % lv), lv)
    order = sorted(range(len(pts)), key=lambda i: (pts[i]['t'], i))
    pts = [pts[i] for i in order]
    hz_words = {d['h'] for d in full if len(d['h']) > 1}
    sents = [[z for sc in dialogues(daily, did, second) for z in sentences(sc)] for did in ids]
    out, free = place_said(pts, sents, mg.inside, hz_words, lesson_pins(lv))
    return {did: out[i] for i, did in enumerate(ids)}, free, len(pts)


def lesson_pins(lv):
    """The guided lessons' `pat:` lines of the level (content/lesson/N.txt): chapter index (h3-01 = 0) -> point id."""
    path = os.path.join(ROOT, 'content', 'lesson', '%d.txt' % lv)
    pins, cur = {}, None
    if not os.path.exists(path):
        return pins
    for line in open(path, encoding='utf8'):
        m = re.match(r'## h(\d)-(\d+)', line)
        if m:
            cur = int(m.group(2)) - 1 if int(m.group(1)) == lv else None
        elif cur is not None and line.startswith('pat:') and cur not in pins:
            pins[cur] = line[4:].strip()
    return pins


def bct_core(daily, lex, maxlen):
    """Each BCT module's mission dialogue (ba-01 … bb-08), cut by longest match over the HSK and BCT words, keeps the
    words of its own book it says (two hanzi or more: 很, 在, 吧 teach nothing about a module), each in the first module
    that says it; words said in half the book's dialogues or more (谢谢, 可以 …) are left out too."""
    with open(os.path.join(ROOT, 'content', 'bct', 'words.json'), encoding='utf8') as fh:
        bw = json.load(fh)
    out = {}
    for book in 'ab':
        mine = {w['h'] for w in bw if w['b'] == book}
        vocab = lex | mine
        ml = max(maxlen, max(len(h) for h in mine))
        ids = sorted(i for i, sc in daily.items() if sc.get('bct') and i[1] == book)
        said = {}
        for i in ids:
            ws = []
            for line in texts(daily[i]):
                for t in cut(line, vocab, ml):
                    if t in mine and len(t) > 1 and t not in ws:
                        ws.append(t)
            said[i] = ws
        common = Counter(h for ws in said.values() for h in ws)
        taken = set()
        for i in ids:
            out[i] = [h for h in said[i] if common[h] < len(ids) / 2 and h not in taken]
            taken.update(out[i])
    return out


def bct_grammar(daily, bct, full):
    """The BCT book's points (BCT A = the grammar files' `v: bct A`, B = `bct B`), in the app's learning order (stage,
    then file order 1-6, x), each placed in the module whose business dialogue or core words' example sentences use it,
    with the same rules as the HSK chapters ([place]). Returns module id -> point ids, and the counts per book."""
    import make_grammar as mg
    with open(os.path.join(ROOT, 'content', 'bct', 'words.json'), encoding='utf8') as fh:
        bw = json.load(fh)
    zs = {w['h']: w.get('z', '') for w in bw}
    hz_words = {d['h'] for d in full if len(d['h']) > 1} | {w['h'] for w in bw if len(w['h']) > 1}
    allp = []
    for level in [*range(1, 7), 0]:
        path = os.path.join(mg.DIR, f'{level}.txt' if level else 'x.txt')
        if os.path.exists(path):
            allp += mg.parse(path, level)
    out, counts = {}, {}
    for book, lv in (('a', 1), ('b', 2)):
        pts = [p for p in allp if (p.get('v') or {}).get('bct') == lv]
        order = sorted(range(len(pts)), key=lambda i: (pts[i]['t'], i))
        pts = [pts[i] for i in order]
        ids = sorted(i for i, sc in daily.items() if sc.get('bct') and i[1] == book)
        core = [bct[i] for i in ids]
        sents = [sentences(daily[i]) + [zs[h] for h in bct[i] if zs.get(h)] for i in ids]
        got, by_use, by_theme = place(pts, sents, core, mg.inside, hz_words)
        out.update({i: got[k] for k, i in enumerate(ids)})
        counts[book] = (by_use, by_theme, len(pts), [len(x) for x in got])
    return out, counts


def main():
    words = load_vocab()
    lex = {h for _, h, _ in words}
    maxlen = max(len(h) for h in lex)
    level_of = defaultdict(set)
    for l, h, _ in words:
        level_of[h].add(l)
    daily = {sc['id']: sc for sc in json.load(open(DAILY, encoding='utf8'))}
    ems = ' '.join(em for _, _, em in words)
    with open(VOCAB, encoding='utf8') as fh:
        full = [json.loads(x.strip().rstrip(',')) for x in fh if x.strip().startswith('{')]
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    gram = {}
    chapters = chapter_ids()
    second = talk2()
    result = {}
    report = []
    empty = []  # chapters whose dialogues use no grammar point of their level
    for lv, ids in chapters.items():
        missing = [i for i in ids if i not in daily] + [second[i] for i in ids if i in second and second[i] not in daily]
        if missing:
            sys.exit('dailyIds with no scenario: %s' % missing)
        counts = []  # per chapter: Counter of level-lv words said
        for did in ids:
            c = Counter()
            skip = set(NOT_SAID.get(did, '').split())
            for line in (x for sc in dialogues(daily, did, second) for x in texts(sc)):
                for t in cut_said(line, lex, maxlen):
                    if lv in level_of.get(t, ()) and t not in skip:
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
                    continue  # a dialogue already placed it (in this chapter or another)
                core[i].append(h)
                placed.add(h)
                by_hand += 1
        # the third source: the word's English meaning against each chapter's topic stems
        pats = [[topic_re(t, ems) for t in TOPICS[did].split()] for did in ids]
        by_topic = 0
        for l, h, em in words:
            if l != lv or h in placed or h in NOT_TOPIC:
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
        places, free, npts = grammar_places(lv, ids, daily, full, second)
        gram.update(places)
        report.append('       grammar: %d of %d points used by a chapter\'s own dialogues; per chapter %s; %d stay in the '
                      'grammar book only' % (npts - len(free), npts, [len(places[d]) for d in ids], len(free)))
        empty += [d for d in ids if not places[d]]
    if empty:
        print('\n'.join(report))
        sys.exit('chapters whose dialogues use no grammar point of their level (give one a line that does): %s' % empty)
    bct = bct_core(daily, lex, maxlen)
    report.append('BCT: words of the book its business dialogue says, per module %s'
                  % ', '.join('%s %d' % (m, len(bct[m])) for m in sorted(bct)))
    bgram, bcounts = bct_grammar(daily, bct, full)
    for book, (by_use, by_theme, npts, per) in bcounts.items():
        report.append('BCT %s grammar: %d of %d points placed by the module\'s own sentences, %d more by examples '
                      'about its words; per module %s' % (book.upper(), by_use, npts, by_theme, per))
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
    lines.append('/// BCT module id -> the words of its book that the module\'s business dialogue says (the word pillar asks for')
    lines.append('/// these first; content/speak/bct_missions.py)')
    lines.append('const syllabusBctCore = <String, List<String>>{')
    for mid in sorted(bct):
        lines.append("  '%s': [%s]," % (mid, ', '.join("'%s'" % h for h in bct[mid])))
    lines.append('};')
    lines.append('')
    lines.append('/// BCT module id -> the BCT grammar points (ids) it teaches: the ones its dialogue and core words use first')
    lines.append('const syllabusBctGrammar = <String, List<String>>{')
    for mid in sorted(bgram):
        lines.append("  '%s': [%s]," % (mid, ', '.join("'%s'" % g for g in bgram[mid])))
    lines.append('};')
    lines.append('')
    with open(OUT, 'w', encoding='utf8') as fh:
        fh.write('\n'.join(lines))
    print('\n'.join(report))
    print('wrote', os.path.relpath(OUT, ROOT))


if __name__ == '__main__':
    main()
