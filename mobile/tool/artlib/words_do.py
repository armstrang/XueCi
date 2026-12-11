"""Word pictures: actions (a cast member doing the thing, with the one prop that says what it is)."""

from .cast import person, face, huhu
from .ink import PURPLE, ORANGE, SUN, PINK, WOOD_D, STONE, WATER, GREY, SKYW, LEAF, FLOOR
from .wordbase import (W, reg, ground, bowl, cup, steam, coin, cloud, sun, moon, leaf_tree, paper_sheet, INK, WHITE,
                       SEAL, INDIGO, OCHRE, JADE, WOOD, rect, path, line, flat, shadow, circ, ell, dot)
from .ink import tr

GREY_L = "#D9D1CA"


def P(k, x=50, y=88, s=.72, **kw):
    return person(k, x, y, s, **kw)


def bubble(cx, cy, w=26, h=16, fill=WHITE, tail=-1):
    """a speech bubble with three dots (no words)"""
    tx = cx + tail * w * .25
    return (path(f"M{cx - w / 2} {cy - h / 2}H{cx + w / 2}Q{cx + w / 2 + 4} {cy - h / 2} {cx + w / 2 + 4} {cy}"
                 f"Q{cx + w / 2 + 4} {cy + h / 2} {cx + w / 2} {cy + h / 2}H{tx + 4}L{tx - tail * 2} {cy + h / 2 + 7}"
                 f"L{tx - 3} {cy + h / 2}H{cx - w / 2}Q{cx - w / 2 - 4} {cy + h / 2} {cx - w / 2 - 4} {cy}"
                 f"Q{cx - w / 2 - 4} {cy - h / 2} {cx - w / 2} {cy - h / 2}Z", fill, 1.8)
            + dot(cx - 7, cy, 1.8) + dot(cx, cy, 1.8) + dot(cx + 7, cy, 1.8))


def note(cx, cy, s=1.0, c=INK):
    return tr(f'<ellipse cx="-3" cy="6" rx="3.6" ry="2.8" fill="{c}"/>' + line("M0.4 6V-8Q4 -6 6 -2", 1.8, c), cx, cy, s)


def table(y=66):
    return rect(10, y, 80, 6, WOOD, 1, 1.8) + line(f"M18 {y + 6}V92M82 {y + 6}V92", 2.4)


# ---- eating, drinking ----

@reg("吃")
def eat():
    sticks = line("M2 -2L12 -24M5 -1L15 -22", 1.8)
    return (P("suhaimi", 44, 100, .82, bust=True, arm="eat", mood="talk") + tr(sticks, 41, 46)
            + table(78) + path("M60 78Q60 68 72 68Q84 68 84 78Z", "#F7EEDC", 1.8) + bowl(72, 78, 11, WHITE, SEAL))


@reg("喝")
def drink():
    return (P("liuxiaolu", 46, 100, .82, bust=True, arm="eat", mood="smile") + table(78)
            + tr(cup(0, 0, 12, 14, WHITE, "#C9A25A", False), 52, 26, 1, -25) + steam(62, 18, 1))


@reg("饿")
def hungry():
    return (P("wangdan", 50, 104, .82, bust=True, arm="hold", mood="worry")
            + path("M60 60q4 -4 8 0t8 0", "none", 1.6) + bowl(50, 74, 12, WHITE, INDIGO) + table(86))


@reg("渴")
def thirsty():
    return (P("aina", 40, 94, .82, bust=True, arm="desk", mood="worry") + sun(82, 18, 6)
            + path("M68 44H86L83 76H71Z", WHITE) + line("M71 70H83", 1.4, WATER))


@reg("饱")
def full():
    return P("suhaimi", 50, 94, .82, bust=True, arm="hold", mood="laugh") + table(86) + \
        bowl(50, 72, 12, WHITE, SEAL) + ell(50, 72, 12, 2.4, "#F6EBDA", 1.4)


# ---- school, reading, writing ----

@reg("看")
def look():
    lens = circ(0, 0, 6, SKYW, 1.6) + circ(13, 0, 6, SKYW, 1.6) + rect(4, -2, 5, 4, INK, 1, 1)
    return P("aina", 40, 90, .78, arm="point") + tr(lens, 38, 22) + line("M60 26L76 20M60 30L78 32", 1.4, GREY) + \
        sun(84, 20, 4)


