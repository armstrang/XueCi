"""Word pictures: nature and weather, animals, transport, places in town."""

from .ink import PURPLE, ORANGE, SUN, PINK, WOOD_D, STONE, WATER, GREY, SKYW, LEAF, FLOOR
from .wordbase import (reg, ground, building, sign_disc, coin, sun, moon, cloud, leaf_tree, bowl, INK, WHITE, SEAL,
                       INDIGO, OCHRE, JADE, WOOD, rect, path, line, flat, shadow, circ, ell, dot)

# ---- nature and weather ----


@reg("树")
def tree():
    return ground(86, 28) + leaf_tree(50, 86, 74, LEAF)


@reg("花")
def flower():
    petals = "".join(circ(50 + 11 * c, 36 + 11 * s, 8, PINK, 1.8) for c, s in
                     ((1, 0), (-1, 0), (0, 1), (0, -1), (.7, .7), (-.7, .7), (.7, -.7), (-.7, -.7)))
    return (ground(88, 22) + line("M50 48V86", 3) + path("M50 70Q36 58 30 66Q38 76 50 72Z", LEAF, 1.6)
            + path("M50 62Q64 52 70 58Q62 68 50 66Z", LEAF, 1.6) + petals + circ(50, 36, 7, SUN))


@reg("草", "草地")
def grass():
    blades = "".join(path(f"M{x} 82Q{x - 2} {62 - (i % 3) * 8} {x + 5} {48 - (i % 2) * 10}Q{x + 2} {64 - (i % 3) * 6} {x + 7} 82Z",
                          LEAF, 1.6) for i, x in enumerate(range(16, 80, 9)))
    return ground(84, 36) + rect(12, 78, 76, 8, "#9CC7A2", 3) + blades


@reg("山")
def mountain():
    return (path("M10 82L38 30L52 52L64 38L90 82Z", "#7C9C86") + path("M30 45L38 30L46 43L41 40L36 46Z", WHITE, 1.6)
            + path("M58 46L64 38L70 47Z", WHITE, 1.4) + sun(78, 22, 6) + line("M6 82H94"))


@reg("海")
def sea():
    return (rect(10, 20, 80, 62, SKYW, 4) + sun(72, 34, 7) + rect(10, 50, 80, 32, WATER, 0, 0.1)
            + line("M10 50H90", 2) + line("M16 60q6 -5 12 0t12 0M50 68q6 -5 12 0t12 0M24 74q6 -5 12 0", 1.8, WHITE)
            + path("M26 46L36 30V46Z", WHITE, 1.6) + path("M22 46H42L38 50H26Z", SEAL, 1.6))


@reg("河")
def river():
    return (rect(10, 18, 80, 66, "#CFE3B0", 4) + path("M40 18Q30 40 50 50Q70 60 56 84H80Q90 58 72 46Q54 34 62 18Z", WATER)
            + leaf_tree(24, 60, 30, LEAF) + leaf_tree(84, 34, 22, LEAF))


@reg("月亮")
def moon_word():
    return (rect(12, 14, 76, 72, "#2E3F63", 8) + moon(50, 48, 22) + dot(24, 26, 1.6, SUN) + dot(76, 70, 1.6, SUN)
            + dot(28, 72, 1.2, SUN) + dot(74, 24, 1.2, SUN))


@reg("太阳")
def sun_word():
    return sun(50, 50, 18)


@reg("雨", "下雨")
def rain():
    drops = "".join(line(f"M{x} {y}l-4 9", 2.4, INDIGO) for x, y in ((30, 60), (44, 66), (58, 60), (72, 66), (38, 78),
                                                                       (64, 78)))
    return cloud(50, 40, 1.5, GREY_L) + drops


GREY_L = "#D9D1CA"


@reg("雪")
def snow():
    def flake(cx, cy, r):
        return "".join(line(f"M{cx - r * c:g} {cy - r * s:g}L{cx + r * c:g} {cy + r * s:g}", 2, INDIGO)
                       for c, s in ((1, 0), (.5, .87), (-.5, .87)))
    return (cloud(50, 34, 1.4, WHITE) + flake(32, 64, 6) + flake(56, 72, 7) + flake(72, 58, 5)
            + ell(50, 86, 34, 4, WHITE, 1.6))


