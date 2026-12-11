"""The word-picture registry and the shared pieces word pictures are built from.

A word picture is drawn in a 100 x 100 box: one thing, centred, about 15 % paper around it (content inside
15..85). `W[hanzi] = function` returns the body; make_art.py wraps it in paper and writes content/art/words/."""

from .ink import (INK, WHITE, SEAL, INDIGO, OCHRE, JADE, WOOD, SKYW, GREY_L, FLOOR,
                  rect, path, line, flat, shadow, circ, ell, g, dot)

W = {}


def reg(*words):
    """@reg("苹果") registers a drawing for one or more words (true synonyms share one picture)"""
    def deco(fn):
        for w in words:
            assert w not in W, w
            W[w] = fn
        return fn
    return deco


# ---- shared pieces ----

def building(body_fill, roof, sign="", door=WOOD, wide=56, tall=44, flag=False):
    """a front-on building: walls, roof line, two windows, a door, a sign shape above the door (no text)"""
    x0 = 50 - wide / 2
    top = 80 - tall
    s = shadow(50, 82, wide / 2 + 6, 2.6)
    s += rect(x0, top, wide, tall, body_fill)
    s += path(f"M{x0 - 4} {top}L50 {top - 14}L{x0 + wide + 4} {top}Z", roof)
    s += rect(x0 + 7, top + 10, 11, 10, SKYW, 1.5, 1.6) + rect(x0 + wide - 18, top + 10, 11, 10, SKYW, 1.5, 1.6)
    s += rect(44, 62, 12, 18, door, 1.5, 1.8)
    s += line(f"M{x0 - 8} 80H{x0 + wide + 8}")
    if flag:
        s += line(f"M50 {top - 14}V{top - 28}", 1.8) + path(f"M50 {top - 28}L62 {top - 24}L50 {top - 20}Z", SEAL, 1.6)
    return s + sign


def sign_disc(cx, cy, fill, inner):
    """a round sign on a wall with a little picture in it"""
    return circ(cx, cy, 8, fill, 1.8) + inner


def bowl(cx=50, cy=60, r=22, fill=WHITE, band=INDIGO):
    """a rice bowl seen from the side (its rim at cy)"""
    s = path(f"M{cx - r} {cy}Q{cx - r} {cy + r * 1.05} {cx} {cy + r * 1.05}Q{cx + r} {cy + r * 1.05} {cx + r} {cy}Z", fill)
    s += line(f"M{cx - r * .82} {cy + r * .42}Q{cx} {cy + r * .62} {cx + r * .82} {cy + r * .42}", 1.6, band)
    s += rect(cx - r * .32, cy + r * 1.02, r * .64, 4, fill, 1.5, 1.6)
    return s


def cup(cx=50, cy=50, w=26, h=30, fill=WHITE, liquid="", handle=True):
    """a mug, its top at cy"""
    s = ""
    if handle:
        s += path(f"M{cx + w / 2} {cy + 8}Q{cx + w / 2 + 12} {cy + 8} {cx + w / 2 + 11} {cy + h / 2}"
                  f"Q{cx + w / 2 + 10} {cy + h - 6} {cx + w / 2 - 1} {cy + h - 6}", "none", 2)
    s += path(f"M{cx - w / 2} {cy}L{cx - w / 2 + 3} {cy + h}Q{cx} {cy + h + 3} {cx + w / 2 - 3} {cy + h}L{cx + w / 2} {cy}Z",
              fill)
    if liquid:
        s += ell(cx, cy, w / 2, 3.4, liquid, 1.6)
    else:
        s += ell(cx, cy, w / 2, 3.4, fill, 1.6)
    return s


def steam(cx, cy, n=2):
    return "".join(line(f"M{cx + i * 7 - (n - 1) * 3.5} {cy}q-3 -5 0 -9t0 -9", 1.6) for i in range(n))


