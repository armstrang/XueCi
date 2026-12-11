"""The ink-and-seal palette and the small drawing helpers every picture uses.

Style (PENDING-JOSH: the 10 style samples in /mnt/project-files/huhu-art/samples/ wait for Josh's yes):
cream paper, dark ink lines with round caps, flat fills from the app's palette, dot eyes, no text in a picture.
"""

PAPER = "#FBF3E6"
INK = "#2A2220"
SEAL = "#A23F26"
INDIGO = "#2E5C93"
PURPLE = "#6A4FB5"
OCHRE = "#C98A2B"
JADE = "#1D784C"
# lighter and supporting tones (mixes of the five with paper, so the set stays one family)
WHITE = "#FFFDFB"
FLOOR = "#EFE2CC"
WOOD = "#E9D3AE"
WOOD_D = "#C9A57A"
SKYW = "#DCE8F2"
LEAF = "#5E9E6E"
SUN = "#E3B23C"
ORANGE = "#D9772F"
PINK = "#E58C86"
GREY = "#9C928C"
GREY_L = "#D9D1CA"
STONE = "#C9B89F"
WATER = "#8FB6D8"
BLUSH = "#D9776A"

LINE = 2.0  # the ink line in picture units (word pictures 128 units, scenes 360 units)


def o(w=LINE):
    """ink stroke attributes"""
    return f'stroke="{INK}" stroke-width="{w:g}" stroke-linecap="round" stroke-linejoin="round"'


def g(body, w=LINE):
    """a group whose children are outlined in ink"""
    return f'<g {o(w)}>{body}</g>'


def tr(body, x=0, y=0, s=1.0, rot=0, flip=False):
    """move / scale / rotate / mirror a piece"""
    parts = []
    if x or y:
        parts.append(f"translate({x:g} {y:g})")
    if rot:
        parts.append(f"rotate({rot:g})")
    if flip:
        parts.append(f"scale({-s:g} {s:g})")
    elif s != 1:
        parts.append(f"scale({s:g})")
    if not parts:
        return body
    return f'<g transform="{" ".join(parts)}">{body}</g>'


def circ(cx, cy, r, fill, w=LINE):
    return f'<circle cx="{cx:g}" cy="{cy:g}" r="{r:g}" fill="{fill}" {o(w)}/>'


def ell(cx, cy, rx, ry, fill, w=LINE):
    return f'<ellipse cx="{cx:g}" cy="{cy:g}" rx="{rx:g}" ry="{ry:g}" fill="{fill}" {o(w)}/>'


def rect(x, y, w, h, fill, r=0, lw=LINE):
    rr = f' rx="{r:g}"' if r else ""
    return f'<rect x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}"{rr} fill="{fill}" {o(lw)}/>'


def path(d, fill="none", w=LINE):
    return f'<path d="{d}" fill="{fill}" {o(w)}/>'


def line(d, w=LINE, color=INK):
    """an open ink line (no fill)"""
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{w:g}" stroke-linecap="round" stroke-linejoin="round"/>'


def flat(d, fill, op=1.0):
    """a flat colour shape without ink (shadows, shine, ground)"""
    a = f' opacity="{op:g}"' if op != 1 else ""
    return f'<path d="{d}" fill="{fill}"{a}/>'


def dot(cx, cy, r=1.6, fill=INK):
    return f'<circle cx="{cx:g}" cy="{cy:g}" r="{r:g}" fill="{fill}"/>'


def shadow(cx, cy, rx, ry=None):
    """the soft ground shadow under a thing"""
    return f'<ellipse cx="{cx:g}" cy="{cy:g}" rx="{rx:g}" ry="{(ry or rx * .18):g}" fill="{INK}" opacity=".10"/>'


def svg(body, w, h, bg=PAPER, vb=None):
    """a whole picture: paper behind, body on top"""
    view = vb or f"0 0 {w:g} {h:g}"
    back = f'<rect width="{w:g}" height="{h:g}" fill="{bg}"/>' if bg else ""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w:g}" height="{h:g}" viewBox="{view}">'
            f'{back}<g stroke-linecap="round" stroke-linejoin="round">{body}</g></svg>')


def fmt(s):
    """keeps a finished picture small: numbers to one decimal, round caps and joins once on the root group"""
    import re
    s = re.sub(r"(\d+\.\d)\d+", r"\1", s)
    s = re.sub(r"(\d+)\.0(?!\d)", r"\1", s)
    head, sep, rest = s.partition('<g stroke-linecap="round" stroke-linejoin="round">')
    rest = rest.replace(' stroke-linecap="round" stroke-linejoin="round"', "").replace(' stroke-linecap="round"', "")
    return head + sep + rest
