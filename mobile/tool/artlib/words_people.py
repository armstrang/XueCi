"""Word pictures: people and family, jobs, the body, clothes, colours."""

from .cast import person, face, CAST
from .ink import PURPLE, ORANGE, SUN, PINK, WOOD_D, STONE, WATER, GREY, SKYW, LEAF, BLUSH
from .wordbase import (reg, ground, paper_sheet, INK, WHITE, SEAL, INDIGO, OCHRE, JADE, WOOD,
                       rect, path, line, flat, shadow, circ, ell, dot)


def P(k, x=50, y=88, s=.7, **kw):
    return person(k, x, y, s, **kw)


def ghost(body):
    """the others in a group: pale, so the one the word means stands out"""
    return f'<g opacity=".28">{body}</g>'


def pair(focus, other, focus_left=True, s=.72):
    a, b = (36, 66) if focus_left else (66, 36)
    return ghost(P(other, b, 88, s)) + P(focus, a, 88, s)


# ---- family ----

@reg("爸爸")
def dad():
    return ghost(P("mom", 64, 88, .7) + P("boy", 82, 88, .7)) + P("dad", 36, 88, .74, arm="wave")


@reg("妈妈")
def mom():
    return ghost(P("dad", 36, 88, .7) + P("boy", 82, 88, .7)) + P("mom", 62, 88, .74, arm="wave")


@reg("爷爷")
def grandpa():
    return ghost(P("gma", 66, 88, .74)) + P("gpa", 36, 88, .76, arm="wave")


@reg("奶奶")
def grandma():
    return ghost(P("gpa", 34, 88, .74)) + P("gma", 64, 88, .78, arm="wave")


@reg("哥哥")
def older_brother():
    return ghost(P("girl", 70, 88, .72)) + P("teenb", 40, 88, .8, arm="wave")


@reg("弟弟")
def younger_brother():
    return ghost(P("teeng", 36, 88, .78)) + P("boy", 66, 88, .78, arm="wave")


@reg("姐姐")
def older_sister():
    return ghost(P("boy", 70, 88, .72)) + P("teeng", 40, 88, .8, arm="wave")


@reg("妹妹")
def younger_sister():
    return ghost(P("teenb", 36, 88, .78)) + P("girl", 66, 88, .8, arm="wave")


@reg("儿子")
def son():
    return ghost(P("mom", 36, 88, .74)) + P("boy", 66, 88, .8, arm="wave")


@reg("女儿")
def daughter():
    return ghost(P("dad", 36, 88, .74)) + P("girl", 66, 88, .82, arm="wave")


@reg("孩子", "小孩儿", "小朋友")
def child():
    return P("boy", 38, 88, .9, arm="wave", mood="happy") + P("girl", 66, 88, .9, arm="cheer", mood="happy")


@reg("男孩儿")
def boy():
    return P("boy", 50, 88, 1.0, arm="wave", mood="happy")


@reg("女孩儿")
def girl():
    return P("girl", 50, 88, 1.0, arm="wave", mood="happy")


@reg("男人", "男")
def man():
    return P("man", 50, 90, .76, arm="wave")


@reg("女人", "女")
def woman():
    return P("woman", 50, 90, .78, arm="wave")


@reg("老人")
def old_person():
    cane = line("M67 58V90", 2.6, WOOD_D) + line("M67 58Q67 54 63 54", 2.6, WOOD_D)
    return P("elder", 48, 90, .78) + cane


@reg("家人")
def family():
    return (P("dad", 22, 90, .62) + P("mom", 44, 90, .62) + P("teeng", 64, 90, .62) + P("boy", 82, 90, .62, arm="wave"))


@reg("朋友")
def friends():
    return P("suhaimi", 36, 88, .68, arm="wave", mood="happy") + P("wangdan", 64, 88, .68, mood="laugh")


@reg("同学")
def classmates():
    return (P("aina", 34, 88, .68, mood="happy") + P("liuxiaolu", 64, 88, .68, arm="wave")
            + rect(56, 50, 10, 12, INDIGO, 2, 1.4))


@reg("同事")
def colleagues():
    return (P("liuxiaolu", 34, 92, .68, bust=True, arm="desk") + P("wangdan", 68, 92, .68, bust=True, arm="desk")
            + rect(10, 62, 80, 6, WOOD, 1, 1.8) + rect(24, 50, 18, 12, INK, 1.5, 1) + rect(58, 50, 18, 12, INK, 1.5, 1))


# ---- jobs ----

@reg("老师")
def teacher():
    return (rect(42, 14, 46, 34, "#2F4A3C", 2) + line("M50 24H70M50 32H64M50 40H74", 2, WHITE)
            + P("teacher", 30, 90, .74, arm="point", mood="talk"))


