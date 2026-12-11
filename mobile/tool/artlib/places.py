"""Place templates for the chapter scenes (360 x 240 units, rendered 720 px wide).

Each template returns a Place: the background (`back`), things drawn in front of the people (`front`), where people
stand (`stand`: x positions on the floor at `floor`), whether they show from the waist up behind a counter or desk
(`bust`), and free spots for the chapter's things (`slots`: x, y, size)."""

from .ink import (INK, WHITE, SEAL, INDIGO, PURPLE, OCHRE, JADE, WOOD, WOOD_D, SKYW, FLOOR, STONE, WATER, GREY,
                  GREY_L, LEAF, SUN, ORANGE, PINK, rect, path, line, flat, circ, ell, dot, shadow, tr)
from .wordbase import sun, moon, cloud, leaf_tree, coin, bowl

SW, SH = 360, 240


class Place:
    def __init__(self, back, front="", stand=(90, 180, 270), floor=214, bust=False, slots=(), sky=False, counter=0,
                 desk=0, laptops=False):
        self.back, self.front, self.stand, self.floor, self.bust = back, front, stand, floor, bust
        self.slots, self.sky = list(slots), sky
        self.counter = counter  # a service counter's top: staff stand behind it (waist up), customers in front
        self.desk = desk        # a desk's top: everyone sits behind it (waist up)
        self.laptops = laptops  # a laptop (seen from behind) in front of each person at the desk


def _room(wall="#F4E7D3", floor=FLOOR, fy=172):
    return rect(-4, -4, SW + 8, fy + 4, wall, 0, 0.1) + rect(-4, fy, SW + 8, SH - fy + 4, floor, 0, 0.1) + \
        line(f"M0 {fy}H{SW}")


def _window(x, y, w, h, night=False):
    s = rect(x, y, w, h, WOOD, 3) + rect(x + 5, y + 5, w - 10, h - 10, "#2E3F63" if night else SKYW, 1, 1.6)
    s += line(f"M{x + w / 2} {y + 5}V{y + h - 5}M{x + 5} {y + h / 2}H{x + w - 5}", 1.8)
    if night:
        s += moon(x + w * .72, y + h * .3, 6)
    else:
        s += flat(f"M{x + 10} {y + h / 2 - 6}q6 -8 14 -3q4 -6 9 0", WHITE, .9)
    return s


def _plant(x, base, h=34):
    return (path(f"M{x - 9} {base}L{x - 11} {base - 16}H{x + 11}L{x + 9} {base}Z", OCHRE)
            + path(f"M{x} {base - 16}q-12 -{h * .5} -4 -{h}M{x} {base - 16}q10 -{h * .45} 6 -{h * .9}"
                   f"M{x} {base - 16}q-2 -{h * .4} 0 -{h * .75}", "none", 3).replace(INK, JADE)
            + line(f"M{x} {base - 16}q-12 -{h * .5} -4 -{h}M{x} {base - 16}q10 -{h * .45} 6 -{h * .9}", 1.2))


def _desk(x0, x1, y, fill=WOOD):
    return rect(x0, y, x1 - x0, 8, fill, 2) + line(f"M{x0 + 8} {y + 8}V{y + 40}M{x1 - 8} {y + 8}V{y + 40}", 3)


def _counter(y=170, fill=WOOD, top=WOOD_D):
    return rect(-4, y, SW + 8, SH - y + 4, fill, 0) + rect(-4, y - 6, SW + 8, 8, top, 2)


def _shelf(x, y, w, items):
    s = rect(x, y, w, 6, WOOD_D, 1, 1.8)
    for i, (c, kind) in enumerate(items):
        cx = x + 10 + i * ((w - 20) / max(1, len(items) - 1))
        if kind == "book":
            s += rect(cx - 4, y - 20, 8, 20, c, 1, 1.5)
        elif kind == "jar":
            s += rect(cx - 6, y - 16, 12, 16, c, 3, 1.5) + rect(cx - 4, y - 19, 8, 4, WHITE, 1, 1.2)
        else:
            s += circ(cx, y - 7, 7, c, 1.6)
    return s


