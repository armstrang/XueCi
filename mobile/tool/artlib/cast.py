"""The fixed cast (content/story/cast.txt) and the unnamed roles, built from the same parts in every picture:
head, hair, face, top, bottom, hands, accessories. A person stands with the feet at (0, 0) and is about 104 units
tall; Huhu the tiger cub sits about 56 units tall. Every look is fixed here, so a character looks the same in
every chapter and pose."""

from .ink import (INK, WHITE, SEAL, INDIGO, PURPLE, OCHRE, JADE, SUN, ORANGE, GREY, GREY_L, BLUSH, PINK,
                  o, circ, ell, rect, path, line, dot, flat, shadow, tr)

# key: name, skin, hair, top, bottom, shoes, height (1 = 王丹). Skin tones differ on purpose.
CAST = {
    "wangdan": dict(name="王丹", skin="#F2CDA8", hair="#2A2220", top=INDIGO, bottom="#4A3F3A", shoe=INK, h=1.0),
    "liuxiaolu": dict(name="刘晓露", skin="#E7B48A", hair="#3A2A24", top=PURPLE, bottom="#3B3533", shoe="#5A2E22",
                      h=.96),
    "suhaimi": dict(name="苏海蜜", skin="#B97A50", hair="#2A2220", top=ORANGE, bottom=INDIGO, shoe=WHITE, h=1.05),
    "zhengximo": dict(name="郑西莫", skin="#EAC29E", hair="#4A403B", top="#3B3533", bottom="#3B3533", shoe=INK,
                      h=1.03),
    "aina": dict(name="艾娜", skin="#9A6342", hair="#1E1714", top=JADE, bottom="#4A3F3A", shoe=SEAL, h=.93),
    # unnamed roles: plain looks, so the five stay the centre
    "teacher": dict(name="", skin="#E8BE98", hair="#8E8681", top=OCHRE, bottom="#5A4D46", shoe=INK, h=.98),
    "waiter": dict(name="", skin="#D9A57C", hair="#2A2220", top=INK, bottom=INK, shoe=INK, h=1.0),
    "doctor": dict(name="", skin="#F0C8A0", hair="#3A2A24", top=WHITE, bottom=INDIGO, shoe=INK, h=1.0),
    "clerk": dict(name="", skin="#C68E64", hair="#2A2220", top=SEAL, bottom="#3B3533", shoe=INK, h=.97),
    "kid": dict(name="", skin="#F0C39C", hair="#3A2A24", top=SUN, bottom=INDIGO, shoe=SEAL, h=.66),
    "elder": dict(name="", skin="#E2B48C", hair=GREY_L, top="#7A8F6E", bottom="#5A4D46", shoe=INK, h=.95),
    "man": dict(name="", skin="#D7A47A", hair="#2A2220", top="#7C93B0", bottom="#4A3F3A", shoe=INK, h=1.0),
    "woman": dict(name="", skin="#EDC4A0", hair="#4A2E22", top=PINK, bottom="#4A3F3A", shoe=INK, h=.95),
}
# family members for word pictures (look like nobody in the story)
CAST.update({
    "dad": dict(name="", skin="#E0AD84", hair="#2A2220", top="#5E7FA8", bottom="#4A3F3A", shoe=INK, h=1.0),
    "mom": dict(name="", skin="#EDC4A0", hair="#3A2A24", top=SEAL, bottom="#4A3F3A", shoe=INK, h=.95),
    "gpa": dict(name="", skin="#E2B48C", hair=GREY_L, top="#7A8F6E", bottom="#5A4D46", shoe=INK, h=.92),
    "gma": dict(name="", skin="#E8BE98", hair=GREY_L, top=PURPLE, bottom="#5A4D46", shoe=INK, h=.88),
    "teenb": dict(name="", skin="#D7A47A", hair="#2A2220", top=JADE, bottom=INDIGO, shoe=WHITE, h=.84),
    "teeng": dict(name="", skin="#EDC4A0", hair="#3A2A24", top=SUN, bottom=INDIGO, shoe=SEAL, h=.8),
    "boy": dict(name="", skin="#F0C39C", hair="#2A2220", top=ORANGE, bottom=INDIGO, shoe=SEAL, h=.62),
    "girl": dict(name="", skin="#E7B48A", hair="#3A2A24", top=PINK, bottom=INDIGO, shoe=SEAL, h=.6),
})
# 你 (the learner): a faceless ink figure, four looks per gender (Me.art = ni-<g><look>); the learner picks one.
# Skin tones and clothes differ on purpose and stay apart from the named five. PENDING-JOSH: the eight looks.
NI_LOOKS = {
    "ni-m0": dict(name="你", skin="#E8BE98", hair="#2A2220", top="#6E8B74", bottom="#3B3533", shoe=INK, h=1.0),
    "ni-m1": dict(name="你", skin="#C68E64", hair="#1E1714", top=OCHRE, bottom=INDIGO, shoe=WHITE, h=1.02),
    "ni-m2": dict(name="你", skin="#F2CDA8", hair="#4A2E22", top="#7C93B0", bottom="#4A3F3A", shoe=INK, h=.99),
    "ni-m3": dict(name="你", skin="#9A6342", hair="#1E1714", top=GREY, bottom="#3B3533", shoe=SEAL, h=1.03),
    "ni-f0": dict(name="你", skin="#EDC4A0", hair="#2A2220", top="#C77D6A", bottom="#4A3F3A", shoe=INK, h=.95),
    "ni-f1": dict(name="你", skin="#B97A50", hair="#1E1714", top="#7A8F6E", bottom=INDIGO, shoe=WHITE, h=.94),
    "ni-f2": dict(name="你", skin="#F0C8A0", hair="#5A3A2A", top=INDIGO, bottom="#5A4D46", shoe=SEAL, h=.93),
    "ni-f3": dict(name="你", skin="#D9A57C", hair="#8E6F86", top="#E9E2D6", bottom="#4A3F3A", shoe=INK, h=.95),
}
CAST.update(NI_LOOKS)
NI = tuple(NI_LOOKS)
# 你's unnamed flatmate (室友, content/story/cast.txt): the same gender as 你, so one plain look each
CAST["shiyou-m"] = dict(CAST["man"], name="室友")
CAST["shiyou-f"] = dict(CAST["woman"], name="室友")
SHIYOU = ("shiyou-m", "shiyou-f")