@reg("风")
def wind():
    return (line("M14 40H62Q74 40 74 30Q74 22 66 22Q58 22 60 30", 3) + line("M14 54H78Q90 54 90 64Q90 72 82 72Q74 72 76 64",
                                                                           3)
            + line("M20 68H50", 3) + path("M30 22Q36 14 44 22Q36 26 30 22Z", LEAF, 1.6)
            + path("M44 76Q52 70 58 78Q50 82 44 76Z", LEAF, 1.6))


@reg("晴")
def sunny():
    return sun(50, 46, 16) + cloud(74, 72, .6, WHITE)


@reg("阴")
def overcast():
    return cloud(40, 44, 1.2, GREY_L) + cloud(60, 60, 1.3, "#B8AFA8")


@reg("天气")
def weather():
    return sun(36, 36, 11) + cloud(58, 56, 1.2, WHITE) + line("M50 72l-3 7M62 72l-3 7", 2.2, INDIGO)


@reg("冰")
def ice():
    return (ground(84, 30) + path("M24 40L50 28L76 40V70L50 82L24 70Z", "#D7EAF5") + path("M24 40L50 52L76 40M50 52V82",
                                                                                         "none", 1.8)
            + line("M32 50L40 54M58 62L66 58", 2, WHITE))


@reg("冷")
def cold():
    from .cast import face
    return (face("wangdan", 50, 140, 1.15) + path("M28 84Q30 66 50 64Q70 66 72 84Z", SEAL)
            + line("M28 72H72", 3, WHITE) + line("M14 30l6 4M16 44l7 0M84 30l-6 4M84 44h-7", 2.2, INDIGO))


@reg("热")
def hot():
    from .cast import face
    return (face("aina", 50, 140, 1.15) + sun(84, 18, 6)
            + path("M76 46Q72 52 76 54Q80 52 76 46Z", WATER, 1.4) + path("M22 40Q18 46 22 48Q26 46 22 40Z", WATER, 1.4))


# ---- animals ----


@reg("狗")
def dog():
    return (ground(86, 30) + path("M70 50Q84 40 82 30", "none", 3.4)
            + path("M30 52Q30 40 44 40H64Q74 40 74 52V64Q74 70 68 70H36Q30 70 30 64Z", OCHRE)
            + rect(34, 64, 9, 20, OCHRE, 3) + rect(60, 64, 9, 20, OCHRE, 3)
            + circ(30, 38, 14, OCHRE) + path("M18 30Q12 40 20 48L24 36Z", "#8A5A2A", 1.6)
            + path("M38 26Q46 32 40 42L36 32Z", "#8A5A2A", 1.6) + ell(22, 42, 6, 4.4, "#F1DDB2", 1.4)
            + dot(17, 40, 2.2) + dot(28, 34, 1.8) + line("M30 52H44", 3, SEAL))


@reg("猫")
def cat():
    return (ground(86, 28) + path("M64 80Q86 80 82 60Q80 52 74 54", "none", 3.4)
            + path("M30 84Q28 56 50 54Q72 56 70 84Z", GREY) + circ(50, 42, 18, GREY)
            + path("M34 32L34 16L46 26Z", GREY) + path("M66 32L66 16L54 26Z", GREY)
            + dot(43, 42, 2.2) + dot(57, 42, 2.2) + path("M48 48h4l-2 2Z", PINK, 1)
            + line("M30 46H40M30 51L40 49M70 46H60M70 51L60 49", 1.2) + line("M44 66V84M56 66V84", 1.4))


@reg("马")
def horse():
    return (ground(88, 34) + path("M24 44Q18 56 22 66", "none", 4)
            + path("M26 42H64Q70 42 70 50V60Q70 64 64 64H32Q26 64 26 58Z", "#8A5A2A")
            + rect(30, 60, 7, 26, "#8A5A2A", 2) + rect(58, 60, 7, 26, "#8A5A2A", 2)
            + path("M62 46L72 20Q76 14 82 18L88 30Q90 36 84 36L76 34L70 52Z", "#8A5A2A")
            + path("M70 20Q64 24 62 40", "none", 3) + dot(78, 24, 1.8))


