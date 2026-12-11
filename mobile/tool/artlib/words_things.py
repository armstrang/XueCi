"""Word pictures: home, school, office and everyday things."""

from .ink import PURPLE, ORANGE, SUN, PINK, WOOD_D, STONE, WATER, GREY, SKYW
from .wordbase import (reg, ground, coin, paper_sheet, ticket, cup, INK, WHITE, SEAL, INDIGO, OCHRE, JADE, WOOD,
                       rect, path, line, flat, shadow, circ, ell, dot)


@reg("桌子")
def table():
    return (ground(84, 36) + path("M14 42H86L80 50H20Z", WOOD) + rect(20, 50, 60, 6, WOOD_D, 0, 1.8)
            + rect(24, 56, 6, 28, WOOD_D, 1, 1.8) + rect(70, 56, 6, 28, WOOD_D, 1, 1.8))


@reg("椅子")
def chair():
    return (ground(86, 26) + rect(34, 14, 32, 34, WOOD, 4) + line("M40 24H60M40 32H60", 1.6, WOOD_D)
            + path("M28 52H72L68 60H32Z", WOOD) + rect(32, 60, 5, 26, WOOD_D, 1, 1.8) + rect(63, 60, 5, 26, WOOD_D, 1, 1.8)
            + rect(36, 46, 5, 8, WOOD_D, 0, 1.6) + rect(59, 46, 5, 8, WOOD_D, 0, 1.6))


@reg("床")
def bed():
    return (ground(84, 40) + rect(12, 34, 10, 50, WOOD_D, 2) + rect(80, 50, 8, 34, WOOD_D, 2)
            + rect(16, 56, 70, 18, WHITE, 3) + path("M36 56H84V74H36Z", INDIGO)
            + line("M36 62H84", 1.6, WHITE) + rect(22, 46, 18, 10, WHITE, 5))


@reg("门")
def door():
    return (ground(88, 28) + rect(26, 10, 48, 78, FLOOR_D, 0) + rect(31, 15, 38, 73, SEAL, 1)
            + rect(36, 22, 28, 22, "#B65438", 2, 1.6) + rect(36, 50, 28, 30, "#B65438", 2, 1.6)
            + circ(62, 50, 2.6, SUN, 1.4))


FLOOR_D = "#E9D3AE"


@reg("窗户")
def window():
    return (rect(20, 14, 60, 64, WOOD, 3) + rect(26, 20, 48, 52, SKYW, 1) + line("M50 20V72M26 46H74")
            + flat("M30 42Q34 34 42 36Q44 30 46 36", WHITE, .9) + rect(16, 76, 68, 6, WOOD_D, 2))


@reg("灯")
def lamp():
    return (ground(88, 22) + path("M32 44L40 16H60L68 44Z", SUN) + line("M50 44V82", 3) + ell(50, 84, 16, 4, INK, 1)
            + flat("M36 46L24 76H76L64 46Z", SUN, .2) + line("M46 22L42 38", 2, WHITE))


@reg("电视")
def tv():
    return (ground(86, 30) + rect(14, 22, 72, 48, INK, 5) + rect(19, 27, 62, 38, SKYW, 2, 1.4)
            + path("M19 56L34 42L46 52L58 38L81 58V65H19Z", JADE, 1.4) + circ(70, 36, 4, SUN, 1.4)
            + line("M40 70L36 84M60 70L64 84M30 84H70", 2.4))


@reg("电脑")
def computer():
    return (ground(86, 34) + rect(20, 18, 60, 42, INK, 4) + rect(24, 22, 52, 34, SKYW, 2, 1.4)
            + rect(30, 28, 22, 4, INDIGO, 1, 1) + rect(30, 36, 34, 3, WHITE, 1, 1) + rect(30, 43, 28, 3, WHITE, 1, 1)
            + path("M14 64H86L80 76H20Z", GREY) + line("M28 69H72", 1.4, WHITE) + rect(44, 60, 12, 4, GREY, 0, 1.6))


@reg("笔记本")
def laptop():
    return (ground(84, 36) + path("M24 20H76V62H24Z", "#5A4D46") + rect(28, 24, 44, 34, SKYW, 2, 1.4)
            + path("M14 62H86L82 72H18Z", STONE) + line("M40 67H60", 2))