HAIR_AS = {"dad": "man", "mom": "woman", "gpa": "elder", "gma": "teacher", "teenb": "doctor", "teeng": "woman",
           "boy": "kid", "girl": "girlhair", "shiyou-m": "man", "shiyou-f": "woman"}
NAMED = ("wangdan", "liuxiaolu", "suhaimi", "zhengximo", "aina")

HEAD_Y = -86  # head centre
HEAD_R = 11.5


def _hair_back(k, c):
    k = HAIR_AS.get(k, k)
    if k == "ni-m3":       # hood behind the neck
        return path("M-16 -75Q-17 -65 0 -65Q17 -65 16 -75", "#5E5753")
    if k == "ni-f0":       # long straight hair
        return path("M-13 -88Q-14 -102 0 -102Q14 -102 13 -88L15 -62Q0 -58 -15 -62Z", c)
    if k == "ni-f1":       # high ponytail
        return path("M8 -97Q19 -101 20 -90Q21 -80 17 -72Q13 -80 13 -88Q12 -94 8 -97Z", c, 1.6)
    if k == "ni-f2":       # chin-length bob
        return path("M-14 -88Q-14.5 -103 0 -103Q14.5 -103 14 -88L14.5 -78Q14 -75 10 -76L-10 -76Q-14 -75 -14.5 -78Z", c)
    if k == "ni-f3":       # headscarf over the head and shoulders
        return path("M-15.5 -86Q-15.5 -105 0 -105Q15.5 -105 15.5 -86L18 -68Q0 -61 -18 -68Z", c)
    if k == "girlhair":   # two little bunches
        return circ(-12, -92, 5, c, 1.6) + circ(12, -92, 5, c, 1.6)
    if k == "liuxiaolu":   # long hair behind the head, gathered low
        return path("M-12.5 -88Q-14 -102 0 -102Q14 -102 12.5 -88L12 -74Q0 -70 -12 -74Z", c)
    if k == "aina":        # the bob
        return path("M-14 -88Q-14.5 -103 0 -103Q14.5 -103 14 -88L14.5 -77Q14 -73 9 -74L-9 -74Q-14 -73 -14.5 -77Z", c)
    if k == "suhaimi":     # hood behind the neck
        return path("M-16 -75Q-17 -65 0 -65Q17 -65 16 -75", "#B8601F")
    if k == "teacher":     # bun
        return circ(0, -100, 6, c, 1.8)
    if k == "woman":
        return path("M-13 -88Q-14 -102 0 -102Q14 -102 13 -88L14 -70Q0 -67 -14 -70Z", c)
    return ""