@reg("学生")
def student():
    return P("aina", 50, 90, .76, arm="wave", mood="happy") + rect(56, 44, 14, 18, INDIGO, 3, 1.6)


@reg("大学生")
def college_student():
    cap = path("M32 18L50 10L68 18L50 26Z", INK, 1) + line("M64 20V28", 1.6, SUN)
    return P("wangdan", 50, 92, .74, arm="hold", hold=rect(-9, -6, 18, 14, SEAL, 2, 1.6)) + cap


@reg("医生")
def doctor():
    scope = line("M44 46Q42 56 48 58Q54 60 56 54M48 58V62", 1.6) + circ(48, 64, 2.6, GREY, 1.2)
    return P("doctor", 50, 90, .78, arm="down") + scope


@reg("病人")
def patient():
    return (rect(10, 56, 80, 18, WHITE, 3) + rect(10, 44, 8, 40, WOOD_D, 2) + rect(82, 52, 8, 32, WOOD_D, 2)
            + face("wangdan", 28, 112, .8).replace("<g", "<g", 1) + path("M34 50H82V64H34Z", SKYW)
            + rect(18, 52, 10, 4, WHITE, 0, 0.1) + path("M60 20h8v-6h6v6h8v6h-8v6h-6v-6h-8Z", SEAL, 1.4))


@reg("司机")
def driver():
    return (P("man", 50, 104, .82, bust=True, arm="desk", mood="smile")
            + path("M14 60H86V90H14Z", "#5A4D46") + circ(50, 60, 16, "none", 4) + circ(50, 60, 4, INK, 1)
            + line("M50 60V76M34 60H66", 3) + rect(30, 14, 40, 6, SKYW, 1, 1.4))


@reg("服务员")
def waiter():
    tray = (ell(28, 34, 16, 3, GREY_L, 1.6) + cup(22, 24, 8, 9) + cup(34, 25, 8, 8))
    return P("waiter", 54, 90, .76, arm="wave") + f'<g transform="translate(46 -8)">{tray}</g>'


GREY_L = "#D9D1CA"


def cup(cx, cy, w, h):
    return path(f"M{cx - w / 2} {cy}L{cx - w / 2 + 1} {cy + h}H{cx + w / 2 - 1}L{cx + w / 2} {cy}Z", WHITE, 1.4)


@reg("经理")
def manager():
    return P("zhengximo", 50, 90, .76, arm="point", mood="talk") + rect(18, 52, 14, 12, "#5A4D46", 2, 1.6) + \
        line("M22 52V49H28V52", 1.4)


@reg("运动员")
def athlete():
    medal = line("M44 44L50 56L56 44", 1.6, SEAL) + circ(50, 59, 4, SUN, 1.4)
    return P("suhaimi", 50, 90, .76, arm="cheer", mood="happy", legs="walk") + medal


@reg("画家")
def painter():
    easel = (line("M64 30L56 88M64 30L76 88M64 30V86", 2.4, WOOD_D) + rect(54, 20, 28, 30, WHITE, 1, 1.8)
             + circ(62, 32, 5, SEAL, 1.2) + path("M56 48L64 38L72 46L80 40V48Z", JADE, 1.2))
    return P("liuxiaolu", 32, 90, .72, arm="point") + easel


@reg("客人")
def guest():
    door = rect(12, 14, 30, 76, WOOD, 1, 1.8) + circ(36, 54, 2, INK, 1)
    gift = rect(-8, -8, 16, 12, SEAL, 1.5, 1.4) + line("M0 -8V4", 1.6, SUN)
    return door + P("aina", 64, 90, .76, arm="hold", mood="happy", hold=gift)


@reg("邻居")
def neighbour():
    def hs(x, roof):
        return path(f"M{x - 18} 52L{x} 36L{x + 18} 52Z", roof) + rect(x - 14, 52, 28, 30, "#F1DDB2", 0, 1.8) + \
            rect(x - 4, 66, 8, 16, WOOD, 1, 1.6)
    return (hs(22, SEAL) + hs(78, INDIGO) + P("man", 40, 90, .5, arm="wave") + P("woman", 60, 90, .5, arm="wave",
                                                                                 flip=True))


# ---- the body ----

def _big_face(hl=""):
    k = "wangdan"
    c = CAST[k]
    body = (circ(-13.5, -84, 3.6, c["skin"], 1.4) + circ(13.5, -84, 3.6, c["skin"], 1.4)
            + circ(0, -86, 11.5, c["skin"]) + path("M-12 -87Q-11 -100 0 -100Q11 -100 12 -87Q6 -93 0 -93Q-6 -93 -12 -87Z",
                                                   c["hair"])
            + dot(-4.2, -85, 1.45) + dot(4.2, -85, 1.45) + line("M-2.6 -80.2Q0 -78 2.6 -80.2", 1.2))
    return f'<g transform="translate(50 200) scale(1.9)">{body}{hl}</g>'


