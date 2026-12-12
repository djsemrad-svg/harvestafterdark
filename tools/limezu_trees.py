"""LimeZu Modern Farm trees, added next to the Pixel Crawler trees for variety (Dec 12, Daniel: "Let's add the
limezu trees for even more diversity").

Writes art/trees/<kind>_<season>.png for:
  lzoak, lzoak2      oaks (medium, big): green in spring, blue-green or green in summer, brown in autumn
  lzbirch, lzbirch2  birches (big, medium): green, then yellow or brown in autumn
  lzpine, lzpine2, lzpine3  pines in three greens
Winter: deciduous trees take the green picture with the leaves turned to heaps of snow (snow_laden, as the
Pixel Crawler trees do); pines get snow settled on the top of each layer (snowify).
Everything is dulled a little, like the other LimeZu packs.

Run: python3 -I tools/limezu_trees.py <packs folder> <art folder>   (also run by import_packs.py)
"""
import os
import sys
import colorsys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))


def _helpers():
    # snowify and snow_laden live in import_packs.py; read just those two functions so the importer's
    # top-level work doesn't run
    src = open(os.path.join(HERE, "import_packs.py"), encoding="utf-8").read()
    ns = {}
    for name in ("snowify", "snow_laden"):
        start = src.index("def %s(" % name)
        end = src.index("\ndef ", start + 1)
        exec(src[start:end], ns)
    return ns["snowify"], ns["snow_laden"]


def dull(im, sat=0.88, val=0.97):
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a:
                h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
                r2, g2, b2 = colorsys.hsv_to_rgb(h, s * sat, v * val)
                px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    return out


def trim(im):
    box = im.getbbox()
    if box is None:
        return im
    # keep the bottom row (the trunk's foot) where it is: trim only the sides and the top
    return im.crop((box[0], box[1], box[2], im.height))


def _outline(c):
    r, g, b = c[:3]
    return c[3] == 0 or (b >= r and b >= g and abs(r - g) < 16 and r < 125)


def _leaf(c):
    if _outline(c):
        return False
    hi, lo = max(c[:3]), min(c[:3])
    return hi > 0 and (hi - lo) / hi > 0.12


def snow(im, depth=2, ratio=0.62):
    """Snow settled on top of every clump of leaves: white where the pixel above is air or outline, paler for one
    or two pixels below. Outline and bark are left alone, so each clump keeps its edge."""
    src = im.load()
    out = im.copy()
    px = out.load()
    for x in range(im.width):
        for y in range(1, im.height):
            c = src[x, y]
            up = src[x, y - 1]
            if not _leaf(c) or not (_outline(up) or sum(up[:3]) < sum(c[:3]) * ratio):
                continue
            px[x, y] = (238, 242, 248, c[3])
            for k in range(1, depth + 1):
                if y + k < im.height and _leaf(src[x, y + k]):
                    px[x, y + k] = (214, 222, 234, c[3]) if k == 1 else (192, 202, 218, c[3])
    return out


GROUND = {(55, 133, 78), (45, 114, 86), (71, 151, 87)}   # the painted grass shade under ME trees


def unground(im):
    """Modern Exteriors trees stand on a painted patch of grass shade; make it a soft see-through shadow so the
    game's own ground (dirt, sand, snow) shows under it."""
    out = im.copy()
    px = out.load()
    for y in range(int(im.height * 0.7), im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in GROUND:
                px[x, y] = (12, 24, 20, 70)
    return out


def me(packs, n):
    return unground(Image.open(os.path.join(packs, "modernexteriors-win", "Modern_Exteriors_16x16",
                                   "Modern_Exteriors_Complete_Singles_16x16",
                                   "ME_Singles_Camping_16x16_Tree_%d.png" % n)).convert("RGBA"))


# Modern Exteriors camping trees by number (green, teal, orange, gold sets; winter from the autumn one)
ME_KINDS = {
    "lzelm": {"spring": 97, "summer": 109, "autumn": 103, "winter": 103},
    "lzwide": {"spring": 157, "summer": 163, "autumn": 160, "winter": 160},
    "lzpine4": {"spring": 206, "summer": 206, "autumn": 206, "winter": 206},
    "lzpine5": {"spring": 230, "summer": 230, "autumn": 230, "winter": 230},
}

KINDS = {
    # kind: (tree, size, {season: colour})
    "lzoak": ("Oak", "Medium", {"spring": "Green", "summer": "Blue_Green", "autumn": "Brown", "winter": "Green"}),
    "lzoak2": ("Oak", "Big", {"spring": "Green", "summer": "Green", "autumn": "Brown", "winter": "Green"}),
    "lzbirch": ("Birch", "Big", {"spring": "Green", "summer": "Green", "autumn": "Yellow", "winter": "Green"}),
    "lzbirch2": ("Birch", "Medium", {"spring": "Green", "summer": "Green", "autumn": "Brown", "winter": "Green"}),
    "lzpine": ("Pine", "Medium", {s: "Green" for s in ("spring", "summer", "autumn", "winter")}),
    "lzpine2": ("Pine", "Big", {s: "Dark_Green" for s in ("spring", "summer", "autumn", "winter")}),
    "lzpine3": ("Pine", "Big", {s: "Blue_Green" for s in ("spring", "summer", "autumn", "winter")}),
}


def build(packs, art):
    d = os.path.join(packs, "Modern_Farm", "16x16", "Single_Files_16x16", "Trees_16x16")
    if not os.path.isdir(d):
        print("limezu_trees: no Modern Farm trees in", d)
        return 0
    out_dir = os.path.join(art, "trees")
    os.makedirs(out_dir, exist_ok=True)
    n = 0
    for kind, (tree, size, cols) in KINDS.items():
        for season, col in cols.items():
            im = Image.open(os.path.join(d, "Tree_%s_%s_%s_16x16.png" % (tree, col, size))).convert("RGBA")
            if season == "winter":
                if tree == "Pine":
                    im = snow(dull(im, 0.8, 0.92), 2)
                else:
                    # oaks and birches keep a few dry brown leaves under the snow
                    brown = Image.open(os.path.join(d, "Tree_%s_Brown_%s_16x16.png" % (tree, size))).convert("RGBA")
                    im = snow(dull(brown, 0.55, 0.82), 2)
            im = trim(dull(im))
            im.save(os.path.join(out_dir, "%s_%s.png" % (kind, season)))
            n += 1
    for kind, nums in ME_KINDS.items():
        for season, num in nums.items():
            im = me(packs, num)
            if season == "winter":
                im = snow(dull(im, 0.8 if "pine" in kind else 0.55, 0.9 if "pine" in kind else 0.82), 2, 0.86)
            im = trim(dull(im))
            im.save(os.path.join(out_dir, "%s_%s.png" % (kind, season)))
            n += 1
    print("limezu_trees: %d pictures" % n)
    return n


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2])