def _hair_front(k, c):
    k = HAIR_AS.get(k, k)
    if k == "ni-m0":       # short, even
        return path("M-12 -87Q-11 -100 0 -100Q11 -100 12 -87Q6 -93 0 -93Q-6 -93 -12 -87Z", c)
    if k == "ni-m1":       # close crop
        return path("M-12 -88Q-10 -99 0 -99Q10 -99 12 -88Q8 -93 0 -93Q-8 -93 -12 -88Z", c)
    if k == "ni-m2":       # long fringe swept to the right
        return path("M-12 -86Q-13 -101 0 -101Q13 -101 12 -84Q8 -90 4 -92Q-4 -95 -12 -86Z", c)
    if k == "ni-m3":       # knit cap
        return (path("M-12.5 -89Q-12 -103 0 -103Q12 -103 12.5 -89Z", SEAL)
                + line("M-12.5 -89H12.5", 3.2, "#8C3B2E") + circ(0, -104, 3, SEAL, 1.4))
    if k == "ni-f0":       # fringe
        return path("M-12 -87Q-11 -100 0 -100Q11 -100 12 -87Q4 -93 -12 -87Z", c)
    if k == "ni-f1":       # swept back, a band at the top
        return path("M-12 -88Q-11 -100 0 -100Q11 -100 12 -88Q6 -95 0 -95Q-6 -95 -12 -88Z", c) + \
            rect(8, -99, 5, 3.4, SUN, 1, 1.1)
    if k == "ni-f2":       # side parting and a small clip
        return path("M-13 -88Q-12 -100 0 -100Q12 -100 13 -86Q6 -95 -3 -94Q-8 -93 -13 -88Z", c) + \
            rect(6, -96, 5, 2.6, JADE, 1, 1)
    if k == "ni-f3":       # the scarf frames the face
        return path("M-12.6 -86Q-12.5 -101 0 -101Q12.5 -101 12.6 -86Q7 -96.5 0 -96.5Q-7 -96.5 -12.6 -86Z", c)
    if k == "girlhair":
        return path("M-12 -87Q-11 -100 0 -100Q11 -100 12 -87Q4 -95 -12 -87Z", c)
    if k == "wangdan":     # side parting: a sweep from the left
        return path("M-12 -86Q-13.5 -101 0 -101Q13.5 -101 12 -86Q9 -95 -2 -94Q-8 -93 -12 -86Z", c) + \
            line("M-3 -100Q-5 -96 -4 -93.5", 1.2, "#6B5E58")
    if k == "liuxiaolu":   # middle parting
        return path("M-12 -87Q-11 -100 0 -100Q11 -100 12 -87Q7 -95 0 -96Q-7 -95 -12 -87Z", c)
    if k == "suhaimi":     # curls
        cs = [(-11, -90), (-7.5, -96), (-2, -99.5), (4, -99), (9, -95.5), (11.8, -89.5), (-12.5, -84), (12.5, -84)]
        return "".join(circ(x, y, 4.8, c, 1.6) for x, y in cs)
    if k == "zhengximo":   # short, greying at the temples
        return (path("M-12 -88Q-11 -100 0 -100Q11 -100 12 -88Q6 -94.5 0 -94.5Q-6 -94.5 -12 -88Z", c)
                + flat("M-12.3 -89Q-12.6 -84 -11.2 -82L-9.6 -86Z", "#D8D2CE")
                + flat("M12.3 -89Q12.6 -84 11.2 -82L9.6 -86Z", "#D8D2CE"))
    if k == "aina":        # fringe + yellow headband
        return (path("M-13 -88Q-12 -99 0 -99Q12 -99 13 -88Q0 -92.5 -13 -88Z", c)
                + line("M-13 -93Q0 -106 13 -93", 3.6, SUN))
    if k in ("teacher", "woman"):
        return path("M-12 -87Q-11 -100 0 -100Q11 -100 12 -87Q4 -95 -12 -87Z", c)
    if k == "elder":
        return path("M-12 -88Q-10 -98 0 -98Q10 -98 12 -88Q8 -92 0 -92Q-8 -92 -12 -88Z", c)
    if k == "doctor":
        return path("M-12 -87Q-12 -100 0 -100Q12 -100 12 -87Q2 -93 -12 -87Z", c)
    if k == "kid":
        return path("M-12 -86Q-12 -100 0 -100Q12 -100 12 -86Q6 -92 0 -91Q-6 -92 -12 -86Z", c) + \
            line("M0 -100Q2 -104 5 -103", 1.6)
    return path("M-12 -87Q-11 -100 0 -100Q11 -100 12 -87Q6 -93 0 -93Q-6 -93 -12 -87Z", c)


