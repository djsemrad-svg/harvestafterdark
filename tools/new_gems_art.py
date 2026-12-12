"""Icons and mine rocks for the ten newer gems (Dec 12, Daniel: "about 10 new gems ... For sure!").

Each one is a recolour of a gem the game already has, picked for its cut (peridot from emerald, tanzanite from
amethyst, ...): the coloured pixels are mapped by lightness onto a ramp of the new gem's colour; the slate outline
and the grey rock round a mine rock's flecks stay as they are. Lapis lazuli gets a few gold flecks.
Writes art/icons/<id>.png and art/objects/ore_rock_<id>.png.

Run: python3 -I tools/new_gems_art.py <art folder>   (also run by import_packs.py, after the recolour)
"""
import colorsys
import json
import os
import sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = {"peridot": "emerald", "citrine": "topaz", "aquamarine": "jade", "lapis_lazuli": "jade",
        "tourmaline": "ruby", "moonstone": "opal", "sunstone": "garnet", "onyx": "jade", "tanzanite": "amethyst",
        "alexandrite": "emerald"}


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def coloured(c, rock):
    r, g, b, a = c
    if a == 0:
        return False
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    if b >= r and b >= g and abs(r - g) < 16 and r < 125:
        return False                      # slate outline
    return s > (0.28 if rock else 0.12) or (not rock and v > 0.85)


def recolour(im, target, rock=False, flecks=False, shine=None, light=False):
    out = im.copy()
    px = out.load()
    pts = [(x, y) for y in range(im.height) for x in range(im.width) if coloured(px[x, y], rock)]
    if not pts:
        return out
    lums = [sum(px[x, y][:3]) / 3 for x, y in pts]
    lo, hi = min(lums), max(lums)
    tr, tg, tb = [v / 255 for v in target]
    for (x, y), l in zip(pts, lums):
        t = (l - lo) / max(1.0, hi - lo)          # 0 darkest .. 1 lightest
        if t > 0.86:                               # the shine
            k = (t - 0.86) / 0.14
            if shine is not None:        # alexandrite: the light catches red
                c = tuple(v / 255 for v in shine)
                px[x, y] = (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), px[x, y][3])
                continue
            c = (tr + (1 - tr) * (0.55 + 0.45 * k), tg + (1 - tg) * (0.55 + 0.45 * k), tb + (1 - tb) * (0.55 + 0.45 * k))
        else:
            m = (0.72 + 0.5 * t) if light else (0.42 + 0.85 * t)
            c = (min(1, tr * m), min(1, tg * m), min(1, tb * m))
        px[x, y] = (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), px[x, y][3])
    if flecks:
        for i, (x, y) in enumerate(pts):
            if i % 7 == 3:
                px[x, y] = (232, 196, 88, px[x, y][3])
    return out


def build(art):
    gems = json.load(open(os.path.join(HERE, "new_gems.json")))
    n = 0
    for gid, col in gems:
        base = BASE[gid]
        target = hexc(col)
        for sub, name, rock in (("icons", "%s.png", False), ("objects", "ore_rock_%s.png", True)):
            src = os.path.join(art, sub, name % base)
            if not os.path.exists(src):
                print("new_gems_art: no", src)
                continue
            im = Image.open(src).convert("RGBA")
            recolour(im, target, rock, flecks=gid == "lapis_lazuli", shine=(214, 92, 120) if gid == "alexandrite" else None,
                     light=gid == "aquamarine").save(os.path.join(art, sub, name % gid))
            n += 1
    print("new_gems_art: %d pictures" % n)


if __name__ == "__main__":
    build(sys.argv[1])