@reg("脸")
def face_word():
    return _big_face() + f'<g transform="translate(50 200) scale(1.9)"><circle cx="0" cy="-86" r="14" fill="none" ' \
                         f'stroke="{SEAL}" stroke-width="1.4" stroke-dasharray="2 2.5"/></g>'


@reg("眼睛")
def eye():
    return (path("M12 50Q50 14 88 50Q50 86 12 50Z", WHITE) + circ(50, 50, 16, INDIGO) + circ(50, 50, 7, INK, 1)
            + dot(45, 45, 3, WHITE) + line("M22 30L26 36M38 22L40 29M62 22L60 29M78 30L74 36", 2.2))


@reg("耳朵")
def ear():
    return (path("M40 16Q74 12 74 44Q74 60 60 66Q54 70 54 82Q52 90 42 88Q32 86 34 74Q36 64 32 54Q22 36 40 16Z",
                 "#E7B48A") + path("M44 30Q62 28 62 44Q60 54 50 56", "none", 2) + path("M48 40Q54 40 52 48", "none",
                                                                                         1.6))


@reg("嘴")
def mouth():
    return (path("M14 50Q30 30 44 38Q50 34 56 38Q70 30 86 50Q70 76 50 76Q30 76 14 50Z", "#D9776A")
            + path("M14 50Q50 58 86 50", "none", 2) + flat("M30 46Q40 40 46 44", WHITE, .5))


@reg("牙")
def tooth():
    return (ground(88, 22) + path("M26 30Q26 14 40 16Q50 20 60 16Q74 14 74 30Q74 50 66 60L62 84Q56 88 54 80L50 62"
                                  "L46 80Q44 88 38 84L34 60Q26 50 26 30Z", WHITE)
            + line("M36 26Q38 22 42 22", 2, SKYW))


@reg("牙刷")
def toothbrush():
    bristles = "".join(rect(x, 28, 4, 10, WHITE if i % 2 else SKYW, 1, 1.2) for i, x in enumerate(range(54, 82, 5)))
    return ground(84, 34) + bristles + path("M14 66Q14 60 20 58L82 38V46L22 70Q14 72 14 66Z", JADE) + \
        rect(52, 36, 32, 6, JADE, 2, 1.8)


@reg("手")
def hand():
    return path("M34 88V56L24 40Q22 34 28 34Q32 34 36 42L40 48V20Q40 14 45 14Q50 14 50 20V44V16Q50 10 55 10Q60 10 60 16"
                "V44V20Q60 15 65 15Q70 15 70 20V48V30Q70 25 74 25Q79 25 79 30V62Q79 80 66 88Z", "#E7B48A") + \
        line("M44 70Q54 74 64 70", 1.4, OCHRE)


@reg("脚")
def foot():
    toes = "".join(circ(x, y, r, "#E7B48A", 1.6) for x, y, r in ((30, 24, 6.5), (42, 18, 5), (52, 17, 4.6), (61, 19, 4.2),
                                                                 (69, 23, 3.8)))
    return toes + path("M26 34Q46 26 70 32Q78 50 70 66Q64 86 46 88Q26 88 28 66Q30 52 26 34Z", "#E7B48A")


@reg("腿")
def leg():
    return (ground(90, 26) + path("M40 10H62L60 50Q60 60 58 70L58 82H36L40 70Q38 58 38 48Z", "#E7B48A")
            + path("M40 10H62L61 36H39Z", INDIGO) + path("M34 80H60Q72 80 72 88H34Z", SEAL) + line("M44 54q4 3 8 0", 1.4))


@reg("头发")
def hair():
    c = "#2A2220"
    strands = "".join(line(f"M{x} 24Q{x - 6} 50 {x + 2} 80", 2.2, "#5A4D46") for x in (34, 44, 56, 66))
    return (circ(50, 44, 22, "#F2CDA8") + path("M18 84Q14 30 50 16Q86 30 82 84Q76 70 72 50Q60 34 50 32Q40 34 28 50"
                                               "Q24 70 18 84Z", c) + strands
            + dot(42, 48, 1.8) + dot(58, 48, 1.8) + line("M46 58Q50 61 54 58", 1.4))


@reg("身体")
def body():
    return P("suhaimi", 50, 92, .8, arm="cheer", mood="happy") + line("M18 20V86M82 20V86", 1.6, GREY)


# ---- clothes ----

