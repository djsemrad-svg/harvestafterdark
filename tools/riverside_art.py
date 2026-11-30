# Riverside Row and the Long Night Supper (Nov 30): long supper tables and the share crate.
# Run last by import_packs.py (needs SRC, OUT, save). Sources: Modern Exteriors 16x16, 11 Camping
# (benched tables with and without dishes); the game's own crate picture for the share crate.
import os, colorsys
from PIL import Image

ME = os.path.join(SRC, "modernexteriors-win", "Modern_Exteriors_16x16", "Modern_Exteriors_Complete_Singles_16x16")
CAMP = os.path.join(ME, "ME_Singles_Camping_16x16_%s.png")


def load(p):
    return Image.open(p).convert("RGBA")


def dull(im, sat=0.85, val=0.95):
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            r2, g2, b2 = colorsys.hsv_to_rgb(h, s * sat, v * val)
            px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    return im


def bench_rows(im):
    """The rows of the front bench: from the first fully clear row under the table top to the bottom."""
    w, h = im.size
    px = im.load()
    # walk up from the bottom past the bench, then find the gap (legs only) between bench and table
    rows = [sum(1 for x in range(w) if px[x, y][3] > 128) for y in range(h)]
    y = h - 1
    while y > 0 and rows[y] == 0:
        y -= 1
    bottom = y
    while y > 0 and rows[y] <= w * 0.6:     # the bench's own legs
        y -= 1
    while y > 0 and rows[y] > w * 0.6:      # the bench plank
        y -= 1
    top = y + 1
    return top, bottom


def long_table(src):
    """A table seen from the front with a bench behind it as well as in front, for people to sit at."""
    im = load(CAMP % src)
    bb = im.getbbox()
    im = im.crop((0, bb[1], im.width, bb[3]))
    top, bottom = bench_rows(im)
    bench = im.crop((0, top, im.width, bottom + 1))
    out = Image.new("RGBA", (im.width, im.height + bench.height - 3), (0, 0, 0, 0))
    out.alpha_composite(bench, (0, 0))                     # back bench, mostly hidden by the table
    out.alpha_composite(im, (0, bench.height - 3))
    return dull(out)


n = 0
save(long_table("Benched_Table_4"), "objects/supper_table_0.png"); n += 1
t1 = long_table("Benched_Table_3")
# a few dishes from the small table on the plain long one
dish = load(CAMP % "Benched_Table_2")
db = dish.getbbox()
dish = dish.crop((db[0], db[1], db[2], db[3]))
plate = dull(dish.crop((4, 6, 30, 16)))
ty = t1.height - 24
t1.alpha_composite(plate, (10, max(0, ty)))
save(t1, "objects/supper_table_1.png"); n += 1
# the share crate is the game's own supply crate, a little warmer
crate = os.path.join(OUT, "objects", "crate.png")
if os.path.exists(crate):
    save(load(crate), "objects/share_crate.png"); n += 1
print("riverside: %d pictures" % n)