@reg("手机")
def phone():
    return (ground(88, 18) + rect(32, 10, 36, 76, INK, 7) + rect(36, 18, 28, 58, SKYW, 2, 1.4)
            + rect(40, 24, 9, 9, SEAL, 2, 1.2) + rect(51, 24, 9, 9, JADE, 2, 1.2) + rect(40, 36, 9, 9, SUN, 2, 1.2)
            + rect(51, 36, 9, 9, INDIGO, 2, 1.2) + rect(45, 13, 10, 2, WHITE, 1, 0.1) + circ(50, 81, 2, WHITE, 1))


@reg("电话")
def telephone():
    return (ground(86, 30) + path("M24 50Q24 40 34 40H66Q76 40 76 50L80 80H20Z", SEAL)
            + path("M18 34Q18 22 50 22Q82 22 82 34L72 38L66 30H34L28 38Z", SEAL)
            + circ(50, 62, 10, WHITE) + circ(50, 62, 3, SEAL, 1.4)
            + "".join(dot(50 + 7 * c, 62 + 7 * s, 1.2) for c, s in ((1, 0), (-1, 0), (0, 1), (0, -1), (.7, .7), (-.7, -.7))))


@reg("空调")
def aircon():
    return (rect(14, 18, 72, 26, WHITE, 6) + rect(20, 36, 60, 4, GREY_L, 2, 1.4) + dot(76, 26, 2, JADE)
            + "".join(line(f"M{x} 52q-4 8 0 14t0 14", 2, WATER) for x in (34, 50, 66))
            + path("M44 62l6 4l6 -4M44 70l6 4l6 -4", "none", 1.6))


GREY_L = "#D9D1CA"


@reg("洗衣机")
def washer():
    return (ground(88, 26) + rect(24, 14, 52, 72, WHITE, 5) + line("M24 28H76") + dot(32, 21, 2) + dot(40, 21, 2)
            + rect(58, 18, 12, 6, GREY_L, 2, 1.4) + circ(50, 56, 18, GREY_L) + circ(50, 56, 12, WATER, 1.6)
            + path("M40 58q5 -5 10 0t10 0", "none", 1.6, ))


@reg("书")
def book():
    return (ground(84, 34) + path("M50 28Q36 20 16 24V76Q36 72 50 80Z", WHITE) + path("M50 28Q64 20 84 24V76Q64 72 50 80Z", WHITE)
            + path("M14 28V80Q34 76 50 84Q66 76 86 80V28", "none", 2) + line("M50 28V80", 1.6)
            + line("M22 36Q34 33 44 38M22 46Q34 43 44 48M22 56Q34 53 44 58M56 38Q66 33 78 36M56 48Q66 43 78 46", 1.4,
                   GREY))


@reg("课本")
def textbook():
    return (ground(86, 30) + rect(26, 14, 50, 70, INDIGO, 3) + rect(22, 14, 8, 70, "#244B79", 2)
            + rect(36, 24, 32, 22, WHITE, 2, 1.6) + circ(52, 35, 6, SEAL, 1.4) + line("M38 58H66M38 66H60", 2, WHITE))


@reg("本子")
def notebook():
    rings = "".join(f'<circle cx="30" cy="{y}" r="3" fill="none" stroke="{INK}" stroke-width="1.8"/>' for y in
                    range(22, 82, 10))
    return (ground(88, 28) + rect(30, 14, 48, 72, SUN, 3) + rect(38, 26, 32, 12, WHITE, 1, 1.6) + rings)


@reg("笔记")
def notes():
    return (ground(86, 32) + paper_sheet(22, 18, 46, 64, 7) + path("M76 22L82 28L58 72L50 74L52 66Z", SUN)
            + line("M52 66L58 72", 1.6) + flat("M50 74L52 66L58 72Z", INK))


@reg("笔")
def pen():
    return (ground(84, 30) + path("M24 78L30 64L72 22Q78 18 82 22Q86 26 80 32L38 74Z", INDIGO)
            + path("M24 78L30 64L38 74Z", WHITE) + flat("M24 78L27 71L31 75Z", INK) + line("M66 28L76 38", 2, WHITE))


@reg("铅笔")
def pencil():
    return (ground(84, 30) + path("M22 80L28 64L70 22L80 32L38 74Z", SUN) + path("M22 80L28 64L38 74Z", "#F1DDB2")
            + flat("M22 80L25 73L29 77Z", INK) + path("M70 22L74 18Q78 16 82 20Q84 24 80 28L80 32Z", PINK)
            + line("M32 68L74 26", 1.4, OCHRE))


@reg("纸")
def paper():
    return ground(86, 30) + path("M26 14H62L76 28V84H26Z", WHITE) + path("M62 14V28H76", "none", 1.8)