@reg("看见")
def see():
    return P("wangdan", 30, 90, .7, arm="point", mood="talk") + huhu(76, 88, .9, "wave") + \
        line("M44 24L56 28M44 30L58 36", 1.4, GREY)


@reg("读")
def read_aloud():
    book = path("M0 0Q-8 -4 -16 -2V10Q-8 8 0 12Q8 8 16 10V-2Q8 -4 0 0Z", WHITE, 1.6) + line("M0 0V12", 1.4)
    return P("liuxiaolu", 46, 92, .78, arm="hold", mood="talk", hold=book) + line("M64 22q5 4 0 8M70 18q8 8 0 16", 1.8)


@reg("读书", "学习")
def study():
    book = path("M50 64Q40 58 28 60V72Q40 70 50 76Q60 70 72 72V60Q60 58 50 64Z", WHITE) + line("M50 64V76", 1.6)
    return (P("wangdan", 50, 100, .82, bust=True, arm="desk", mood="smile") + table(74) + book
            + rect(76, 52, 8, 22, SUN, 1, 1.6) + path("M74 52L80 42L86 52Z", "#F1DDB2", 1.4))


@reg("写")
def write():
    pen = line("M0 0L10 -14", 3, INDIGO)
    return (P("aina", 50, 100, .82, bust=True, arm="desk") + table(72) + paper_sheet(26, 60, 34, 14, 1)
            + tr(pen, 62, 66) + line("M32 68q4 -4 8 0t8 0", 1.6, INDIGO))


@reg("上课")
def in_class():
    return (rect(12, 12, 46, 28, "#2F4A3C", 2) + line("M18 22H40M18 30H34", 2, WHITE)
            + P("teacher", 70, 70, .5, arm="point", mood="talk", flip=True)
            + P("aina", 26, 100, .56, bust=True) + P("wangdan", 52, 100, .56, bust=True) + P("liuxiaolu", 78, 100, .56,
                                                                                         bust=True)
            + rect(10, 78, 80, 5, WOOD, 1, 1.6))


@reg("教")
def teach():
    return (rect(48, 12, 42, 32, "#2F4A3C", 2) + circ(62, 26, 6, "none", 2).replace(INK, WHITE)
            + line("M72 22H84M72 30H82", 2, WHITE) + P("teacher", 30, 70, .52, arm="point", mood="talk")
            + P("suhaimi", 66, 100, .6, bust=True, mood="happy"))


@reg("考试", "考")
def exam():
    return (P("liuxiaolu", 50, 100, .8, bust=True, arm="desk", mood="worry") + table(72)
            + paper_sheet(28, 56, 44, 18, 2) + path("M62 60l3 3l6 -6", "none", 2, ) + line("M62 60l3 3l6 -6", 2, JADE)
            + circ(82, 20, 9, WHITE) + line("M82 20V14M82 20L86 22", 1.6))


@reg("回答")
def answer():
    return P("aina", 34, 90, .74, arm="wave", mood="talk") + bubble(70, 26, 24, 16, WHITE, -1)


@reg("问")
def ask():
    return (P("wangdan", 34, 90, .74, arm="point", mood="talk")
            + path("M64 16Q64 8 72 8Q80 8 80 16Q80 22 72 24V30", "none", 3.4) + dot(72, 38, 2.4))


# ---- talking, phone ----

@reg("说", "说话", "聊")
def talk():
    return (P("liuxiaolu", 28, 90, .68, arm="point", mood="talk") + P("suhaimi", 74, 90, .68, mood="happy", flip=True)
            + bubble(44, 16, 20, 12, WHITE, -1))


@reg("打电话", "喂")
def phone_call():
    ph = rect(-3, -7, 6, 13, INK, 1.5, 1)
    return P("wangdan", 44, 90, .78, arm="phone", mood="talk") + tr(ph, 54, 26, 1, 20) + \
        line("M64 16q4 4 0 8M68 12q7 8 0 16", 1.8, SEAL)