def _face(k, mood):
    if k.startswith("ni-"):  # 你 has no face: the learner is behind it
        return ""
    if mood in ("sleep", "laugh"):   # closed eyes
        s = line("M-6 -85Q-4.2 -83 -2.4 -85M2.4 -85Q4.2 -83 6 -85", 1.3) if mood == "sleep" else \
            line("M-6 -84Q-4.2 -86.5 -2.4 -84M2.4 -84Q4.2 -86.5 6 -84", 1.3)
    else:
        s = dot(-4.2, -85, 1.45) + dot(4.2, -85, 1.45)
    if mood == "cry":
        s += (line("M-2.4 -79.2Q0 -80.8 2.4 -79.2", 1.2) + line("M-6.4 -90.5L-2.6 -89.2M6.4 -90.5L2.6 -89.2", 1.1)
              + path("M-5 -82Q-6.5 -78 -5 -76.5Q-3.5 -78 -5 -82Z", "#8FB6D8", .9)
              + path("M5 -82Q3.5 -78 5 -76.5Q6.5 -78 5 -82Z", "#8FB6D8", .9))
    elif mood == "laugh":
        s += path("M-3.4 -81Q0 -76 3.4 -81Z", "#8C3B2E", 1.1)
    elif mood == "sleep":
        s += line("M-1.5 -80H1.5", 1.1)
    elif mood == "talk":
        s += ell(0, -79.6, 2.2, 1.7, "#8C3B2E", 1.1)
    elif mood == "worry":
        s += line("M-2.4 -79.4Q0 -80.6 2.4 -79.4", 1.2) + line("M-6.4 -90.5L-2.6 -89.4M6.4 -90.5L2.6 -89.4", 1.1)
    elif mood == "happy":
        s += path("M-3 -80.6Q0 -77 3 -80.6Z", "#8C3B2E", 1.1)
    else:
        s += line("M-2.6 -80.2Q0 -78 2.6 -80.2", 1.2)
    s += f'<circle cx="-7.4" cy="-81.4" r="1.9" fill="{BLUSH}" opacity=".35"/>' \
         f'<circle cx="7.4" cy="-81.4" r="1.9" fill="{BLUSH}" opacity=".35"/>'
    if k == "wangdan":     # round glasses
        s += (f'<circle cx="-4.5" cy="-85" r="3.7" fill="none" {o(1.2)}/><circle cx="4.5" cy="-85" r="3.7" '
              f'fill="none" {o(1.2)}/>' + line("M-0.8 -85h1.6", 1.2))
    if k == "zhengximo":   # square glasses
        s += (f'<rect x="-8.6" y="-87.5" width="7.2" height="5" rx="1" fill="none" {o(1.2)}/>'
              f'<rect x="1.4" y="-87.5" width="7.2" height="5" rx="1" fill="none" {o(1.2)}/>' + line("M-1.4 -85.6h2.8", 1.2))
    if k == "elder":
        s += line("M-6 -90Q-4 -91 -2 -90M2 -90Q4 -91 6 -90", 1.1)
    return s


