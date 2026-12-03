"""Bows, crossbows, slingshots, thrown weapons, boomerangs, the speargun, nail guns, the Molotov and the pipe bomb,
redrawn (Dec 2, Daniel: "the in-game models for everything is almost unrecognizable"). None of the packs has these
in a modern style, so they are drawn here in Pixeltiers' palette with its dark outline, at the size they are held:
side on, pointing right, the hand on the grip. The menu picture is the same picture lying flat (like the guns,
tools/gun_icons.py): up to 16 x 16 it fills the slot, bigger ones sit in a 32 x 32 picture shown at half size.

Run from import_packs.py (SRC, OUT, save given) after item_pack_weapons.py, or alone:
python3 tools/ranged_art.py <packs> <art folder>
Writes held/<id>.png, icons/<id>.png and each shooting weapon's hand and muzzle points in held/index.json."""
import json
import math
import os
import sys
from PIL import Image

if "SRC" not in globals():
    SRC, OUT = sys.argv[1], sys.argv[2]
    save = None

OUTLINE = (10, 20, 35, 255)
PAL = {
    "k": (26, 38, 55), "K": (51, 57, 65), "D": (70, 70, 80), "S": (110, 106, 112), "M": (160, 147, 141),
    "L": (206, 199, 183), "W": (255, 255, 255),
    "w": (107, 63, 44), "b": (175, 103, 72), "y": (219, 181, 118), "a": (236, 220, 180), "A": (196, 172, 124),
    "r": (180, 32, 42), "R": (136, 0, 38), "o": (223, 62, 35), "O": (240, 140, 50), "Y": (246, 210, 80),
    "g": (96, 150, 64), "G": (52, 92, 44), "v": (150, 226, 80), "V": (70, 140, 40),
    "u": (120, 150, 200), "U": (70, 95, 150), "e": (150, 220, 255), "c": (210, 130, 70), "C": (140, 80, 40),
    "q": (70, 130, 84), "Q": (130, 196, 130), "n": (232, 192, 80), "N": (160, 120, 40),
    "s": (232, 228, 214), "f": (204, 64, 60), "F": (150, 40, 40), "p": (190, 120, 150), "P": (120, 70, 90),
    "t": (220, 220, 230), "x": (214, 74, 46), "X": (30, 30, 36), "z": (200, 120, 160),
}
NO_OUTLINE = set("stxXz")      # strings, bands and thin lines      # strings and thin lines: no dark border round them


class Pic:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = {}

    def put(self, x, y, ch):
        if 0 <= x < self.w and 0 <= y < self.h and ch and ch != ".":
            self.px[(x, y)] = ch

    def rows(self, rows, x0=0, y0=0):
        for dy, row in enumerate(rows):
            for dx, ch in enumerate(row):
                self.put(x0 + dx, y0 + dy, ch)

    def line(self, x0, y0, x1, y1, ch, under=False):
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            x = round(x0 + (x1 - x0) * i / n)
            y = round(y0 + (y1 - y0) * i / n)
            if under and (x, y) in self.px:
                continue
            self.put(x, y, ch)

    def image(self):
        im = Image.new("RGBA", (self.w + 2, self.h + 2), (0, 0, 0, 0))
        p = im.load()
        for (x, y), ch in self.px.items():
            p[x + 1, y + 1] = (*PAL[ch], 255)
        for (x, y), ch in list(self.px.items()):
            if ch in NO_OUTLINE:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + dy)
                if q not in self.px:
                    p[q[0] + 1, q[1] + 1] = OUTLINE
        bb = im.getbbox()
        self.off = (1 - bb[0], 1 - bb[1])      # where picture (0, 0) ends up after the border and the crop
        return im.crop(bb)


# ---------------------------------------------------------------- bows
def arrow(P, x0, x1, y, shaft="y", fletch="f", head=("M", "L", "W")):
    for x in range(x0, x1 + 1):
        P.put(x, y, shaft)
    P.put(x0, y - 1, fletch); P.put(x0 + 1, y - 1, fletch); P.put(x0, y + 1, fletch); P.put(x0 + 1, y + 1, fletch)
    P.put(x1 + 1, y - 1, head[0]); P.put(x1 + 1, y, head[1]); P.put(x1 + 1, y + 1, head[0]); P.put(x1 + 2, y, head[2])