@reg("听")
def listen():
    phones = path("M-12 -88Q-12 -103 0 -103Q12 -103 12 -88", "none", 2.4) + rect(-15, -92, 5, 9, SEAL, 2, 1.4) + \
        rect(10, -92, 5, 9, SEAL, 2, 1.4)
    return P("aina", 44, 90, .8, mood="laugh") + tr(phones, 44, 90, .8 * .93) + note(74, 28) + note(82, 48, .8)


@reg("音乐", "歌")
def music():
    return note(36, 50, 2.2) + note(64, 40, 1.6, SEAL) + note(78, 66, 1.2, INDIGO) + ground(86, 30)


@reg("唱", "唱歌")
def sing():
    mic = rect(-2, -4, 4, 14, INK, 1, 1) + circ(0, -7, 4, GREY_L, 1.4)
    return P("liuxiaolu", 42, 90, .8, arm="eat", mood="laugh") + tr(mic, 48, 30, 1, -20) + note(72, 24, 1, SEAL) + \
        note(82, 44, .9, INDIGO)


@reg("跳舞")
def dance():
    return P("aina", 50, 90, .8, arm="cheer", legs="walk", mood="laugh") + note(20, 28, .9, PURPLE) + \
        note(82, 30, .9, SEAL) + line("M14 60q4 -4 8 0M78 64q4 -4 8 0", 1.6)


# ---- moving ----

@reg("走", "走路")
def walk():
    return P("wangdan", 46, 90, .8, legs="walk", arm="down") + line("M70 60H84M72 70H88", 1.6, GREY)


@reg("跑", "跑步")
def run():
    return (P("suhaimi", 50, 88, .8, legs="walk", arm="cheer", mood="happy")
            + line("M10 40H24M8 52H22M12 64H26", 2, GREY))


@reg("跳")
def jump():
    return (P("aina", 50, 74, .74, legs="walk", arm="cheer", mood="happy") + shadow(50, 90, 16, 2.4)
            + line("M30 80l-6 6M70 80l6 6M50 82V90", 1.6, GREY))


@reg("爬", "爬山")
def climb():
    return (path("M6 90L44 26L58 46L70 34L96 90Z", "#7C9C86") + path("M36 40L44 26L52 38Z", WHITE, 1.6)
            + P("suhaimi", 62, 66, .42, legs="walk", arm="wave", mood="happy") + line("M8 90H94"))


@reg("坐")
def sit():
    chair = rect(30, 30, 40, 34, WOOD, 4) + path("M24 64H76L72 70H28Z", WOOD) + line("M30 70V90M70 70V90", 3)
    return chair + P("liuxiaolu", 50, 88, .78, legs="sit", mood="smile")


@reg("站")
def stand():
    return P("zhengximo", 50, 90, .8) + line("M20 90H80", 2)


@reg("游泳")
def swim():
    return (rect(6, 54, 88, 36, WATER, 4) + circ(40, 52, 10, "#B97A50") + path("M30 50Q30 40 40 40Q50 40 50 50", INK, 1)
            + path("M50 46Q50 40 44 38", "none", 1) + rect(30, 46, 20, 3, SEAL, 1, 1)
            + line("M52 58Q64 44 76 50", 5) + line("M52 58Q64 44 76 50", 3, "#B97A50")
            + line("M12 66q6 -4 12 0t12 0t12 0t12 0t12 0t12 0M16 78q6 -4 12 0t12 0t12 0t12 0t12 0", 1.6, WHITE))


@reg("骑")
def ride():
    bike = (circ(-24, -10, 12, "none", 2.4) + circ(24, -10, 12, "none", 2.4)
            + path("M-24 -10L-10 -30H14L24 -10M-10 -30L0 -10L14 -30", "none", 2.2) + line("M0 -10H-24", 2.2))
    return tr(bike, 50, 90) + P("wangdan", 46, 82, .62, legs="sit", arm="point")


@reg("开车")
def drive():
    return (path("M10 88V58Q10 50 18 48L30 28Q34 22 42 22H66Q72 22 76 28L84 46Q92 48 92 58V88Z", SEAL)
            + path("M34 46L42 30H70L78 46Z", SKYW, 1.8) + face("aina", 58, 132, .92)
            + circ(44, 56, 8, "none", 3) + line("M10 70H92", 1.8) + circ(28, 90, 8, INK, 1) + circ(74, 90, 8, INK, 1))


