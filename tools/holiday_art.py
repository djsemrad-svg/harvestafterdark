"""Winter holidays (Dec 13, Daniel's winter list: "holiday decor and string lights"): LimeZu Modern Interiors
Christmas pieces (theme sheet 15 and the animated tree lights).

usage: python3 holiday_art.py PACKS_DIR ART_DIR   (run from import_packs.py)

objects/holiday_tree_f<0..5>.png  the Christmas sheet's pine with LimeZu's twinkling tree lights over it (6 frames)
objects/holiday_gifts.png         a pile of wrapped presents
decor/holiday_wreath.png          a wreath with red bows, hung on doors
"""
import os
import sys
from PIL import Image

PACKS, OUT = sys.argv[1], sys.argv[2]
MI = os.path.join(PACKS, "moderninteriors-win")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import house_art
house_art.SHEETS["X"] = "15_Christmas_Shadowless.png"
blob = house_art.blob

os.makedirs(os.path.join(OUT, "objects"), exist_ok=True)
os.makedirs(os.path.join(OUT, "decor"), exist_ok=True)
tree = blob("X", 32, 27)
lights = Image.open(os.path.join(MI, "3_Animated_objects", "16x16", "spritesheets", "animated_Christmas_tree_lights.png")).convert("RGBA")
for f in range(6):
    fr = lights.crop((f * 32, 0, f * 32 + 32, 48))
    fb = fr.getbbox()          # the lights span y 18..41 of the frame
    can = Image.new("RGBA", (32, max(48, tree.height + 6)), (0, 0, 0, 0))
    ty = can.height - tree.height
    can.alpha_composite(tree, ((32 - tree.width) // 2, ty))
    # fit the light garland over the tree's crown
    lt = fr.crop(fb)
    lt = lt.resize((min(tree.width, lt.width), max(8, int(tree.height * 0.72))), Image.NEAREST)
    can.alpha_composite(lt, ((32 - lt.width) // 2, ty + 3))
    can.crop(can.getbbox()).save(os.path.join(OUT, "objects", "holiday_tree_f%d.png" % f))
    if f == 0:
        can.crop(can.getbbox()).save(os.path.join(OUT, "objects", "holiday_tree.png"))
blob("X", 92, 70).save(os.path.join(OUT, "objects", "holiday_gifts.png"))
blob("X", 184, 18, (176, 6, 194, 34)).save(os.path.join(OUT, "decor", "holiday_wreath.png"))
print("holiday pictures: 9")

# icons for the snowball and the sled (LimeZu has neither): drawn in its snow and wood colours with its outline
os.makedirs(os.path.join(OUT, "icons"), exist_ok=True)
ic = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
px = ic.load()
for y in range(16):
    for x in range(16):
        d = ((x - 7.5) ** 2 + (y - 8.5) ** 2) ** 0.5
        if d < 5.6:
            px[x, y] = (58, 58, 80, 255)
        if d < 4.6:
            lit = (x - 6) * -0.5 + (y - 7) * -0.5
            px[x, y] = (242, 246, 252, 255) if lit > -1 else ((214, 224, 238, 255) if lit > -3 else (188, 202, 222, 255))
ic.save(os.path.join(OUT, "icons", "snowball.png"))
sl = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
p2 = sl.load()
for x in range(1, 15):
    for y in range(6, 11):
        p2[x, y] = (58, 42, 30, 255) if y in (6, 10) or x in (1, 14) else ((176, 122, 68, 255) if y != 8 else (138, 90, 48, 255))
    p2[x, 11] = (200, 58, 50, 255); p2[x, 12] = (122, 36, 32, 255)
p2[15, 11] = (200, 58, 50, 255); p2[15, 10] = (200, 58, 50, 255); p2[15, 9] = (122, 36, 32, 255)
sl.save(os.path.join(OUT, "icons", "sled.png"))