def _torso(k, p, bot):
    top = p["top"]
    s = path(f"M-15 -72Q-18 -72 -18 -68L-16 {bot}L16 {bot}L18 -68Q18 -72 15 -72Z", top)
    if k == "liuxiaolu":   # white top under the purple cardigan, buttons
        s += path("M-5.5 -72L0 -58L5.5 -72Z", WHITE, 1.4) + line(f"M0 -58V{bot}", 1.2) + \
            dot(-2.2, -52, .9) + dot(-2.2, -45, .9)
    elif k == "zhengximo":  # shirt, red tie, lapels
        s += (path("M-6.5 -72L0 -56L6.5 -72Z", WHITE, 1.4) + path("M0 -70L-2.5 -66L0 -50L2.5 -66Z", SEAL, 1.2)
              + line("M-6.5 -72L-4 -60L-8 -64M6.5 -72L4 -60L8 -64", 1.2))
    elif k == "wangdan":   # white collar
        s += path("M-6 -72L0 -66L6 -72", WHITE, 1.4)
    elif k == "suhaimi":   # hoodie strings + pocket
        s += line("M-3 -70v8M3 -70v8", 1.2) + (line(f"M-9 {bot + 10}h18", 1.2) if bot > -45 else "")
    elif k == "aina":      # shirt collar and buttons
        s += line("M-6 -72L-1 -66.5M6 -72L1 -66.5", 1.4) + dot(0, -58, .9) + dot(0, -50, .9)
    elif k == "waiter":    # white apron
        s += path(f"M-10 -60H10L11 {bot + 2}H-11Z", WHITE, 1.4) + line("M-10 -60L-15 -66M10 -60L15 -66", 1.2)
    elif k == "doctor":    # open white coat over a blue shirt
        s += path("M-5 -72L0 -62L5 -72Z", "#BFD3EA", 1.3) + line(f"M0 -62V{bot}", 1.2) + \
            rect(5, -60, 6, 5, "none", 0, 1.1)
    elif k == "clerk":
        s += path("M-5 -72L0 -64L5 -72Z", WHITE, 1.3)
    elif k == "teacher":
        s += line(f"M0 -72V{bot}", 1.2)
    return s


ARMS = {  # shoulder -> hand, left then right (the picture's left)
    "down": ((-16, -66, -20, -42), (16, -66, 20, -42)),
    "wave": ((-16, -66, -20, -42), (16, -67, 25, -89)),
    "point": ((-16, -66, -20, -42), (16, -66, 31, -75)),
    "desk": ((-16, -66, -12, -50), (16, -66, 21, -50)),
    "hold": ((-16, -66, -8, -52), (16, -66, 8, -52)),
    "phone": ((-16, -66, -20, -42), (16, -66, 12, -84)),
    "cheer": ((-16, -67, -25, -90), (16, -67, 25, -90)),
    "eat": ((-16, -66, -10, -50), (16, -66, 7, -78)),
}


def _limb(x1, y1, x2, y2, color, w=8):
    d = f"M{x1:g} {y1:g}L{x2:g} {y2:g}"
    return (f'<path d="{d}" stroke="{INK}" stroke-width="{w + 4}" stroke-linecap="round" fill="none"/>'
            f'<path d="{d}" stroke="{color}" stroke-width="{w}" stroke-linecap="round" fill="none"/>')