def bow(limb=("y", "b"), grip=("K", "k"), depth=6, h=23, recurve=True, string="s", stripes=None, arrow_cols=None,
        tips=None, wraps=None):
    """A bow drawn at full draw-ready: limbs curving back from the grip to the tips, the string straight down the
    back, an arrow on the string."""
    P = Pic(depth + 9, h)
    mid = h // 2
    x0 = 3
    for y in range(1, h - 1):
        P.put(x0, y, string)
    for y in range(h):
        t = (y - mid) / (h / 2)
        x = x0 + depth - round(depth * t * t)
        if recurve and abs(t) > 0.82:
            x += 1 if abs(t) < 0.95 else 2
        c0, c1 = limb
        if stripes and y % 3 == 0:
            c0 = stripes
        P.put(x, y, c0); P.put(x + 1, y, c1)
        if abs(t) < 0.25:
            P.put(x, y, grip[0]); P.put(x + 1, y, grip[1]); P.put(x + 2, y, grip[1])
        if tips and abs(t) > 0.9:
            P.put(x, y, tips); P.put(x + 1, y, tips)
        if wraps and abs(abs(t) - 0.5) < 0.06:
            P.put(x, y, wraps); P.put(x + 1, y, wraps)
    ac = arrow_cols or {}
    arrow(P, 1, depth + 5, mid, **ac)
    return P, (x0 + depth + 1, mid), (depth + 8, mid)


