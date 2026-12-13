"""North and south (Dec 13, Daniel: "the further you move north or south, you start to see more of their environment
specific scenery, plants, animals"): LimeZu pieces for what only grows or lives at one end of the county.

usage: python3 region_art.py PACKS_DIR ART_DIR   (run from import_packs.py)

critters/gull_<0..3>.png   LimeZu's beach seagull (idle frames), on the coast and the southern water
critters/frog_<0..1>.png   LimeZu's frog (Modern Interiors animated frog), on southern banks in the warm months
critters/hare_<0..1>.png   the rabbit gone snow-white: snowshoe hares in the northern winter
objects/rg_mush_<v>.png    LimeZu's camping mushrooms (north woods; _winter_ dusted with snow)
objects/rg_pebbles_<v>.png LimeZu's dirt props: frost-split stones on the rocky northern ground
objects/rg_sunflower.png   LimeZu's small sunflower (south; _autumn_ going over, _winter_ a dry stalk)
"""
import os
import sys
from PIL import Image

PACKS, OUT = sys.argv[1], sys.argv[2]
ME = os.path.join(PACKS, "modernexteriors-win", "Modern_Exteriors_16x16")
SING = os.path.join(ME, "Modern_Exteriors_Complete_Singles_16x16")
MI = os.path.join(PACKS, "moderninteriors-win", "3_Animated_objects", "16x16", "spritesheets")


def single(name):
    return Image.open(os.path.join(SING, name + ".png")).convert("RGBA")


def trim(im):
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def tint(im, f):
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            c = px[x, y]
            if c[3]:
                px[x, y] = f(c)
    return out


def snowcap(im):
    """Snow on the top edge of a thing: the topmost two opaque pixels in each column go white-blue."""
    out = im.copy()
    px = out.load()
    for x in range(out.width):
        k = 0
        for y in range(out.height):
            if px[x, y][3]:
                px[x, y] = (240, 244, 252, 255) if k == 0 else (214, 224, 240, 255)
                k += 1
                if k >= 2:
                    break
    return out


os.makedirs(os.path.join(OUT, "critters"), exist_ok=True)
os.makedirs(os.path.join(OUT, "objects"), exist_ok=True)
n = 0
gull = Image.open(os.path.join(ME, "Animated_16x16", "Animated_sheets_16x16", "Beach_Seagull_Idle_Left_16x16.png")).convert("RGBA")
for i, f in enumerate([0, 2, 6, 10]):
    fr = gull.crop((f * 16, 0, f * 16 + 16, 32))
    fr.crop((0, 8, 16, 32)).save(os.path.join(OUT, "critters", "gull_%d.png" % i))
    n += 1
frog = Image.open(os.path.join(MI, "animated_frog_idle.png")).convert("RGBA")
for i, f in enumerate([0, 3]):
    trim(frog.crop((f * 16, 0, f * 16 + 16, 16))).save(os.path.join(OUT, "critters", "frog_%d.png" % i))
    n += 1
for i in range(2):
    rb = Image.open(os.path.join(OUT, "critters", "rabbit_%d.png" % i)).convert("RGBA")
    # keep the outline and the eye dark, everything else snow white with a cool shade
    def white(c):
        lum = (c[0] * 3 + c[1] * 6 + c[2]) / 10
        if lum < 50:
            return c
        return (int(196 + lum * 0.22), int(202 + lum * 0.2), int(214 + lum * 0.16), c[3])
    tint(rb, white).save(os.path.join(OUT, "critters", "hare_%d.png" % i))
    n += 1
for v in range(6):
    m = trim(single("ME_Singles_Camping_16x16_Mushrooms_%d" % (v + 1)))
    m.save(os.path.join(OUT, "objects", "rg_mush_%d.png" % v))
    snowcap(m).save(os.path.join(OUT, "objects", "rg_mush_winter_%d.png" % v))
    n += 2
for v, k in enumerate([2, 3, 4, 16]):
    p = trim(single("ME_Singles_Terrains_and_Fences_16x16_Props_Dirt_%d" % k))
    p.save(os.path.join(OUT, "objects", "rg_pebbles_%d.png" % v))
    snowcap(p).save(os.path.join(OUT, "objects", "rg_pebbles_winter_%d.png" % v))
    n += 2
sf = trim(single("ME_Singles_Garden_16x16_Small_Sunflower"))
sf.save(os.path.join(OUT, "objects", "rg_sunflower.png"))
tint(sf, lambda c: (int(c[0] * 0.85 + 20), int(c[1] * 0.7 + 10), int(c[2] * 0.55), c[3])).save(os.path.join(OUT, "objects", "rg_sunflower_autumn.png"))
snowcap(tint(sf, lambda c: (int(110 + c[0] * 0.15), int(86 + c[1] * 0.1), int(60 + c[2] * 0.05), c[3]))).save(os.path.join(OUT, "objects", "rg_sunflower_winter.png"))
n += 3
print("north and south pictures:", n)
