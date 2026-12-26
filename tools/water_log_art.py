#!/usr/bin/env python3
"""Dec 25 (Daniel: "Add a limezu log"): the log floating in ponds, art/tiles/water_log.png, is LimeZu's single upright
log from Modern Exteriors (Camping, Tileset_22), turned on its side (rows and columns swapped, so its light still
falls from the top and the cut end faces right), replacing the old one drawn in code.
Only the log itself is kept (its grass tufts are dropped). The bottom rows sit under the water: those pixels are
LimeZu's own, shaded toward the pond's blue-green (a colour change only, no pixel moves).
Packs folder: LIMEZU_PACKS (default /tmp/packs). Run: python3 -I tools/water_log_art.py
"""
import colorsys, glob, os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACKS = os.environ.get("LIMEZU_PACKS", "/tmp/packs")
CUT = (64, 195, 82, 222)      # the single upright log, in 16 px pixels after shrinking the MV sheet by 3
UNDER = 3                     # rows under the waterline
WATER = (47, 106, 120)


def is_grass(p):
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    return 0.2 < h < 0.45 and s > 0.25


def largest(im):
    """Keep only the biggest connected piece (the cut can catch the edge of a neighbour on the sheet)."""
    px = im.load()
    seen, best = set(), []
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] == 0 or (x, y) in seen: continue
            comp, stack = [], [(x, y)]
            seen.add((x, y))
            while stack:
                cx, cy = stack.pop()
                comp.append((cx, cy))
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < im.width and 0 <= ny < im.height and (nx, ny) not in seen and px[nx, ny][3]:
                        seen.add((nx, ny)); stack.append((nx, ny))
            if len(comp) > len(best): best = comp
    out = Image.new("RGBA", im.size)
    op = out.load()
    for x, y in best: op[x, y] = px[x, y]
    return out.crop(out.getbbox())


def main():
    src = glob.glob(os.path.join(PACKS, "Modern_Exteriors", "**", "Tileset_22_MV.png"), recursive=True)[0]
    sheet = Image.open(src).convert("RGBA")
    sheet = sheet.resize((sheet.width // 3, sheet.height // 3), Image.NEAREST)   # MV sheets are exactly 3x
    im = sheet.crop(CUT)
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] and is_grass(px[x, y]): px[x, y] = (0, 0, 0, 0)
    im = largest(im).transpose(Image.Transpose.TRANSPOSE)
    px = im.load()
    for y in range(im.height - UNDER, im.height):
        k = 0.45 + 0.12 * (y - (im.height - UNDER))         # deeper rows sink further into the blue-green
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a: px[x, y] = (round(r + (WATER[0] - r) * k), round(g + (WATER[1] - g) * k), round(b + (WATER[2] - b) * k), a)
    im.save(os.path.join(ROOT, "art", "tiles", "water_log.png"))
    print(im.size)


if __name__ == "__main__":
    main()