def compound(body=("K", "D"), accent="S", camo=None, h=21):
    """A modern compound bow: an angular dark riser with a sight, short straight limbs, a cam wheel at each tip and
    two strings back to the cams."""
    P = Pic(17, h)
    mid = h // 2
    rx = 10                                       # the riser's front edge
    # riser, from mid-7 to mid+7, kinked forward at the grip
    for y in range(mid - 7, mid + 8):
        off = 0 if abs(y - mid) <= 2 else (1 if abs(y - mid) <= 5 else 0)
        P.put(rx - off, y, body[0]); P.put(rx + 1 - off, y, body[1])
    for y in range(mid - 1, mid + 2):
        P.put(rx - 1, y, "k"); P.put(rx, y, "k"); P.put(rx + 1, y, "k")      # rubber grip
    P.put(rx + 2, mid - 3, accent); P.put(rx + 3, mid - 3, accent); P.put(rx + 3, mid - 4, "Y")   # sight pin
    # limbs: from the riser ends back toward the tips
    for i in range(5):
        P.put(rx - 1 - i, mid - 8 - i // 2, body[0]); P.put(rx - i, mid - 8 - i // 2, body[1])
        P.put(rx - 1 - i, mid + 8 + i // 2, body[0]); P.put(rx - i, mid + 8 + i // 2, body[1])
    # cams at the tips
    for cy in (mid - 10, mid + 10):
        for dx, dy in ((-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)):
            P.put(4 + dx, cy + dy, accent if dy != 0 else "M")
        P.put(4, cy, "k")
    # strings
    P.line(3, mid - 9, 3, mid + 9, "s")
    P.line(5, mid - 9, rx - 1, mid - 1, "t", under=True)
    if camo:
        for (x, y) in list(P.px):
            if P.px[(x, y)] in body and (x * 3 + y * 5) % 7 < 3:
                P.put(x, y, camo[(x + y) % 2])
    arrow(P, 1, 13, mid)
    return P, (rx, mid), (16, mid)


# ---------------------------------------------------------------- crossbows
def crossbow(stock=("w", "b"), rail=("K", "D"), prod=("K", "D"), size=1.0, mag=False, bell=False, etch=None,
             scrap=False):
    """Side on, with the bow at the front turned toward you so its arc shows: stock and grip behind, the rail, the
    string drawn back to the latch, and a bolt on the rail."""
    w = 25 if size >= 1 else 17
    h = 15 if size >= 1 else 11
    P = Pic(w, h)
    mid = h // 2
    front = w - 5
    # the bow (prod): an arc at the front, tips swept back
    half = mid
    for y in range(h):
        t = (y - mid) / half
        x = front - round(2.4 * t * t)
        P.put(x, y, prod[0]); P.put(x + 1, y, prod[1])
    # string from the tips back to the latch
    latch = 9 if size >= 1 else 6
    P.line(front - 2, 0, latch, mid, "s", under=True)
    P.line(front - 2, h - 1, latch, mid, "s", under=True)
    # rail
    for x in range(latch - 1, front + 3):
        P.put(x, mid, rail[0]); P.put(x, mid + 1, rail[1])
    # stock
    if size >= 1:
        P.rows([
            "bbbbbbbb.",
            "wbbbbbbbb",
            "wwbbbbbbb",
            "wwwwbbbb.",
            "www......",
        ], 0, mid - 1)
        P.rows(["kk", "kk", "kK", ".K"], latch - 1, mid + 2)        # grip
        P.put(latch + 2, mid + 2, "M")                               # trigger
    else:
        P.rows(["kk", "kk", "kK", ".K"], 2, mid + 2)
        P.rows(["KKKK", "kkkk"], 0, mid)
        P.put(4, mid + 2, "M")
    if stock != ("w", "b"):
        for (x, y), ch in list(P.px.items()):
            if ch == "w": P.put(x, y, stock[0])
            elif ch == "b": P.put(x, y, stock[1])
    # bolt
    for x in range(latch + 1, front + 3):
        P.put(x, mid - 1, "y")
    P.put(front + 3, mid - 1, "L"); P.put(front + 4, mid - 1, "W")
    P.put(latch + 1, mid - 2, "f")
    if mag:          # a box magazine of bolts on top, with a lever
        for x in range(latch + 1, latch + 8):
            for y in (mid - 4, mid - 3):
                P.put(x, y, "w" if y == mid - 4 else "b")
        P.line(latch, mid - 2, latch - 3, mid - 6, "M")
    if bell:
        P.rows([".n.", "nNn", ".N."], front - 4, mid + 2)
    if etch:
        for x in range(latch + 2, front, 2):
            P.put(x, mid + 1, etch)
    if scrap:        # tape and rust patches
        for (x, y) in ((3, mid), (4, mid), (12, mid), (13, mid + 1)):
            P.put(x, y, "S")
        P.put(16, mid, "C"); P.put(17, mid + 1, "C")
    grip = (latch, mid + 4) if size >= 1 else (3, mid + 4)
    return P, grip, (front + 4, mid - 1)


# ---------------------------------------------------------------- slingshots
def slingshot(frame=("b", "w"), band="x", pouch="w", brace=False, fire=False, crust=None):
    """A Y-shaped slingshot facing you, its band and pouch pulled back to the left."""
    P = Pic(14, 15)
    fx = 8
    # handle
    for y in range(8, 15):
        P.put(fx, y, frame[0]); P.put(fx + 1, y, frame[1])
    # fork
    for i in range(6):
        P.put(fx - 1 - i // 2, 7 - i, frame[0]); P.put(fx - i // 2, 7 - i, frame[1])
        P.put(fx + 2 + i // 2, 7 - i, frame[0]); P.put(fx + 3 + i // 2, 7 - i, frame[1])
    # band from both prong tips back to the pouch
    P.line(fx - 3, 2, 1, 5, band, under=True)
    P.line(fx + 4, 2, 2, 6, band, under=True)
    P.rows([pouch + pouch, pouch + pouch], 0, 5)
    if brace:        # a wrist brace running back from the handle
        P.line(fx, 10, 3, 13, frame[0]); P.line(fx, 11, 3, 14, frame[1])
    if fire:
        P.rows([".Y.", "YOY", "OoO"], 0, 2)
    if crust:
        for (x, y) in list(P.px):
            if P.px[(x, y)] in frame and (x + 2 * y) % 3 == 0:
                P.put(x, y, crust)
    return P, (fx, 12), (fx + 1, 3)


# ---------------------------------------------------------------- thrown
def throwing_knife(blade=("W", "L", "M"), handle=("K", "k"), drip=None):
    """A one-piece throwing knife: a wrapped handle with a ring at the end, and a long double-edged blade."""
    P = Pic(14, 5)
    P.rows([
        ".KkK.LLLL.....",
        "K.kKKWWWWWWWL.",
        ".KkK.MMMM.....",
    ], 0, 1)
    P.put(13, 2, "L")
    m = {"W": blade[0], "L": blade[1], "M": blade[2], "K": handle[0], "k": handle[1]}
    for (x, y), ch in list(P.px.items()):
        P.put(x, y, m.get(ch, ch))
    if drip:
        P.put(7, 4, drip); P.put(9, 4, drip); P.put(11, 3, drip)
    return P


HATCHET_HEAD = [
    "WWWWWW.",
    "LLLLLLW",
    ".CCCCCS",
    "..CCCS.",
    "...CS..",
    "..SCCS.",
    "..SDCS.",
    "..SCCS.",
    "..SCCS.",
    "...SS..",
]


def hatchet(Pc=None, x0=0, y0=0, cheek=("M", "S"), handle=("b", "w", "y"), wrap=("K", "k"), stamp=None):
    """A throwing hatchet held by the end of its handle: a sharpened edge on top with its bevel, the cheek of the
    head sweeping back to a bearded point, the eye and wedge where the handle goes through, a small poll below;
    a wooden handle with grain, a wrapped grip and a knob at the end."""
    P = Pc or Pic(14, 11)
    for x in range(1, 9):
        P.put(x0 + x, y0 + 6, handle[0]); P.put(x0 + x, y0 + 7, handle[1])
        if x % 3 == 1:
            P.put(x0 + x, y0 + 6, handle[2])                      # grain
    for x in range(1, 5):
        P.put(x0 + x, y0 + 6, wrap[x % 2]); P.put(x0 + x, y0 + 7, wrap[(x + 1) % 2])
    P.rows(["w", "w", "w", "w"], x0, y0 + 5)                      # knob
    m = {"C": cheek[0], "S": cheek[1]}
    for dy, row in enumerate(HATCHET_HEAD):
        for dx, ch in enumerate(row):
            if ch != ".":
                P.put(x0 + 7 + dx, y0 + dy, m.get(ch, ch))
    if stamp:
        for (dx, dy) in stamp:
            P.put(x0 + 7 + dx, y0 + dy, "Y")
    return P


def twins():
    """The Twins: a matched pair of red hatchets, the one behind a shade darker, one stamped with a sun and the
    other with a moon."""
    P = Pic(15, 14)
    hatchet(P, 0, 0, cheek=("R", "F"), handle=("w", "w", "b"), wrap=("r", "R"), stamp=[(3, 2), (2, 2)])
    for k in list(P.px):
        if P.px[k] in "WL":
            P.put(k[0], k[1], "M" if P.px[k] == "W" else "S")      # the back one's edge in shadow
    hatchet(P, 0, 3, cheek=("r", "R"), handle=("b", "w", "y"), wrap=("r", "R"), stamp=[(2, 2), (3, 3), (4, 2)])
    return P


def javelin():
    P = Pic(31, 3)
    for x in range(0, 25):
        P.put(x, 1, "y")
    for x in range(11, 15):
        P.put(x, 1, "k")
    P.rows(["..LM..", "LLWWWW", "..LM.."], 24, 0)
    P.put(30, 1, "W")
    return P


# ---------------------------------------------------------------- boomerangs
BOOM_LINE = [(0.9, 6.6), (3.0, 5.1), (5.7, 3.4), (8.0, 2.2), (9.7, 1.7), (11.0, 2.3), (11.7, 3.8), (12.0, 6.2),
             (11.9, 9.0), (11.5, 12.3)]


def boomerang(c=("w", "b", "y"), edge=None, streak=None, teeth=False):
    """A classic boomerang like Daniel's photo: two long arms meeting in one smooth, fairly tight bend, a little
    wider at the bend and narrowing to rounded tips. Lit along its outer edge, shaded along the inner edge."""
    P = Pic(14, 14)
    pts = []
    for i in range(len(BOOM_LINE) - 1):
        (x0, y0), (x1, y1) = BOOM_LINE[i], BOOM_LINE[i + 1]
        for k in range(12):
            q = k / 12
            pts.append((x0 + (x1 - x0) * q, y0 + (y1 - y0) * q, (i + q) / (len(BOOM_LINE) - 1)))
    pts.append((*BOOM_LINE[-1], 1.0))
    for y in range(14):
        for x in range(14):
            best, side, tt = 99.0, 0.0, 0.0
            for i in range(len(pts) - 1):
                px0, py0, t0 = pts[i]
                d = math.hypot(x - px0, y - py0)
                if d < best:
                    dx, dy = pts[i + 1][0] - px0, pts[i + 1][1] - py0
                    ln = math.hypot(dx, dy) or 1.0
                    best, side, tt = d, (dx * (y - py0) - dy * (x - px0)) / ln, t0
            mid = 1.0 - abs(tt - 0.45) * 2                         # 1 at the bend, 0 at the tips
            half = 0.8 + 0.9 * min(1.0, mid * 1.6)
            if best <= half:
                ch = c[2] if side < -0.45 else (c[0] if side > 0.45 else c[1])
                if edge and side < -0.45:
                    ch = edge
                if teeth and side < -0.45 and (x + y) % 3 == 0:
                    continue
                P.put(x, y, ch)
    if streak:
        for (x, y) in ((6, 3), (7, 3), (8, 2), (9, 2)):
            if (x, y) in P.px:
                P.put(x, y, streak)
    return P


# ---------------------------------------------------------------- speargun and nail guns
def speargun():
    P = Pic(30, 9)
    for x in range(2, 21):
        P.put(x, 3, "D"); P.put(x, 4, "K")
    P.rows(["KKK", "KDK", "KKK", "KKK"], 20, 2)                   # muzzle head
    P.rows(["kK", "kK", "kK", "kk", ".k"], 7, 5)                  # grip
    P.put(10, 5, "M")                                              # trigger
    P.rows(["YY", "YK", "YY"], 0, 3)                               # butt cap
    for x in range(3, 28):
        P.put(x, 2, "L")                                           # the spear
    P.rows([".M.", "LLW", ".M."], 27, 1)
    P.put(28, 3, "M")
    P.line(21, 2, 13, 1, "o"); P.line(21, 6, 13, 7, "o")          # rubber bands
    P.put(12, 1, "o"); P.put(12, 7, "o")
    return P, (8, 8), (29, 2)


def nail_gun(body=("O", "o"), dark=("K", "k"), strip=("M", "S"), hose=False, coils=False):
    P = Pic(18, 14)
    P.rows([
        ".BBBBBBBBBB.....",
        "BbbbbbbbbbbBKK..",
        "BbbbbbbbbbbBKKKK",
        ".BBBBBBBBBBBKKKM",
        "...kk......KKKK.",
        "...kK....NNNKK..",
        "...kK...NnNn....",
        "...kK..NnNn.....",
        "...kK.NnNn......",
        "...kKNnNn.......",
        "...kkkNn........",
    ], 0, 1)
    m = {"B": body[1], "b": body[0], "K": dark[0], "k": dark[1], "N": strip[0], "n": strip[1]}
    for (x, y), ch in list(P.px.items()):
        P.put(x, y, m.get(ch, ch))
    P.put(5, 5, "M")
    if hose:
        P.rows(["SS", ".S", "SS", "S."], 2, 11)
        P.put(0, 2, "r"); P.put(0, 3, "r")
    if coils:
        for x in (3, 5, 7, 9):
            P.put(x, 2, "c"); P.put(x, 3, "C")
        P.put(16, 1, "e"); P.put(17, 0, "e"); P.put(17, 3, "e")
    return P, (4, 10), (16, 4)


# ---------------------------------------------------------------- throwables
def molotov():
    P = Pic(9, 17)
    P.rows([
        "...Y.....",
        "..YOY....",
        "..OoO....",
        "...LM....",
        "...LML...",
        "...qQ....",
        "..qqQQ...",
        ".qqqQQQ..",
        ".qQqqqQ..",
        ".qQqqqq..",
        ".OOOOOO..",
        ".OoOOoO..",
        ".qqqqqq..",
        "..qqqq...",
    ], 0, 0)
    return P


def pipe_bomb():
    P = Pic(15, 9)
    P.rows([
        "...........tY",
        "..........t..",
        "DDD......DDD.",
        "DSLLLLDDLLSD.",
        "DSMMMMDDMMSD.",
        "DSMMMMDDMMSD.",
        "DSSSSSDDSSSD.",
        "DDD..r.u.DDD.",
        ".....r.u.....",
    ], 1, 0)
    return P


def menu_picture(im):
    if im.width <= 16 and im.height <= 16:
        size = 16
    else:
        im = im.crop((0, 0, min(32, im.width), min(32, im.height)))
        size = 32
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.alpha_composite(im, ((size - im.width) // 2, (size - im.height) // 2))
    return out


def build():
    """id -> (picture, grip, muzzle); grip and muzzle are None for weapons that are thrown."""
    out = {}

    def keep(wid, P, grip=None, muz=None):
        im = P.image()
        ox, oy = P.off
        out[wid] = (im, (grip[0] + ox, grip[1] + oy) if grip else None, (muz[0] + ox, muz[1] + oy) if muz else None)

    keep("recurve_bow", *bow())
    keep("hunting_bow", *bow(limb=("b", "w"), recurve=False, depth=5))
    keep("ash_hunting_bow", *bow(limb=("a", "A"), grip=("w", "w"), recurve=False, depth=5))
    keep("laminated_recurve_bow", *bow(limb=("y", "w"), stripes="a", grip=("k", "K")))
    keep("whisper", *bow(limb=("a", "A"), grip=("U", "U"), string="t", tips="L", wraps="M",
                         arrow_cols={"shaft": "a", "fletch": "L", "head": ("u", "e", "W")}))
    keep("compound_bow", *compound())
    keep("tuned_compound_bow", *compound(accent="u"))
    keep("hunters_compound_bow", *compound(body=("G", "g"), accent="S", camo=("w", "V")))
    keep("crossbow", *crossbow())
    keep("hand_crossbow", *crossbow(size=0.6))
    keep("scrap_crossbow", *crossbow(stock=("S", "M"), prod=("C", "c"), rail=("S", "D"), scrap=True))
    keep("waxed_rail_crossbow", *crossbow(stock=("C", "c"), rail=("N", "n"), prod=("w", "b")))
    keep("repeating_crossbow", *crossbow(mag=True))
    keep("iron_psalm", *crossbow(stock=("w", "b"), rail=("k", "K"), prod=("k", "K"), bell=True, etch="n"))
    keep("slingshot", *slingshot())
    keep("ball_bearing_slingshot", *slingshot(frame=("L", "M"), band="X", pouch="K", brace=True))
    keep("firestarter_slingshot", *slingshot(frame=("M", "S"), band="x", pouch="w", fire=True))
    keep("bile_sling", *slingshot(frame=("V", "G"), band="z", pouch="P", crust="v"))
    keep("throwing_knives", throwing_knife())
    keep("balanced_throwing_knives", throwing_knife(blade=("e", "u", "U")))
    keep("venom_throwing_knives", throwing_knife(blade=("W", "L", "M"), handle=("G", "q"), drip="v"))
    keep("throwing_axe", hatchet())
    keep("the_twins", twins())
    keep("javelin", javelin())
    keep("wooden_boomerang", boomerang())
    keep("steel_boomerang", boomerang(c=("S", "M", "L")))
    keep("razor_boomerang", boomerang(c=("S", "M", "L"), edge="W", teeth=True))
    keep("comet", boomerang(c=("k", "K", "D"), edge="L", streak="O"))
    keep("speargun", *speargun())
    keep("nail_gun", *nail_gun())
    keep("high_pressure_nail_gun", *nail_gun(body=("L", "M"), hose=True))
    keep("tesla_nail_gun", *nail_gun(body=("D", "K"), coils=True))
    keep("molotov_cocktail", molotov())
    keep("pipe_bomb", pipe_bomb())
    return out


if __name__ == "__main__" or save is not None:
    pics = build()
    ip = os.path.join(OUT, "held", "index.json")
    meta = json.load(open(ip)) if os.path.isfile(ip) else {}
    for wid, (im, grip, muz) in pics.items():
        for rel, pic in (("held/%s.png" % wid, im), ("icons/%s.png" % wid, menu_picture(im))):
            if save is not None:
                save(pic, rel)
            else:
                p = os.path.join(OUT, rel)
                os.makedirs(os.path.dirname(p), exist_ok=True)
                pic.save(p)
        if grip is not None:
            meta[wid] = {"grip": list(grip), "fore": None, "muzzle": list(muz)}
        else:
            meta.pop(wid, None)
    os.makedirs(os.path.dirname(ip), exist_ok=True)
    with open(ip, "w") as fh:
        json.dump(meta, fh, indent=1)
    print("ranged weapon pictures:", len(pics))
