"""Winter looks for the town's planted things (Dec 12, 19:45): planters, flower beds and patches, garden beds, shrubs
and hedges stayed green with flowers in the snow. In winter their leaves go dormant (dull olive-brown), the flowers
fade, and snow settles on top (the same snow as the trees, tools/limezu_trees.py).

objects/<type>_winter_<v>.png from objects/<type>_<v>.png. Listed in tools/winter_plants.json so the recolour
tool leaves them alone.
Run: python3 -I tools/winter_plants.py <art folder>   (also run by import_packs.py, after the recolour)
"""
import colorsys
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image
from limezu_trees import snow

TYPES = ["planter", "flower_bed", "flower_patch", "garden_bed", "shrub", "hedge"]


def dormant(im):
    out = im.copy()
    px = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if 0.17 < h < 0.5 and s > 0.15:                       # leaves: dormant olive-brown
                nr, ng, nb = colorsys.hsv_to_rgb(0.1, s * 0.42, v * 0.78)
            elif s > 0.3 and (h > 0.5 or h < 0.02 or (0.12 < h <= 0.17 and v > 0.75)):   # flowers fade
                nr, ng, nb = colorsys.hsv_to_rgb(0.08, 0.3, v * 0.62)
            else:
                continue
            px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
    return out


def build(art):
    out = os.path.join(art, "objects")
    written = []
    for t in TYPES:
        for v in range(4):
            src = os.path.join(out, "%s_%d.png" % (t, v))
            if not os.path.exists(src):
                continue
            snow(dormant(Image.open(src).convert("RGBA")), 2).save(os.path.join(out, "%s_winter_%d.png" % (t, v)))
            written.append("objects/%s_winter_%d.png" % (t, v))
    json.dump({"written": written}, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "winter_plants.json"), "w"), indent=0)
    print("winter_plants: %d pictures" % len(written))


if __name__ == "__main__":
    build(sys.argv[1])
