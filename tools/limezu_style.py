#!/usr/bin/env python3
"""Test conversion (Dec 8): recolour a picture toward LimeZu's measured style.
The rules, from the LimeZu comparison:
 1. Outlines: slate #3a3a50 on the shadow side (bottom, right), #46465e on the left, and on the lit top edge a dark
    shade of the object's own colour (a selective outline), never black.
 2. Dark lines inside the picture (black or near-black seams) become a dark, slightly purple shade of what's around them.
 3. Shadows lean cool (toward blue-purple), highlights lean warm.
 4. Colours muted (average saturation pulled toward 0.38) and the whole picture lifted (average brightness toward 0.57),
    with the darkest fills lifted off black so the ramp has room.
Shapes are left exactly as they are: only colours change.
Usage: python3 limezuify.py in.png out.png
"""
import colorsys, math, statistics as st, sys
from PIL import Image

OUT_DARK = (0x3a, 0x3a, 0x50)
OUT_MID = (0x46, 0x46, 0x5e)
COOL, WARM = 0.70, 0.12


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def hue_toward(h, target, amt):
    d = ((target - h + 0.5) % 1.0) - 0.5
    return (h + d * amt) % 1.0


def shade(c, amt, cool=0.5):
    """A darker shade of c, hue nudged cool, like LimeZu's coloured outlines and seams."""
    h, s, v = colorsys.rgb_to_hsv(*(x / 255 for x in c))
    h = hue_toward(h, COOL, cool)
    r, g, b = colorsys.hsv_to_rgb(h, min(1.0, s * 0.8 + 0.08), v * amt)
    return (int(r * 255), int(g * 255), int(b * 255))


DEEP_DARK = (0x22, 0x22, 0x30)
DEEP_MID = (0x2c, 0x2c, 0x3e)


