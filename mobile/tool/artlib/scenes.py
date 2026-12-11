"""One scene per chapter (96): a place template, the chapter's cast in a pose, and the chapter's things.

The things come from the chapter's `spot:` lines in content/lesson/<level>.txt when there are any (word at x, y as
0..1 of the scene); otherwise the default things below go into the place's free slots, and make_art.py writes their
points to content/art/scene_spots.tsv so a lesson can tap them."""

from .cast import person
from .ink import tr, rect, circ, GREY, WHITE
from .places import PLACES, SW, SH
from .wordbase import W

# chapter id: place, cast ("key:arm:mood", first = the learner's role), default things (word pictures)
# PENDING-JOSH: the cast per chapter follows the proposed roles in docs/bab-hidup.md. 你's flatmate (室友) has
# 你's gender, so a scene never draws them: in a flat chapter the flatmate stays out of the picture.
CHAPTERS = {
    "h1-01": ("classroom", "wangdan:wave:happy aina:wave:smile liuxiaolu:down:smile", "书 本子"),
    "h1-02": ("restaurant", "wangdan:point:talk waiter:hold:smile suhaimi:down:happy", "茶 饺子 包子"),
    "h1-03": ("shop", "aina:point:talk clerk:wave:smile", "苹果 香蕉 钱"),
    "h1-04": ("home", "suhaimi:point:talk wangdan:down:worry", "手机 本子"),
    "h1-05": ("home", "aina:hold:happy wangdan:down:smile", "照片"),
    "h1-06": ("street", "wangdan:point:talk man:point:smile", "医院 书店"),
    "h1-07": ("street", "liuxiaolu:down:smile wangdan:wave:happy", "出租车 公交车"),
    "h1-08": ("street", "aina:down:worry suhaimi:down:smile", "伞 雨"),
    "h1-09": ("park", "suhaimi:wave:happy wangdan:down:laugh", "篮球 书"),
    "h1-10": ("home", "wangdan:phone:talk", "手机 电话"),
    "h2-01": ("street", "wangdan:point:talk liuxiaolu:point:smile", "出租车 地图"),
    "h2-02": ("station", "aina:point:talk clerk:down:smile wangdan:down:smile", "箱子 票"),
    "h2-03": ("restaurant", "suhaimi:wave:happy liuxiaolu:down:smile wangdan:down:smile", "蛋糕 茶"),
    "h2-04": ("clothes_shop", "aina:point:talk clerk:hold:smile", "裤子 鞋"),
    "h2-05": ("bank", "wangdan:point:talk clerk:down:smile", "钱 卡"),
    "h2-06": ("pharmacy", "suhaimi:down:worry clerk:hold:smile", "药 水"),
    "h2-07": ("barber", "wangdan:down:smile man:point:talk", "椅子"),
    "h2-08": ("gym", "suhaimi:cheer:happy wangdan:down:smile", "篮球 足球"),
    "h2-09": ("cinema", "liuxiaolu:down:laugh wangdan:down:happy", "电影 饮料"),
    "h2-10": ("cafe", "aina:down:worry waiter:point:talk", "咖啡 包"),
    "h3-01": ("hotel", "wangdan:point:talk clerk:hold:smile", "钥匙 箱子"),
    "h3-02": ("hospital", "wangdan:down:worry doctor:point:talk", "药 水"),
    "h3-03": ("office", "liuxiaolu:phone:talk", "手机 笔记"),
    "h3-04": ("post_office", "aina:hold:talk clerk:down:smile", "箱子 信"),
    "h3-05": ("office", "wangdan:desk:worry liuxiaolu:point:talk", "电脑 纸"),
    "h3-06": ("repair", "suhaimi:point:worry man:desk:smile", "手机 电脑"),
    "h3-07": ("home", "aina:cheer:happy liuxiaolu:hold:happy wangdan:wave:laugh", "蛋糕 礼物"),
    "h3-08": ("cafe", "liuxiaolu:point:talk wangdan:down:smile", "书 电影"),
    "h3-09": ("station", "aina:point:worry clerk:down:smile", "包 手机"),
    "h3-10": ("classroom", "wangdan:point:talk teacher:hold:smile", "课本 笔"),
    "h3-11": ("home", "", "床 钥匙"),
    "h3-12": ("airport", "wangdan:point:worry clerk:down:talk", "手机 机票"),
    "h3-13": ("home", "liuxiaolu:point:talk aina:down:happy wangdan:down:smile", "地图 照片"),
    "h3-14": ("home", "man:hold:smile", "空调 水"),
    "h3-15": ("clothes_shop", "liuxiaolu:hold:talk clerk:down:smile", "衣服 裙子"),
    "h3-16": ("bedroom", "wangdan:down:sleep", "钟 牛奶"),
    "h4-01": ("shop", "aina:point:worry clerk:down:talk", "箱子 手机"),
    "h4-02": ("office", "wangdan:desk:worry zhengximo:point:talk", "纸 笔"),
    "h4-03": ("home", "wangdan:point:talk man:wave:smile", "钥匙 窗户"),
    "h4-04": ("bank", "liuxiaolu:phone:talk clerk:down:smile", "手机 卡"),
    "h4-05": ("home", "suhaimi:point:happy wangdan:down:smile", "地图 箱子"),
    "h4-06": ("airport", "wangdan:down:worry aina:phone:talk", "钟 箱子"),
    "h4-07": ("corridor", "suhaimi:phone:worry man:hold:smile", "包 手机"),
    "h4-08": ("park", "aina:cheer:happy suhaimi:down:smile", "水果 水"),
    "h4-09": ("office", "wangdan:point:talk zhengximo:desk:smile", "纸 钟"),
    "h4-10": ("library", "liuxiaolu:point:talk aina:desk:smile", "书 词典"),
    "h4-11": ("home", "wangdan:point:talk man:down:smile", "纸 钥匙"),
    "h4-12": ("home", "aina:hold:worry", "箱子 电脑"),
    "h4-13": ("office", "wangdan:desk:smile zhengximo:point:talk", "电脑 笔记本"),
    "h4-14": ("bank", "suhaimi:phone:talk clerk:down:smile", "手机 卡"),
    "h4-15": ("hospital", "wangdan:down:worry doctor:point:talk", "水果 药"),
    "h4-16": ("restaurant", "liuxiaolu:cheer:happy suhaimi:wave:laugh aina:down:happy", "菜 茶"),
    "h4-17": ("office", "liuxiaolu:point:talk wangdan:desk:smile", "纸 电脑"),
    "h4-18": ("cafe", "aina:point:talk wangdan:down:smile", "书 电影"),
    "h4-19": ("post_office", "aina:point:talk clerk:down:smile", "护照 照片"),
    "h4-20": ("shop", "suhaimi:point:talk clerk:hold:smile", "电脑 笔记本"),
    "h5-01": ("meeting", "zhengximo:point:talk wangdan:down:smile liuxiaolu:down:smile", "笔记本 钟"),
    "h5-02": ("office", "wangdan:phone:worry", "电话 电脑"),
    "h5-03": ("office", "liuxiaolu:point:talk aina:desk:smile", "茶 电脑"),
    "h5-04": ("home", "wangdan:desk:talk", "电脑 咖啡"),
    "h5-05": ("meeting", "liuxiaolu:point:talk wangdan:down:smile zhengximo:down:smile", "笔记本 纸"),
    "h5-06": ("classroom", "aina:point:talk teacher:down:smile", "电脑 课本"),
    "h5-07": ("home", "wangdan:point:talk woman:down:smile", "钥匙 纸"),
    "h5-08": ("park", "liuxiaolu:wave:happy suhaimi:point:talk aina:down:happy", "花 饮料"),
    "h5-09": ("shop", "wangdan:phone:talk", "手机 包"),
    "h5-10": ("park", "wangdan:down:smile suhaimi:cheer:happy", "自行车 水"),
    "h5-11": ("meeting", "zhengximo:point:talk wangdan:down:worry", "纸 笔记本"),
    "h5-12": ("meeting", "liuxiaolu:point:talk wangdan:point:talk aina:down:smile", "电脑 咖啡"),
    "h5-13": ("meeting", "wangdan:point:worry man:point:talk liuxiaolu:down:smile", "钟 电话"),
    "h5-14": ("bank", "suhaimi:point:talk clerk:down:smile", "钱 卡"),
    "h5-15": ("park", "aina:point:talk liuxiaolu:hold:happy", "树 花"),
    "h5-16": ("office", "wangdan:desk:smile liuxiaolu:point:talk", "电脑 手机"),
    "h5-17": ("corridor", "wangdan:point:talk man:down:worry woman:down:smile", "音乐 门"),
    "h5-18": ("stage", "wangdan:point:talk zhengximo:down:smile", "电脑 钱"),
    "h5-19": ("office", "liuxiaolu:point:talk wangdan:down:smile", "瓶子 杯子"),
    "h5-20": ("classroom", "aina:point:talk kid:wave:happy", "书 课本"),
    "h6-01": ("green_city", "wangdan:point:talk liuxiaolu:down:smile", "自行车 树"),
    "h6-02": ("meeting", "zhengximo:point:talk wangdan:down:smile", "钱 报纸"),
    "h6-03": ("meeting", "wangdan:point:talk man:down:worry liuxiaolu:down:smile", "茶 纸"),
    "h6-04": ("home", "aina:phone:worry suhaimi:point:talk", "手机 电脑"),
    "h6-05": ("meeting", "wangdan:point:talk zhengximo:down:smile liuxiaolu:down:smile", "地图 笔记本"),
    "h6-06": ("street", "liuxiaolu:point:talk wangdan:down:smile", "公交车 自行车"),
    "h6-07": ("heritage", "aina:point:talk elder:down:smile wangdan:down:smile", "照相机 地图"),
    "h6-08": ("stage", "liuxiaolu:point:talk wangdan:down:smile", "书 电脑"),
    "h6-09": ("heritage", "suhaimi:hold:talk aina:point:smile", "照相机 箱子"),
    "h6-10": ("park", "wangdan:down:smile liuxiaolu:down:smile", "茶 树"),
    "h6-11": ("studio", "aina:point:talk elder:down:smile", "照相机 书"),
    "h6-12": ("meeting", "zhengximo:phone:worry wangdan:point:talk", "电话 报纸"),
    "h6-13": ("stage", "wangdan:point:talk liuxiaolu:down:smile", "树 自行车"),
    "h6-14": ("hospital", "liuxiaolu:point:talk doctor:down:smile", "电脑 药"),
    "h6-15": ("street", "wangdan:point:talk man:down:worry", "汽车 公交车"),
    "h6-16": ("studio", "suhaimi:point:talk aina:down:happy", "画 照相机"),
    "h6-17": ("park", "liuxiaolu:point:talk elder:down:smile kid:wave:happy", "树 椅子"),
    "h6-18": ("park", "wangdan:down:smile", "茶 书"),
    "h6-19": ("lab", "wangdan:point:talk liuxiaolu:desk:smile", "电脑 书"),
    "h6-20": ("airport", "aina:wave:happy wangdan:wave:happy suhaimi:down:smile", "护照 箱子"),
}

