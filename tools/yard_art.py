"""The workshop yard beside the farmhouse (Dec 13), all LimeZu Modern Exteriors pieces.

usage: python3 yard_art.py PACKS_DIR ART_DIR   (run from import_packs.py)

tiles/yard<t>_<v>.png and tiles/ypath<t>_<v>.png (+ _winter_): the yard's floor for each tier and the walkway through it
  1 packed gravel, cobbled walkway; 2 light herringbone pavers, mossy cobbles; 3 the same pavers, a herringbone walkway
objects/yd_fence_<piece>_<v>.png: LimeZu's low house-yard fence (Additional Houses Fence_5 brown for v 0, Fence_3 white
  for v 1), pieces tl t tr l r bl b br
objects/yd_wall_<top|mid|bot>.png: a knee-high stone divider one tile wide (Terrains and Fences Wall_1 halves joined)
objects/yd_shed_<v>.png: the garden storage shed (brown, then blue and white); yd_cart, yd_potting, yd_shelf, yd_pot_<v>,
  yd_lantern (Camping lantern)
"""
import os
import sys
import random
from PIL import Image

PACKS, OUT = sys.argv[1], sys.argv[2]
ME = os.path.join(PACKS, "modernexteriors-win", "Modern_Exteriors_16x16", "Modern_Exteriors_Complete_Singles_16x16")


def load(name):
    return Image.open(os.path.join(ME, name + ".png")).convert("RGBA")


def winter(im, seed):
    """A dusting of snow: lighter, cooler, a few bright flakes in the joints."""
    r = random.Random(seed)
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            c = px[x, y]
            if c[3] == 0:
                continue
            k = 0.42
            px[x, y] = (int(c[0] + (232 - c[0]) * k), int(c[1] + (238 - c[1]) * k), int(c[2] + (246 - c[2]) * k), c[3])
    for _ in range(14):
        x, y = r.randrange(16), r.randrange(16)
        px[x, y] = (246, 249, 255, 255)
    return out


def vary(im, seed, amt=10):
    """A copy with its tone nudged a little, so a floor doesn't repeat."""
    r = random.Random(seed)
    d = r.randint(-amt, amt)
    out = im.copy()
    px = out.load()
    for y in range(16):
        for x in range(16):
            c = px[x, y]
            px[x, y] = (max(0, min(255, c[0] + d)), max(0, min(255, c[1] + d)), max(0, min(255, c[2] + d)), c[3])
    return out


T = "ME_Singles_Terrains_and_Fences_16x16_"
os.makedirs(os.path.join(OUT, "tiles"), exist_ok=True)
os.makedirs(os.path.join(OUT, "objects"), exist_ok=True)
FLOORS = {"yard1": ["Others_9"] * 4, "ypath1": ["Others_1", "Others_2", "Others_1", "Others_2"],
          "yard2": ["Others_5"] * 4, "ypath2": ["Others_3", "Others_4", "Others_3", "Others_4"],
          "yard3": ["Others_5"] * 4, "ypath3": ["Others_7", "Others_8", "Others_7", "Others_8"]}
n = 0
for t, names in FLOORS.items():
    for v, nm in enumerate(names):
        im = vary(load(T + nm), hash(t) % 1000 + v, 6 if v else 0)
        if nm == "Others_9":      # LimeZu's gravel is near black: warmed and lifted to packed earth and grit
            px = im.load()
            for yy in range(16):
                for xx in range(16):
                    c = px[xx, yy]
                    px[xx, yy] = (int(c[0] * 0.55 + 150 * 0.45), int(c[1] * 0.55 + 132 * 0.45), int(c[2] * 0.55 + 112 * 0.45), c[3])
            if v % 2 == 1:
                im = im.transpose(Image.FLIP_LEFT_RIGHT)
        im.save(os.path.join(OUT, "tiles", "%s_%d.png" % (t, v)))
        winter(im, v * 31 + len(t)).save(os.path.join(OUT, "tiles", "%s_winter_%d.png" % (t, v)))
        n += 2

PIECES = {"tl": "Top_Left", "t": "Top_Middle", "tr": "Top_Right", "l": "Middle_Left", "r": "Middle_Right",
          "bl": "Bottom_Left", "b": "Bottom_Middle", "br": "Bottom_Right"}
for v, fn in enumerate([5, 3]):
    for p, nm in PIECES.items():
        load("24_Additional_Houses_Fence_%d_%s_16x16" % (fn, nm)).save(os.path.join(OUT, "objects", "yd_fence_%s_%d.png" % (p, v)))
        n += 1


def join(a, b):
    """One tile-wide piece from LimeZu's two-tile-wide halves: a's left edge, b's right edge."""
    A, B = load(T + "Wall_1_%d" % a), load(T + "Wall_1_%d" % b)
    out = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    out.alpha_composite(A.crop((6, 0, 11, 16)), (3, 0))
    out.alpha_composite(B.crop((5, 0, 11, 16)), (8, 0))
    return out


join(9, 10).save(os.path.join(OUT, "objects", "yd_wall_top.png"))
join(4, 8).save(os.path.join(OUT, "objects", "yd_wall_mid.png"))
join(12, 11).save(os.path.join(OUT, "objects", "yd_wall_bot.png"))
n += 3

G = "ME_Singles_Garden_16x16_"
for nm, src in {"yd_shed_0": G + "Brown_Wood_Storage", "yd_shed_1": G + "Blue_White_Wood_Storage",
                "yd_cart": G + "Big_Wood_Cart_Full_4", "yd_potting": G + "Flowers_Bench_Horizontal", "yd_shelf": G + "Big_Shelf",
                "yd_pot_0": G + "Bush_Potted_1", "yd_pot_1": G + "Big_Sunflower_Vase", "yd_pot_2": G + "Blue_Vase_1_Four_Flowers",
                "yd_lantern": "ME_Singles_Camping_16x16_Lantern_2", "yd_lamp": "ME_Singles_City_Props_16x16_Street_Lamp_1"}.items():
    im = load(src)
    bb = im.getbbox()
    if bb:
        im = im.crop((0, bb[1], im.width, im.height)) if nm != "yd_lantern" else im.crop(bb)
    im.save(os.path.join(OUT, "objects", nm + ".png"))
    n += 1
print("yard pictures:", n)