@reg("回家")
def go_home():
    return (path("M54 46L74 28L94 46Z", SEAL) + rect(58, 46, 32, 30, "#F1DDB2") + rect(70, 58, 10, 18, WOOD, 1, 1.6)
            + P("wangdan", 34, 80, .62, legs="walk") + line("M48 54H58", 2, GREY) + line("M6 80H96"))


@reg("出门")
def go_out():
    return (rect(54, 12, 34, 78, WOOD, 1) + rect(58, 16, 26, 74, "#3B3533", 1, 1.6)
            + P("suhaimi", 40, 90, .72, legs="walk", arm="wave", flip=True) + line("M8 90H92"))


@reg("进")
def enter():
    return (rect(22, 12, 40, 78, WOOD, 1) + rect(26, 16, 32, 74, "#3B3533", 1, 1.6)
            + path("M58 16L80 22V86L58 90Z", SEAL, 1.6) + P("aina", 42, 90, .64, legs="walk", flip=True))


@reg("飞机起飞", "起飞")
def take_off():
    return (line("M6 86H94", 2.4) + line("M14 86H30M44 86H60", 2, WHITE)
            + tr(tr(W["飞机"](), -50, -50), 50, 52, .7, -24))


# ---- home life ----

@reg("睡觉", "睡")
def sleep():
    return (rect(8, 58, 84, 18, WHITE, 3) + rect(8, 44, 8, 42, WOOD_D, 2) + rect(84, 54, 8, 32, WOOD_D, 2)
            + rect(14, 50, 24, 10, WHITE, 5) + face("liuxiaolu", 27, 116, .72, "sleep")
            + path("M38 56H84V72H38Z", PURPLE) + moon(72, 22, 9) + dot(48, 16, 1.4, OCHRE) + dot(56, 30, 1.2, OCHRE))


@reg("起床")
def get_up():
    clock = circ(80, 30, 9, WHITE) + line("M80 30V24M80 30L84 32", 1.6) + line("M72 20L76 22M88 20L84 22", 2)
    return (rect(8, 64, 76, 16, WHITE, 3) + rect(8, 48, 8, 40, WOOD_D, 2) + path("M40 62H80V76H40Z", INDIGO)
            + P("wangdan", 30, 92, .72, bust=True, arm="cheer", mood="laugh") + clock + sun(16, 18, 5))


@reg("洗")
def wash():
    bubbles = "".join(circ(x, y, r, WHITE, 1.4) for x, y, r in ((36, 50, 5), (46, 44, 4), (56, 48, 5), (64, 42, 3)))
    hand = path("M0 0L-4 -12Q-5 -16 -1 -16L3 -8L4 -20Q4 -24 8 -24Q11 -24 11 -20V-6Q14 -12 17 -10Q19 -8 16 0Z",
                "#9A6342", 1.6)
    return (rect(14, 60, 72, 26, WHITE, 6) + ell(50, 62, 30, 5, SKYW, 1.6) + path("M50 30V18H70V24", "none", 3.4)
            + line("M50 32V44", 2.4, WATER) + tr(hand, 30, 70, 1, 20) + tr(hand, 70, 70, 1, -20, True) + bubbles)


@reg("洗澡")
def shower():
    drops = "".join(line(f"M{x} {y}l-2 6", 1.8, WATER) for x, y in ((30, 28), (42, 32), (54, 28), (66, 32), (36, 44),
                                                                      (60, 44)))
    return (path("M74 92V14H60", "none", 3) + path("M46 10H64L60 20H50Z", GREY) + drops
            + face("suhaimi", 48, 138, 1.0, "laugh") + rect(12, 66, 76, 24, WHITE, 6) + ell(50, 66, 34, 4, SKYW, 1.6)
            + circ(30, 62, 4, WHITE, 1.4) + circ(38, 60, 3, WHITE, 1.4) + circ(66, 61, 4, WHITE, 1.4))


@reg("打扫", "扫")
def sweep():
    broom = line("M0 -40L14 6", 3, WOOD_D) + path("M6 4L24 0L28 14L10 18Z", OCHRE, 1.6)
    return P("liuxiaolu", 40, 90, .78, arm="hold") + tr(broom, 46, 74) + "".join(dot(x, 88, 1.4, GREY) for x in
                                                                                    (76, 82, 86))


