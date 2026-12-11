"""Word pictures: food, drink, kitchen and table things."""

from .ink import PURPLE, ORANGE, SUN, LEAF, PINK, WOOD_D, STONE, WATER, GREY
from .wordbase import (W, reg, bowl, cup, steam, ground, table_top, sun, moon, INK, WHITE, SEAL, INDIGO, OCHRE,
                       JADE, WOOD, rect, path, line, flat, shadow, circ, ell, dot)


def _apple(cx=50, cy=54, r=24, fill=SEAL):
    return (path(f"M{cx} {cy - r * .62}Q{cx - r * .45} {cy - r * 1.05} {cx - r * .95} {cy - r * .55}"
                 f"Q{cx - r * 1.35} {cy + r * .1} {cx - r * .7} {cy + r * .85}Q{cx - r * .35} {cy + r * 1.15} {cx} {cy + r * .9}"
                 f"Q{cx + r * .35} {cy + r * 1.15} {cx + r * .7} {cy + r * .85}Q{cx + r * 1.35} {cy + r * .1} {cx + r * .95} {cy - r * .55}"
                 f"Q{cx + r * .45} {cy - r * 1.05} {cx} {cy - r * .62}Z", fill)
            + line(f"M{cx} {cy - r * .6}Q{cx + 1} {cy - r * .95} {cx + 4} {cy - r * 1.12}", 2.2)
            + path(f"M{cx + 3} {cy - r * .92}Q{cx + r * .55} {cy - r * 1.35} {cx + r * .8} {cy - r * .95}"
                   f"Q{cx + r * .4} {cy - r * .7} {cx + 3} {cy - r * .92}Z", JADE, 1.6)
            + flat(f"M{cx - r * .7} {cy - r * .2}Q{cx - r * .6} {cy - r * .55} {cx - r * .3} {cy - r * .6}", "none")
            + line(f"M{cx - r * .62} {cy - r * .05}Q{cx - r * .62} {cy - r * .42} {cx - r * .3} {cy - r * .52}", 2.2, WHITE))


@reg("苹果")
def apple():
    return ground(80, 24) + _apple()


def _banana(dx=0, dy=0, rot=0):
    b = (path("M22 40Q30 74 66 76Q80 76 84 70Q70 70 56 62Q40 52 32 34Z", SUN)
         + line("M30 44Q40 64 62 70", 1.4, OCHRE) + rect(28, 30, 6, 7, "#8A6A3A", 1.5, 1.6) + dot(84, 70, 1.8))
    return f'<g transform="translate({dx} {dy}) rotate({rot} 50 55)">{b}</g>'


@reg("香蕉")
def banana():
    return ground(82, 30) + _banana(0, 2, -6)


@reg("水果")
def fruit():
    return (ground(82, 34) + bowl(50, 60, 30, WOOD, OCHRE)
            + _banana(-6, -24, -18) + _apple(38, 50, 13) + circ(62, 50, 12, ORANGE) + dot(62, 39, 1.6)
            + circ(50, 46, 10, PURPLE) + line("M50 36v-3", 1.6))


@reg("米饭")
def rice():
    grains = "".join(f'<ellipse cx="{x}" cy="{y}" rx="1.8" ry="1" fill="#C9B89F" transform="rotate({r} {x} {y})"/>'
                     for x, y, r in ((40, 52, 20), (50, 47, -10), (58, 53, 35), (45, 57, -30), (62, 48, 0)))
    return (ground(84, 26) + steam(50, 30, 3)
            + path("M30 58Q30 38 50 38Q70 38 70 58Z", WHITE) + grains + bowl(50, 58, 24))


@reg("饭")
def meal():
    return (ground(84, 34) + rect(14, 78, 72, 5, WOOD, 1.5)
            + path("M26 60Q26 44 40 44Q54 44 54 60Z", WHITE) + bowl(40, 60, 16)
            + path("M60 66Q60 58 72 58Q84 58 84 66Z", JADE, 1.6) + ell(72, 66, 13, 3, WHITE, 1.6)
            + line("M30 34L58 48M34 32L60 46", 2.2))