@reg("牛")
def cow():
    return (ground(88, 34) + path("M20 44H64Q70 44 70 52V62Q70 66 64 66H26Q20 66 20 60Z", WHITE)
            + flat("M30 46Q40 48 38 58Q30 60 28 52Z", INK) + rect(24, 62, 7, 22, WHITE, 2) + rect(58, 62, 7, 22, WHITE, 2)
            + path("M62 38Q62 28 74 28Q86 28 86 38V48Q86 56 74 56Q62 56 62 48Z", WHITE)
            + path("M62 32L56 26M86 32L92 26", "none", 2.6) + ell(74, 50, 9, 6, PINK, 1.6) + dot(69, 38, 1.8)
            + dot(79, 38, 1.8))


@reg("羊")
def sheep():
    wool = "".join(circ(x, y, 8, WHITE, 1.8) for x, y in ((28, 50), (38, 44), (50, 42), (62, 44), (68, 54), (58, 60),
                                                         (44, 60), (32, 58)))
    return (ground(86, 30) + line("M34 64V84M60 64V84", 4) + wool + ell(48, 52, 18, 10, WHITE, 0.1)
            + ell(76, 46, 9, 11, "#3B3533") + path("M70 38Q64 34 64 42", "none", 2) + dot(79, 44, 1.6, WHITE))


@reg("大熊猫")
def panda():
    return (ground(86, 30) + ell(50, 70, 24, 16, WHITE) + ell(30, 78, 9, 7, INK, 1) + ell(70, 78, 9, 7, INK, 1)
            + path("M28 56Q36 66 44 60", INK, 0.1) + circ(34, 24, 8, INK, 1) + circ(66, 24, 8, INK, 1)
            + circ(50, 42, 22, WHITE) + ell(41, 42, 5, 6.5, INK, 1) + ell(59, 42, 5, 6.5, INK, 1)
            + dot(42, 41, 1.6, WHITE) + dot(58, 41, 1.6, WHITE) + ell(50, 51, 3, 2, INK, 1)
            + path("M68 60Q80 50 74 40", "none", 2) + path("M70 44L84 30L86 34L74 48Z", LEAF, 1.6))


@reg("鸟")
def bird():
    return (line("M14 78H86", 3, "#8A5A2A") + line("M44 70V78M52 70V78", 2)
            + path("M30 52Q30 34 48 34Q62 34 64 48L82 44L68 56Q62 70 46 70Q30 68 30 52Z", INDIGO)
            + path("M36 52Q46 44 56 54Q46 60 36 52Z", "#7C9DD0", 1.6) + path("M30 42L20 45L30 48Z", SUN, 1.6)
            + dot(40, 42, 2))


@reg("动物")
def animals():
    return (ground(88, 40) + f'<g transform="translate(-6 18) scale(.62)">{dog()}</g>'
            + f'<g transform="translate(42 20) scale(.6)">{cat()}</g>'
            + f'<g transform="translate(26 -4) scale(.5)">{bird()}</g>')


# ---- transport ----


def _wheel(cx, cy, r=7):
    return circ(cx, cy, r, INK, 1) + circ(cx, cy, r * .4, GREY_L, 1.4)


@reg("汽车", "车")
def car():
    return (ground(86, 40) + path("M12 66V56Q12 50 18 50L28 36Q32 30 40 30H62Q68 30 72 36L80 50Q88 50 88 58V66Z", SEAL)
            + path("M32 48L38 38H48V48Z", SKYW, 1.6) + path("M54 48V38H64L70 48Z", SKYW, 1.6)
            + rect(80, 54, 6, 4, SUN, 1, 1.2) + _wheel(30, 68, 8) + _wheel(70, 68, 8))


@reg("出租车", "打车")
def taxi():
    return (car().replace(SEAL, SUN) + rect(42, 22, 16, 8, INK, 2, 1.6) + rect(45, 24, 10, 4, SUN, 1, 0.1))


@reg("公交车")
def bus():
    wins = "".join(rect(x, 34, 12, 12, SKYW, 2, 1.6) for x in (16, 32, 48, 64))
    return (ground(88, 40) + rect(10, 26, 80, 50, JADE, 6) + wins + rect(80, 34, 8, 26, SKYW, 2, 1.6)
            + line("M10 56H90", 1.8) + rect(14, 60, 10, 6, SUN, 1, 1.4) + _wheel(26, 78, 8) + _wheel(72, 78, 8))