PERSON_S = .94
STAFF = ("clerk", "waiter", "doctor")
THING_S = 46


def thing(word, x, y, size=THING_S):
    """a word picture placed in a scene, centred at x, y"""
    return tr(tr(W[word](), -50, -50), x, y, size / 100)


def compose(cid, spots=None):
    """the scene's SVG body and the points of its things [(word, x, y as 0..1)] and people [(castId, x, y)]"""
    place_id, cast_s, things = CHAPTERS[cid]
    pl = PLACES[place_id]()
    out = [pl.back]
    people = [c.split(":") for c in cast_s.split()]
    n = len(people)
    xs = list(pl.stand)
    if n == 1:
        xs = [xs[len(xs) // 2]]
    elif n == 2 and len(xs) > 2:  # two people: the outer places, the middle stays free for the chapter's things
        xs = [xs[0], xs[-1]]
    where, placed, figs, back_figs = [], [], [], []
    if spots:
        placed = [(w, fx * SW, fy * SH, THING_S) for w, fx, fy in spots if w in W]
    else:
        placed = [(w,) + tuple(sl) for w, sl in zip([t for t in things.split() if t in W], pl.slots)]
    for i, (k, arm, mood) in enumerate(people):
        x = xs[i]
        flip = x > SW / 2 + 10 and arm in ("point", "phone", "hold", "desk", "wave")
        staff = pl.counter and (k in STAFF or arm == "desk")
        if staff:
            y, bust = pl.counter + 44, True
        elif pl.desk:
            y, bust = pl.desk + 44, True
        else:
            y, bust = pl.floor, arm == "desk"
        fig = person(k, x, y, PERSON_S, arm=arm, mood=mood, flip=flip, bust=bust)
        if pl.laptops:
            fig += rect(x - 20, pl.desk - 22, 40, 22, GREY, 2, 1.8) + circ(x, pl.desk - 11, 3, WHITE, 1.2)
        (back_figs if staff or pl.desk else figs).append(fig)
        where.append((k, x / SW, (y - 86 * PERSON_S) / SH))
    # things high on the wall go behind the people, things on tables and counters in front; a lesson's spots on top
    wall = [p for p in placed if p[-1] == "w"]
    rest = [p for p in placed if p not in wall]
    out += [thing(*p[:4]) for p in wall] + back_figs + [pl.front] + figs + [thing(*p[:4]) for p in rest]
    pts = [(p[0], round(p[1] / SW, 3), round(p[2] / SH, 3)) for p in placed]
    return "".join(out), pts, [(k, round(x, 3), round(y, 3)) for k, x, y in where]
