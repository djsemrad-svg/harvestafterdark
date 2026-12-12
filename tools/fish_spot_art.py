"""LimeZu's bubbles and swimming fish shadows (Modern Exteriors animated sheets), for fishing spots (Dec 12, Daniel:
"an animation, whether it be bubbles or shadows of fish, should increase bite rates ... and/or the chance of
rarer fish").

The sheets are drawn on LimeZu's own water colour; that is taken out, so they sit on the game's water: pixels darker
than the water become see-through dark (the fish), lighter ones see-through white (the bubbles).
Writes art/fx/fishspot_<bubbles|fish1|fish2|fish3>_f<N>.png and art/fx/fishspot.json (frame counts).

Run: python3 -I tools/fish_spot_art.py <packs folder> <art folder>   (also run by import_packs.py)
"""
import json
import os
import sys
from PIL import Image

SHEETS = {"bubbles": "Bubbles_16x16.png", "fish1": "Fishes_1_16x16.png", "fish2": "Fishes_2_16x16.png",
          "fish3": "Fishes_3_16x16.png"}
WATER = (60, 163, 178)


def lum(c):
    return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def cut(cell):
    out = Image.new("RGBA", cell.size, (0, 0, 0, 0))
    src, px = cell.load(), out.load()
    base = lum(WATER)
    for y in range(cell.height):
        for x in range(cell.width):
            c = src[x, y]
            if c[3] == 0:
                continue
            d = lum(c) - base
            if abs(d) < 3:
                continue
            if d < 0:   # fish shadow: deep blue, more solid the darker it is
                px[x, y] = (14, 38, 60, min(225, int(-d * 16)))
            else:       # bubble: white
                px[x, y] = (240, 252, 255, min(255, int(d * 13)))
    return out


def build(packs, art):
    d = os.path.join(packs, "modernexteriors-win", "Modern_Exteriors_16x16", "Animated_16x16", "Animated_sheets_16x16")
    if not os.path.isdir(d):
        print("fish_spot_art: no sheets in", d)
        return
    out_dir = os.path.join(art, "fx")
    os.makedirs(out_dir, exist_ok=True)
    counts = {}
    for kind, fn in SHEETS.items():
        sh = Image.open(os.path.join(d, fn)).convert("RGBA")
        n = sh.width // 16
        counts[kind] = n
        for i in range(n):
            cut(sh.crop((i * 16, 0, i * 16 + 16, 16))).save(os.path.join(out_dir, "fishspot_%s_f%d.png" % (kind, i)))
    json.dump(counts, open(os.path.join(out_dir, "fishspot.json"), "w"))
    print("fish_spot_art:", counts)


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2])
