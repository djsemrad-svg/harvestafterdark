"""Pictures for the Militia Trials shooting range and the Hollow Night lantern maze (Dec 12), in the LimeZu palette
(slate outline, warm wood): the target stand (a post and a board; the cut-outs that pop up are drawn by the game),
the range bench, the maze wall of hay bales (LimeZu's bale, already in art/objects/hay_bale.png) and the candle
on its stand, unlit and lit.

Run: python3 -I tools/fest_games_art.py <art folder>   (also run by import_packs.py)
"""
import os
import sys
from PIL import Image

INK = (58, 58, 80, 255)
WOOD = (150, 100, 62, 255)
WOOD_D = (110, 72, 46, 255)
WOOD_L = (186, 132, 82, 255)
STRAW = (226, 196, 120, 255)


def rect(px, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px[x, y] = c


def outline(im):
    out = im.copy()
    src, px = im.load(), out.load()
    for y in range(im.height):
        for x in range(im.width):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < im.width and 0 <= y + dy < im.height and src[x + dx, y + dy][3] and src[x + dx, y + dy] != INK:
                    px[x, y] = INK
                    break
    return out


def target_stand():
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    rect(px, 2, 10, 13, 12, WOOD)        # the lowered board, lying back on its hinge
    rect(px, 2, 10, 13, 10, WOOD_L)
    rect(px, 7, 5, 8, 14, WOOD_D)        # post
    rect(px, 4, 14, 11, 14, WOOD_D)      # foot
    for x in (4, 8, 12):
        px[x, 11] = WOOD_D
    return outline(im)


def bench():
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    rect(px, 1, 6, 14, 8, WOOD_L)
    rect(px, 1, 9, 14, 9, WOOD_D)
    rect(px, 2, 10, 3, 14, WOOD_D)
    rect(px, 12, 10, 13, 14, WOOD_D)
    rect(px, 5, 4, 9, 6, (92, 96, 110, 255))     # an ammo tin
    rect(px, 5, 4, 9, 4, (140, 146, 160, 255))
    px[11, 5] = (200, 60, 50, 255)               # a little red flag on a stick
    px[11, 4] = (200, 60, 50, 255)
    px[12, 4] = (200, 60, 50, 255)
    rect(px, 11, 4, 11, 6, WOOD_D)
    return outline(im)


def candle(lit):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    rect(px, 5, 11, 10, 14, (120, 120, 132, 255))       # a little stone stand
    rect(px, 5, 11, 10, 11, (160, 160, 172, 255))
    rect(px, 7, 6, 8, 10, (236, 228, 200, 255))         # the candle
    px[7, 6] = (250, 244, 224, 255)
    px[7, 5] = (40, 30, 24, 255)                        # wick
    if lit:
        px[7, 4] = (255, 200, 80, 255)
        px[7, 3] = (255, 236, 150, 255)
        px[8, 4] = (240, 140, 50, 255)
        px[6, 4] = (240, 140, 50, 255)
    return outline(im)


def build(art):
    d = os.path.join(art, "objects")
    target_stand().save(os.path.join(d, "fest_target.png"))
    bench().save(os.path.join(d, "fest_bench.png"))
    candle(False).save(os.path.join(d, "maze_candle.png"))
    candle(True).save(os.path.join(d, "maze_candle_lit.png"))
    bale = os.path.join(d, "hay_bale.png")
    if os.path.exists(bale):
        im = Image.open(bale).convert("RGBA")
        full = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        full.alpha_composite(im, (0, 16 - im.height))
        full.save(os.path.join(d, "maze_bale.png"))
        pk = os.path.join(d, "fest_pumpkin_0.png")
        if os.path.exists(pk):      # a jack-o'-lantern sitting on a bale, for the maze's outer wall
            p = Image.open(pk).convert("RGBA")
            lamp = Image.new("RGBA", (16, 16 + p.height - 4), (0, 0, 0, 0))
            lamp.alpha_composite(im, (0, lamp.height - im.height))
            lamp.alpha_composite(p, ((16 - p.width) // 2, 0))
            lamp.save(os.path.join(d, "maze_bale_lamp.png"))
    sign = os.path.join(d, "fest_sign.png")
    if os.path.exists(sign):
        Image.open(sign).save(os.path.join(d, "maze_sign.png"))
    print("fest_games_art: done")


if __name__ == "__main__":
    build(sys.argv[1])