@reg("休息")
def rest():
    sofa = (rect(10, 54, 80, 22, PURPLE, 6) + rect(6, 48, 12, 34, PURPLE, 4) + rect(82, 48, 12, 34, PURPLE, 4)
            + line("M14 82V90M86 82V90", 3))
    return sofa + P("suhaimi", 48, 76, .62, legs="sit", mood="sleep") + cup(78, 34, 10, 10, WHITE, "#C9A25A", False)


@reg("搬", "搬家")
def move_house():
    box = rect(-16, -14, 32, 26, WOOD, 2, 1.8) + line("M-16 -6H16M0 -14V-6", 1.4)
    return P("wangdan", 42, 90, .8, arm="hold", legs="walk", hold=box) + rect(66, 64, 24, 24, WOOD, 2) + \
        line("M66 72H90", 1.4)


@reg("帮", "帮忙", "帮助")
def help_():
    box = rect(36, 40, 30, 22, WOOD, 2) + line("M36 48H66", 1.4)
    return (P("liuxiaolu", 26, 90, .72, arm="point") + P("wangdan", 76, 90, .72, arm="point", flip=True) + box)


@reg("买")
def buy():
    bag = path("M-10 -4H10L8 16H-8Z", OCHRE, 1.6) + path("M-5 -4Q-5 -10 0 -10Q5 -10 5 -4", "none", 1.4)
    return (rect(52, 56, 42, 34, WOOD) + P("clerk", 76, 96, .62, bust=True, mood="happy", flip=True)
            + P("aina", 30, 90, .74, arm="hold", hold=bag) + coin(58, 50, 5))


@reg("卖")
def sell():
    fruit = circ(30, 58, 6, SEAL, 1.6) + circ(42, 58, 6, SEAL, 1.6) + circ(36, 50, 6, ORANGE, 1.6) + \
        circ(62, 58, 6, SUN, 1.6) + circ(72, 56, 6, "#3E9B5F", 1.6)
    return (path("M8 30H92L86 40H14Z", SEAL) + line("M14 40V88M86 40V88", 3) + P("teacher", 50, 98, .7, bust=True,
                                                                                    arm="wave", mood="talk")
            + rect(10, 64, 80, 24, WOOD) + fruit)


@reg("找")
def search():
    glass = circ(0, 0, 9, SKYW, 2.4) + line("M7 7L15 15", 4)
    return P("wangdan", 40, 90, .78, arm="point", mood="worry") + tr(glass, 70, 34) + \
        path("M80 74Q80 68 86 68Q92 68 92 74", "none", 1.6)


@reg("送", "给")
def give():
    gift = rect(-8, -8, 16, 14, SEAL, 1.5, 1.6) + line("M0 -8V6M-8 -2H8", 1.6, SUN)
    return (P("aina", 28, 90, .7, arm="point", mood="happy") + tr(gift, 52, 34)
            + P("liuxiaolu", 74, 90, .7, arm="point", mood="laugh", flip=True))


@reg("拿")
def hold():
    box = rect(-10, -10, 20, 18, SKYW, 2, 1.6) + line("M-10 -4H10", 1.4)
    return P("suhaimi", 50, 90, .8, arm="hold", hold=box)


@reg("借")
def borrow():
    book = rect(-8, -10, 16, 20, INDIGO, 1.5, 1.6) + line("M-4 -4H4", 1.4, WHITE)
    return (rect(52, 58, 42, 30, WOOD) + P("teacher", 76, 92, .6, bust=True, flip=True)
            + P("wangdan", 30, 90, .72, arm="point") + tr(book, 56, 46) + rect(62, 40, 6, 18, SEAL, 1, 1.4)
            + rect(70, 40, 6, 18, SUN, 1, 1.4))


@reg("打开")
def open_():
    return (rect(24, 50, 52, 36, WOOD, 2) + path("M24 50L12 34L40 34L50 50Z", WOOD, 1.8) + path("M76 50L88 34L60 34L50 50Z",
                                                                                              WOOD, 1.8)
            + flat("M30 50H70V56H30Z", "#B08A5A") + path("M42 24l4 6M50 20v8M58 24l-4 6", "none", 2)
            .replace("none", "none") + line("M42 24l4 6M50 20v8M58 24l-4 6", 2, SUN))