@reg("地铁")
def metro():
    return (ground(88, 40) + rect(12, 22, 76, 56, "#D9D1CA", 12) + rect(20, 30, 60, 24, INK, 4, 1)
            + rect(24, 34, 52, 16, SKYW, 2, 1.4) + line("M12 62H88", 3, SEAL) + circ(26, 70, 4, SUN, 1.6)
            + circ(74, 70, 4, SUN, 1.6) + line("M20 82L28 78M80 82L72 78", 2.4) + line("M10 86H90", 2.4))


@reg("火车")
def train():
    return (ground(86, 42) + rect(10, 34, 52, 38, SEAL, 4) + rect(16, 40, 14, 12, SKYW, 2, 1.6)
            + rect(36, 40, 14, 12, SKYW, 2, 1.6) + path("M62 44H80Q88 44 88 52V72H62Z", "#7A2E22")
            + rect(66, 28, 10, 16, INK, 1, 1) + circ(71, 20, 5, GREY_L, 1.4) + circ(82, 12, 4, GREY_L, 1.4)
            + _wheel(22, 76, 7) + _wheel(48, 76, 7) + _wheel(76, 76, 7) + line("M6 84H94", 2))


@reg("高铁")
def bullet_train():
    return (ground(86, 44) + path("M6 70V40H62Q86 40 94 66Q94 70 90 70Z", WHITE) + line("M6 58H92", 3, INDIGO)
            + path("M66 44Q80 44 86 56H66Z", INK, 1) + "".join(rect(x, 46, 10, 8, SKYW, 1.5, 1.4) for x in (12, 28, 44))
            + line("M4 78H96", 2) + line("M14 74V78M40 74V78M66 74V78", 2))


@reg("飞机")
def airplane():
    return (path("M12 52Q12 44 22 44H70L84 30H90L84 46Q94 48 94 52Q94 56 84 58L90 74H84L70 60H22Q12 60 12 52Z", WHITE)
            + path("M40 46L58 20H66L58 46Z", INDIGO) + path("M40 58L58 84H66L58 58Z", INDIGO)
            + "".join(dot(x, 52, 1.8, INDIGO) for x in (24, 32, 70, 78)) + path("M12 52Q12 46 18 46V58Q12 58 12 52Z",
                                                                                 SKYW, 1.6))


@reg("飞")
def fly():
    return cloud(28, 70, .8, WHITE) + cloud(76, 32, .6, WHITE) + \
        f'<g transform="rotate(-22 50 52) translate(50 52) scale(.8) translate(-50 -52)">{airplane()}</g>' + \
        line("M8 76L22 70M12 86L28 78", 2, GREY)


@reg("自行车")
def bicycle():
    return (ground(84, 40) + circ(26, 64, 16, "none", 3) + circ(74, 64, 16, "none", 3)
            + path("M26 64L40 40H66L74 64M40 40L50 64L66 40M50 64H26", "none", 2.6) + line("M26 64L40 40", 2.6, SEAL)
            + line("M36 34H46M66 40L62 28H70", 2.6) + dot(26, 64, 2.4) + dot(74, 64, 2.4))


@reg("船")
def boat():
    return (rect(8, 68, 84, 18, WATER, 2) + line("M14 76q6 -4 12 0t12 0t12 0t12 0t12 0", 1.6, WHITE)
            + path("M16 58H84L74 74H26Z", SEAL) + line("M50 58V14", 2.4) + path("M52 18L78 52H52Z", WHITE)
            + path("M48 24L28 52H48Z", SUN))


# ---- places ----


@reg("学校")
def school():
    return building("#F1DDB2", SEAL, flag=True) + circ(50, 46, 5, WHITE, 1.6) + line("M50 46V43M50 46l2 1", 1.2)


@reg("医院")
def hospital():
    cross = rect(46, 22, 8, 22, SEAL, 1, 1.4) + rect(39, 29, 22, 8, SEAL, 1, 1.4)
    return building(WHITE, "#BFD3EA", tall=52, wide=60) + circ(50, 33, 14, WHITE) + cross