@reg("早饭")
def breakfast():
    return sun(74, 26, 7) + _plate_meal(cup_fill=WHITE, extra=_egg(40, 66, .8))


@reg("午饭")
def lunch():
    return sun(50, 20, 7) + _plate_meal(cup_fill=None, extra="")


@reg("晚饭")
def dinner():
    return moon(72, 24, 8) + dot(30, 20, 1.2, OCHRE) + dot(22, 30, 1, OCHRE) + _plate_meal(cup_fill=None, extra="",
                                                                                          dish=SEAL)


def _plate_meal(cup_fill, extra, dish=JADE):
    s = shadow(50, 86, 36, 2.6)
    s += ell(50, 74, 36, 9, WHITE) + ell(50, 73, 26, 5.5, "#F6EBDA", 1.4)
    if extra:
        s += extra
    else:
        s += path("M34 72Q34 60 50 60Q66 60 66 72Z", dish, 1.8) + line("M40 64q3 -3 6 0M52 63q3 -3 6 0", 1.4, WHITE)
    if cup_fill:
        s += cup(74, 56, 14, 16, cup_fill, "#E9D3AE", False)
    return s


def _egg(cx, cy, k=1.0):
    return ell(cx, cy, 16 * k, 10 * k, WHITE) + circ(cx + 1, cy - 1, 5.4 * k, SUN, 1.6)


@reg("鸡蛋")
def egg():
    return (ground(80, 26) + path("M38 50Q38 28 50 28Q62 28 62 50Q62 66 50 66Q38 66 38 50Z", "#F4E6CF")
            + path("M58 64Q58 50 68 50Q78 50 78 64Q78 76 68 76Q58 76 58 64Z", WHITE)
            + line("M42 40Q44 34 48 32", 2, WHITE))


@reg("面条儿", "面条")
def noodles():
    return (ground(86, 28) + steam(50, 26, 2)
            + path("M28 56Q30 44 50 44Q70 44 72 56Z", "#F1DDB2")
            + line("M36 52Q40 46 44 52T52 52T60 52T66 52M34 56Q38 50 42 56T50 56T58 56T66 56", 1.6, OCHRE)
            + line("M56 22L46 56M64 24L50 56", 2.2) + path("M34 50Q38 47 42 50L40 53Z", JADE, 1.2)
            + bowl(50, 56, 25, WHITE, SEAL))


@reg("饺子")
def dumplings():
    def dump(cx, cy):
        return (path(f"M{cx - 14} {cy + 4}Q{cx - 14} {cy - 10} {cx} {cy - 11}Q{cx + 14} {cy - 10} {cx + 14} {cy + 4}"
                     f"Q{cx} {cy + 10} {cx - 14} {cy + 4}Z", "#F7EEDC")
                + line(f"M{cx - 8} {cy - 6}q2 3 4 0t4 0t4 0", 1.3))
    return ground(84, 36) + ell(50, 70, 36, 9, WHITE) + dump(36, 62) + dump(64, 62) + dump(50, 52)


@reg("包子")
def baozi():
    def bun(cx, cy, r):
        return (path(f"M{cx - r} {cy + r * .5}Q{cx - r} {cy - r * .7} {cx} {cy - r * .9}Q{cx + r} {cy - r * .7} "
                     f"{cx + r} {cy + r * .5}Q{cx} {cy + r * .8} {cx - r} {cy + r * .5}Z", "#FBF6EC")
                + line(f"M{cx} {cy - r * .85}L{cx - r * .45} {cy - r * .2}M{cx} {cy - r * .85}L{cx} {cy - r * .1}"
                       f"M{cx} {cy - r * .85}L{cx + r * .45} {cy - r * .2}", 1.4, GREY))
    return (ground(84, 34) + rect(16, 66, 68, 12, WOOD, 3) + line("M16 72H84", 1.4, WOOD_D)
            + bun(36, 58, 15) + bun(64, 58, 15) + steam(50, 30, 2))