def _legs(p, legs):
    c, sh = p["bottom"], p["shoe"]
    if legs == "walk":
        return (_limb(-5, -36, -11, -4, c, 9) + _limb(5, -36, 9, -4, c, 9)
                + ell(-12, -1.5, 6.5, 3, sh, 1.4) + ell(11, -1.5, 6.5, 3, sh, 1.4))
    if legs == "sit":  # front view, seated: short shins under the knees
        return (rect(-13, -24, 11, 22, c, 4) + rect(2, -24, 11, 22, c, 4)
                + rect(-15, -30, 30, 9, c, 4) + ell(-7.5, -1, 7, 3, sh, 1.4) + ell(7.5, -1, 7, 3, sh, 1.4))
    return (rect(-13, -40, 11, 38, c, 4) + rect(2, -40, 11, 38, c, 4)
            + ell(-7.5, -1, 7, 3, sh, 1.4) + ell(7.5, -1, 7, 3, sh, 1.4))


def person(k, x=0, y=0, s=1.0, arm="down", legs="stand", mood="smile", flip=False, bust=False, hold=""):
    """character k with the feet at (x, y); bust = waist up (behind a desk or counter); hold = a drawing put in
    the hands (centred at the hands, drawn in person units)"""
    p = CAST[k]
    out = [_hair_back(k, p["hair"])]
    sit = legs == "sit"
    bot = -38 if not sit else -24
    lift = 14 if sit else 0  # the upper body moves down when seated
    if not bust:
        if k == "liuxiaolu" and not sit:   # A-line skirt over the legs
            out.append(rect(-11, -24, 8.5, 22, "#E7B48A", 3) + rect(2.5, -24, 8.5, 22, "#E7B48A", 3))
            out.append(ell(-7, -1, 6.5, 3, p["shoe"], 1.4) + ell(7, -1, 6.5, 3, p["shoe"], 1.4))
            out.append(path("M-15 -40L15 -40L19 -20Q0 -16 -19 -20Z", p["bottom"]))
        else:
            out.append(_legs(p, legs))
    up = []
    (a1, a2) = ARMS.get(arm, ARMS["down"])
    sleeve = p["top"] if k != "doctor" else WHITE
    up.append(_limb(*a1, sleeve) + _limb(*a2, sleeve))
    up.append(_torso(k, p, bot if not bust else -48))
    for hx, hy in ((a1[2], a1[3]), (a2[2], a2[3])):
        up.append(circ(hx, hy, 3.7, p["skin"], 1.6))
    if hold:
        up.append(tr(hold, 0, -50))
    if k == "aina" and not bust and arm in ("down", "phone", "point", "wave"):  # tote bag on the left arm
        up.append(path("M-26 -55Q-21 -66 -15 -55", "none", 1.6) + rect(-29, -55, 15, 16, OCHRE, 2)
                  + line("M-25 -48h7", 1.1))
    if k == "liuxiaolu":   # the low ponytail over the right shoulder
        up.append(path("M7 -78Q17 -76 16 -64Q15 -54 18 -45Q11 -47 9.5 -56Q7.5 -66 7 -78Z", p["hair"], 1.6)
                  + rect(7.5, -77, 6, 3.2, SUN, 1, 1))
    up.append(rect(-3.3, -77, 6.6, 6, p["skin"], 0, 1.4))
    up.append(circ(0, HEAD_Y, HEAD_R, p["skin"]))
    up.append(_hair_front(k, p["hair"]))
    up.append(_face(k, mood))
    out.append(tr("".join(up), 0, lift) if lift else "".join(up))
    sc = s * p["h"]
    body = "".join(out)
    if not bust:
        body = shadow(0, 0.5, 20, 3.2) + body
    return tr(body, x, y, sc, flip=flip)


def face(k, x=0, y=0, s=1.0, mood="smile"):
    """head and shoulders only (round avatars, word pictures of people)"""
    p = CAST[k]
    body = (_hair_back(k, p["hair"]) + _torso(k, p, -54) + rect(-3.3, -77, 6.6, 6, p["skin"], 0, 1.4)
            + circ(0, HEAD_Y, HEAD_R, p["skin"]) + _hair_front(k, p["hair"]) + _face(k, mood))
    if k == "liuxiaolu":
        body += path("M8 -77Q15 -74 14 -64Q13 -58 15 -55Q10 -56 9 -62Q8 -68 8 -77Z", p["hair"], 1.6)
    return tr(body, x, y, s)


# ---- Huhu, the tiger cub (the app icon's Huhu: orange, cream muzzle, 王 on the forehead) ----
H_OR = "#F39A3D"
H_CREAM = "#FFF4E2"