def _hanger(top=14):
    return line(f"M50 {top + 8}Q50 {top} 55 {top}Q60 {top} 58 {top + 5}", 2) + line(f"M50 {top + 8}L22 {top + 22}H78Z",
                                                                                     2)


@reg("衣服")
def clothes():
    return _hanger(10) + path("M36 30L22 38L14 56L26 62L30 54V88H70V54L74 62L86 56L78 38L64 30Q50 40 36 30Z", INDIGO) + \
        path("M40 30Q50 38 60 30", "none", 1.8)


@reg("衬衫")
def shirt():
    return (_hanger(8) + path("M36 28L22 36L14 56L26 60L30 52V88H70V52L74 60L86 56L78 36L64 28Z", WHITE)
            + path("M36 28L44 40L50 32L56 40L64 28", "none", 1.8) + line("M50 32V88", 1.6)
            + dot(54, 50, 1.4) + dot(54, 62, 1.4) + dot(54, 74, 1.4) + rect(60, 46, 8, 7, WHITE, 0, 1.4))


@reg("上衣")
def top():
    return (_hanger(8) + path("M34 28L20 38L28 50L32 46V86H68V46L72 50L80 38L66 28Q50 36 34 28Z", SEAL)
            + line("M32 60H68", 2, WHITE))


@reg("大衣")
def coat():
    return (path("M38 12L22 22L14 72L24 74L28 46V90H72V46L76 74L86 72L78 22L62 12L50 30Z", OCHRE)
            + path("M38 12L50 30L62 12", "none", 2) + line("M50 30V90", 1.8) + dot(46, 46, 1.8) + dot(46, 60, 1.8)
            + dot(46, 74, 1.8) + rect(28, 64, 12, 3, OCHRE, 1, 1.4) + rect(60, 64, 12, 3, OCHRE, 1, 1.4))


@reg("裤子")
def trousers():
    return ground(92, 26) + path("M30 12H70L76 88H56L50 36L44 88H24Z", INDIGO) + line("M30 20H70", 1.8) + \
        line("M50 20V36", 1.6)


@reg("短裤")
def shorts():
    return ground(80, 30) + path("M24 22H76L84 72H58L50 44L42 72H16Z", OCHRE) + line("M24 30H76", 1.8) + \
        line("M50 30V44", 1.6)


@reg("裙子")
def skirt():
    return (ground(88, 30) + rect(34, 14, 32, 8, PURPLE, 2) + path("M34 22H66L84 84Q50 92 16 84Z", PURPLE)
            + line("M42 22L34 84M50 22V88M58 22L66 84", 1.4, "#8F78D0"))


@reg("鞋")
def shoe():
    return (ground(84, 36) + path("M14 70V44Q14 38 20 38H34Q38 50 50 50Q60 50 72 58Q86 62 86 70V76H14Z", SEAL)
            + rect(12, 74, 76, 8, WHITE, 3) + line("M38 46l6 -4M42 52l6 -4", 1.8, WHITE))


@reg("帽子")
def hat():
    return ground(80, 34) + path("M30 60Q30 26 50 26Q70 26 70 60Z", INDIGO) + ell(50, 64, 34, 8, INDIGO) + \
        line("M30 54H70", 3, SUN)


# ---- colours (a paint pot of the colour and a brush; no text) ----

def _paint(col, lid=WHITE):
    return (ground(88, 28) + path("M24 40H76L72 84H28Z", WHITE) + path("M24 40H76L75 52Q60 58 56 52Q52 66 46 54Q36 60 25 52Z", col)
            + ell(50, 40, 26, 6, col) + path("M66 12L74 16L58 40L54 38Z", WOOD) + path("M54 38L58 40L54 48L50 44Z",
                                                                                       col, 1.4))


@reg("红色")
def red():
    return _paint(SEAL)


@reg("白色")
def white():
    return _paint(WHITE)


@reg("黑色")
def black():
    return _paint("#26201E")


@reg("绿色")
def green():
    return _paint("#3E9B5F")


@reg("黄色")
def yellow():
    return _paint("#F0C23C")


@reg("蓝色")
def blue():
    return _paint("#3A6FB5")


@reg("颜色")
def colours():
    blobs = "".join(circ(x, y, 6.5, c, 1.6) for x, y, c in ((36, 36, SEAL), (52, 30, "#F0C23C"), (66, 38, "#3E9B5F"),
                                                           (34, 54, "#3A6FB5"), (70, 56, PURPLE)))
    return (ground(86, 36) + path("M50 14Q86 14 88 46Q90 60 76 62Q66 62 68 72Q70 84 54 84Q16 84 14 50Q12 14 50 14Z",
                                  WOOD) + circ(52, 64, 6, "#FBF3E6", 1.8) + blobs)
