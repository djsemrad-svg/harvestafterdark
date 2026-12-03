"""Fishing rods (Dec 2, Daniel: use the LimeZu rod, recoloured for each kind of rod in the game).
Menu pictures: LimeZu Modern Interiors' fishing shop rod (standing, with reel, line and bobber) recoloured for each
rod, in a 32 x 32 picture (shown at half size in menus, like the long guns).
In your hand: the LimeZu Modern Farm rod in the fishing animation (art/characters/farm/tool_fish_*.png, made by
farm_poses.py) recoloured the same way, written as tool_<anim>_<rod id>.png; WorldView picks the one for the rod
you're holding and falls back to the plain strip.
Run from import_packs.py after farm_poses (SRC, OUT, save given), or alone: python3 tools/rod_art.py <packs> <art>"""
import os
import sys
from PIL import Image

if "SRC" not in globals():
    SRC, OUT = sys.argv[1], sys.argv[2]
    save = None


def _save(im, rel):
    if save is not None:
        save(im, rel)
    else:
        p = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        im.save(p)


# shaft light, shaft dark, grip light, grip dark, reel (None keeps the pack's grey)
RODS = {
    "fishing_rod": ((196, 184, 164), (150, 136, 120), (120, 86, 62), (92, 64, 46), None),             # Driftwood
    "fishing_rod_bamboo": ((222, 206, 112), (150, 150, 64), (200, 150, 90), (160, 112, 62), None),
    "fishing_rod_fiberglass": ((110, 186, 120), (56, 120, 80), (72, 72, 84), (50, 50, 60), None),
    "fishing_rod_ironreel": ((150, 190, 230), (80, 116, 170), (64, 64, 76), (44, 44, 54), (120, 126, 140)),
    "fishing_rod_aurium": ((110, 230, 205), (34, 150, 128), (240, 200, 90), (190, 140, 40), (232, 192, 80)),
}

# the shop rod's colours
SHOP = {"shaft": (208, 190, 156), "shaft2": (185, 158, 134), "grip": (230, 63, 56), "grip2": (217, 50, 50),
        "reel": (167, 151, 150)}
# the fishing animation rod's colours: three shades of wood along the rod, and the reel's greys
ANIM_SHAFT = [(213, 147, 94), (202, 136, 84), (168, 95, 70)]
ANIM_REEL = [(157, 163, 183), (139, 139, 171), (125, 127, 153)]


def swap(im, table):
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in table:
                px[x, y] = (*table[(r, g, b)], a)
    return im


def mix(c1, c2, t):
    return tuple(round(a + (b - a) * t) for a, b in zip(c1, c2))


shop = os.path.join(SRC, "moderninteriors-win", "1_Interiors", "16x16", "Theme_Sorter_Singles", "9_Fishing_Singles",
                    "Fishing_Singles_12.png")
n = 0
if os.path.isfile(shop):
    base = Image.open(shop).convert("RGBA")
    base = base.crop(base.getbbox())
    for rid, (s1, s2, g1, g2, reel) in RODS.items():
        t = {SHOP["shaft"]: s1, SHOP["shaft2"]: s2, SHOP["grip"]: g1, SHOP["grip2"]: g2}
        if reel:
            t[SHOP["reel"]] = reel
        im = swap(base, t)
        out = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        out.alpha_composite(im, ((32 - im.width) // 2, (32 - im.height) // 2))
        _save(out, "icons/%s.png" % rid)
        n += 1

for anim in ("fish_throw", "fish_idle", "fish_pull", "fish_caught"):
    p = os.path.join(OUT, "characters", "farm", "tool_%s.png" % anim)
    if not os.path.isfile(p):
        continue
    strip = Image.open(p).convert("RGBA")
    for rid, (s1, s2, g1, g2, reel) in RODS.items():
        t = {ANIM_SHAFT[0]: s1, ANIM_SHAFT[1]: mix(s1, s2, 0.35), ANIM_SHAFT[2]: s2}
        if reel:
            for i, c in enumerate(ANIM_REEL):
                t[c] = mix(reel, (60, 50, 30), i * 0.2)
        _save(swap(strip, t), "characters/farm/tool_%s_%s.png" % (anim, rid))
print("fishing rods:", n)