@reg("药店")
def pharmacy():
    pill = (f'<g transform="rotate(-35 50 30)">{path("M38 30A6 6 0 0 1 44 24H50V36H44A6 6 0 0 1 38 30Z", WHITE, 1.6)}'
            f'{path("M50 24H56A6 6 0 0 1 56 36H50Z", JADE, 1.6)}</g>')
    return building("#E7F4EE", JADE) + circ(50, 30, 12, WHITE) + pill


@reg("药")
def medicine():
    return (ground(86, 32) + rect(22, 30, 26, 52, "#E7F4EE", 4) + rect(24, 22, 22, 10, WHITE, 2)
            + rect(26, 46, 18, 16, WHITE, 1, 1.4) + rect(33, 50, 4, 8, SEAL, 0, 0.1) + rect(31, 52, 8, 4, SEAL, 0, 0.1)
            + f'<g transform="rotate(-30 66 62)">{path("M56 62A6 6 0 0 1 62 56H66V68H62A6 6 0 0 1 56 62Z", WHITE, 1.6)}'
            f'{path("M66 56H70A6 6 0 0 1 70 68H66Z", SEAL, 1.6)}</g>' + circ(72, 80, 5, WHITE, 1.6))


@reg("商店", "店")
def shop():
    stripes = "".join(path(f"M{x} 34H{x + 9}L{x + 9} 44Q{x + 4.5} 48 {x} 44Z", SEAL if i % 2 == 0 else WHITE, 1.6)
                      for i, x in enumerate(range(18, 82, 9)))
    return (shadow(50, 84, 38, 2.6) + rect(20, 40, 60, 42, "#F1DDB2") + rect(18, 26, 64, 8, SEAL, 1.5) + stripes
            + rect(26, 52, 22, 18, SKYW, 1.5, 1.6) + circ(32, 64, 3, SEAL, 1.2) + circ(40, 64, 3, SUN, 1.2)
            + rect(56, 52, 16, 30, WOOD, 1.5, 1.8) + line("M10 82H90"))


@reg("超市")
def supermarket():
    return (ground(86, 36) + line("M12 24H22L32 62H74L82 34H26", 2.8) + path("M26 34H82L74 62H32Z", "#E7F4EE", 1.8)
            + circ(36, 74, 5, INK, 1) + circ(68, 74, 5, INK, 1) + circ(44, 30, 7, SEAL, 1.6) + circ(58, 28, 8, SUN, 1.6)
            + path("M64 30L74 22L78 30Z", LEAF, 1.6) + line("M40 44H76M44 52H74", 1.4, GREY))


@reg("饭店", "饭馆")
def restaurant():
    sign = sign_disc(50, 30, WHITE, bowl(50, 28, 6, WHITE, SEAL) + line("M44 22L56 30", 1.4))
    return building("#F6E3C9", SEAL) + rect(16, 42, 68, 6, SEAL, 1, 1.6) + sign + \
        "".join(circ(x, 52, 3.6, SEAL, 1.4) for x in (24, 76))


@reg("酒店", "宾馆")
def hotel():
    bed = rect(43, 28, 14, 5, WHITE, 1, 1.2) + rect(43, 26, 5, 4, WHITE, 1, 1.2) + line("M43 33V35M57 31V35", 1.2)
    return (building(SKYW, INDIGO, wide=50, tall=60) + circ(50, 30, 11, SUN) + bed
            + "".join(rect(x, 46, 8, 8, WHITE, 1, 1.4) for x in (30, 62)))


@reg("银行")
def bank():
    cols = "".join(rect(x, 40, 6, 32, WHITE, 0, 1.6) for x in (24, 38, 56, 70))
    return (shadow(50, 84, 40, 2.6) + path("M14 36L50 16L86 36Z", STONE) + rect(18, 36, 64, 4, WHITE, 0, 1.6) + cols
            + rect(16, 72, 68, 6, STONE, 0, 1.8) + rect(12, 78, 76, 5, STONE, 0, 1.8) + coin(50, 28, 6))