@reg("词典", "字典")
def dictionary():
    tabs = "".join(rect(74, y, 6, 7, c, 1, 1.4) for y, c in ((24, SEAL), (36, JADE), (48, SUN), (60, INDIGO)))
    return (ground(88, 30) + tabs + rect(22, 14, 54, 72, "#7A2E22", 3) + rect(26, 14, 50, 72, SEAL, 3)
            + rect(34, 26, 34, 20, WHITE, 2, 1.6) + path("M42 38L48 30L54 38L60 32", "none", 1.6)
            + line("M36 74H66", 3, SUN))


@reg("报纸")
def newspaper():
    return (ground(84, 34) + path("M16 22H80V76Q80 82 74 82H22Q16 82 16 76Z", WHITE) + rect(22, 28, 52, 10, INK, 1, 0.1)
            + rect(22, 44, 22, 18, STONE, 1, 1.4) + line("M50 46H74M50 52H74M50 58H70M22 68H74M22 74H66", 1.6, GREY)
            + path("M80 30H86V76Q86 82 80 82", "none", 2))


@reg("信")
def letter():
    return (ground(80, 36) + rect(14, 30, 72, 46, WHITE, 3) + path("M14 32L50 58L86 32", "none", 2)
            + rect(66, 36, 12, 14, SEAL, 1, 1.6) + line("M24 62H40M24 68H36", 1.6, GREY))


@reg("邮件", "邮箱")
def email():
    return (ground(86, 30) + rect(20, 24, 60, 46, SKYW, 4) + path("M20 28L50 52L80 28", "none", 2)
            + circ(76, 26, 9, SEAL) + line("M76 21V27", 2, WHITE) + dot(76, 31, 1.4, WHITE))


@reg("书包")
def schoolbag():
    return (ground(88, 28) + path("M36 30Q36 14 50 14Q64 14 64 30", "none", 3) + rect(24, 26, 52, 60, INDIGO, 10)
            + path("M24 46Q50 54 76 46", "none", 2) + rect(36, 58, 28, 18, "#244B79", 4) + rect(46, 44, 8, 8, SUN, 2, 1.4))


@reg("包")
def bag():
    return (ground(86, 32) + path("M34 40Q34 16 50 16Q66 16 66 40", "none", 3)
            + path("M18 40H82L76 84H24Z", OCHRE) + line("M18 52H82", 1.8) + rect(44, 48, 12, 9, SUN, 2, 1.6))


@reg("箱子", "行李")
def suitcase():
    return (ground(90, 26) + path("M40 26V16H60V26", "none", 3) + rect(24, 26, 52, 58, SEAL, 6)
            + line("M38 30V80M62 30V80", 2) + circ(34, 87, 3, INK, 1) + circ(66, 87, 3, INK, 1)
            + rect(46, 50, 8, 10, SUN, 2, 1.4))


@reg("伞")
def umbrella():
    return (ground(88, 26) + path("M14 46Q16 16 50 14Q84 16 86 46Q80 40 74 46Q68 40 62 46Q56 40 50 46Q44 40 38 46Q32 40 "
                                  "26 46Q20 40 14 46Z", INDIGO)
            + path("M50 14Q40 26 38 46M50 14Q60 26 62 46", "none", 1.6) + line("M50 46V80Q50 86 44 86Q38 86 38 80", 3)
            + line("M50 10V14", 2.4))


@reg("雨衣")
def raincoat():
    return (ground(88, 30) + path("M38 18Q50 8 62 18L66 28L80 40L74 48L70 44V86H30V44L26 48L20 40L34 28Z", SUN)
            + path("M40 26Q50 34 60 26", "none", 1.8) + line("M50 32V86", 1.6) + dot(54, 46) + dot(54, 58) + dot(54, 70))


@reg("手表")
def watch():
    return (rect(40, 10, 20, 22, "#5A4D46", 4) + rect(40, 68, 20, 22, "#5A4D46", 4) + circ(50, 50, 22, SUN)
            + circ(50, 50, 17, WHITE, 1.6) + line("M50 50V39M50 50L58 54", 2.2) + dot(50, 50, 1.8)
            + rect(71, 46, 5, 8, SUN, 1, 1.6))


@reg("钱")
def money():
    note = (rect(14, 30, 58, 32, JADE, 3) + rect(20, 36, 46, 20, "#7FB596", 2, 1.4) + circ(43, 46, 7, WHITE, 1.4))
    return (ground(84, 34) + f'<g transform="rotate(-10 43 46)">{note}</g>' + coin(66, 70, 11) + coin(80, 60, 9))


