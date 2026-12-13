"""Dirt in LimeZu's style (Dec 12, Daniel: "Why are all the paths and road like this? So straight ... make the dirt
more detailed and varied, and the edges more natural and curved").

LimeZu's dirt (Modern Farm terrains, and the dirt paths in the power-station picture) is a warm orange-tan, nearly
flat, with darker and lighter grains. Eight 16 x 16 dirt tiles: five plain ones with their own grains (so the ground
never repeats), one with pebbles, one with a little tuft of grass and one with a darker damp patch. A touch duller than
the pack, like the other LimeZu art in the game. The edges (round, wobbly, a dark rim and grass tufts over the dirt)
are made in the game from these (Art.dirt_tile).

Writes art/tiles/dirt_0..7.png (and removes the old dirt_edge_* lips, which the game no longer uses).

Run: python3 -I tools/limezu_dirt.py <art folder>   (also run by import_packs.py, after the recolour)
"""
import glob
import os
import random
import sys
from PIL import Image

BASE = (196, 134, 86)
DARK = (176, 116, 76)
DARKER = (156, 100, 68)
LIGHT = (212, 152, 100)
INK = (88, 64, 58)
STONE = [(150, 140, 128), (122, 112, 102), (176, 168, 156)]
GRASS = [(66, 132, 78), (84, 156, 90), (52, 112, 70)]


def grains(px, rnd, n_dark, n_light):
    for _ in range(n_dark):
        x, y = rnd.randrange(16), rnd.randrange(16)
        px[x, y] = DARK
        if rnd.random() < 0.35:
            px[(x + 1) % 16, y] = DARK
    for _ in range(n_light):
        x, y = rnd.randrange(16), rnd.randrange(16)
        px[x, y] = LIGHT
    for _ in range(2):          # a few darker grains in little clumps
        x, y = rnd.randrange(16), rnd.randrange(16)
        px[x, y] = DARKER


def pebble(px, x, y, big):
    c = STONE
    if big:
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 1)):
            px[x + dx, y + dy] = c[0]
        px[x, y] = c[2]
        px[x + 1, y + 1] = c[1]
        px[x + 2, y + 1] = c[1]
        for dx in range(-1, 4):
            if 0 <= x + dx < 16 and y + 2 < 16 and px[x + dx, y + 2][:3] != c[1]:
                px[x + dx, y + 2] = DARKER      # its shadow
    else:
        px[x, y] = c[2]
        px[x + 1, y] = c[0]
        if y + 1 < 16:
            px[x, y + 1] = c[1]
            px[x + 1, y + 1] = DARKER


def tuft(px, x, y):
    blades = [(0, 0), (0, -1), (1, 0), (1, -1), (1, -2), (2, 0), (2, -1), (3, 0)]
    for dx, dy in blades:
        g = GRASS[1] if dy == -2 or (dx == 1 and dy == -1) else (GRASS[0] if dy == -1 else GRASS[2])
        px[x + dx, y + dy] = g
    for dx in range(4):
        px[x + dx, y + 1] = DARK


def damp(px, rnd):
    cx, cy = rnd.randrange(4, 12), rnd.randrange(4, 12)
    for y in range(16):
        for x in range(16):
            d = ((x - cx) / 4.5) ** 2 + ((y - cy) / 3.2) ** 2
            if d < 1.0:
                r, g, b = px[x, y][:3]
                k = 0.86 if d < 0.6 else 0.93
                px[x, y] = (int(r * k), int(g * k), int(b * k * 1.02))


def build(art):
    d = os.path.join(art, "tiles")
    for v in range(8):
        rnd = random.Random(7100 + v)
        im = Image.new("RGB", (16, 16), BASE)
        px = im.load()
        grains(px, rnd, 9 + v % 3 * 2, 5 + v % 2 * 2)
        if v == 5:
            pebble(px, rnd.randrange(2, 8), rnd.randrange(2, 7), True)
            pebble(px, rnd.randrange(9, 13), rnd.randrange(9, 13), False)
            pebble(px, rnd.randrange(2, 6), rnd.randrange(11, 14), False)
        elif v == 6:
            tuft(px, rnd.randrange(3, 10), rnd.randrange(6, 12))
        elif v == 7:
            damp(px, rnd)
        im.convert("RGBA").save(os.path.join(d, "dirt_%d.png" % v))
        # winter: frozen, darker ground with a dusting of snow in the grains (and snow where the tuft was)
        w = im.copy()
        wp = w.load()
        for y in range(16):
            for x in range(16):
                r, g, b = wp[x, y]
                if (r, g, b) in GRASS:
                    wp[x, y] = (226, 232, 240)
                    continue
                l = (r + g + b) / 3
                wp[x, y] = (int(r * 0.62 + l * 0.22), int(g * 0.66 + l * 0.22), int(b * 0.72 + l * 0.24))
        for _ in range(10):
            x, y = rnd.randrange(16), rnd.randrange(16)
            wp[x, y] = (214, 222, 234)
        w.convert("RGBA").save(os.path.join(d, "dirt_winter_%d.png" % v))
    for f in glob.glob(os.path.join(d, "dirt_edge_*")):
        os.remove(f)
    print("limezu_dirt: 8 tiles, 8 winter tiles")


if __name__ == "__main__":
    build(sys.argv[1])
