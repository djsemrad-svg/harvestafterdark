"""Basic tools have stone heads (Dec 12, Daniel: "make the 'head' of each basic level tool ... look like a stone
color, instead of the bronzy brown color it currently is. make sure to keep the handles brown for wood. also make
sure the stone color is different enough from all the other upgrades").

The basic axe, pickaxe and hoe icons: every pixel of the head (everything but the wooden haft running up the
diagonal from the bottom left, and the dark outline) is mapped by lightness onto a warm grey stone ramp. It sits
well apart from the upgrades: darker and browner than Iron's cool blue-grey, nothing like Silver's near-white, and no
colour at all next to Copper, Gold and Aurium. Two darker flecks on the biggest face so it reads as stone, not metal.
Matching tier colour in Data.tool_tiers[0], used for the tools in your hands.

Run: python3 -I tools/stone_tools.py <art folder>   (also run by import_packs.py, after the recolour)
"""
import os
import sys
from PIL import Image

RAMP = [(94, 88, 80), (124, 117, 106), (155, 147, 133), (189, 181, 165), (214, 208, 194)]
FLECK = (78, 72, 66)
TOOLS = ("axe", "pickaxe", "hoe")


def lum(c):
    return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def handle(x, y):
    """The haft: the band up the diagonal from the bottom left corner, below the head."""
    return x <= 10 and y >= 5 and 13 <= x + y <= 18


def stone(path):
    im = Image.open(path).convert("RGBA")
    px = im.load()
    head = [(x, y) for y in range(im.height) for x in range(im.width)
            if px[x, y][3] and not handle(x, y) and lum(px[x, y]) >= 75]
    if not head:
        return False
    ls = sorted(lum(px[x, y]) for x, y in head)
    cuts = [ls[int(len(ls) * q)] for q in (0.2, 0.45, 0.7, 0.92)]
    for x, y in head:
        l = lum(px[x, y])
        i = sum(1 for c in cuts if l >= c)
        px[x, y] = RAMP[i] + (px[x, y][3],)
    # two flecks on the mid-tone pixels furthest from the edge of the head
    mids = [(x, y) for x, y in head if px[x, y][:3] in (RAMP[1], RAMP[2])]
    mids.sort(key=lambda p: (p[0] * 7 + p[1] * 3) % 11)
    for x, y in mids[:2]:
        px[x, y] = FLECK + (px[x, y][3],)
    im.save(path)
    return True


def build(art):
    n = 0
    for t in TOOLS:
        p = os.path.join(art, "icons", "%s.png" % t)
        if os.path.exists(p) and stone(p):
            n += 1
    print("stone_tools: %d icons" % n)


if __name__ == "__main__":
    build(sys.argv[1])
