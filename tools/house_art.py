"""The farmhouse rooms (Dec 13, Daniel: "give those the same treatment you've given other interiors using limezu
assets"): LimeZu Modern Interiors pieces cut from the theme sheets (16 x 16 cells, shadowless sorter).

usage: python3 house_art.py PACKS_DIR ART_DIR   (run from import_packs.py)

objects/<name>.png for furniture (drawn standing on their bottom row), decor/<name>.png for rugs and wall pictures.
"""
import os
import sys
from PIL import Image

PACKS, OUT = sys.argv[1], sys.argv[2]
TS = os.path.join(PACKS, "moderninteriors-win", "1_Interiors", "16x16", "Theme_Sorter_Shadowless")
SHEETS = {"LR": "2_LivingRoom_Shadowless.png", "BD": "4_Bedroom_Shadowless.png", "BT": "3_Bathroom_Shadowless.png",
          "K": "12_Kitchen_Shadowless.png", "G": "1_Generic_Shadowless.png"}
_cache = {}


def sheet(k):
    if k not in _cache:
        _cache[k] = Image.open(os.path.join(TS, SHEETS[k])).convert("RGBA")
    return _cache[k]


def cell(k, c, r, w=1, h=1):
    im = sheet(k).crop((c * 16, r * 16, (c + w) * 16, (r + h) * 16))
    bb = im.getbbox()
    if not bb:
        raise SystemExit("empty cell %s %d %d" % (k, c, r))
    # keep the full width (so pieces line up with their tiles), trim empty rows above
    return im.crop((0, bb[1], im.width, im.height))


def blob(k, sx, sy, lim=None):
    """The piece under a seed pixel: every pixel joined to it (8-neighbours, gaps of one pixel bridged), cropped.
    The theme sheets don't keep to the 16-pixel grid, so pieces are found by what touches, not by cell."""
    im = sheet(k)
    W, H = im.size
    a = im.getchannel("A").load()
    if a[sx, sy] == 0:      # nudge onto the piece
        for r in range(1, 8):
            hit = [(sx + dx, sy + dy) for dx in range(-r, r + 1) for dy in range(-r, r + 1) if 0 <= sx + dx < W and 0 <= sy + dy < H and a[sx + dx, sy + dy] > 0]
            if hit:
                sx, sy = hit[0]
                break
    seen = {(sx, sy)}
    st = [(sx, sy)]
    while st:
        x, y = st.pop()
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                n = (x + dx, y + dy)
                if n in seen or not (0 <= n[0] < W and 0 <= n[1] < H) or a[n] == 0:
                    continue
                if lim and not (lim[0] <= n[0] < lim[2] and lim[1] <= n[1] < lim[3]):
                    continue
                seen.add(n)
                st.append(n)
    xs = [p[0] for p in seen]; ys = [p[1] for p in seen]
    box = (min(xs), min(ys), max(xs) + 1, max(ys) + 1)
    out = Image.new("RGBA", (box[2] - box[0], box[3] - box[1]), (0, 0, 0, 0))
    src = im.load(); dst = out.load()
    for (x, y) in seen:
        dst[x - box[0], y - box[1]] = src[x, y]
    return out


OBJ = {
    # living room
    "hs_sofa_grey": ("LR", 40, 463, (16, 446, 64, 484)), "hs_sofa_brown": ("LR", 127, 463, (112, 446, 144, 484)),
    "hs_bookshelf": ("LR", 176, 405, (160, 384, 192, 426)), "hs_bookshelf_b": ("LR", 207, 405, (192, 384, 224, 426)),
    "hs_plant_tall": ("LR", 224, 360), "hs_plant_small": ("LR", 200, 330), "hs_globe": ("LR", 199, 362),
    "hs_floor_lamp": ("LR", 183, 203), "hs_cabinet": ("LR", 127, 87), "hs_plant_table": ("LR", 214, 130),
    "hs_tv": ("BD", 156, 208),
    # bedroom
    "hs_dresser": ("BD", 212, 150, (186, 136, 240, 160)), "hs_wardrobe": ("BD", 24, 1594), "hs_nightlamp": ("BD", 7, 1159),
    "hs_bunk": ("BD", 24, 1401), "hs_bed_green": ("BD", 141, 345), "hs_bed_blue": ("BD", 172, 345),
    # bathroom
    "hs_toilet": ("BT", 168, 55), "hs_tub": ("BT", 241, 260), "hs_vanity": ("BT", 129, 105),
    "hs_washer": ("BT", 208, 30), "hs_towels": ("BT", 239, 25),
}
DECOR = {
    "hs_rug_green": ("BD", 127, 1087), "hs_rug_orange": ("BD", 176, 1087), "hs_rug_round": ("BD", 224, 1279),
    "hs_rug_check": ("BD", 224, 1169), "hs_rug_pink": ("BD", 24, 362), "hs_rug_dots": ("BD", 71, 362),
    "hs_pic_a": ("LR", 8, 433), "hs_pic_b": ("LR", 8, 467), "hs_pic_c": ("LR", 8, 498), "hs_pic_d": ("LR", 8, 528),
    "hs_map": ("LR", 176, 370), "hs_mirror": ("BT", 136, 147),
}

if __name__ == "__main__":
    os.makedirs(os.path.join(OUT, "objects"), exist_ok=True)
    os.makedirs(os.path.join(OUT, "decor"), exist_ok=True)
    n = 0
    for nm, a in OBJ.items():
        blob(*a).save(os.path.join(OUT, "objects", nm + ".png"))
        n += 1
    for nm, a in DECOR.items():
        blob(*a).save(os.path.join(OUT, "decor", nm + ".png"))
        n += 1
    print("farmhouse pictures:", n)