def coin(cx, cy, r=9):
    """a round coin with a square hole (no writing)"""
    return circ(cx, cy, r, "#E3B23C") + rect(cx - r * .28, cy - r * .28, r * .56, r * .56, "#FBF3E6", 0, 1.5)


def ground(y=82, w=34):
    return shadow(50, y, w, 2.6)


def table_top(y=72, x0=18, x1=82):
    return rect(x0, y, x1 - x0, 6, WOOD, 1.5) + line(f"M{x0 + 5} {y + 6}V{y + 14}M{x1 - 5} {y + 6}V{y + 14}")


def sun(cx, cy, r=8):
    rays = "".join(line(f"M{cx + (r + 3) * c:g} {cy + (r + 3) * s:g}L{cx + (r + 7) * c:g} {cy + (r + 7) * s:g}", 1.8)
                   for c, s in ((1, 0), (-1, 0), (0, 1), (0, -1), (.7, .7), (-.7, .7), (.7, -.7), (-.7, -.7)))
    return rays + circ(cx, cy, r, "#E3B23C")


def moon(cx, cy, r=9):
    return path(f"M{cx + 2} {cy - r}A{r} {r} 0 1 0 {cx + r} {cy + 3}A{r * .78} {r * .78} 0 0 1 {cx + 2} {cy - r}Z", "#F3D27A")


def cloud(cx, cy, s=1.0, fill=WHITE):
    k = s
    return path(f"M{cx - 16 * k} {cy + 6 * k}Q{cx - 22 * k} {cy + 6 * k} {cx - 21 * k} {cy}Q{cx - 20 * k} {cy - 7 * k} "
                f"{cx - 12 * k} {cy - 6 * k}Q{cx - 9 * k} {cy - 15 * k} {cx} {cy - 13 * k}Q{cx + 9 * k} {cy - 15 * k} "
                f"{cx + 12 * k} {cy - 6 * k}Q{cx + 21 * k} {cy - 7 * k} {cx + 21 * k} {cy + 1 * k}Q{cx + 21 * k} {cy + 6 * k} "
                f"{cx + 15 * k} {cy + 6 * k}Z", fill)


def paper_sheet(x, y, w, h, lines_n=3, fill=WHITE):
    s = rect(x, y, w, h, fill, 1.5)
    for i in range(lines_n):
        s += line(f"M{x + 5} {y + 8 + i * 6}H{x + w - 5 - (i % 2) * 6}", 1.3, "#9C928C")
    return s


def ticket(cx, cy, fill=SEAL, w=50, h=26):
    x, y = cx - w / 2, cy - h / 2
    d = (f"M{x} {y}H{x + w}V{y + h * .35}A{h * .15} {h * .15} 0 0 0 {x + w} {y + h * .65}V{y + h}H{x}V{y + h * .65}"
         f"A{h * .15} {h * .15} 0 0 0 {x} {y + h * .35}Z")
    return path(d, fill) + line(f"M{x + w * .68} {y + 3}V{y + h - 3}", 1.4, WHITE) + \
        line(f"M{x + 7} {y + h * .38}H{x + w * .55}M{x + 7} {y + h * .62}H{x + w * .45}", 1.6, WHITE)


def leaf_tree(cx, base, h=40, crown=JADE):
    return (rect(cx - 3.5, base - h * .45, 7, h * .45, "#A0714A", 1.5)
            + circ(cx, base - h * .7, h * .32, crown) + circ(cx - h * .2, base - h * .55, h * .2, crown)
            + circ(cx + h * .2, base - h * .55, h * .2, crown))


__all__ = ["W", "reg", "building", "sign_disc", "bowl", "cup", "steam", "coin", "ground", "table_top", "sun",
           "moon", "cloud", "paper_sheet", "ticket", "leaf_tree", "INK", "WHITE", "SEAL", "INDIGO", "OCHRE", "JADE",
           "WOOD", "SKYW", "GREY_L", "FLOOR", "rect", "path", "line", "flat", "shadow", "circ", "ell", "g", "dot"]