@reg("面包")
def bread():
    return (ground(80, 34) + path("M18 60Q16 40 34 38Q50 30 66 38Q84 40 82 60L80 72Q50 78 20 72Z", "#D9A05B")
            + line("M34 46l6 10M48 42l6 12M62 46l6 10", 2, "#9A6630"))


@reg("蛋糕")
def cake():
    return (ground(84, 32) + ell(50, 78, 34, 6, WHITE)
            + rect(24, 50, 52, 26, PINK, 4)
            + path("M24 56Q30 62 36 56T48 56T60 56T72 56L76 56V54Q76 48 70 48H30Q24 48 24 54Z", WHITE)
            + rect(47, 34, 6, 14, INDIGO, 1.5, 1.6) + path("M50 26Q46 31 50 33Q54 31 50 26Z", SUN, 1.4)
            + dot(34, 68, 2, SEAL) + dot(50, 70, 2, SEAL) + dot(66, 68, 2, SEAL))


@reg("冰激凌")
def ice_cream():
    return (path("M36 50L50 86L64 50Z", "#D9A05B") + line("M40 58L58 66M42 66L56 58M44 74L52 70", 1.4, "#9A6630")
            + circ(50, 40, 14, PINK) + circ(42, 48, 8, PINK) + circ(58, 48, 8, PINK) + circ(50, 22, 4, SEAL, 1.6))


@reg("菜")
def vegetable():   # a head of bok choy
    return (ground(82, 26) + path("M50 80Q30 78 32 56Q28 36 40 24Q50 30 50 46Q50 30 60 24Q72 36 68 56Q70 78 50 80Z", LEAF)
            + path("M42 80Q40 62 46 50Q50 62 50 80ZM58 80Q60 62 54 50Q50 62 50 80Z", "#EEF4E2", 1.6)
            + line("M50 46V80", 1.6))


@reg("肉")
def meat():
    return (ground(82, 30) + path("M22 58Q18 40 40 34Q64 28 78 44Q86 58 70 70Q50 80 32 72Q24 68 22 58Z", "#C5574A")
            + path("M30 60Q34 48 46 46Q58 44 64 52", "none", 2) + line("M30 60Q34 48 46 46Q58 44 64 52", 3, WHITE)
            + circ(72, 56, 5, WHITE, 1.6))


@reg("鱼")
def fish():
    return (path("M18 52Q34 30 62 40L80 28Q78 50 80 72L62 62Q34 74 18 52Z", WATER)
            + path("M34 44Q38 52 34 60", "none", 1.6) + dot(26, 50, 2.2) + line("M44 46q4 6 0 12M52 45q4 6 0 13", 1.4)
            + path("M42 40Q48 30 56 38", INDIGO, 1.6))


@reg("鸡")
def chicken():
    return (ground(84, 24) + line("M44 72V82M56 72V82M41 82H47M53 82H59", 2, OCHRE)
            + path("M30 50Q28 74 50 76Q72 76 74 56Q76 42 66 44Q58 46 56 52Q54 30 42 30Q30 32 30 50Z", WHITE)
            + path("M38 30Q40 22 44 28Q46 20 50 28Q52 24 52 32Z", SEAL, 1.6) + path("M28 40L20 43L28 46Z", SUN, 1.6)
            + dot(36, 39, 2) + path("M34 46Q32 54 36 56", SEAL, 1.4) + line("M48 58Q56 66 64 58", 1.6))


@reg("茶")
def tea():
    return (ground(84, 32) + steam(46, 26, 2)
            + path("M24 46H68Q68 78 46 78Q24 78 24 46Z", WHITE) + line("M28 58H64", 1.6, JADE)
            + ell(46, 46, 22, 4, "#C9A25A", 1.6)
            + path("M68 52Q80 52 78 62Q76 70 66 68", "none", 2) + ell(46, 80, 26, 4, WHITE, 1.6)
            + path("M40 44Q44 38 50 42Q44 46 40 44Z", JADE, 1.2))


