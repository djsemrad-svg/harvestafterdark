"""Dec 7 evening (Daniel: more LimeZu detail in the mines, more rock variants, survivor camps underground; and "I
love these for the pedestal in town"). Writes into art/:
- objects/rock_<palette>_<v>.png, v 0-5, for every mine palette (upper, lower, ancient, living, crumbling,
  pristine): the two old rock shapes, two ROGN nodes and two LimeZu camping rocks, each recoloured onto the band's
  stone ramp (dark outline, three shades, a highlight).
- mine/<name>.png flat floor details from LimeZu (Worksite dirt mounds and puddles, Camping moss, rope, bottles),
  toned to the mine's dark dirt.
- decor/mine_<name>.png standing props for the mine and its survivor camps (Camping tent, sleeping bags, cooking
  pot over a fire, campfire, backpacks, tires, boards; Worksite pipe and plank stacks).
- objects/notice_board_<v>.png: LimeZu's camping signboards with notices pinned on (Wood_Board 2 and 3).
- objects/town_ledger.png: LimeZu's museum lectern with an open book.
"""
import colorsys, os, sys
from PIL import Image

SRC = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/packs"
OUT = sys.argv[2] if len(sys.argv) > 2 else "art"
ME = os.path.join(SRC, "modernexteriors-win/Modern_Exteriors_16x16/ME_Theme_Sorter_16x16")
CAMP = os.path.join(ME, "11_Camping_Singles_16x16", "ME_Singles_Camping_16x16_%s.png")
WORK = os.path.join(ME, "8_Worksite_Singles_16x16", "ME_Singles_Worksite_16x16_%s.png")
ROGN = os.path.join(SRC, "ROGN_Free", "Nodes", "%s.png")

RAMPS = {   # outline, dark, mid, light, highlight
    "upper": ["#2a201b", "#4e3d31", "#76604c", "#9c8268", "#c2a98a"],
    "lower": ["#202229", "#3c4048", "#5d636c", "#838a93", "#adb4bc"],
    "ancient": ["#2e241a", "#57462f", "#81694a", "#a98f68", "#d0b994"],
    "living": ["#1c261c", "#344632", "#4f6747", "#6f8a5c", "#9ab47e"],
    "crumbling": ["#291a17", "#4a2f28", "#6e4a3c", "#94705a", "#b9977c"],
    "pristine": ["#1e2230", "#37405a", "#56627f", "#7c89a6", "#a9b6d0"],
}


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def lum(p):
    return p[0] * 0.3 + p[1] * 0.59 + p[2] * 0.11


def no_green(im):
    """Take the grass tufts off LimeZu's outdoor rocks."""
    out = im.copy(); px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a and g > r + 12 and g > b + 6: px[x, y] = (0, 0, 0, 0)
    return out


def ramp(im, pal):
    """Each pixel to the ramp by its brightness among the picture's own shades; the darkest stays the outline."""
    cols = sorted({p[:3] for p in im.getdata() if p[3] > 0}, key=lambda c: lum(c))
    if not cols: return im
    lo, hi = lum(cols[0]), lum(cols[-1])
    R = [hexc(h) for h in pal]
    out = im.copy(); px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] == 0: continue
            t = (lum(p) - lo) / max(1.0, hi - lo)
            i = 0 if t < 0.12 else (1 if t < 0.38 else (2 if t < 0.62 else (3 if t < 0.85 else 4)))
            q = R[i]
            px[x, y] = (q[0], q[1], q[2], p[3])
    return out


def fit16(im):
    """Trim and sit on the bottom of a 16 x 16 cell, centred."""
    bb = im.getbbox()
    if not bb: return Image.new("RGBA", (16, 16))
    im = im.crop(bb)
    if im.width > 16 or im.height > 16:
        s = min(16 / im.width, 16 / im.height)
        im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.NEAREST)
    out = Image.new("RGBA", (16, 16))
    out.alpha_composite(im, ((16 - im.width) // 2, 16 - im.height))
    return out


def dull(im, k=0.85, dark=0.9):
    out = im.copy(); px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if not a: continue
            h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            rr, gg, bb = colorsys.hls_to_rgb(h, l * dark, s * k)
            px[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255), a)
    return out


def save(im, rel):
    p = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p)