@reg("等")
def wait():
    return P("aina", 40, 90, .78, mood="worry") + circ(76, 28, 12, WHITE) + line("M76 28V20M76 28L82 30", 2) + \
        line("M64 54H70M62 62H68", 1.6, GREY)


@reg("笑")
def laugh():
    return P("suhaimi", 50, 92, .8, mood="laugh", arm="cheer") + line("M18 26l6 4M16 40h8M82 26l-6 4M84 40h-8", 2, SUN)


@reg("哭")
def cry():
    tears = path("M-5 -76Q-9 -66 -5 -62Q-1 -66 -5 -76Z", WATER, 1) + path("M5 -76Q1 -66 5 -62Q9 -66 5 -76Z", WATER, 1)
    return P("wangdan", 50, 92, .8, mood="cry", arm="down") + tr(tears, 50, 92, .8)


@reg("生病", "病")
def ill():
    therm = rect(-2, -14, 4, 18, WHITE, 2, 1.4) + circ(0, 6, 3.4, SEAL, 1.4) + line("M0 4V-6", 1.6, SEAL)
    return (rect(8, 58, 84, 18, WHITE, 3) + rect(8, 44, 8, 42, WOOD_D, 2) + rect(84, 54, 8, 32, WOOD_D, 2)
            + rect(14, 50, 24, 10, WHITE, 5) + face("wangdan", 27, 116, .72, "worry") + path("M40 56H84V72H40Z", SKYW)
            + tr(therm, 36, 52, 1, 60))


@reg("发烧")
def fever():
    therm = rect(-3, -22, 6, 28, WHITE, 3, 1.6) + circ(0, 8, 5, SEAL, 1.6) + line("M0 6V-14", 2.4, SEAL)
    return (face("aina", 40, 152, 1.15) + tr(therm, 76, 50) + path("M62 20Q58 26 62 28Q66 26 62 20Z", WATER, 1.4))


@reg("感冒")
def flu():
    tissue = path("M-8 -8H8L10 8H-10Z", WHITE, 1.6)
    return face("liuxiaolu", 46, 150, 1.15).replace(">", ">", 1) + tr(tissue, 50, 68) + \
        line("M74 40l8 -4M76 50h8M74 60l8 4", 2, GREY)


@reg("看病")
def see_doctor():
    return (P("doctor", 70, 90, .74, arm="point", mood="talk", flip=True) + P("wangdan", 30, 90, .72, legs="sit",
                                                                                mood="worry")
            + rect(18, 64, 24, 4, WOOD, 1, 1.6))


@reg("工作", "上班")
def work():
    return (P("liuxiaolu", 50, 98, .82, bust=True, arm="desk") + table(72) + rect(28, 44, 44, 26, INK, 3, 1)
            + rect(31, 47, 38, 20, SKYW, 1, 0.1) + rect(34, 50, 16, 3, INDIGO, 1, 0.1) + rect(34, 56, 26, 2.4, WHITE, 1, 0.1))


@reg("拍照")
def take_photo():
    cam = rect(-10, -7, 20, 14, INK, 2, 1) + circ(0, 0, 4.4, SKYW, 1.4)
    return P("suhaimi", 36, 90, .76, arm="eat", mood="happy") + tr(cam, 38, 30) + \
        line("M52 24L60 18M52 30H62M52 36L60 42", 1.6, SUN) + huhu(78, 88, .6, "wave")


@reg("玩", "玩儿")
def play():
    ball = circ(0, 0, 8, ORANGE, 1.8) + line("M-8 0H8M0 -8V8", 1.2)
    return P("boy", 36, 90, .9, arm="point", mood="laugh") + tr(ball, 74, 30) + huhu(76, 88, .55)