@reg("绿茶")
def green_tea():
    return (ground(84, 22) + path("M34 34H66L62 80H38Z", WHITE) + ell(50, 34, 16, 3, "#CFE3B0", 1.6)
            + flat("M36 44H64L61 78H39Z", "#CFE3B0")
            + path("M44 50Q50 44 56 50Q50 56 44 50Z", JADE, 1.4) + path("M46 64Q52 58 56 66Q50 68 46 64Z", JADE, 1.4)
            + rect(32, 30, 36, 6, WHITE, 1.5))


@reg("红茶")
def black_tea():
    return (ground(84, 22) + path("M34 34H66L62 80H38Z", WHITE)
            + flat("M36 44H64L61 78H39Z", "#B2512E")
            + line("M36 44H64", 1.6) + rect(32, 30, 36, 6, WHITE, 1.5) + line("M58 28L64 22", 2)
            + rect(52, 52, 8, 10, WHITE, 1, 1.4) + line("M56 52V36", 1.2))


@reg("咖啡")
def coffee():
    return (ground(84, 30) + steam(46, 30, 2) + ell(48, 80, 28, 5, WHITE, 1.6)
            + cup(46, 46, 32, 30, WHITE, "#6B4226") + path("M40 46Q46 42 52 46Q46 50 40 46Z", "#E9D3AE", 1))


@reg("奶茶")
def milk_tea():
    pearls = "".join(dot(x, y, 2.6, INK) for x, y in ((42, 74), (50, 76), (58, 74), (46, 70), (54, 70)))
    return (ground(84, 20) + line("M54 12L52 34", 3) + path("M34 34H66L61 80H39Z", "#E2C49B") + pearls
            + rect(31, 28, 38, 7, WHITE, 3))


@reg("牛奶")
def milk():
    return (ground(84, 24) + path("M34 40L42 26H58L66 40V80H34Z", WHITE) + path("M42 26L50 40L58 26", "none", 1.6)
            + line("M34 40H66", 1.6) + rect(40, 18, 20, 8, INDIGO, 1.5)
            + flat("M34 56Q42 50 50 56T66 56V68H34Z", "#BFD3EA")
            + circ(50, 64, 6, WHITE, 1.4) + dot(48, 63, 1) + dot(52, 63, 1))


@reg("水")
def water():
    return (ground(84, 20) + path("M34 30H66L62 82H38Z", WHITE)
            + flat("M35.5 46H64.5L62 82H38Z", WATER, .8) + line("M35.5 46H64.5", 1.6) + line("M40 54V74", 2, WHITE)
            + path("M50 6Q44 16 44 20A6 6 0 0 0 56 20Q56 16 50 6Z", WATER, 1.6))


@reg("矿泉水")
def mineral_water():
    return (ground(86, 18) + rect(43, 14, 14, 8, INDIGO, 2) + path("M44 22H56L58 32Q64 36 64 44V82H36V44Q36 36 42 32Z", "#DCEBF5")
            + rect(36, 52, 28, 16, WHITE, 0, 1.6) + path("M42 60L46 55L50 60L54 55L58 60", "none", 1.4))


@reg("饮料")
def drink():
    return (ground(84, 22) + line("M56 14L52 30M56 14L66 12", 2.4) + path("M34 30H66L62 82H38Z", ORANGE)
            + rect(31, 26, 38, 6, WHITE, 2) + circ(64, 34, 8, SUN) + line("M64 28V40M58 34H70", 1.2)
            + line("M42 44V72", 2.4, WHITE))


@reg("啤酒")
def beer():
    return (ground(84, 26) + path("M66 44Q78 44 78 56Q78 68 66 68", "none", 4)
            + path("M32 38H66V80Q66 84 62 84H36Q32 84 32 80Z", SUN)
            + path("M30 38Q28 28 38 28Q42 20 50 24Q58 20 62 28Q70 28 68 38Z", WHITE)
            + line("M42 48V74M52 48V74", 2, WHITE))