@reg("信用卡", "卡")
def card():
    return (ground(80, 36) + rect(16, 28, 68, 44, INDIGO, 5) + rect(16, 38, 68, 8, INK, 0, 0.1)
            + rect(24, 52, 12, 9, SUN, 2, 1.4) + line("M44 58H74", 2, WHITE) + circ(70, 34, 0.1, INDIGO, 0.1))


@reg("护照")
def passport():
    return (ground(88, 28) + rect(26, 12, 50, 72, "#7A2E22", 4) + circ(51, 42, 13, "none", 1.8)
            + path("M38 42H64M51 29Q44 42 51 55Q58 42 51 29", "none", 1.6) + line("M36 70H66", 2.4, SUN))


@reg("票")
def ticket_word():
    return ground(80, 30) + ticket(50, 54, SEAL)


@reg("机票")
def plane_ticket():
    plane = path("M44 49l14 -2l7 -8l3 1l-3 8l8 1l2 -3h2l-1 5l1 5h-2l-2 -3l-8 1l3 8l-3 1l-7 -8l-14 -2Z", WHITE, 1.2)
    return ground(82, 34) + ticket(50, 56, INDIGO, 70, 34) + f'<g transform="translate(-14 2)">{plane}</g>'


@reg("门票")
def admission_ticket():
    return ground(82, 30) + ticket(50, 56, JADE, 64, 30) + path("M22 48L28 40L34 48L30 48L30 54L26 54L26 48Z", WHITE, 1)


@reg("地图")
def map_():
    return (ground(86, 34) + path("M14 24L36 16L64 24L86 16V76L64 84L36 76L14 84Z", "#F1E7C6")
            + line("M36 16V76M64 24V84", 1.6) + path("M20 60Q34 40 48 52T80 36", "none", 2.6)
            + line("M20 60Q34 40 48 52T80 36", 1.2, WHITE) + flat("M20 30Q28 26 30 36Q22 40 20 30Z", "#9CC7A2")
            + path("M64 30Q64 22 70 22Q76 22 76 30Q76 36 70 44Q64 36 64 30Z", SEAL, 1.6) + dot(70, 30, 2, WHITE))


@reg("照片")
def photo():
    return (ground(86, 32) + f'<g transform="rotate(-6 50 50)">{rect(18, 18, 64, 64, WHITE, 2)}'
            f'{rect(24, 24, 52, 40, SKYW, 0, 1.4)}{path("M24 64L40 44L52 56L60 48L76 64Z", JADE, 1.4)}'
            f'{circ(64, 34, 5, SUN, 1.4)}</g>')


@reg("照相机")
def camera():
    return (ground(84, 34) + rect(16, 32, 68, 46, INK, 6) + rect(34, 24, 18, 10, INK, 2) + circ(50, 55, 16, GREY)
            + circ(50, 55, 10, INDIGO, 1.6) + circ(46, 51, 3, WHITE, 0.1) + rect(70, 38, 8, 5, SUN, 1, 1.2))


@reg("礼物")
def gift():
    return (ground(88, 34) + rect(20, 42, 60, 44, SEAL, 3) + rect(16, 32, 68, 14, "#B65438", 3)
            + rect(45, 32, 10, 54, SUN, 0, 1.8) + path("M50 32Q36 14 30 22Q26 30 50 32Q74 30 70 22Q64 14 50 32Z", SUN))


@reg("钥匙")
def key():
    return (ground(80, 30) + circ(32, 50, 14, SUN) + circ(32, 50, 5, "#FBF3E6", 1.8)
            + path("M44 46H84V54H78V62H72V54H66V60H60V54H44Z", SUN))


@reg("黑板")
def blackboard():
    return (ground(86, 36) + rect(12, 16, 76, 54, WOOD_D, 3) + rect(16, 20, 68, 46, "#2F4A3C", 1, 1.6)
            + line("M24 32Q32 26 40 32T56 32M24 44H50M24 54Q30 50 36 54", 2, WHITE) + circ(66, 46, 8, "none", 2)
            .replace(INK, WHITE) + rect(56, 68, 12, 4, WHITE, 1, 1.4) + line("M30 70V84M70 70V84", 3))


@reg("钟")
def clock():
    return (ground(86, 28) + circ(50, 50, 32, WHITE) + circ(50, 50, 32, "none", 3)
            + "".join(dot(50 + 26 * c, 50 + 26 * s, 1.8) for c, s in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            + line("M50 50V30M50 50L64 58", 2.6) + dot(50, 50, 2.4, SEAL))