def convert(im, deep=False):
    """deep: the picture lives in the dark mine, where a light slate line glows, so the slate is darker."""
    OUT_DARK, OUT_MID = (DEEP_DARK, DEEP_MID) if deep else (globals()["OUT_DARK"], globals()["OUT_MID"])
    im = im.convert("RGBA")
    W, H = im.size
    src = im.load()
    out = im.copy()
    px = out.load()
    op = {(x, y) for y in range(H) for x in range(W) if src[x, y][3] >= 128}
    if not op:
        return out
    inside = lambda p: p in op
    edge = {p for p in op if any(not inside((p[0] + dx, p[1] + dy)) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
    L = {p: lum(src[p]) for p in op}
    fill = [p for p in op if L[p] >= 45]
    med = st.median([L[p] for p in fill]) if fill else 100
    dark_cut = max(40, med * 0.42)
    dark_all = {p for p in op if L[p] < dark_cut}
    # only thin dark lines are seams; big dark areas are shadow and get shaded like any fill
    def thin(p):
        n = sum(1 for dx in (-1, 0, 1) for dy in (-1, 0, 1) if (dx or dy) and (p[0] + dx, p[1] + dy) in dark_all)
        return n <= 3
    dark = {p for p in dark_all if thin(p) or p in edge}
    # 4. fills: mute, lift, cool shadows and warm highlights
    hsv = {p: colorsys.rgb_to_hsv(*(v / 255 for v in src[p][:3])) for p in op if p not in dark}
    if hsv:
        ms = st.mean(v[1] for v in hsv.values())
        mv = st.mean(v[2] for v in hsv.values())
        # moderate: pull saturation toward 0.5 and the average brightness toward 0.5, never all the way
        k_s = max(0.6, min(1.0, 0.50 / ms)) if ms > 0 else 1.0
        gamma = max(0.72, min(1.0, math.log(0.50) / math.log(max(0.05, mv)))) if mv < 0.5 else 1.0
        # foliage is its own material in LimeZu: a saturated teal-green (hue about 0.41), shadows bluer (0.46),
        # lights yellower (0.37), and a narrow brightness range (about 0.34 to 0.61), unlike the rest of its art
        greens = {p: t for p, t in hsv.items() if 0.19 < t[0] < 0.55 and t[1] > 0.25}      # true greens; gold and yellow stay
        if len(greens) <= max(12, len(hsv) * 0.3): greens = {}      # only leafy things, not a few green bits on an object
        if greens:
            gh = st.mean(t[0] for t in greens.values())
            gv = sorted(t[2] for t in greens.values())
            v5, v95 = gv[int(len(gv) * 0.05)], gv[int(len(gv) * 0.95) - 1]
            for p, (h, s, v) in greens.items():
                vn = min(1.0, max(0.0, (v - v5) / max(0.05, v95 - v5)))
                h2 = (0.405 + (h - gh) * 0.5 + (0.5 - vn) * 0.11) % 1.0
                s2 = min(0.8, max(0.45, 0.6 + (s - 0.7) * 0.5))
                v2 = 0.34 + vn * 0.27
                r, g, b = colorsys.hsv_to_rgb(h2, s2, v2)
                px[p] = (int(r * 255), int(g * 255), int(b * 255), src[p][3])
        for p, (h, s, v) in hsv.items():
            if p in greens: continue
            warm = (h < 0.12 or h > 0.92) and s > 0.2      # browns and reds stay rich (LimeZu's wood and bark)
            metal = s < 0.18      # greys and blacks (gun metal, steel) are lifted less, so black stays dark, just not pure black
            v2 = max(0.16, v * 1.02) if metal else 0.07 + 0.91 * (v ** (max(gamma, 0.9) if warm else gamma))
            s2 = s * (max(k_s, 0.85) if warm else k_s)
            if v2 < 0.5:
                h = hue_toward(h, COOL, min(0.3, (0.5 - v2) * 0.75))
            elif v2 > 0.7:
                h = hue_toward(h, WARM, min(0.2, (v2 - 0.7) * 0.6))
            r, g, b = colorsys.hsv_to_rgb(h, min(1.0, s2), min(1.0, v2))
            px[p] = (int(r * 255), int(g * 255), int(b * 255), src[p][3])
    # 2. dark seams inside: a dark shade of their lit neighbours
    for p in dark - edge:
        nb = [px[q][:3] for q in ((p[0] + 1, p[1]), (p[0] - 1, p[1]), (p[0], p[1] + 1), (p[0], p[1] - 1)) if q in op and q not in dark]
        base = tuple(int(st.mean(c[i] for c in nb)) for i in range(3)) if nb else OUT_MID
        if colorsys.rgb_to_hsv(*(v / 255 for v in base))[1] < 0.18:
            px[p] = OUT_DARK + (src[p][3],)      # on grey metal (guns, steel) the lines stay LimeZu's darkest slate
            continue
        c = shade(base, 0.55, 0.6)
        mix = tuple(int(0.55 * c[i] + 0.45 * OUT_MID[i]) for i in range(3))
        px[p] = mix + (src[p][3],)
    # 1. the outline: slate on the shadow side, mid slate on the left, the object's own dark shade on top
    for p in edge:
        x, y = p
        up, down = not inside((x, y - 1)), not inside((x, y + 1))
        left, right = not inside((x - 1, y)), not inside((x + 1, y))
        if L[p] >= dark_cut * 1.5 and not (down or right):
            # a lit edge with no line drawn: LimeZu leaves it a touch darker than the fill
            px[p] = shade(px[p][:3], 0.85 if max(W, H) > 20 else 0.6, 0.2) + (src[p][3],)      # small icons keep a soft outline
            continue
        if down or right:
            c = OUT_DARK
        elif max(W, H) <= 20:
            c = OUT_MID      # small icons: a soft slate line all round, as LimeZu's icons have
        elif left and not up:
            c = OUT_MID
        else:
            nb = [px[q][:3] for q in ((x, y + 1), (x + 1, y), (x - 1, y)) if q in op and q not in edge and q not in dark]
            c = shade(nb[0], 0.5, 0.5) if nb else OUT_MID
        px[p] = c + (src[p][3],)
    return out


if __name__ == "__main__":
    convert(Image.open(sys.argv[1])).save(sys.argv[2])


def convert_tile(im):
    """Ground tiles (Dec 8): no outlines to change. Greens move toward LimeZu's grass (hue about 0.37, light, a soft
    texture rather than a busy one); other ground (dirt, soil, autumn grass, mine floors) keeps its warmth, its shadow
    pixels lean a little cool, and it's lifted only a touch."""
    im = im.convert("RGBA")
    out = im.copy()
    px = out.load()
    W, H = im.size
    pts = [(x, y) for y in range(H) for x in range(W) if px[x, y][3] > 0]
    hsv = {p: colorsys.rgb_to_hsv(*(v / 255 for v in px[p][:3])) for p in pts}
    greens = {p: t for p, t in hsv.items() if 0.19 < t[0] < 0.5 and t[1] > 0.2}
    if greens:
        gh = st.mean(t[0] for t in greens.values())
        gvm = st.mean(t[2] for t in greens.values())
        for p, (h, s, v) in greens.items():
            h2 = (h + (0.365 - gh) * 0.85) % 1.0
            v2 = min(0.85, max(0.2, 0.52 + (v - gvm) * 0.6))
            if v2 < 0.48: h2 = hue_toward(h2, COOL, (0.48 - v2) * 0.6)
            r, g, b = colorsys.hsv_to_rgb(h2, min(0.8, s * 0.95), v2)
            px[p] = (int(r * 255), int(g * 255), int(b * 255), px[p][3])
    rest = [p for p in pts if p not in greens]
    if rest:
        vm = st.mean(hsv[p][2] for p in rest)
        for p in rest:
            h, s, v = hsv[p]
            v2 = min(1.0, v ** 0.93)
            if v2 < vm: h = hue_toward(h, COOL, min(0.12, (vm - v2) * 0.5))
            r, g, b = colorsys.hsv_to_rgb(h, s * 0.92, v2)
            px[p] = (int(r * 255), int(g * 255), int(b * 255), px[p][3])
    return out