@reg("游戏")
def game():
    return (ground(80, 36) + path("M18 46Q18 34 32 34H68Q82 34 82 46L88 70Q90 78 82 78Q76 78 72 70L66 60H34L28 70"
                                  "Q24 78 18 78Q10 78 12 70Z", "#5A4D46")
            + line("M30 46V54M26 50H34", 2.6, WHITE) + circ(64, 46, 3, SEAL, 1.2) + circ(72, 52, 3, JADE, 1.2))


@reg("画")
def paint():
    easel = (line("M60 26L52 88M60 26L72 88", 2.4, WOOD_D) + rect(48, 18, 28, 30, WHITE, 1, 1.8)
             + sun(56, 28, 3) + path("M50 46L60 34L68 42L74 36V46Z", JADE, 1.2))
    return P("aina", 28, 90, .72, arm="point") + easel + line("M42 30L48 24", 2.4, SEAL)


@reg("踢", "足球")
def kick():
    ball = circ(0, 0, 9, WHITE, 1.8) + path("M0 -4L4 -1L2.6 4H-2.6L-4 -1Z", INK, 1)
    return P("suhaimi", 40, 90, .78, legs="walk", arm="cheer", mood="happy") + tr(ball, 74, 78) + \
        line("M84 66l6 -4M86 76h7", 1.6, GREY)


@reg("篮球")
def basketball():
    return (ground(86, 26) + circ(50, 52, 28, ORANGE) + line("M22 52H78M50 24V80", 1.8)
            + path("M30 32Q40 52 30 72M70 32Q60 52 70 72", "none", 1.8))


@reg("网球")
def tennis():
    return (ground(86, 30) + tr(ell(0, 0, 18, 22, "none", 3) + line("M-16 -8H16M-16 0H16M-16 8H16M-8 -20V20M0 -22V22"
                                                                     "M8 -20V20", .9) + line("M0 22V44", 5), 40, 40, 1, -30)
            + circ(72, 64, 9, "#D4E157") + path("M64 60Q72 64 80 58", "none", 1.4).replace(INK, WHITE))


@reg("羽毛球")
def badminton():
    return (ground(86, 26) + path("M40 22L60 22L56 58H44Z", WHITE) + line("M46 22L48 58M54 22L52 58M40 34H60", 1.2)
            + path("M42 58H58Q58 72 50 72Q42 72 42 58Z", SEAL))


@reg("球")
def ball():
    return (ground(84, 26) + circ(50, 54, 26, WHITE) + path("M50 28A26 26 0 0 1 76 54H50Z", SEAL, 1.6)
            + path("M50 80A26 26 0 0 1 24 54H50Z", INDIGO, 1.6) + path("M76 54A26 26 0 0 1 50 80V54Z", SUN, 1.6)
            + circ(50, 54, 26, "none", 2))


@reg("运动", "锻炼")
def exercise():
    bell = rect(-14, -3, 28, 6, GREY, 1, 1.4) + rect(-20, -8, 6, 16, INK, 1, 1) + rect(14, -8, 6, 16, INK, 1, 1)
    return P("aina", 50, 90, .78, arm="cheer", mood="happy") + tr(bell, 32, 25, .55, 90) + tr(bell, 68, 25, .55, 90)


@reg("上网")
def online():
    arcs = "".join(path(f"M{50 - r} {40 - r * .2}Q50 {40 - r * 1.1} {50 + r} {40 - r * .2}", "none", 2.6) for r in (8, 16, 24))
    return (ground(86, 34) + arcs + dot(50, 40, 3) + path("M24 50H76V76H24Z", "#5A4D46") + rect(28, 54, 44, 18, SKYW, 1, 1.4)
            + path("M14 76H86L82 84H18Z", STONE))


@reg("寄")
def send_parcel():
    return (rect(30, 40, 40, 34, WOOD, 2) + line("M30 50H70M50 40V50", 1.6) + rect(54, 58, 12, 9, WHITE, 1, 1.4)
            + line("M18 56h8M14 64h10", 2, GREY) + path("M74 50l10 7l-10 7", "none", 2.4))


@reg("迟到")
def late():
    clock = circ(0, 0, 11, WHITE, 2) + line("M0 0V-7M0 0L6 2", 1.8)
    return P("wangdan", 36, 90, .76, legs="walk", arm="cheer", mood="worry") + tr(clock, 76, 26) + \
        line("M10 40H18M8 54H16", 2, GREY)