@reg("机场")
def airport():
    return (shadow(50, 84, 40, 2.6) + path("M12 82V56Q50 40 88 56V82Z", SKYW) + line("M12 66H88", 1.6)
            + "".join(line(f"M{x} 52V82", 1.4) for x in (30, 50, 70)) + rect(62, 22, 6, 40, WHITE, 0, 1.8)
            + rect(56, 16, 18, 8, INDIGO, 2) + f'<g transform="translate(4 2) scale(.5)">{airplane()}</g>')


@reg("车站")
def station():
    return (ground(86, 40) + rect(14, 26, 72, 8, INDIGO, 2) + line("M20 34V82M80 34V82", 3)
            + rect(30, 56, 40, 6, WOOD, 1, 1.8) + line("M34 62V70M66 62V70", 2.4) + rect(40, 38, 20, 12, WHITE, 1, 1.6)
            + path("M44 47V41H50Q54 41 54 44Q54 47 50 47Z", INDIGO, 1.2))


@reg("公园")
def park():
    return (rect(8, 70, 84, 14, "#9CC7A2", 3) + leaf_tree(26, 74, 54, LEAF) + leaf_tree(78, 74, 38, JADE)
            + rect(42, 60, 26, 4, WOOD, 1, 1.6) + rect(42, 52, 26, 4, WOOD, 1, 1.6) + line("M45 64V72M65 64V72", 2)
            + sun(80, 22, 6))


@reg("动物园")
def zoo():
    bars = "".join(line(f"M{x} 40V84", 2.2) for x in range(16, 90, 10))
    neck = (path("M54 84V60L66 22Q68 16 74 18L80 22L76 26L72 26L64 62V84Z", SUN)
            + "".join(dot(x, y, 2, OCHRE) for x, y in ((60, 70), (62, 52), (66, 40), (70, 30))) + dot(75, 21, 1.4))
    return ground(86, 40) + neck + bars + line("M12 40H88M12 84H88", 3)


@reg("图书馆")
def library():
    books = "".join(rect(x, 52, 5, 18, c, 1, 1.4) for x, c in ((24, SEAL), (30, INDIGO), (36, SUN), (58, JADE),
                                                              (64, PURPLE), (70, SEAL)))
    return (shadow(50, 84, 40, 2.6) + path("M12 36L50 14L88 36Z", "#7C9C86") + rect(16, 36, 68, 46, "#F1E7C6")
            + rect(20, 46, 24, 28, WHITE, 1, 1.6) + rect(54, 46, 24, 28, WHITE, 1, 1.6) + books
            + line("M20 70H44M54 70H78", 1.6) + path("M42 28Q50 24 50 30Q50 24 58 28V34Q50 30 50 34Q50 30 42 34Z",
                                                     WHITE, 1.4))


@reg("书店")
def bookstore():
    return shop().replace(SEAL, INDIGO).replace(
        rect(26, 52, 22, 18, SKYW, 1.5, 1.6),
        rect(26, 52, 22, 18, SKYW, 1.5, 1.6) + rect(29, 56, 4, 12, SEAL, 1, 1.2) + rect(34, 56, 4, 12, SUN, 1, 1.2)
        + rect(39, 56, 4, 12, JADE, 1, 1.2))


@reg("电影")
def film():
    holes = "".join(rect(x, 30, 4, 4, "#FBF3E6", 0.5, 0.1) + rect(x, 66, 4, 4, "#FBF3E6", 0.5, 0.1)
                    for x in range(18, 84, 9))
    return (ground(86, 36) + f'<g transform="rotate(-8 50 50)">{rect(12, 26, 76, 48, INK, 3, 1)}{holes}'
            f'{rect(18, 38, 18, 24, SKYW, 1, 1.2)}{rect(41, 38, 18, 24, "#F3D27A", 1, 1.2)}'
            f'{rect(64, 38, 18, 24, "#E5C6C0", 1, 1.2)}</g>')


@reg("电影院")
def cinema():
    seats = "".join(path(f"M{x} 82V74Q{x} 70 {x + 4} 70H{x + 10}Q{x + 14} 70 {x + 14} 74V82Z", SEAL, 1.6)
                    for x in (16, 36, 56, 76) if x < 80)
    return (rect(10, 14, 80, 50, INK, 3, 1) + rect(16, 20, 68, 38, SKYW, 1, 1.4)
            + path("M16 58L36 36L48 48L60 32L84 58Z", JADE, 1.4) + circ(70, 28, 4, SUN, 1.2) + seats)