def build():
    n = 0
    old = [Image.open(os.path.join(OUT, "objects", "rock_upper_0.png")).convert("RGBA"),
           Image.open(os.path.join(OUT, "objects", "rock_lower_1.png")).convert("RGBA")]
    if not os.path.exists(os.path.join(OUT, "objects", "rock_upper_0_src.png")):
        old[0].save(os.path.join(OUT, "objects", "rock_upper_0_src.png")); old[1].save(os.path.join(OUT, "objects", "rock_lower_1_src.png"))
    else:
        old = [Image.open(os.path.join(OUT, "objects", "rock_upper_0_src.png")).convert("RGBA"),
               Image.open(os.path.join(OUT, "objects", "rock_lower_1_src.png")).convert("RGBA")]
    shapes = old + [fit16(Image.open(ROGN % "stoneNode").convert("RGBA")), fit16(Image.open(ROGN % "forgeStoneNode").convert("RGBA")),
                    fit16(no_green(Image.open(CAMP % "Rock_3").convert("RGBA"))), fit16(no_green(Image.open(CAMP % "Rock_7").convert("RGBA")))]
    for pal, R in RAMPS.items():
        for v, sh in enumerate(shapes):
            save(ramp(sh, R), "objects/rock_%s_%d.png" % (pal, v)); n += 1
    # flat floor details (mine/<name>.png), toned to dark cave dirt
    for name, src in [("lz_mound_1", WORK % "Props_2"), ("lz_mound_2", WORK % "Props_3"), ("lz_mound_3", WORK % "Props_8"),
                      ("lz_puddle", WORK % "Props_5"), ("lz_moss_1", CAMP % "Moss_1"), ("lz_moss_2", CAMP % "Moss_2"),
                      ("lz_rope", CAMP % "Rope_1"), ("lz_bottles", CAMP % "Bottle_2"), ("lz_bottle", CAMP % "Bottle_5")]:
        im = fit16(Image.open(src).convert("RGBA"))
        im = dull(im, 0.75, 0.72) if "mound" in name else dull(im, 0.8, 0.8)
        save(im, "mine/%s.png" % name); n += 1
    # standing props (decor/mine_<name>.png)
    for name, src in [("tent", CAMP % "Tent_3"), ("tent_blue", CAMP % "Tent_1"), ("sleeping_bag", CAMP % "Sleeping_Bag_3"),
                      ("sleeping_bag_2", CAMP % "Sleeping_Bag_4"), ("cookpot", CAMP % "Hanging_Cooking_Pot_5"), ("campfire", CAMP % "Campfire_3"),
                      ("backpack", CAMP % "Backpack_3"), ("backpack_2", CAMP % "Backpack_5"), ("tire", CAMP % "Tire_1"),
                      ("pipes", WORK % "Stacked_Material_2"), ("boards", WORK % "Stacked_Material_1"), ("rope", CAMP % "Rope_2")]:
        im = Image.open(src).convert("RGBA")
        im = im.crop(im.getbbox())
        save(dull(im, 0.8, 0.82), "decor/mine_%s.png" % name); n += 1
    # the town notice boards
    for v, k in enumerate([2, 3, 2, 3]):
        im = Image.open(CAMP % ("Wood_Board_%d" % k)).convert("RGBA")
        im = im.crop(im.getbbox())
        save(dull(im, 0.9, 0.95), "objects/notice_board_%d.png" % v); n += 1
    # Dec 7 (Daniel: "do we have a bettr asset for this"): the town ledger on the square is LimeZu's museum
    # lectern with an open book (Modern Interiors, Museum single 132)
    import glob
    mi = os.path.join(SRC, "moderninteriors-win", "1_Interiors", "16x16", "Theme_Sorter_Singles", "22_Museum_Singles")
    src = glob.glob(os.path.join(mi, "*_132.png"))
    if src:
        im = Image.open(src[0]).convert("RGBA")
        save(im.crop(im.getbbox()), "objects/town_ledger.png"); n += 1
    return n


if __name__ == "__main__":
    print("mine extras:", build())

# Dec 7: the kids' toy pistols (art/held/toy_gun*.png) are drawn in the repo directly (see git history); kept here
# as a note so a rebuild of art/ from the packs doesn't look for them in a pack.