@reg("酒")
def wine():
    return (ground(86, 26) + path("M60 18H70V30Q78 36 78 46V84H52V46Q52 36 60 30Z", "#5E2E40")
            + rect(54, 52, 22, 16, WHITE, 1, 1.6)
            + path("M24 40H46Q46 58 35 60Q24 58 24 40Z", WHITE) + flat("M25 46H45Q44 58 35 59Q26 58 25 46Z", SEAL)
            + line("M35 60V80M27 82H43"))


@reg("方便面")
def instant_noodles():
    return (ground(84, 26) + path("M28 34H72L66 80H34Z", SEAL) + ell(50, 34, 22, 5, WHITE)
            + line("M36 52Q40 48 44 52T52 52T60 52M38 60Q42 56 46 60T54 60T62 60", 2, SUN)
            + path("M30 26L70 30L70 34L30 30Z", WHITE, 1.6))


@reg("菜单")
def menu():
    return (ground(86, 30) + path("M26 18H62L74 30V84H26Z", WHITE) + rect(26, 18, 48, 66, SEAL, 2) +
            rect(32, 26, 36, 52, WHITE, 1, 1.6) + bowl(50, 34, 9) + line("M38 56H62M38 63H58M38 70H60", 1.6, GREY))


@reg("盘子")
def plate():
    return ground(80, 36) + ell(50, 66, 36, 12, WHITE) + ell(50, 64, 24, 7, "#F6EBDA", 1.6) + \
        line("M20 62Q24 56 32 56", 1.6, INDIGO)


@reg("碗")
def bowl_word():
    return ground(84, 30) + bowl(50, 52, 30, WHITE, SEAL) + ell(50, 52, 30, 5, "#F6EBDA", 1.8)


@reg("筷子")
def chopsticks():
    return (ground(84, 34) + rect(30, 70, 14, 7, WOOD, 2) + line("M22 78L80 20", 4) + line("M22 78L80 20", 2, OCHRE)
            + line("M30 80L86 30", 4) + line("M30 80L86 30", 2, OCHRE))


@reg("勺子")
def spoon():
    return (ground(84, 28) + line("M30 78L62 42", 6) + line("M30 78L62 42", 3, WHITE)
            + path("M60 44Q54 30 64 22Q76 16 80 26Q82 38 66 46Z", WHITE))


@reg("杯子", "杯")
def cup_word():
    return ground(84, 30) + cup(46, 34, 34, 44, WHITE, "", True) + line("M34 48H58", 2, INDIGO) + \
        line("M34 54H58", 2, INDIGO)


@reg("瓶子")
def bottle():
    return (ground(86, 18) + rect(43, 14, 14, 7, SEAL, 2) + path("M44 21H56V32Q64 38 64 48V82H36V48Q36 38 44 32Z", "#CFE3D6")
            + line("M42 48V74", 2.4, WHITE))


@reg("冰箱")
def fridge():
    return (ground(88, 24) + rect(28, 12, 44, 74, WHITE, 5) + line("M28 38H72") + line("M34 22V30M34 46V60", 3)
            + rect(30, 86, 6, 2, INK, 1, 1) + rect(64, 86, 6, 2, INK, 1, 1))


@reg("做饭")
def cooking():
    from .cast import person
    flame = "".join(path(f"M{x} 70Q{x - 4} 64 {x} 58Q{x + 4} 64 {x} 70Z", ORANGE, 1.2) for x in (40, 50, 60))
    return (person("wangdan", 50, 98, .82, arm="desk", bust=True, mood="happy")
            + rect(14, 72, 72, 16, STONE, 2) + rect(30, 69, 40, 4, GREY, 1, 1.6) + flame
            + path("M28 60H62Q62 70 45 70Q28 70 28 60Z", INK, 1.6) + line("M62 62L82 56", 3.4)
            + path("M34 60q3 -6 8 -4q5 -3 8 2q4 -2 6 2", "none", 1.6) + steam(45, 50, 2))


W["饭"].__doc__ = "a bowl of rice and a dish with chopsticks"