@reg("教室")
def classroom():
    return (rect(10, 14, 80, 40, WOOD_D, 3) + rect(14, 18, 72, 32, "#2F4A3C", 1, 1.6)
            + line("M22 28H44M22 38H38", 2, WHITE) + circ(64, 34, 6, "none", 2).replace(INK, WHITE)
            + path("M18 66H46L44 72H20Z", WOOD) + line("M22 72V84M42 72V84", 2.4)
            + path("M54 66H82L80 72H56Z", WOOD) + line("M58 72V84M78 72V84", 2.4))


@reg("办公室")
def office():
    return (rect(10, 14, 80, 40, SKYW, 2) + "".join(rect(x, 24, 8, 30, "#BFD3EA", 0, 1.4) for x in (18, 32, 70))
            + line("M50 14V54", 1.6) + path("M14 66H70L68 72H16Z", WOOD) + line("M20 72V86M64 72V86", 2.4)
            + rect(26, 48, 26, 18, INK, 2, 1) + rect(29, 51, 20, 12, SKYW, 1, 0.1) + line("M39 66V62", 2)
            + path("M76 86V72H86V86Z", OCHRE) + path("M81 72q-8 -10 -4 -20M81 72q6 -10 4 -18", "none", 2.4))


@reg("体育馆")
def gym():
    return (shadow(50, 84, 40, 2.6) + path("M10 82V50Q50 20 90 50V82Z", "#F1DDB2") + line("M14 60H86", 1.6)
            + rect(40, 62, 20, 20, WOOD, 1, 1.8) + circ(50, 40, 9, ORANGE) + line("M41 40H59M50 31V49", 1.4))


@reg("洗手间", "卫生间")
def restroom():
    return (rect(18, 14, 64, 72, SKYW, 4) + line("M50 14V86", 2)
            + circ(34, 34, 5, INDIGO, 1.6) + path("M28 44H40V64H28Z", INDIGO, 1.6)
            + circ(66, 34, 5, SEAL, 1.6) + path("M66 42L58 64H74Z", SEAL, 1.6)
            + line("M31 64V76M37 64V76M63 64V76M69 64V76", 2.4))


@reg("楼")
def tower():
    wins = "".join(rect(x, y, 8, 7, SKYW, 1, 1.2) for y in range(22, 74, 12) for x in (36, 46, 56))
    return ground(86, 26) + rect(30, 12, 40, 74, "#E9D3AE", 2) + wins + rect(45, 74, 10, 12, WOOD_D, 1, 1.6)


@reg("房子")
def house():
    return (ground(86, 36) + path("M16 46L50 18L84 46Z", SEAL) + rect(24, 44, 52, 40, "#F1DDB2")
            + rect(32, 52, 14, 12, SKYW, 1.5, 1.6) + rect(54, 58, 14, 26, WOOD, 1.5, 1.8) + rect(66, 22, 8, 16, STONE, 0, 1.6))


@reg("家")
def home():
    return house() + path("M44 34Q44 28 50 30Q56 28 56 34Q56 38 50 42Q44 38 44 34Z", PINK, 1.4)


@reg("路", "马路")
def road():
    return (rect(8, 20, 84, 64, "#9CC7A2", 3) + path("M36 20H64L84 84H16Z", "#8F8783")
            + line("M50 26V34M50 44V54M50 64V78", 3, WHITE) + leaf_tree(18, 56, 26, LEAF) + leaf_tree(84, 50, 22, LEAF))


@reg("街")
def street():
    return (rect(8, 70, 84, 14, "#8F8783", 2) + line("M14 77H26M38 77H50M62 77H74", 2.4, WHITE)
            + rect(10, 30, 22, 40, "#F1DDB2", 1) + rect(34, 18, 26, 52, SKYW, 1) + rect(62, 36, 26, 34, "#E5C6C0", 1)
            + "".join(rect(x, y, 6, 6, WHITE, 1, 1.2) for x, y in ((15, 38), (23, 38), (39, 26), (49, 26), (39, 40),
                                                                    (49, 40), (68, 44), (78, 44))))