def _huhu_head():
    head = ("M0 -25C16 -25 27 -16 27 -3C27 1 30 3 31 6C28 6 26 5 25 6C22 16 12 23 0 23C-12 23 -22 16 -25 6"
            "C-26 5 -28 6 -31 6C-30 3 -27 1 -27 -3C-27 -16 -16 -25 0 -25Z")
    return (circ(-19.5, -21, 9.5, H_OR, 1.8) + circ(19.5, -21, 9.5, H_OR, 1.8)
            + f'<circle cx="-19" cy="-20" r="5" fill="#FDE6C4"/><circle cx="19" cy="-20" r="5" fill="#FDE6C4"/>'
            + path(head, H_OR, 1.8)
            + line("M-5 -19.5H5M-4 -15H4M-5 -10.5H5M0 -19.5V-10.5", 2.4)          # 王
            + line("M-25.5 -6.5Q-21 -6 -19 -3.5M-26 -0.5Q-22 0 -20 2M-24 5.5Q-21 5.5 -19.5 7.5", 2.2)
            + line("M25.5 -6.5Q21 -6 19 -3.5M26 -0.5Q22 0 20 2M24 5.5Q21 5.5 19.5 7.5", 2.2)
            + f'<ellipse cx="0" cy="11" rx="14" ry="9.5" fill="{H_CREAM}"/>'
            + f'<circle cx="-6.5" cy="10" r="7" fill="{H_CREAM}"/><circle cx="6.5" cy="10" r="7" fill="{H_CREAM}"/>'
            + f'<ellipse cx="-9.5" cy="-2" rx="3.6" ry="4.1" fill="{INK}"/><ellipse cx="9.5" cy="-2" rx="3.6" ry="4.1" '
              f'fill="{INK}"/><circle cx="-8.3" cy="-3.6" r="1.3" fill="#fff"/><circle cx="10.7" cy="-3.6" r="1.3" '
              f'fill="#fff"/>'
            + path("M-3.4 5.4Q0 4 3.4 5.4Q2.6 8.4 0 8.8Q-2.6 8.4 -3.4 5.4Z", "#E57D84", 1)
            + line("M0 8.8V10.4M0 10.4Q-2 13 -4.6 11.6M0 10.4Q2 13 4.6 11.6", 1.2)
            + f'<ellipse cx="-17.5" cy="7" rx="3.6" ry="2.4" fill="#FF8F8F" opacity=".45"/>'
              f'<ellipse cx="17.5" cy="7" rx="3.6" ry="2.4" fill="#FF8F8F" opacity=".45"/>')


def huhu(x=0, y=0, s=1.0, pose="sit", flip=False):
    """Huhu sitting (or waving) with its bottom at (x, y); about 56 units tall at s = 1"""
    tail = path("M16 -6Q30 -4 31 -16Q32 -24 26 -26", "none", 6.4) + line("M16 -6Q30 -4 31 -16Q32 -24 26 -26", 3.6,
                                                                          H_OR)
    body = (shadow(0, 0, 20, 3) + tail
            + path("M-17 0Q-20 -22 0 -26Q20 -22 17 0Z", H_OR, 1.8)
            + flat("M-9 0Q-10 -15 0 -17Q10 -15 9 0Z", H_CREAM)
            + line("M-16 -14L-11 -13M-17 -7L-12 -7M16 -14L11 -13M17 -7L12 -7", 2)
            + ell(-9, -1, 6, 3.6, H_OR, 1.6) + ell(9, -1, 6, 3.6, H_OR, 1.6))
    if pose == "wave":
        body += _limb(12, -19, 18, -27, H_OR, 7) + circ(19, -29, 4.8, H_OR, 1.6) + ell(-11, -11, 4, 5, H_OR, 1.6)
    else:
        body += ell(-11, -11, 4, 5, H_OR, 1.6) + ell(11, -11, 4, 5, H_OR, 1.6)
    body += tr(_huhu_head(), 0, -43, .62)
    return tr(body, x, y, s, flip=flip)