def _city(y=172, n=7, tall=1.0):
    cols = ("#E7D8C2", "#D9E3EC", "#EBD3CB", "#DCE7D6")
    s = ""
    for i in range(n):
        x = i * (SW / n)
        h = (50 + (i * 37) % 60) * tall
        s += rect(x + 4, y - h, SW / n - 8, h, cols[i % 4], 1, 1.6)
        for r in range(int(h // 18)):
            s += rect(x + 12, y - h + 8 + r * 18, 8, 8, WHITE, 1, 1.1) + rect(x + SW / n - 22, y - h + 8 + r * 18, 8, 8,
                                                                             WHITE, 1, 1.1)
    return s


def _board(x, y, w, h, chart=False, fill="#2F4A3C"):
    s = rect(x, y, w, h, WOOD_D, 3) + rect(x + 5, y + 5, w - 10, h - 10, fill, 1, 1.6)
    if chart:
        bars = "".join(rect(x + 16 + i * 18, y + h - 12 - hh, 10, hh, c, 1, 1.4)
                       for i, (hh, c) in enumerate(((16, INDIGO), (26, JADE), (20, SUN), (34, SEAL))))
        s += bars + line(f"M{x + 12} {y + h - 12}H{x + w - 12}", 1.6)
    else:
        s += line(f"M{x + 14} {y + 18}H{x + w * .55}M{x + 14} {y + 30}H{x + w * .4}", 2, WHITE)
    return s


# ---- the places ----

def classroom():
    back = (_room("#F1E7D6") + _board(70, 28, 220, 92) + rect(150, 124, 60, 5, WOOD_D, 1, 1.6) + _window(14, 34, 44, 60)
            + _window(302, 34, 44, 60) + circ(180, 16, 0.1, INK, 0.1))
    front = _desk(16, 140, 196) + _desk(220, 344, 196)
    return Place(back, front, stand=(78, 180, 282), slots=[(40, 181, 44), (320, 181, 44), (128, 181, 40)])


def restaurant():
    lanterns = "".join(line(f"M{x} 0V18", 1.6) + ell(x, 30, 12, 13, SEAL) + line(f"M{x - 12} 30H{x + 12}", 1.2, SUN)
                       for x in (70, 180, 290))
    back = _room("#F3E0CC", "#E9D3AE") + lanterns + _window(18, 60, 60, 56) + _window(282, 60, 60, 56)
    front = rect(100, 192, 160, 9, WOOD, 2) + line("M118 201V240M242 201V240", 3)
    return Place(back, front, stand=(70, 180, 290), slots=[(140, 177, 44), (220, 177, 44), (180, 178, 38)])


def cafe():
    back = (_room("#EFE3D3", "#E6D2B5") + _board(120, 24, 120, 62, fill="#3B3533") + _shelf(20, 110, 80, [
        (WHITE, "jar"), (SEAL, "jar"), (SKYW, "jar")]) + _shelf(260, 110, 80, [(JADE, "jar"), (WHITE, "jar"),
                                                                                (OCHRE, "jar")]) + _plant(330, 172))
    front = rect(110, 194, 140, 8, WOOD, 2) + line("M130 202V240M230 202V240", 3)
    return Place(back, front, stand=(70, 180, 290), slots=[(150, 179, 44), (210, 179, 44), (60, 94, 36, "w")])


def shop():
    awn = "".join(path(f"M{x} 0H{x + 30}V14Q{x + 15} 22 {x} 14Z", SEAL if i % 2 == 0 else WHITE, 1.6)
                  for i, x in enumerate(range(0, 360, 30)))
    back = (_room("#F4E7D3") + awn + _shelf(20, 70, 120, [(SEAL, "o"), (ORANGE, "o"), (SUN, "o"), (JADE, "o")])
            + _shelf(20, 120, 120, [(INDIGO, "jar"), (WHITE, "jar"), (SEAL, "jar")])
            + _shelf(220, 70, 120, [(PURPLE, "o"), (SEAL, "o"), (SUN, "o"), (ORANGE, "o")])
            + _shelf(220, 120, 120, [(JADE, "jar"), (OCHRE, "jar"), (WHITE, "jar")]))
    front = rect(140, 186, 80, 8, WOOD, 2) + rect(146, 194, 68, 30, WOOD_D, 1, 1.8)
    return Place(back, front, stand=(70, 180, 290), slots=[(162, 170, 40), (200, 170, 40), (324, 194, 48)])


def clothes_shop():
    rail = line("M30 40H200", 3) + "".join(
        line(f"M{x} 40V48", 1.6) + path(f"M{x - 12} 52L{x} 48L{x + 12} 52L{x + 10} 96H{x - 10}Z", c, 1.6)
        for x, c in ((52, SEAL), (86, INDIGO), (120, SUN), (154, PURPLE), (186, JADE)))
    mirror = rect(270, 30, 60, 130, WOOD, 30) + rect(278, 38, 44, 114, SKYW, 22, 1.6) + \
        line("M290 60L300 50M290 80L310 60", 2, WHITE)
    back = _room("#F2E6E0") + rail + mirror
    return Place(back, "", stand=(80, 170, 250), slots=[(226, 194, 50), (30, 194, 44)])


def home():
    sofa = rect(210, 134, 120, 38, PURPLE, 10) + rect(200, 124, 18, 50, PURPLE, 6) + rect(322, 124, 18, 50, PURPLE, 6)
    back = (_room("#F4E9D8") + _window(30, 34, 70, 70) + rect(140, 40, 40, 30, WHITE, 2) +
            path("M144 66L156 52L166 60L176 48V66Z", JADE, 1.4) + sofa + _plant(122, 172, 40)
            + rect(250, 26, 36, 36, WHITE, 18) + line("M268 44V32M268 44L276 48", 1.6))
    front = rect(140, 194, 80, 7, WOOD, 2) + line("M150 201V226M210 201V226", 3)
    return Place(back, front, stand=(70, 170, 270), slots=[(165, 179, 38), (198, 179, 36), (300, 152, 40)])


def bedroom():
    bed = rect(200, 140, 140, 32, WHITE, 4) + rect(196, 116, 12, 60, WOOD_D, 3) + rect(214, 130, 30, 14, WHITE, 6) + \
        path("M246 140H340V164H246Z", INDIGO)
    back = _room("#E8E4F0", FLOOR) + _window(40, 30, 64, 70, True) + bed + rect(140, 150, 40, 22, WOOD, 2) + \
        circ(160, 140, 8, WHITE, 1.6) + line("M160 140V135M160 140L163 142", 1.2)
    return Place(back, "", stand=(70, 130), slots=[(160, 136, 32), (300, 126, 40)])


def street():
    back = (rect(-4, -4, SW + 8, 180, "#E6EEF3", 0, 0.1) + _city(172) + rect(-4, 172, SW + 8, 72, "#B9B2AC", 0, 0.1)
            + line("M0 172H360") + "".join(line(f"M{x} 210H{x + 24}", 3, WHITE) for x in range(10, 360, 48))
            + leaf_tree(20, 176, 60, LEAF) + leaf_tree(342, 176, 56, LEAF)
            + rect(300, 100, 8, 72, GREY, 1, 1.6) + rect(294, 84, 20, 40, INK, 3, 1)
            + circ(304, 94, 4, SEAL, 1) + circ(304, 104, 4, SUN, 1) + circ(304, 114, 4, "#3E9B5F", 1))
    return Place(back, "", stand=(90, 180, 250), floor=222, slots=[(170, 206, 64), (320, 206, 56)], sky=True)


def station():
    board = rect(110, 22, 140, 44, INK, 4, 1) + "".join(rect(122, 32 + i * 10, 116 - (i % 2) * 30, 5, c, 1, 0.1)
                                                        for i, c in enumerate((SUN, WHITE, WHITE)))
    train = (rect(-4, 96, 250, 60, WHITE, 8) + line("M-4 122H246", 3, SEAL)
             + "".join(rect(x, 102, 26, 16, SKYW, 2, 1.4) for x in (12, 52, 92, 132, 172)) + rect(206, 100, 24, 52, SKYW, 2, 1.6))
    back = _room("#E9EEF2", "#D6CEC4") + train + board + line("M0 172H360", 3, SUN) + rect(280, 130, 74, 8, WOOD, 2) + \
        line("M288 138V172M346 138V172", 2.4)
    return Place(back, "", stand=(70, 160, 240), slots=[(322, 116, 40), (40, 198, 46)])


def airport():
    plane = (path("M40 80Q40 72 52 72H150L170 54H180L172 74Q190 76 190 82Q190 88 172 90L180 108H170L150 92H52Q40 92 40 82Z",
                  WHITE, 1.8) + path("M100 74L124 50H134L120 74Z", INDIGO, 1.6))
    win = rect(-4, 10, SW + 8, 130, SKYW, 0, 1.8) + "".join(line(f"M{x} 10V140", 2) for x in (90, 180, 270))
    board = rect(250, 22, 96, 36, INK, 4, 1) + "".join(rect(258, 30 + i * 9, 70 - i * 14, 4, c, 1, 0.1)
                                                       for i, c in enumerate((SUN, WHITE, WHITE)))
    back = _room("#EEF0F2", "#DAD4CC") + win + cloud(60, 40, .9) + plane + board + \
        rect(10, 146, 110, 10, GREY, 2) + line("M20 156V172M110 156V172", 2.4)
    return Place(back, "", stand=(150, 230, 300), slots=[(50, 132, 42), (225, 200, 50)])


def park():
    back = (rect(-4, -4, SW + 8, 160, "#E3EEF2", 0, 0.1) + sun(300, 40, 14) + cloud(90, 44, 1.1)
            + path("M-4 150Q90 118 190 146T364 140V244H-4Z", "#B9D6A8") + line("M-4 150Q90 118 190 146T364 140")
            + leaf_tree(40, 170, 110, LEAF) + leaf_tree(330, 172, 90, JADE)
            + path("M150 240Q170 200 230 172L250 172Q200 200 190 240Z", "#E9D9BB", 1.6)
            + rect(250, 150, 60, 6, WOOD, 2) + rect(250, 140, 60, 6, WOOD, 2) + line("M256 156V170M304 156V170", 2.4))
    return Place(back, "", stand=(110, 200, 290), floor=222, slots=[(56, 208, 46), (156, 204, 46)], sky=True)


def bank():
    glass = rect(20, 60, 320, 70, SKYW, 2, 1.6) + "".join(line(f"M{x} 60V130", 1.8) for x in (100, 180, 260))
    back = (_room("#EDE8DD", "#D9D1C4") + rect(120, 14, 120, 26, WHITE, 3) + coin(180, 27, 9) + glass)
    return Place(back, _counter(176, "#D8C9B0", STONE), stand=(90, 180, 270), counter=176,
                 slots=[(48, 160, 40), (312, 160, 40)])


def hospital():
    bed = rect(220, 120, 120, 26, WHITE, 3) + rect(216, 96, 10, 76, GREY, 2) + line("M232 146V172M332 146V172", 3)
    cross = rect(170, 20, 20, 52, SEAL, 2, 1.6) + rect(154, 36, 52, 20, SEAL, 2, 1.6)
    back = (_room("#EAF1F2", "#DCE3E2") + circ(180, 46, 34, WHITE) + cross + bed + _window(30, 40, 60, 70)
            + rect(120, 100, 40, 72, "#BFD3EA", 2) + line("M140 100V172", 1.4))
    return Place(back, "", stand=(70, 150, 230), slots=[(300, 106, 40), (100, 198, 42)])


def pharmacy():
    back = (_room("#E7F1EC", "#D9E0D6") + _shelf(20, 60, 140, [(WHITE, "jar"), (JADE, "jar"), (SEAL, "jar"), (WHITE, "jar")])
            + _shelf(20, 110, 140, [(SKYW, "jar"), (WHITE, "jar"), (SUN, "jar"), (JADE, "jar")])
            + _shelf(200, 60, 140, [(WHITE, "jar"), (SEAL, "jar"), (WHITE, "jar"), (JADE, "jar")])
            + rect(250, 86, 40, 14, JADE, 3) + rect(266, 80, 8, 26, JADE, 2, 0.1))
    return Place(back, _counter(178, "#E2EDE6", JADE), stand=(100, 200, 290), counter=178, slots=[(48, 162, 40), (320, 162, 40)])


def barber():
    mirror = rect(60, 30, 90, 90, WOOD, 6) + rect(68, 38, 74, 74, SKYW, 4, 1.6) + line("M80 60L94 46M84 84L114 54", 2, WHITE)
    pole = rect(300, 40, 16, 80, WHITE, 8) + "".join(line(f"M300 {y}L316 {y - 10}", 3, c) for y, c in
                                                     ((60, SEAL), (80, INDIGO), (100, SEAL), (120, INDIGO)))
    back = _room("#F0E8E2", "#E3DCD4") + mirror + pole + rect(170, 120, 60, 40, INK, 6, 1) + rect(180, 160, 40, 12, GREY, 2)
    return Place(back, "", stand=(90, 200, 280), slots=[(250, 196, 46), (40, 196, 44)])


def gym():
    hoop = rect(150, 20, 60, 40, WHITE, 2) + rect(166, 34, 28, 18, "none", 0, 1.6) + line("M166 64H194", 3, ORANGE) + \
        path("M168 64L174 84H186L192 64", "none", 1.4)
    back = _room("#F1E4CF", "#E3C99E") + hoop + line("M0 200H360", 2, WHITE) + path("M120 240Q180 196 240 240", "none",
                                                                                   2).replace(INK, WHITE)
    return Place(back, "", stand=(80, 180, 280), floor=220, slots=[(300, 200, 50), (60, 200, 46)])


def cinema():
    screen = rect(40, 14, 280, 100, INK, 4, 1) + rect(48, 22, 264, 84, "#DCE8F2", 2, 1.4) + \
        path("M48 106L110 60L150 86L210 44L312 106Z", "#7C9C86", 1.4) + circ(260, 50, 10, SUN, 1.4)
    seats = "".join(path(f"M{x} 240V196Q{x} 184 {x + 12} 184H{x + 36}Q{x + 48} 184 {x + 48} 196V240Z", SEAL, 1.8)
                    for x in (-10, 50, 250, 310))
    back = rect(-4, -4, SW + 8, SH + 8, "#3B3238", 0, 0.1) + screen
    return Place(back, seats, stand=(130, 230), slots=[(180, 210, 42), (330, 166, 36)])


def hotel():
    keys = "".join(line(f"M{x} 40V48", 1.4) + circ(x, 52, 4, SUN, 1.2) for x in range(40, 120, 16))
    back = (_room("#F2E9DA", "#E5D7C0") + rect(30, 30, 100, 50, WOOD, 3) + keys + _plant(330, 172, 44)
            + rect(200, 30, 100, 60, "#E5C6C0", 3) + path("M206 84L230 56L250 74L270 50L294 84Z", JADE, 1.4))
    front = _counter(176, WOOD, WOOD_D) + path("M170 170Q170 160 180 160Q190 160 190 170Z", SUN, 1.6) + dot(180, 157, 2)
    return Place(back, front, stand=(90, 180, 270), counter=176, slots=[(48, 160, 40), (312, 160, 40)])


def post_office():
    boxes = "".join(rect(x, y, w, h, WOOD, 2) + line(f"M{x} {y + h * .35}H{x + w}", 1.4)
                    for x, y, w, h in ((20, 110, 50, 40), (30, 70, 40, 40), (280, 120, 56, 40), (290, 90, 40, 30)))
    back = _room("#EFE6DA", "#DED3C2") + boxes + rect(140, 20, 80, 50, SEAL, 4) + \
        path("M150 30L180 52L210 30", "none", 2).replace(INK, WHITE) + rect(150, 30, 60, 30, "none", 2, 0.1)
    front = _counter(180, "#D8C9B0", STONE) + rect(170, 166, 40, 10, GREY, 2) + rect(186, 160, 8, 8, WHITE, 1, 1.4)
    return Place(back, front, stand=(100, 260), counter=180, slots=[(48, 164, 40), (312, 164, 40)])


def office():
    back = (_room("#EAEFF2", "#DCD6CE") + rect(20, 20, 320, 92, SKYW, 2, 1.8) + _city(112, 6, .62)
            + "".join(line(f"M{x} 20V112", 2) for x in (100, 180, 260)) + rect(20, 20, 320, 92, "none", 2, 1.8)
            + _plant(340, 172, 40))
    return Place(back, _desk(20, 340, 186), stand=(85, 180, 275), bust=True, desk=186, laptops=True,
                 slots=[(180, 171, 40), (330, 171, 36), (134, 171, 34)])


def meeting():
    back = _room("#EEECE6", "#D9D3CB") + _board(110, 20, 140, 84, chart=True, fill=WHITE) + _plant(30, 172, 46) + \
        _window(296, 30, 50, 70)
    front = rect(20, 188, 320, 12, WOOD, 4) + line("M40 200V240M320 200V240", 3) + \
        rect(70, 180, 30, 10, WHITE, 1, 1.4) + rect(260, 180, 30, 10, WHITE, 1, 1.4)
    return Place(back, front, stand=(80, 180, 280), bust=False, slots=[(180, 173, 40), (128, 173, 34), (236, 173, 34)])


def library():
    shelves = "".join(_shelf(x, y, 90, [(c, "book") for c in (SEAL, INDIGO, SUN, JADE, PURPLE, OCHRE)])
                      for x in (16, 254) for y in (60, 110, 160))
    back = _room("#F1E9DC", "#E3D6C1") + shelves + _window(140, 30, 80, 70)
    front = _desk(120, 240, 190)
    return Place(back, front, stand=(140, 220), slots=[(160, 175, 40), (205, 175, 40)])


def repair():
    tools = line("M40 40V80", 3) + path("M34 40H46V48H34Z", GREY, 1.6) + line("M70 40L80 80", 3) + circ(70, 38, 6, GREY, 1.6)
    back = _room("#ECE8E2", "#D9D1C4") + rect(20, 30, 110, 60, WOOD, 3) + tools + _shelf(220, 70, 120, [
        (INK, "jar"), (GREY, "jar"), (INDIGO, "jar")]) + _shelf(220, 120, 120, [(GREY, "jar"), (INK, "jar"), (SEAL, "jar")])
    front = _counter(180, "#D8C9B0", STONE)
    return Place(back, front, stand=(100, 260), counter=180, slots=[(180, 160, 44), (320, 164, 36)])


def stage():
    lights = "".join(path(f"M{x} 0L{x - 40} 160H{x + 40}Z", "#FFF1C9", 0.1) for x in (100, 260))
    back = (rect(-4, -4, SW + 8, SH + 8, "#3E3346", 0, 0.1) + f'<g opacity=".25">{lights}</g>'
            + rect(60, 16, 240, 80, "#DCE8F2", 3) + path("M80 82L130 50L170 70L220 36L280 82Z", JADE, 1.4)
            + rect(-4, 160, SW + 8, 84, "#7A5A46", 0, 1.8) + line("M0 160H360", 2))
    front = path("M150 240L156 176H204L210 240Z", WOOD, 1.8) + line("M180 176V156", 2) + circ(180, 152, 4, INK, 1)
    return Place(back, front, stand=(80, 280), floor=212, slots=[(320, 198, 46), (40, 198, 46)])


def green_city():
    turbines = "".join(line(f"M{x} 120V50", 2.4) + path(f"M{x} 50L{x - 4} 20L{x + 2} 48ZM{x} 50L{x + 28} 62L{x + 2} 54Z"
                                                        f"M{x} 50L{x - 26} 64L{x - 2} 52Z", WHITE, 1.4) + dot(x, 50, 2.4)
                       for x in (60, 120))
    back = (rect(-4, -4, SW + 8, 180, "#E3EEF2", 0, 0.1) + sun(320, 34, 12) + turbines + _city(172, 5).replace(
        "#E7D8C2", "#D7E6D0") + "".join(rect(x, 96, 30, 4, "#3A6FB5", 1, 1.2) for x in (200, 236))
            + rect(-4, 172, SW + 8, 72, "#B9D6A8", 0, 0.1) + line("M0 172H360") + leaf_tree(20, 180, 54, LEAF)
            + leaf_tree(340, 180, 50, JADE))
    return Place(back, "", stand=(100, 190, 280), floor=224, slots=[(240, 204, 54), (40, 208, 46)], sky=True)


def heritage():
    gate = (rect(110, 60, 14, 112, SEAL, 1, 1.8) + rect(236, 60, 14, 112, SEAL, 1, 1.8)
            + path("M90 60H270L282 46H78Z", "#3B3533") + rect(104, 66, 152, 14, SUN, 1, 1.6)
            + path("M100 40H260L274 28H86Z", "#3B3533"))
    back = (rect(-4, -4, SW + 8, 180, "#F1E4D3", 0, 0.1) + cloud(300, 30, .9) + gate
            + "".join(line(f"M{x} 80V92", 1.4) + ell(x, 100, 8, 9, SEAL) for x in (150, 210))
            + rect(-4, 172, SW + 8, 72, "#D8C9B0", 0, 0.1) + line("M0 172H360") + _city(172, 2).replace("#E7D8C2", "#E0D2BF"))
    return Place(back, "", stand=(60, 180, 300), floor=222, slots=[(180, 204, 46), (330, 204, 44)], sky=True)


def lab():
    flask = path("M0 0V18L-14 44H14L0 18V0", WHITE, 1.8) + flat("M-10 36H10L14 44H-14Z", JADE)
    back = (_room("#EAF0F1", "#D9DEDE") + _window(20, 30, 70, 70) + rect(140, 30, 90, 60, WHITE, 3)
            + path("M150 80L170 60L186 70L206 46L220 80Z", INDIGO, 1.4) + tr(flask, 290, 60) + tr(flask, 320, 80, .7))
    return Place(back, _desk(10, 350, 188), stand=(90, 180, 270), bust=True, desk=188, laptops=True, slots=[(180, 172, 40), (300, 172, 40)])


def corridor():
    doors = "".join(rect(x, 50, 50, 122, WOOD, 2) + circ(x + 42, 112, 3, SUN, 1.2) + rect(x + 14, 64, 22, 10, WHITE, 1, 1.2)
                    for x in (30, 280))
    back = _room("#ECE6DE", "#D9CFC2") + doors + rect(150, 40, 60, 40, WHITE, 2) + _plant(230, 172, 30)
    return Place(back, "", stand=(110, 190, 250), slots=[(180, 198, 46), (130, 198, 40)])


def studio():
    cam = rect(-14, -10, 28, 20, INK, 3, 1) + circ(16, 0, 7, GREY, 1.4) + line("M0 10L-12 60M0 10L12 60M0 10V60", 2.4)
    back = (rect(-4, -4, SW + 8, SH + 8, "#E9E2EE", 0, 0.1) + rect(100, 20, 160, 100, "#D6CBE4", 3)
            + circ(180, 70, 30, WHITE) + path("M180 44V96M154 70H206", "none", 1.6) + rect(-4, 172, SW + 8, 72, "#CFC4D9", 0,
                                                                                         1.8)
            + tr(cam, 320, 120) + rect(120, 150, 120, 30, WOOD, 3))
    front = line("M150 180V150M150 150L170 140", 2) + circ(172, 139, 4, INK, 1)
    return Place(back, front, stand=(110, 250), slots=[(150, 136, 36), (210, 136, 36)])


PLACES = {f.__name__: f for f in (classroom, restaurant, cafe, shop, clothes_shop, home, bedroom, street, station,
                                  airport, park, bank, hospital, pharmacy, barber, gym, cinema, hotel, post_office,
                                  office, meeting, library, repair, stage, green_city, heritage, lab, corridor, studio)}
